/// scr_Battle (Pass 1 — 2.5D Orbital Stage & Kinetic Combat Loop)

function write_to_battle_log(_text) {
    show_debug_message(_text);
    array_push(global.battle_log_buffer, _text);
    var _mgr = obj_battle_controller;
    if (instance_exists(_mgr)) {
        _mgr.menu_message = _text;
        _mgr.message_waiting = true;
    }
}

function scr_battle_confirm_pressed() {
    return keyboard_check_pressed(ord("Z")) || keyboard_check_pressed(vk_enter);
}

// =====================================================================
// ENCOUNTERS & MULTI-POSE SPRITES
// =====================================================================

function scr_get_encounter_enemies(_encounter_id) {
    switch (_encounter_id) {
        case "test":         return ["Test Enemy", "Test Enemy", "Test Enemy"];
        case "test_solo":    return ["Test Enemy"];
        case "test_duo":     return ["Test Enemy", "Test Enemy"];
        case "test_trio":    return ["Test Enemy", "Test Enemy", "Test Enemy"];
        case "test_saturos": return ["Saturos"];
        default:             return ["Test Enemy", "Test Enemy", "Test Enemy"];
    }
}

function scr_battler_build_sprites(_name, _is_party) {
    var _idle = spr_b_ERROR;
    var _atk1 = -1;
    var _atk2 = -1;
    var _hit  = -1;
    var _cast = -1;
    var _flip = 1; // +1 = draws as authored, -1 = mirrored horizontally

    if (_is_party) {
        // Use Joshua's dedicated Golden Sun back-view sprites when present
        var _isaac = asset_get_index("spr_b_isaac_back");
        if (_name == "Joshua" && _isaac != -1) {
            _idle = _isaac;
            _atk1 = asset_get_index("spr_b_isaac_back_attack1");
            _atk2 = asset_get_index("spr_b_isaac_back_attack2");
            _hit  = asset_get_index("spr_b_isaac_back_hit");
            _cast = asset_get_index("spr_b_isaac_back_cast1");
            _flip = 1;
        } else {
            // Fall back to overworld character idle sprite until dedicated battle sheets exist
            if (instance_exists(obj_party_controller)
                && variable_struct_exists(obj_party_controller.char_sprites, _name)) {
                var _set = obj_party_controller.char_sprites[$ _name];
                if (variable_struct_exists(_set, "idle") && _set.idle != -1) _idle = _set.idle;
            } else {
                var _guess = asset_get_index("spr_" + string_lower(_name) + "_stand");
                if (_guess != -1) _idle = _guess;
            }
            _flip = -1; // Face left toward enemies
        }
    } else {
        if (variable_struct_exists(global.enemy_index, _name)) {
            var _e = global.enemy_data[global.enemy_index[$ _name]];
            var _s_idle = variable_struct_exists(_e, "enemy_standing_sprite")
                ? _e.enemy_standing_sprite
                : (variable_struct_exists(_e, "enemy_sprite") ? _e.enemy_sprite : "");
            var _idx = asset_get_index(_s_idle);
            if (_idx != -1) _idle = _idx;

            if (variable_struct_exists(_e, "enemy_attack_sprite1")) _atk1 = asset_get_index(_e.enemy_attack_sprite1);
            if (variable_struct_exists(_e, "enemy_attack_sprite2")) _atk2 = asset_get_index(_e.enemy_attack_sprite2);
            if (variable_struct_exists(_e, "enemy_hurt_sprite"))    _hit  = asset_get_index(_e.enemy_hurt_sprite);
            if (variable_struct_exists(_e, "enemy_cast_sprite"))    _cast = asset_get_index(_e.enemy_cast_sprite);
        }
        _flip = 1;
    }

    return {
        idle:    _idle,
        attack1: (_atk1 != -1) ? _atk1 : _idle,
        attack2: (_atk2 != -1) ? _atk2 : ((_atk1 != -1) ? _atk1 : _idle),
        hit:     (_hit  != -1) ? _hit  : _idle,
        cast:    (_cast != -1) ? _cast : _idle,
        flip:    _flip
    };
}

function scr_battler_get_active_sprite(_b) {
    switch (_b.anim_state) {
        case "attack":
        case "attack1": return _b.sprites.attack1;
        case "attack2": return _b.sprites.attack2;
        case "hit":     return _b.sprites.hit;
        case "cast":    return _b.sprites.cast;
        default:        return _b.sprites.idle;
    }
}

// =====================================================================
// BATTLER CONSTRUCTOR (Includes Equipped Gear Bonuses + 3D Coords)
// =====================================================================

function scr_party_calc_gear_bonuses(_c) {
    var _out = { hp: 0, vp: 0, atk: 0, def: 0, agi: 0, luk: 0 };
    var _slots = [_c.eq_weapon, _c.eq_helm, _c.eq_shirt, _c.eq_armor, _c.eq_shield, _c.eq_boots, _c.eq_acc1, _c.eq_acc2];
    for (var i = 0; i < array_length(_slots); i++) {
        var _it = _slots[i];
        if (_it == undefined || !is_struct(_it)) continue;
        if (variable_struct_exists(_it, "weap_attack"))  _out.atk += _it.weap_attack;
        if (variable_struct_exists(_it, "weap_defense")) _out.def += _it.weap_defense;
        if (variable_struct_exists(_it, "weap_agility")) _out.agi += _it.weap_agility;
        if (variable_struct_exists(_it, "weap_luck"))    _out.luk += _it.weap_luck;
        if (variable_struct_exists(_it, "eq_hp_bonus"))  _out.hp  += _it.eq_hp_bonus;
        if (variable_struct_exists(_it, "eq_vp_bonus"))  _out.vp  += _it.eq_vp_bonus;
        if (variable_struct_exists(_it, "eq_att_bonus")) _out.atk += _it.eq_att_bonus;
        if (variable_struct_exists(_it, "eq_def_bonus")) _out.def += _it.eq_def_bonus;
        if (variable_struct_exists(_it, "eq_agi_bonus")) _out.agi += _it.eq_agi_bonus;
        if (variable_struct_exists(_it, "eq_luck_bonus")) _out.luk += _it.eq_luck_bonus;
    }
    return _out;
}

function scr_make_battler(_name, _is_party, _slot_index, _side_count) {
    var _slot = _is_party
        ? scr_battle_get_party_slot(_slot_index, _side_count)
        : scr_battle_get_enemy_slot(_slot_index, _side_count);

    var _hp_max = 1, _hp_cur = 1, _vp_max = 0, _vp_cur = 0;
    var _atk = 1, _def = 1, _agi = 1, _luk = 1;
    var _ele_ep = 0, _ele_fp = 0, _ele_wp = 0, _ele_np = 0;
    var _ele_er = 0, _ele_fr = 0, _ele_wr = 0, _ele_nr = 0;
    var _status_resist = {}, _strong_foe = false, _creature = "human";
    var _party_ref = undefined;
    var _is_boss = false;

    if (_is_party) {
        var _pi = isInParty(_name);
        if (_pi >= 0) {
            var _c = obj_party_controller._Party[_pi];
            var _g = scr_party_calc_gear_bonuses(_c);
            _party_ref = _c;
            _hp_max = _c.char_hp_max + _g.hp;
            _hp_cur = min(_c.char_hp_current, _hp_max);
            _vp_max = _c.char_vp_max + _g.vp;
            _vp_cur = min(_c.char_vp_current, _vp_max);
            _atk = _c.attack  + _g.atk;
            _def = _c.defense + _g.def;
            _agi = _c.agility + _g.agi;
            _luk = _c.luck    + _g.luk;
            _ele_ep = _c.ele_earth_pow; _ele_fp = _c.ele_fire_pow;
            _ele_wp = _c.ele_water_pow; _ele_np = _c.ele_wind_pow;
            _ele_er = _c.ele_earth_res; _ele_fr = _c.ele_fire_res;
            _ele_wr = _c.ele_water_res; _ele_nr = _c.ele_wind_res;
            _status_resist = is_struct(_c.status_resist) ? _c.status_resist : {};
            _creature = variable_struct_exists(_c, "creature_type") ? _c.creature_type : "human";
        }
    } else if (variable_struct_exists(global.enemy_index, _name)) {
        var _e = global.enemy_data[global.enemy_index[$ _name]];
        _hp_max = _e.enemy_hp; _hp_cur = _e.enemy_hp;
        _vp_max = _e.enemy_vp; _vp_cur = _e.enemy_vp;
        _atk = _e.enemy_attack;  _def = _e.enemy_defense;
        _agi = _e.enemy_agility; _luk = _e.enemy_luck;
        _ele_ep = _e.enemy_ele_earth_pow; _ele_fp = _e.enemy_ele_fire_pow;
        _ele_wp = _e.enemy_ele_water_pow; _ele_np = _e.enemy_ele_wind_pow;
        _ele_er = _e.enemy_ele_earth_res; _ele_fr = _e.enemy_ele_fire_res;
        _ele_wr = _e.enemy_ele_water_res; _ele_nr = _e.enemy_ele_wind_res;
        _status_resist = variable_struct_exists(_e, "status_resist") ? _e.status_resist : {};
        _strong_foe = variable_struct_exists(_e, "strong_foe") ? _e.strong_foe : false;
        _is_boss = variable_struct_exists(_e, "enemy_standing_sprite");
        _creature = variable_struct_exists(_e, "creature_type") ? _e.creature_type : "beast";
    }

    var _sprs = scr_battler_build_sprites(_name, _is_party);

    return {
        name: _name,
        is_party: _is_party,
        party_ref: _party_ref,

        // 3D world space (feet on floor z = 0)
        home_wx: _slot.wx,
        home_wy: _slot.wy,
        home_wz: _slot.wz,
        wx: _slot.wx,
        wy: _slot.wy,
        wz: _slot.wz,
        world_height: _is_party ? 54 : (_is_boss ? 74 : 58),

        // Projected 2D screen coordinates (in 960x540 battle viewport space)
        screen_x: 0,
        screen_y: 0,
        head_screen_x: 0,
        head_screen_y: 0,
        depth: 0,

        hp_current: _hp_cur, hp_max: _hp_max,
        vp_current: _vp_cur, vp_max: _vp_max,
        attack_orig: _atk,  attack_current: _atk,
        defense_orig: _def, defense_current: _def,
        agility_orig: _agi, agility_current: _agi,
        luck_orig: _luk,    luck_current: _luk,

        ele_power_earth: _ele_ep, ele_power_fire: _ele_fp,
        ele_power_water: _ele_wp, ele_power_wind: _ele_np,
        ele_resist_earth: _ele_er, ele_resist_fire: _ele_fr,
        ele_resist_water: _ele_wr, ele_resist_wind: _ele_nr,

        status_resist: _status_resist,
        strong_foe: _strong_foe,
        creature_type: _creature,
        statuses: {},
        attack_stage: 0, defense_stage: 0, agility_stage: 0, luck_stage: 0,

        alive: _hp_cur > 0,
        defending: false,

        sprites: _sprs,
        sprite: _sprs.idle,
        facing_flip: _sprs.flip,
        anim_state: "idle",
        image_index: 0,
        image_speed: 0.14,

        flash_timer: 0,
        hurt_shake: 0,
        action: undefined
    };
}

// =====================================================================
// HELPERS & PROJECTION
// =====================================================================

function scr_battle_living(_list) {
    var _out = [];
    for (var i = 0; i < array_length(_list); i++) {
        if (_list[i].alive) array_push(_out, _list[i]);
    }
    return _out;
}

function scr_battle_first_living_index(_list) {
    for (var i = 0; i < array_length(_list); i++) if (_list[i].alive) return i;
    return -1;
}

function scr_battle_next_living_index(_list, _from) {
    for (var i = _from; i < array_length(_list); i++) if (_list[i].alive) return i;
    return -1;
}

function scr_battle_check_win()  { return array_length(scr_battle_living(obj_battle_controller.enemy_battlers)) <= 0; }
function scr_battle_check_lose() { return array_length(scr_battle_living(obj_battle_controller.party_battlers)) <= 0; }

function scr_battle_sync_party_hp() {
    var _party = obj_battle_controller.party_battlers;
    for (var i = 0; i < array_length(_party); i++) {
        var _b = _party[i];
        if (_b.party_ref != undefined) {
            _b.party_ref.char_hp_current = _b.hp_current;
            _b.party_ref.char_vp_current = _b.vp_current;
            _b.party_ref.downed = !_b.alive;
        }
    }
}

function scr_battle_project_all() {
    var _mgr = obj_battle_controller;
    var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
    for (var _i = 0; _i < array_length(_all); _i++) {
        var _b = _all[_i];
        var _mid  = scr_battle_world_to_screen(_b.wx, _b.wy, _b.wz + _b.world_height * 0.5);
        var _head = scr_battle_world_to_screen(_b.wx, _b.wy, _b.wz + _b.world_height + 10);
        _b.screen_x      = _mid.x;
        _b.screen_y      = _mid.y;
        _b.head_screen_x = _head.x;
        _b.head_screen_y = _head.y;
        _b.depth         = _mid.depth;
    }
}

function scr_array_sort_depth(_arr) {
    // Sort farthest-first (largest depth drawn first)
    var _n = array_length(_arr);
    for (var _i = 1; _i < _n; _i++) {
        var _key = _arr[_i];
        var _j = _i - 1;
        while (_j >= 0 && _arr[_j].depth < _key.depth) {
            _arr[_j + 1] = _arr[_j];
            _j--;
        }
        _arr[_j + 1] = _key;
    }
}

function scr_battle_tick_battler_anims() {
    var _mgr = obj_battle_controller;
    var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
    for (var i = 0; i < array_length(_all); i++) {
        var _b = _all[i];
        if (!_b.alive) continue;
        _b.image_index += _b.image_speed;
        if (_b.flash_timer > 0) _b.flash_timer--;
        if (_b.hurt_shake > 0)  _b.hurt_shake--;
    }
}

// =====================================================================
// TEMPORARY PASS 1 GUI (Pass 2 Upgrades This to the Golden Sun Icon Bar)
// =====================================================================

function scr_battle_draw_UI() {
    var _mgr   = obj_battle_controller;
    var _gui_w = display_get_gui_width();
    var _gui_h = display_get_gui_height();
    var _gx    = _gui_w / _mgr.battle_view_w;
    var _gy    = _gui_h / _mgr.battle_view_h;

    draw_set_font(global.font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);

    // Enemy HP strip (top-left)
    var _ey = 8;
    for (var j = 0; j < array_length(_mgr.enemy_battlers); j++) {
        var _e = _mgr.enemy_battlers[j];
        var _el = _e.name + " " + string(_e.hp_current) + "/" + string(_e.hp_max);
        if (!_e.alive) _el += " [DOWN]";
        draw_text(12, _ey, _el);
        _ey += 16;
    }

    // Party HP/VP strip (top-right)
    var _py = 8;
    draw_set_halign(fa_right);
    for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
        var _b = _mgr.party_battlers[i];
        var _hl = (_mgr.battle_state == eBattleState.PLAYER_TURN && i == _mgr.command_char_index) ? "> " : "";
        var _line = _hl + _b.name + " HP:" + string(_b.hp_current) + "/" + string(_b.hp_max)
                  + " VP:" + string(_b.vp_current) + "/" + string(_b.vp_max);
        if (!_b.alive) _line += " [DOWN]";
        else if (_b.defending) _line += " [DEF]";
        draw_set_color((_hl != "") ? c_yellow : c_white);
        draw_text(_gui_w - 12, _py, _line);
        _py += 16;
    }
    draw_set_color(c_white);
    draw_set_halign(fa_left);

    // Subtle Pass 1 camera debug legend
    draw_set_color(c_ltgray);
    draw_text(12, _gui_h - 68, "Cam Test: [F1] Cmd  [F2] Action  [F3] Sky  [F4] Orbit");
    draw_set_color(c_white);

    // Message bar
    draw_set_color(c_black);
    draw_set_alpha(0.7);
    draw_rectangle(0, _gui_h - 48, _gui_w, _gui_h, false);
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_text(12, _gui_h - 36, _mgr.menu_message);
    if (_mgr.message_waiting) {
        draw_set_halign(fa_right);
        draw_text(_gui_w - 12, _gui_h - 36, "[Z]");
        draw_set_halign(fa_left);
    }

    // Command & Target menus
    if (_mgr.battle_state == eBattleState.PLAYER_TURN && !_mgr.message_waiting) {
        var _idx = _mgr.command_char_index;
        if (_idx >= 0 && _idx < array_length(_mgr.party_battlers)) {
            var _actor = _mgr.party_battlers[_idx];
            // Highlight active hero on the 3D stage with a bouncing arrow
            var _bob = sin(current_time * 0.01) * 4;
            draw_set_color(c_aqua);
            draw_triangle(
                _actor.head_screen_x * _gx,       _actor.head_screen_y * _gy + _bob,
                _actor.head_screen_x * _gx - 6,   _actor.head_screen_y * _gy - 10 + _bob,
                _actor.head_screen_x * _gx + 6,   _actor.head_screen_y * _gy - 10 + _bob,
                false
            );
            draw_set_color(c_white);
        }

        if (_mgr.menu_stage == eMenuStage.ROOT) {
            var _mx = _gui_w - 140;
            var _my = _gui_h - 140;
            draw_set_color(c_black);
            draw_set_alpha(0.75);
            draw_rectangle(_mx - 8, _my - 8, _mx + 120, _my + array_length(_mgr.menu_options) * 18 + 8, false);
            draw_set_alpha(1);
            draw_set_color(c_white);
            for (var o = 0; o < array_length(_mgr.menu_options); o++) {
                var _prefix = (o == _mgr.menu_cursor) ? "> " : "  ";
                draw_text(_mx, _my + o * 18, _prefix + _mgr.menu_options[o]);
            }
        } else if (_mgr.menu_stage == eMenuStage.TARGET) {
            var _foes = scr_battle_living(_mgr.enemy_battlers);
            if (array_length(_foes) > 0) {
                var _sel = _foes[clamp(_mgr.target_cursor, 0, array_length(_foes) - 1)];
                var _tbob = sin(current_time * 0.014) * 5;
                var _tx = _sel.head_screen_x * _gx;
                var _ty = _sel.head_screen_y * _gy + _tbob;

                // Bouncing Golden Sun target pointer locked to the 3D enemy
                draw_set_color(c_yellow);
                draw_triangle(_tx, _ty, _tx - 8, _ty - 12, _tx + 8, _ty - 12, false);
                draw_set_halign(fa_center);
                draw_text(_tx, _ty - 28, _sel.name);
                draw_set_halign(fa_left);
                draw_set_color(c_white);
            }
        }
    }

    if (_mgr.battle_state == eBattleState.WIN) {
        draw_set_halign(fa_center);
        draw_text(_gui_w * 0.5, _gui_h * 0.38, "Victory!");
        draw_set_halign(fa_left);
    } else if (_mgr.battle_state == eBattleState.LOSE) {
        draw_set_halign(fa_center);
        draw_text(_gui_w * 0.5, _gui_h * 0.38, "Defeat...");
        draw_set_halign(fa_left);
    }
}

// =====================================================================
// BEGIN / ENTER / END / EXIT
// =====================================================================

function battle_begin(_encounter_ID, _trigger_type) {
    if (!instance_exists(obj_battle_controller)) {
        instance_create_depth(0, 0, 100, obj_battle_controller);
    }
    if (!instance_exists(obj_party_controller) || array_length(obj_party_controller._Party) <= 0) {
        show_debug_message("battle_begin: no party — aborting");
        return;
    }

    var _mgr = obj_battle_controller;
    load_ability_data();
    global.combat_abilities_loaded = true;

    global.last_room     = room;
    global.player_battle = true;
    global.paused        = true;
    global.game_state    = gState.BATTLE;

    if (instance_exists(Player)) {
        Player.interact_locked = true;
        Player.state = pState.INTERACT;
    }

    if (instance_exists(obj_audio_controller)) {
        var _bgm = asset_get_index("bgm_battle");
        if (_bgm != -1) obj_audio_controller.bgm_push(_bgm, 0);
        var _sting = asset_get_index("sting_battle_start");
        if (_sting != -1) obj_audio_controller.bgm_stinger(_sting);
    }

    // Build Party (up to 4)
    _mgr.party_battlers = [];
    var _pcount = min(array_length(obj_party_controller._Party), PARTY_BATTLE_MAX);
    for (var _i = 0; _i < _pcount; _i++) {
        var _char = obj_party_controller._Party[_i];
        array_push(_mgr.party_battlers, scr_make_battler(_char.char_name, true, _i, _pcount));
    }

    // Build Enemies (up to 7)
    _mgr.enemy_battlers = [];
    var _enemies = scr_get_encounter_enemies(_encounter_ID);
    var _ecount  = min(array_length(_enemies), 7);
    for (var _j = 0; _j < _ecount; _j++) {
        array_push(_mgr.enemy_battlers, scr_make_battler(_enemies[_j], false, _j, _ecount));
    }

    _mgr.action_queue    = [];
    _mgr.action_current  = undefined;
    _mgr.turn_count      = 0;
    _mgr.end_timer       = 0;
    _mgr.enter_timer     = 40; // Smooth ~0.65s intro camera swoop
    _mgr.menu_stage      = eMenuStage.ROOT;
    _mgr.menu_cursor     = 0;
    _mgr.message_waiting = false;
    _mgr.menu_message    = "Battle start!";
    _mgr.visible         = true;
    _mgr.battle_state    = eBattleState.ENTER;

    // Start wide & swoop into Command angle
    scr_battle_cam_set_preset(eBattleCamPreset.INTRO, true);
    scr_battle_cam_set_preset(eBattleCamPreset.COMMAND, false);

    room_goto(rm_battle);
}

function scr_battle_enter() {
    var _mgr = obj_battle_controller;
    _mgr.enter_timer--;
    if (_mgr.enter_timer <= 0 || scr_battle_confirm_pressed()) {
        scr_battle_start_player_turn();
    }
}

function scr_battle_end() {
    var _mgr = obj_battle_controller;
    if (_mgr.end_timer == 0) {
        _mgr.end_timer = 1;
        scr_battle_sync_party_hp();
        if (_mgr.battle_state == eBattleState.WIN) {
            scr_battle_cam_set_preset(eBattleCamPreset.VICTORY);
            write_to_battle_log("Victory! Press [Z] to continue.");
        } else {
            write_to_battle_log("Defeat... Press [Z] to return.");
        }
        return;
    }

    if (_mgr.message_waiting && scr_battle_confirm_pressed()) {
        _mgr.message_waiting = false;
        _mgr.battle_state = eBattleState.EXIT;
    }
}

function scr_battle_exit() {
    var _mgr = obj_battle_controller;
    scr_battle_sync_party_hp();

    global.player_battle = false;
    global.paused        = false;
    global.game_state    = instance_exists(Player) ? gState.OVERWORLD : gState.TITLE;
    _mgr.visible         = false;
    _mgr.party_battlers  = [];
    _mgr.enemy_battlers  = [];
    _mgr.action_queue    = [];
    _mgr.action_current  = undefined;

    if (instance_exists(obj_audio_controller)) obj_audio_controller.bgm_pop(30);
    if (instance_exists(Player)) {
        Player.interact_locked = false;
        Player.state = pState.IDLE;
    }

    var _dest = global.last_room;
    if (_dest == -1 || _dest == rm_battle) _dest = rm_title;
    _mgr.battle_state = eBattleState.ENTER;
    room_goto(_dest);
}

// =====================================================================
// COMMAND PHASE (Over-the-Shoulder View + Subtle Target Peeking)
// =====================================================================

function scr_battle_start_player_turn() {
    var _mgr = obj_battle_controller;
    var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
    for (var i = 0; i < array_length(_all); i++) {
        _all[i].action = undefined;
        _all[i].defending = false;
        _all[i].wx = _all[i].home_wx;
        _all[i].wy = _all[i].home_wy;
        _all[i].wz = _all[i].home_wz;
        if (_all[i].alive) _all[i].anim_state = "idle";
    }

    _mgr.command_char_index = scr_battle_first_living_index(_mgr.party_battlers);
    _mgr.menu_stage         = eMenuStage.ROOT;
    _mgr.menu_cursor        = 0;
    _mgr.target_cursor      = 0;
    _mgr.message_waiting    = false;
    _mgr.cam_peek_x         = 0;
    _mgr.cam_peek_y         = 0;
    _mgr.battle_state       = eBattleState.PLAYER_TURN;

    scr_battle_cam_set_preset(eBattleCamPreset.COMMAND);
    if (_mgr.command_char_index >= 0) {
        _mgr.menu_message = "Command for " + _mgr.party_battlers[_mgr.command_char_index].name;
    }
}

function scr_battle_player_turn() {
    var _mgr = obj_battle_controller;
    if (scr_battle_check_lose()) { _mgr.battle_state = eBattleState.LOSE; return; }
    if (scr_battle_check_win())  { _mgr.battle_state = eBattleState.WIN;  return; }

    _mgr.command_char_index = scr_battle_next_living_index(_mgr.party_battlers, _mgr.command_char_index);
    if (_mgr.command_char_index < 0) {
        _mgr.battle_state = eBattleState.ENEMY_TURN;
        return;
    }

    var _up     = keyboard_check_pressed(vk_up)    || keyboard_check_pressed(vk_left);
    var _down   = keyboard_check_pressed(vk_down)  || keyboard_check_pressed(vk_right);
    var _accept = scr_battle_confirm_pressed();
    var _back   = keyboard_check_pressed(ord("X")) || keyboard_check_pressed(vk_escape);

    if (_mgr.menu_stage == eMenuStage.ROOT) {
        _mgr.cam_peek_x = 0;
        _mgr.cam_peek_y = 0;

        var _n = array_length(_mgr.menu_options);
        if (_up)   _mgr.menu_cursor = (_mgr.menu_cursor + _n - 1) mod _n;
        if (_down) _mgr.menu_cursor = (_mgr.menu_cursor + 1) mod _n;

        // Back steps to previous living hero!
        if (_back) {
            for (var _p = _mgr.command_char_index - 1; _p >= 0; _p--) {
                if (_mgr.party_battlers[_p].alive) {
                    _mgr.command_char_index = _p;
                    _mgr.party_battlers[_p].action = undefined;
                    _mgr.menu_message = "Command for " + _mgr.party_battlers[_p].name;
                    break;
                }
            }
            return;
        }

        if (_accept) {
            var _choice = _mgr.menu_options[_mgr.menu_cursor];
            if (_choice == "Attack") {
                _mgr.menu_stage = eMenuStage.TARGET;
                _mgr.target_cursor = 0;
                _mgr.menu_message = "Select target  ([Left/Right] switch, [Z] confirm, [X] back)";
            } else if (_choice == "Defend") {
                var _b = _mgr.party_battlers[_mgr.command_char_index];
                _b.action = { type: "defend", ability_id: "defend", targets: [_b] };
                scr_battle_advance_command();
            }
        }
    } else if (_mgr.menu_stage == eMenuStage.TARGET) {
        var _foes = scr_battle_living(_mgr.enemy_battlers);
        if (array_length(_foes) <= 0) { _mgr.battle_state = eBattleState.WIN; return; }

        _mgr.target_cursor = clamp(_mgr.target_cursor, 0, array_length(_foes) - 1);
        if (_up)   _mgr.target_cursor = (_mgr.target_cursor + array_length(_foes) - 1) mod array_length(_foes);
        if (_down) _mgr.target_cursor = (_mgr.target_cursor + 1) mod array_length(_foes);

        // Camera subtly peeks toward the highlighted target
        var _sel = _foes[_mgr.target_cursor];
        _mgr.cam_peek_x = (_sel.wx - _mgr.cam_tar_look_x) * 0.16;
        _mgr.cam_peek_y = (_sel.wy - _mgr.cam_tar_look_y) * 0.16;

        if (_back) {
            _mgr.menu_stage = eMenuStage.ROOT;
            _mgr.menu_message = "Command for " + _mgr.party_battlers[_mgr.command_char_index].name;
        } else if (_accept) {
            var _user = _mgr.party_battlers[_mgr.command_char_index];
            _user.action = { type: "attack", ability_id: "attack", targets: [_sel] };
            scr_battle_advance_command();
        }
    }
}

function scr_battle_advance_command() {
    var _mgr  = obj_battle_controller;
    var _next = scr_battle_next_living_index(_mgr.party_battlers, _mgr.command_char_index + 1);
    _mgr.menu_stage    = eMenuStage.ROOT;
    _mgr.menu_cursor   = 0;
    _mgr.target_cursor = 0;
    _mgr.cam_peek_x    = 0;
    _mgr.cam_peek_y    = 0;

    if (_next < 0) {
        _mgr.battle_state = eBattleState.ENEMY_TURN;
        _mgr.menu_message = "";
    } else {
        _mgr.command_char_index = _next;
        _mgr.menu_message = "Command for " + _mgr.party_battlers[_next].name;
    }
}

// =====================================================================
// ENEMY AI + TURN QUEUE + KINETIC ACTION EXECUTION
// =====================================================================

function scr_battle_enemy_turn() {
    var _mgr    = obj_battle_controller;
    var _allies = scr_battle_living(_mgr.party_battlers);

    for (var i = 0; i < array_length(_mgr.enemy_battlers); i++) {
        var _e = _mgr.enemy_battlers[i];
        if (!_e.alive || array_length(_allies) <= 0) { _e.action = undefined; continue; }
        var _target = _allies[irandom(array_length(_allies) - 1)];
        _e.action = { type: "attack", ability_id: "attack", targets: [_target] };
    }

    scr_build_turn_queue();
    scr_battle_build_action_queue();
    _mgr.action_current  = undefined;
    _mgr.battle_state    = eBattleState.ACTION;
    _mgr.message_waiting = false;

    // Sweep smoothly into low 3/4 Golden Sun Action camera!
    scr_battle_cam_set_preset(eBattleCamPreset.ACTION);
}

function scr_build_turn_queue() {
    var _mgr = obj_battle_controller;
    var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
    var _n   = array_length(_all);
    for (var _i = 1; _i < _n; _i++) {
        var _key = _all[_i];
        var _j = _i - 1;
        while (_j >= 0 && _all[_j].agility_current < _key.agility_current) {
            _all[_j + 1] = _all[_j];
            _j--;
        }
        _all[_j + 1] = _key;
    }
    _mgr.turn_queue = _all;
}

function scr_battle_build_action_queue() {
    var _mgr = obj_battle_controller;
    _mgr.action_queue = [];
    for (var i = 0; i < array_length(_mgr.turn_queue); i++) {
        var _b = _mgr.turn_queue[i];
        if (!_b.alive || _b.action == undefined) continue;
        if (_b.action.type == "defend") {
            array_push(_mgr.action_queue, scr_battle_make_defend_tick(_b));
        } else if (_b.action.type == "attack") {
            array_push(_mgr.action_queue, scr_battle_make_attack_tick(_b, _b.action.targets));
        }
    }
}

function scr_battle_make_defend_tick(_user) {
    return {
        user: _user,
        timer: 26,
        started: false,
        start: function() {
            started = true;
            user.defending = true;
            user.anim_state = "idle";
            obj_battle_controller.menu_message = user.name + " defends!";
            obj_battle_controller.message_waiting = false;
        },
        tick: function() {
            if (!started) start();
            timer--;
            return (timer <= 0);
        }
    };
}

function scr_battle_make_attack_tick(_user, _targets) {
    return {
        user: _user,
        targets: _targets,
        target: undefined,
        phase: 0, // 0=dash in, 1=strike & hitstop, 2=dash back
        t: 0,
        dash_dur: 14,
        strike_dur: 20,
        return_dur: 12,
        dest_x: 0,
        dest_y: 0,
        started: false,
        start: function() {
            started = true;
            // Auto-retarget if original target already fell this round
            target = (array_length(targets) > 0 && targets[0].alive) ? targets[0] : undefined;
            if (target == undefined) {
                var _pool = user.is_party
                    ? scr_battle_living(obj_battle_controller.enemy_battlers)
                    : scr_battle_living(obj_battle_controller.party_battlers);
                if (array_length(_pool) > 0) target = _pool[0];
            }
            if (target == undefined) { phase = 99; return; }

            // Stop just in front of target along arena X
            var _offset = user.is_party ? 46 : -46;
            dest_x = target.home_wx + _offset;
            dest_y = target.home_wy;

            user.anim_state = "attack1";
            obj_battle_controller.menu_message = user.name + " attacks " + target.name + "!";
            obj_battle_controller.message_waiting = false;
            phase = 0;
            t = 0;
        },
        tick: function() {
            if (!started) start();
            if (!user.alive || target == undefined) return true;

            // Phase 0: Leap-dash across the 3D arena to target
            if (phase == 0) {
                t++;
                var _u = min(1, t / dash_dur);
                var _ease = 1 - power(1 - _u, 2);
                user.wx = lerp(user.home_wx, dest_x, _ease);
                user.wy = lerp(user.home_wy, dest_y, _ease);
                user.wz = sin(_u * pi) * 18; // Short athletic hop

                if (t >= dash_dur) {
                    user.anim_state = "attack2";
                    // Canonical physical damage: max(0, (ATK - DEF) / 2), halved by Defend
                    var _dmg = max(1, floor((user.attack_current - target.defense_current) * 0.5));
                    if (target.defending) _dmg = max(1, floor(_dmg * 0.5));

                    target.hp_current  = max(0, target.hp_current - _dmg);
                    target.flash_timer = 10;
                    target.hurt_shake  = 12;
                    target.anim_state  = (target.hp_current <= 0) ? "down" : "hit";
                    if (target.hp_current <= 0) target.alive = false;

                    scr_battle_cam_shake(5);
                    scr_spawn_damage_number(target.screen_x, target.screen_y - 12, _dmg);
                    obj_battle_controller.menu_message = user.name + " hits " + target.name + " for " + string(_dmg) + "!";

                    phase = 1;
                    t = 0;
                }
                return false;
            }

            // Phase 1: Impact hold
            if (phase == 1) {
                t++;
                if (t >= strike_dur) {
                    if (target.alive) target.anim_state = "idle";
                    user.anim_state = "idle";
                    phase = 2;
                    t = 0;
                }
                return false;
            }

            // Phase 2: Hop back to home slot
            if (phase == 2) {
                t++;
                var _u2 = min(1, t / return_dur);
                user.wx = lerp(dest_x, user.home_wx, _u2);
                user.wy = lerp(dest_y, user.home_wy, _u2);
                user.wz = sin(_u2 * pi) * 12;
                if (t >= return_dur) {
                    user.wx = user.home_wx;
                    user.wy = user.home_wy;
                    user.wz = user.home_wz;
                    return true;
                }
                return false;
            }

            return true;
        }
    };
}

function scr_battle_tick_action() {
    var _mgr = obj_battle_controller;

    if (_mgr.action_current == undefined) {
        if (array_length(_mgr.action_queue) <= 0) {
            if (scr_battle_check_win())       _mgr.battle_state = eBattleState.WIN;
            else if (scr_battle_check_lose()) _mgr.battle_state = eBattleState.LOSE;
            else {
                _mgr.turn_count++;
                scr_battle_start_player_turn();
            }
            return;
        }
        _mgr.action_current = array_shift(_mgr.action_queue);
        if (variable_struct_exists(_mgr.action_current, "start")) {
            _mgr.action_current.start();
        }
    }

    if (_mgr.action_current.tick()) {
        _mgr.action_current = undefined;
        if (scr_battle_check_win()) {
            _mgr.action_queue = [];
            _mgr.battle_state = eBattleState.WIN;
        } else if (scr_battle_check_lose()) {
            _mgr.action_queue = [];
            _mgr.battle_state = eBattleState.LOSE;
        }
    }
}

function scr_next_turn()          { scr_battle_start_player_turn(); }
function scr_battle_tick_summon() { scr_next_turn(); }
function scr_battler_recalc_stats(_b) {
    _b.attack_current  = _b.attack_orig;
    _b.defense_current = _b.defense_orig;
    _b.agility_current = _b.agility_orig;
    _b.luck_current    = _b.luck_orig;
}
function scr_apply_element(_dmg, _element, _target) { return max(0, _dmg); }
function end_battle() {
    if (instance_exists(obj_battle_controller)) {
        obj_battle_controller.battle_state = eBattleState.EXIT;
        scr_battle_exit();
    }
}