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

// Set font for battle screen UIs
function scr_battle_set_font() {
    if (variable_global_exists("spr_font") && font_exists(global.font)) {
        draw_set_font(global.font);
    } else if (font_exists(fnt_menu_font)) {
        draw_set_font(fnt_menu_font);
	}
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
    var _idle         = -1;
    var _atk1         = -1;
    var _atk2         = -1;
    var _hit          = -1;
    var _cast         = -1;
    var _flip         = 1;
    var _is_dir_strip = false;
    var _dir_frame    = 0;
    var _blend        = c_white;

    if (_is_party) {
        var _lname = string_lower(_name);

        // 1. Check for dedicated battle back-view sprites first
        var _battle_candidates = [
            "spr_b_" + _lname + "_back",
            "spr_" + _lname + "_battle_back",
            _name + "_battle_back"
        ];
        for (var _c = 0; _c < array_length(_battle_candidates); _c++) {
            var _try = asset_get_index(_battle_candidates[_c]);
            if (sprite_exists(_try)) {
                _idle = _try;
                _atk1 = asset_get_index(_battle_candidates[_c] + "_attack1");
                _atk2 = asset_get_index(_battle_candidates[_c] + "_attack2");
                _hit  = asset_get_index(_battle_candidates[_c] + "_hit");
                _cast = asset_get_index(_battle_candidates[_c] + "_cast1");
                _flip = 1; // Flip to -1 if your back-view art is authored facing right
                break;
            }
        }

        // 2. Otherwise check obj_party_controller.char_sprites (strict sprite_exists guard)
        if (!sprite_exists(_idle) && instance_exists(obj_party_controller)
            && variable_struct_exists(obj_party_controller.char_sprites, _name)) {
            var _set = obj_party_controller.char_sprites[$ _name];
            if (is_struct(_set) && variable_struct_exists(_set, "idle") && sprite_exists(_set.idle)) {
                _idle = _set.idle;
            }
        }

        // 3. Otherwise try spr_<name>_stand
        if (!sprite_exists(_idle)) {
            var _guess = asset_get_index("spr_" + _lname + "_stand");
            if (sprite_exists(_guess)) _idle = _guess;
        }

        // 4. Stand-in fallback for heroes without sprites yet (e.g. Freya, Janesh)
        //    Reuses Joshua's sprite tinted by element so all 4 slots are visible and readable
        if (!sprite_exists(_idle)) {
            if (instance_exists(obj_party_controller)
                && variable_struct_exists(obj_party_controller.char_sprites, "Joshua")
                && sprite_exists(obj_party_controller.char_sprites[$ "Joshua"].idle)) {
                _idle = obj_party_controller.char_sprites[$ "Joshua"].idle;
            } else {
                _idle = spr_b_ERROR;
            }
            switch (_name) {
                case "Ariadne": _blend = make_color_rgb(255, 130, 110); break; // Fire
                case "Freya":   _blend = make_color_rgb(120, 195, 255); break; // Water
                case "Janesh":  _blend = make_color_rgb(135, 240, 175); break; // Wind
                default:        _blend = make_color_rgb(235, 215, 130); break; // Earth
            }
        }

        // If this is an 8-direction overworld strip, lock to UP-LEFT facing the enemies (no spinning)
        if (sprite_exists(_idle) && sprite_get_number(_idle) == 8) {
            _is_dir_strip = true;
            _dir_frame    = DIR_UP_LEFT; // 5 = facing up-left toward enemies
            _flip         = 1;
        } else if (!_is_dir_strip && sprite_exists(_idle) && _atk1 == -1) {
            // Single-frame / non-battle fallback (e.g. Ariadne placeholder)
            _flip = 1;
        }

        show_debug_message("Battle sprite [" + _name + "] -> " + sprite_get_name(_idle)
            + " (frames=" + string(sprite_get_number(_idle)) + ", dir_strip=" + string(_is_dir_strip) + ")");
    } else {
        if (variable_struct_exists(global.enemy_index, _name)) {
            var _e = global.enemy_data[global.enemy_index[$ _name]];
            var _s_idle = variable_struct_exists(_e, "enemy_standing_sprite")
                ? _e.enemy_standing_sprite
                : (variable_struct_exists(_e, "enemy_sprite") ? _e.enemy_sprite : "");
            var _idx = asset_get_index(_s_idle);
            if (sprite_exists(_idx)) _idle = _idx;

            if (variable_struct_exists(_e, "enemy_attack_sprite1")) _atk1 = asset_get_index(_e.enemy_attack_sprite1);
            if (variable_struct_exists(_e, "enemy_attack_sprite2")) _atk2 = asset_get_index(_e.enemy_attack_sprite2);
            if (variable_struct_exists(_e, "enemy_hurt_sprite"))    _hit  = asset_get_index(_e.enemy_hurt_sprite);
            if (variable_struct_exists(_e, "enemy_cast_sprite"))    _cast = asset_get_index(_e.enemy_cast_sprite);
        }
        if (!sprite_exists(_idle)) _idle = spr_b_ERROR;
        _flip = 1;
    }

    return {
        idle:         _idle,
        attack1:      sprite_exists(_atk1) ? _atk1 : _idle,
        attack2:      sprite_exists(_atk2) ? _atk2 : (sprite_exists(_atk1) ? _atk1 : _idle),
        hit:          sprite_exists(_hit)  ? _hit  : _idle,
        cast:         sprite_exists(_cast) ? _cast : _idle,
        flip:         _flip,
        is_dir_strip: _is_dir_strip,
        dir_frame:    _dir_frame,
        blend_color:  _blend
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
	var _skills = [];
	var _exp_reward = 15, _gp_reward = 12;
	var _char_class = "", _weapon_ref = undefined;

    if (_is_party) {
        var _pi = isInParty(_name);
        if (_pi >= 0) {
            var _c = obj_party_controller._Party[_pi];
            var _g = scr_party_calc_gear_bonuses(_c);
			_char_class = variable_struct_exists(_c, "char_class") ? _c.char_class : "";
			_weapon_ref = variable_struct_exists(_c, "eq_weapon")  ? _c.eq_weapon  : undefined;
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
		_skills = variable_struct_exists(_e, "enemy_skills") ? _e.enemy_skills : [];
		_exp_reward = variable_struct_exists(_e, "enemy_exp") ? _e.enemy_exp : 15;
		_gp_reward  = variable_struct_exists(_e, "enemy_gp")  ? _e.enemy_gp  : 12;
    }

    var _sprs = scr_battler_build_sprites(_name, _is_party);
	
	// Build battle-usable sorcery list, faefolk states, and bag reference
    var _b_sorceries = [];
    var _b_faefolk   = [];
    var _b_inv       = [];
    if (_is_party && _party_ref != undefined) {
        if (is_array(_party_ref.char_sorceries)) {
            for (var _si = 0; _si < array_length(_party_ref.char_sorceries); _si++) {
                var _sp = _party_ref.char_sorceries[_si];
                if (is_struct(_sp) && variable_struct_exists(_sp, "use_zone") && _sp.use_zone != "Field") {
                    array_push(_b_sorceries, _sp);
                }
            }
        }
        if (is_array(_party_ref.char_feyfolk)) {
		    for (var _fi = 0; _fi < array_length(_party_ref.char_feyfolk); _fi++) {
		        var _fname = _party_ref.char_feyfolk[_fi];
		        var _fdata = undefined;
		        var _felem = "Earth";
		        if (variable_global_exists("fae_index") && variable_struct_exists(global.fae_index, _fname)) {
		            _fdata = global.fae_data[global.fae_index[$ _fname]];
		            _felem = _fdata.element;
		        }
		        array_push(_b_faefolk, {
		            name:           _fname,
		            element:        _felem,
		            data:           _fdata,
		            state:          "set", // "set" | "standby" | "recovery"
		            recovery_turns: 0
		        });
		    }
		}
        if (is_array(_party_ref.inventory)) _b_inv = _party_ref.inventory;
    }

    var _battler = {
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
		
		hp_max_base: _hp_max,
		vp_max_base: _vp_max,
		exp_reward:  _exp_reward,
		gp_reward:   _gp_reward,
		ele_boost_earth: 0,
		ele_boost_fire:  0,
		ele_boost_water: 0,
		ele_boost_wind:  0,
		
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
		
		char_class:       _char_class,
		class_ability:    _is_party ? scr_class_ability_for_class(_char_class) : undefined,
		weapon_ref:       _weapon_ref,
		strong_will_used: false,
		doublecast_on:    false,
		protect_on:       false,

        alive: _hp_cur > 0,
        defending: false,

        sprites:      _sprs,
        sprite:       _sprs.idle,
        facing_flip:  _sprs.flip,
        is_dir_strip: _sprs.is_dir_strip,
        dir_frame:    _sprs.dir_frame,
        blend_color:  _sprs.blend_color,
        anim_state:   "idle",
        image_index:  _sprs.is_dir_strip ? _sprs.dir_frame : 0,
        image_speed:  _sprs.is_dir_strip ? 0 : 0.14,

        flash_timer: 0,
        hurt_shake: 0,
        action: undefined,
		
		sorceries: _b_sorceries,
        faefolk:   _b_faefolk,
        inventory: _b_inv,
		skills: _skills,
    };
	
	scr_battler_recalc_stats(_battler);
	if (_is_party && _party_ref != undefined) {
	    // Start battle with Set Faefolk HP/VP bonuses applied cleanly if hero was at full health
	    if (_party_ref.char_hp_current >= _party_ref.char_hp_max) _battler.hp_current = _battler.hp_max;
	    if (_party_ref.char_vp_current >= _party_ref.char_vp_max) _battler.vp_current = _battler.vp_max;
	}
	return _battler;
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
        if (_b.is_dir_strip) {
            _b.image_index = _b.dir_frame;
        } else {
            _b.image_index += _b.image_speed;
        }
        if (_b.flash_timer > 0) _b.flash_timer--;
        if (_b.hurt_shake > 0)  _b.hurt_shake--;
    }
}

// =====================================================================
// TEMPORARY PASS 1 GUI (Pass 2 Upgrades This to the Golden Sun Icon Bar)
// =====================================================================

function scr_battle_draw_UI() {
    scr_battle_ui_draw();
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

    _mgr.action_queue      = [];
    _mgr.action_current    = undefined;
    _mgr.turn_count        = 0;
    _mgr.end_timer         = 0;
    _mgr.enter_timer       = 40; // Smooth ~0.65s intro camera swoop
    _mgr.menu_stage        = eMenuStage.PARTY_ROOT;
    _mgr.party_root_cursor = 0;
    _mgr.menu_cursor       = 0;
    _mgr.sub_cursor        = 0;
    _mgr.target_cursor     = 0;
    _mgr.pending_action    = undefined;
    _mgr.message_waiting   = false;
    _mgr.menu_message      = "Battle start!";
    _mgr.visible           = true;
    _mgr.battle_state      = eBattleState.ENTER;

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

function scr_battle_exp_for_next_level(_lv) {
    // Clean Option A progression curve (Lv1->2 = 40, Lv2->3 = 120, Lv5->6 = 565)
    return floor(25 * power(_lv, 1.85) + 15 * _lv);
}

function scr_battle_roll_growth(_arr, _fallback) {
    if (is_array(_arr) && array_length(_arr) > 0) {
        return _arr[irandom(array_length(_arr) - 1)];
    }
    return _fallback;
}

function scr_battle_grant_victory_rewards() {
    var _mgr = obj_battle_controller;
    var _total_exp = 0;
    var _total_gp  = 0;

    for (var e = 0; e < array_length(_mgr.enemy_battlers); e++) {
        _total_exp += _mgr.enemy_battlers[e].exp_reward;
        _total_gp  += _mgr.enemy_battlers[e].gp_reward;
    }

    global.party_gold += _total_gp;
    var _level_ups = [];

    for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
        var _b = _mgr.party_battlers[i];
        var _c = _b.party_ref;
        if (_c == undefined || !_b.alive) continue;

        _c.char_exp += _total_exp;
        var _old_lv = _c.char_level;
        var _dhp = 0, _dvp = 0, _datk = 0, _ddef = 0, _dagi = 0, _dluk = 0;

        while (_c.char_level < 99 && _c.char_exp >= scr_battle_exp_for_next_level(_c.char_level)) {
            _c.char_exp -= scr_battle_exp_for_next_level(_c.char_level);
            _c.char_level++;

            var _ghp  = scr_battle_roll_growth(_c.growth_max_hp, 6);
            var _gvp  = scr_battle_roll_growth(_c.growth_max_vp, 3);
            var _gatk = scr_battle_roll_growth(_c.growth_attack, 3);
            var _gdef = scr_battle_roll_growth(_c.growth_defense, 2);
            var _gagi = scr_battle_roll_growth(_c.growth_agility, 2);
            var _gluk = scr_battle_roll_growth(_c.growth_luck, 1);

            _c.char_hp_max += _ghp;  _c.char_hp_current += _ghp;
            _c.char_vp_max += _gvp;  _c.char_vp_current += _gvp;
            _c.attack      += _gatk;
            _c.defense     += _gdef;
            _c.agility     += _gagi;
            _c.luck        += _gluk;

            _dhp += _ghp; _dvp += _gvp; _datk += _gatk;
            _ddef += _gdef; _dagi += _gagi; _dluk += _gluk;
        }

        if (_c.char_level > _old_lv) {
            array_push(_level_ups, {
                name:   _c.char_name,
                old_lv: _old_lv,
                new_lv: _c.char_level,
                hp: _dhp, vp: _dvp, atk: _datk, def: _ddef, agi: _dagi, luk: _dluk
            });
        }
    }

    _mgr.victory_summary = {
        exp:       _total_exp,
        gp:        _total_gp,
        total_gp:  global.party_gold,
        level_ups: _level_ups
    };
}

function scr_battle_end() {
    var _mgr = obj_battle_controller;
    if (_mgr.end_timer == 0) {
        _mgr.end_timer = 1;
        _mgr.summon_visual = undefined;
        scr_battle_sync_party_hp();

        if (_mgr.battle_state == eBattleState.WIN) {
            scr_battle_cam_set_preset(eBattleCamPreset.VICTORY);
            scr_battle_grant_victory_rewards();
            _mgr.message_waiting = true;
        } else {
            _mgr.victory_summary = undefined;
            write_to_battle_log("Defeat... Press [Z] to return.");
        }
        return;
    }

    if (_mgr.message_waiting && scr_battle_confirm_pressed()) {
        _mgr.message_waiting = false;
        _mgr.victory_summary = undefined;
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
// COMMAND PHASE (Layer 0 Party Bar -> Layer 1 Hero Bar -> Submenu -> 3D Target)
// =====================================================================

function scr_battle_build_sub_list(_actor, _mode) {
    var _out = [];
    if (_mode == "sorcery") {
        var _dc = (variable_struct_exists(_actor, "doublecast_on") && _actor.doublecast_on);
        for (var i = 0; i < array_length(_actor.sorceries); i++) {
            var _sp  = _actor.sorceries[i];
            var _vp  = variable_struct_exists(_sp, "vp_cost") ? _sp.vp_cost : 0;
            var _eff_vp = _dc ? (_vp * 2) : _vp;
            var _rng = variable_struct_exists(_sp, "range") ? _sp.range : 1;
            var _rng_txt = is_string(_rng) ? _rng : ("Rng " + string(_rng));
            array_push(_out, {
                label:     _sp.name,
                element:   variable_struct_exists(_sp, "element") ? _sp.element : "",
                cost_text: string(_eff_vp) + (_dc ? " VP(2x)" : " VP"),
                desc:      _sp.description + "  [" + _rng_txt + "]",
                usable:    (_actor.vp_current >= _eff_vp),
                data:      _sp
            });
        }
    } else if (_mode == "items") {
        for (var j = 0; j < array_length(_actor.inventory); j++) {
            var _it = _actor.inventory[j];
            if (_it.item_type != "consume" || _it.item_amt_held <= 0) continue;
            array_push(_out, {
                label:     _it.item_name,
                element:   "",
                cost_text: "x" + string(_it.item_amt_held),
                desc:      _it.item_desc,
                usable:    true,
                data:      _it
            });
        }
   } else if (_mode == "faefolk") {
	   for (var f = 0; f < array_length(_actor.faefolk); f++) {
	        var _fae = _actor.faefolk[f];
	        var _desc = is_struct(_fae.data) ? _fae.data.description : "Elemental spirit.";
	        var _cost = "SET";
	        var _ok   = true;
	        if (_fae.state == "standby") {
	            _cost = "STBY";
	            _desc = "On Standby. Select to Re-Set and restore stat bonuses.";
	        } else if (_fae.state == "recovery") {
	            _cost = "REC " + string(_fae.recovery_turns);
	            _desc = "Recovering (" + string(_fae.recovery_turns) + " turn(s) remaining).";
	            _ok   = false;
	        }
	        array_push(_out, {
	            label:     _fae.name,
	            element:   _fae.element,
	            cost_text: _cost,
	            desc:      _desc,
	            usable:    _ok,
	            data:      _fae
	        });
	    }
	} else if (_mode == "summon") {
	    var _pool = scr_battle_count_standby(true);
	    if (variable_global_exists("summon_data") && is_array(global.summon_data)) {
	        for (var s = 0; s < array_length(global.summon_data); s++) {
	            var _sm = global.summon_data[s];
	            var _re = _sm.req_earth_fae;
	            var _rf = _sm.req_fire_fae;
	            var _rw = _sm.req_wind_fae;
	            var _ra = _sm.req_water_fae;
	            var _can = (_pool.earth >= _re && _pool.fire >= _rf && _pool.wind >= _rw && _pool.water >= _ra);

	            var _req_txt = "";
	            if (_re > 0) _req_txt += string(_re) + "E ";
	            if (_rf > 0) _req_txt += string(_rf) + "F ";
	            if (_rw > 0) _req_txt += string(_rw) + "Wi ";
	            if (_ra > 0) _req_txt += string(_ra) + "Wa ";

	            array_push(_out, {
	                label:     _sm.name,
	                element:   _sm.element,
	                cost_text: string_trim(_req_txt),
	                desc:      _sm.description + " [All Foes]",
	                usable:    _can,
	                data:      _sm
	            });
	        }
	    }
	}
    return _out;
}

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
    _mgr.menu_stage         = eMenuStage.PARTY_ROOT;
    _mgr.party_root_cursor  = 0;
    _mgr.menu_cursor        = 0;
    _mgr.sub_cursor         = 0;
    _mgr.target_cursor      = 0;
    _mgr.pending_action     = undefined;
    _mgr.message_waiting    = false;
    _mgr.cam_peek_x         = 0;
    _mgr.cam_peek_y         = 0;
    _mgr.battle_state       = eBattleState.PLAYER_TURN;
    _mgr.menu_message       = "Choose Fight, Switch, Flee, or Status.";
	_mgr.standby_reserved = { earth: 0, fire: 0, water: 0, wind: 0 };

    scr_battle_cam_set_preset(eBattleCamPreset.COMMAND);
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

    var _left   = keyboard_check_pressed(vk_left);
    var _right  = keyboard_check_pressed(vk_right);
    var _up     = keyboard_check_pressed(vk_up);
    var _down   = keyboard_check_pressed(vk_down);
    var _accept = scr_battle_confirm_pressed();
    var _back   = keyboard_check_pressed(ord("X")) || keyboard_check_pressed(vk_escape);
	var _toggle = keyboard_check_pressed(ord("C")) || keyboard_check_pressed(vk_tab);

    // --- LAYER 0: Fight / Switch / Flee / Status ---
    if (_mgr.menu_stage == eMenuStage.PARTY_ROOT) {
        _mgr.cam_peek_x = 0; _mgr.cam_peek_y = 0;
        if (_left || _up)    _mgr.party_root_cursor = (_mgr.party_root_cursor + 3) mod 4;
        if (_right || _down) _mgr.party_root_cursor = (_mgr.party_root_cursor + 1) mod 4;

        if (_accept) {
            switch (_mgr.party_root_cursor) {
                case 0: // Fight -> Enter Hero 0 commands
                    _mgr.menu_stage = eMenuStage.CHAR_ROOT;
                    _mgr.menu_cursor = 0;
                    _mgr.menu_message = "Choose an action for " + _mgr.party_battlers[_mgr.command_char_index].name + ".";
                    break;
                case 1:
                    _mgr.menu_message = "No reserve party members to switch in.";
                    break;
                case 2: // Flee -> Exit battle cleanly
                    _mgr.battle_state = eBattleState.EXIT;
                    break;
                case 3:
                    _mgr.menu_message = "Status inspection panel coming in Pass 4.";
                    break;
            }
        }
        return;
    }

    var _actor = _mgr.party_battlers[_mgr.command_char_index];

    // --- LAYER 1: Attack / Sorcery / Faefolk / Summon / Items / Defend ---
    if (_mgr.menu_stage == eMenuStage.CHAR_ROOT) {
		if (_toggle && scr_battle_toggle_class_ability(_actor)) return;
        _mgr.cam_peek_x = 0; _mgr.cam_peek_y = 0;
        var _n = array_length(_mgr.menu_options);
        if (_left || _up)    _mgr.menu_cursor = (_mgr.menu_cursor + _n - 1) mod _n;
        if (_right || _down) _mgr.menu_cursor = (_mgr.menu_cursor + 1) mod _n;

        if (_back) {
            // Step back to previous living hero, or return to Party Root from Hero 0
            var _prev = -1;
            for (var _p = _mgr.command_char_index - 1; _p >= 0; _p--) {
                if (_mgr.party_battlers[_p].alive) { _prev = _p; break; }
            }
            if (_prev >= 0) {
                if (_mgr.party_battlers[_prev].action != undefined
                    && _mgr.party_battlers[_prev].action.type == "summon") {
                    var _prev_sm = _mgr.party_battlers[_prev].action.summon;
                    _mgr.standby_reserved.earth = max(0, _mgr.standby_reserved.earth - _prev_sm.req_earth_fae);
                    _mgr.standby_reserved.fire  = max(0, _mgr.standby_reserved.fire  - _prev_sm.req_fire_fae);
                    _mgr.standby_reserved.wind  = max(0, _mgr.standby_reserved.wind  - _prev_sm.req_wind_fae);
                    _mgr.standby_reserved.water = max(0, _mgr.standby_reserved.water - _prev_sm.req_water_fae);
                }
                _mgr.command_char_index = _prev;
                _mgr.party_battlers[_prev].action = undefined;
                _mgr.menu_message = "Choose an action for " + _mgr.party_battlers[_prev].name + ".";
            } else {
                _mgr.menu_stage = eMenuStage.PARTY_ROOT;
                _mgr.menu_message = "Choose Fight, Switch, Flee, or Status.";
            }
            return;
        }

        if (_accept) {
            var _choice = _mgr.menu_options[_mgr.menu_cursor];
            if (_choice == "Attack") {
                _mgr.pending_action    = { type: "attack", ability_id: "attack" };
                _mgr.target_side       = "enemy";
                _mgr.target_range      = 1;
                _mgr.target_no_falloff = false;
                _mgr.target_cursor     = 0;
                _mgr.menu_stage        = eMenuStage.TARGET;
                _mgr.menu_message      = "Select target for " + _actor.name + "'s Attack.";
            } else if (_choice == "Defend") {
                _actor.action = { type: "defend", ability_id: "defend", targets: [_actor] };
                scr_battle_advance_command();
			} else if (_choice == "Sorcery" || _choice == "Items" || _choice == "Faefolk" || _choice == "Summon") {
			    _mgr.sub_mode   = string_lower(_choice);
			    _mgr.sub_list   = scr_battle_build_sub_list(_actor, _mgr.sub_mode);
			    _mgr.sub_cursor = 0;
			    _mgr.menu_stage = eMenuStage.SUB;
			    _mgr.menu_message = "Select " + _choice + " for " + _actor.name + ".";
            } else if (_choice == "Summon") {
                _mgr.menu_message = "Summons unlock once Faefolk are on Standby (Pass 4).";
            }
        }
        return;
    }

    // --- LAYER 2: Submenu (2-column grid) ---
    if (_mgr.menu_stage == eMenuStage.SUB) {
		if (_toggle && _mgr.sub_mode == "sorcery" && scr_battle_toggle_class_ability(_actor)) {
		    _mgr.sub_list = scr_battle_build_sub_list(_actor, "sorcery");
		    return;
		}
        var _sn = array_length(_mgr.sub_list);
        if (_back) {
            _mgr.menu_stage = eMenuStage.CHAR_ROOT;
            _mgr.menu_message = "Choose an action for " + _actor.name + ".";
            return;
        }
        if (_sn <= 0) return;

        if (_left)  _mgr.sub_cursor = (_mgr.sub_cursor + _sn - 1) mod _sn;
        if (_right) _mgr.sub_cursor = (_mgr.sub_cursor + 1) mod _sn;
        if (_up)    _mgr.sub_cursor = (_mgr.sub_cursor + _sn - min(2, _sn)) mod _sn;
        if (_down)  _mgr.sub_cursor = (_mgr.sub_cursor + min(2, _sn)) mod _sn;

        if (_accept) {
            var _pick = _mgr.sub_list[_mgr.sub_cursor];
            if (!_pick.usable) {
                _mgr.menu_message = "Cannot use " + _pick.label + " right now.";
                return;
            }

            if (_mgr.sub_mode == "sorcery") {
                var _sp = _pick.data;
                var _tgt = string_lower(variable_struct_exists(_sp, "target") ? string(_sp.target) : "enemy");
                _mgr.target_side       = (_tgt == "ally" || _tgt == "allallies" || _tgt == "party" || _tgt == "self") ? "ally" : "enemy";
                _mgr.target_range      = variable_struct_exists(_sp, "range") ? _sp.range : 1;
                _mgr.target_no_falloff = variable_struct_exists(_sp, "no_falloff") && _sp.no_falloff;
                _mgr.pending_action = {
				    type:       "sorcery",
				    spell:      _sp,
				    doublecast: (_actor.doublecast_on == true)
				};
                _mgr.target_cursor     = 0;
                _mgr.menu_stage        = eMenuStage.TARGET;
                _mgr.menu_message      = "Select target for " + _sp.name + ".";
            } else if (_mgr.sub_mode == "items") {
                var _it = _pick.data;
                _mgr.target_side       = "ally";
                _mgr.target_range      = 1;
                _mgr.target_no_falloff = true;
                _mgr.pending_action    = { type: "item", item: _it };
                _mgr.target_cursor     = _mgr.command_char_index;
                _mgr.menu_stage        = eMenuStage.TARGET;
                _mgr.menu_message      = "Use " + _it.item_name + " on who?";
            } else if (_mgr.sub_mode == "faefolk") {
			    var _fae = _pick.data;
			    if (_fae.state == "standby") {
			        // Re-Set Faefolk directly onto self
			        _actor.action = { type: "faefolk_reset", faefolk: _fae, targets: [_actor] };
			        scr_battle_advance_command();
			    } else {
			        var _ftgt = (is_struct(_fae.data) && variable_struct_exists(_fae.data, "target")) ? string_lower(_fae.data.target) : "enemy";
			        _mgr.target_side       = (_ftgt == "allallies" || _ftgt == "ally" || _ftgt == "self") ? "ally" : "enemy";
			        _mgr.target_range      = (_ftgt == "allallies") ? "ALL" : 1;
			        _mgr.target_no_falloff = true;
			        _mgr.pending_action    = { type: "faefolk", faefolk: _fae };
			        _mgr.target_cursor     = 0;
			        _mgr.menu_stage        = eMenuStage.TARGET;
			        _mgr.menu_message      = "Unleash " + _fae.name + " on who?";
			    }
			} else if (_mgr.sub_mode == "summon") {
			    var _sm = _pick.data;
			    _mgr.standby_reserved.earth += _sm.req_earth_fae;
			    _mgr.standby_reserved.fire  += _sm.req_fire_fae;
			    _mgr.standby_reserved.wind  += _sm.req_wind_fae;
			    _mgr.standby_reserved.water += _sm.req_water_fae;
			    _actor.action = { type: "summon", summon: _sm, targets: scr_battle_living(_mgr.enemy_battlers) };
			    scr_battle_advance_command();
			}
        }
        return;
    }

    // --- LAYER 3: 3D-Projected Target Picker ---
    if (_mgr.menu_stage == eMenuStage.TARGET) {
        var _pool = (_mgr.target_side == "ally")
            ? scr_battle_living(_mgr.party_battlers)
            : scr_battle_living(_mgr.enemy_battlers);
        if (array_length(_pool) <= 0) {
            _mgr.menu_stage = eMenuStage.CHAR_ROOT;
            return;
        }

        _mgr.target_cursor = clamp(_mgr.target_cursor, 0, array_length(_pool) - 1);
        if (_left || _up)    _mgr.target_cursor = (_mgr.target_cursor + array_length(_pool) - 1) mod array_length(_pool);
        if (_right || _down) _mgr.target_cursor = (_mgr.target_cursor + 1) mod array_length(_pool);

        // Camera subtly peeks toward highlighted 3D target
        var _sel = _pool[_mgr.target_cursor];
        _mgr.cam_peek_x = (_sel.wx - _mgr.cam_tar_look_x) * 0.16;
        _mgr.cam_peek_y = (_sel.wy - _mgr.cam_tar_look_y) * 0.16;

        if (_back) {
            _mgr.menu_stage = (_mgr.pending_action.type == "attack") ? eMenuStage.CHAR_ROOT : eMenuStage.SUB;
            _mgr.menu_message = "Choose an action for " + _actor.name + ".";
            return;
        }

        if (_accept) {
            var _hits = scr_battle_get_range_targets(_pool, _mgr.target_cursor, _mgr.target_range);
            var _act_cmd = _mgr.pending_action;
            _act_cmd.hit_entries = _hits;
            _act_cmd.targets     = [];
            for (var h = 0; h < array_length(_hits); h++) array_push(_act_cmd.targets, _hits[h].battler);
            _act_cmd.no_falloff  = _mgr.target_no_falloff;

            _actor.action = _act_cmd;
            scr_battle_advance_command();
        }
    }
}

function scr_battle_advance_command() {
    var _mgr  = obj_battle_controller;
    var _next = scr_battle_next_living_index(_mgr.party_battlers, _mgr.command_char_index + 1);
    _mgr.menu_stage     = eMenuStage.CHAR_ROOT;
    _mgr.menu_cursor    = 0;
    _mgr.target_cursor  = 0;
    _mgr.pending_action = undefined;
    _mgr.cam_peek_x     = 0;
    _mgr.cam_peek_y     = 0;

    if (_next < 0) {
        _mgr.battle_state = eBattleState.ENEMY_TURN;
        _mgr.menu_message = "";
    } else {
        _mgr.command_char_index = _next;
        _mgr.menu_message = "Choose an action for " + _mgr.party_battlers[_next].name + ".";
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
        if (!_e.alive || array_length(_allies) <= 0) {
            _e.action = undefined;
            continue;
        }

        var _tank   = scr_battle_get_redirect_tank();
        var _target = (_tank != undefined) ? _tank : _allies[irandom(array_length(_allies) - 1)];
        var _has_skills = variable_struct_exists(_e, "skills") && is_array(_e.skills) && array_length(_e.skills) > 0;

        if (_has_skills && irandom(99) < 40) {
            var _sk = _e.skills[irandom(array_length(_e.skills) - 1)];
            var _fake_spell = {
                name:          _sk.act_name,
                element:       _sk.act_element,
                vp_cost:       0,
                power:         _sk.act_damage,
                effect:        "damage_pure",
                status:        variable_struct_exists(_sk, "act_status") ? _sk.act_status : "",
                status_chance: variable_struct_exists(_sk, "act_status_rate") ? _sk.act_status_rate : 0,
                vfx:           (string_lower(_sk.act_element) == "fire") ? "ignite" : "spark"
            };
            _e.action = {
                type:        "sorcery",
                spell:       _fake_spell,
                hit_entries: [{ battler: _target, dist: 0 }],
                targets:     [_target],
                no_falloff:  false
            };
        } else {
            _e.action = {
                type:       "attack",
                ability_id: "attack",
                targets:    [_target]
            };
        }
    }

    scr_build_turn_queue();
    scr_battle_build_action_queue();
    _mgr.action_current  = undefined;
    _mgr.battle_state    = eBattleState.ACTION;
    _mgr.message_waiting = false;

    // Sweep smoothly into low 3/4 Golden Sun Action camera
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

function scr_battle_get_elem_stat(_b, _elem, _is_power) {
    var _boost = 0;
    if (_is_power) {
        _boost += variable_struct_exists(_b, "ele_boost_earth") && string_lower(string(_elem)) == "earth" ? _b.ele_boost_earth : 0;
        _boost += variable_struct_exists(_b, "ele_boost_fire")  && string_lower(string(_elem)) == "fire"  ? _b.ele_boost_fire  : 0;
        _boost += variable_struct_exists(_b, "ele_boost_water") && string_lower(string(_elem)) == "water" ? _b.ele_boost_water : 0;
        _boost += variable_struct_exists(_b, "ele_boost_wind")  && string_lower(string(_elem)) == "wind"  ? _b.ele_boost_wind  : 0;
    }

    switch (string_lower(string(_elem))) {
        case "earth": return (_is_power ? _b.ele_power_earth : _b.ele_resist_earth) + _boost;
        case "fire":  return (_is_power ? _b.ele_power_fire  : _b.ele_resist_fire)  + _boost;
        case "water": return (_is_power ? _b.ele_power_water : _b.ele_resist_water) + _boost;
        case "wind":  return (_is_power ? _b.ele_power_wind  : _b.ele_resist_wind)  + _boost;
        default:
            return _is_power
                ? (_b.ele_power_earth + _b.ele_power_fire + _b.ele_power_water + _b.ele_power_wind) * 0.25
                : (_b.ele_resist_earth + _b.ele_resist_fire + _b.ele_resist_water + _b.ele_resist_wind) * 0.25;
    }
}

function scr_battle_calc_sorcery_damage(_user, _target, _spell, _dist, _no_falloff) {
    // Locked Project Golden Linear Damage Formulae
    var _elem = variable_struct_exists(_spell, "element") ? _spell.element : "Earth";
    var _eff  = variable_struct_exists(_spell, "effect")  ? string(_spell.effect) : "damage_pure";
    var _pow  = scr_battle_get_elem_stat(_user, _elem, true);
    var _res  = scr_battle_get_elem_stat(_target, _elem, false);
    var _rel  = clamp(_pow - _res, -200, 200);

    var _dmg = 0;
    if (_eff == "damage_hybrid") {
        // Hybrid: (max(0, ATK - DEF)/2 * Mult + Add) * (1 + RelPower / 400)
        var _add = real(string_digits(string(_spell.power)));
        var _base = max(0, (_user.attack_current - _target.defense_current) * 0.5) + _add;
        _dmg = _base * (1 + _rel / 400);
    } else {
        // Pure Elemental: Base * (1 + RelPower / 200)
        var _sbase = is_real(_spell.power) ? _spell.power : real(string_digits(string(_spell.power)));
        _dmg = _sbase * (1 + _rel / 200);
    }

    if (!_no_falloff && _dist > 0) {
        _dmg *= max(0.25, 1.0 - 0.25 * _dist);
    }
    if (_target.defending) _dmg *= 0.5;
    return max(1, floor(_dmg));
}

function scr_battle_hitstop(_frames) {
    if (instance_exists(obj_battle_controller)) {
        obj_battle_controller.hitstop_timer = max(obj_battle_controller.hitstop_timer, _frames);
    }
}

function scr_battle_spawn_spell_vfx(_vfx_key, _hit_entries) {
    // Returns frame delay until peak impact so damage numbers & hitstop sync cleanly
    var _n = array_length(_hit_entries);
    if (_n <= 0) return 10;

    switch (string_lower(string(_vfx_key))) {
        case "quake":
            // Quake's 170px shockwave covers the 3-foe cluster from the primary target
            var _pt = _hit_entries[0].battler;
            var _fx = instance_create_depth(_pt.screen_x, _pt.screen_y + 18, -200, obj_bfx_quake);
            _fx.target_x = _pt.screen_x;
            _fx.target_y = _pt.screen_y + 18;
            return 10;

        case "ignite":
            for (var i = 0; i < _n; i++) {
                var _it = _hit_entries[i].battler;
                if (!_it.alive) continue;
                var _ifx = instance_create_depth(_it.screen_x, _it.screen_y + 14, -200, obj_bfx_ignite);
                _ifx.target_x = _it.screen_x;
                _ifx.target_y = _it.screen_y + 14;
            }
            return 8;

        case "spark":
            for (var j = 0; j < _n; j++) {
                var _st = _hit_entries[j].battler;
                if (!_st.alive) continue;
                var _sfx = instance_create_depth(_st.screen_x, _st.screen_y + 8, -200, obj_bfx_spark);
                _sfx.target_x = _st.screen_x;
                _sfx.target_y = _st.screen_y + 8;
                _sfx.sky_y    = max(0, _st.screen_y - 220);
            }
            return 7;

        default:
            return 10;
    }
}

function scr_battle_apply_ailment(_target, _status, _chance_pct) {
    if (!_target.alive || _status == "" || _status == undefined) return;
    if (random(100) >= _chance_pct) return;
    var _key = string_lower(_status);
    if (variable_struct_exists(_target.status_resist, _key)) return;
    if (!variable_struct_exists(_target.statuses, _key)) {
        _target.statuses[$ _key] = (_key == "freeze") ? 2 : 3;
        scr_spawn_status_popup(_target.screen_x, _target.screen_y - 26, _key);
    }
}

function scr_battle_tick_end_of_action_statuses(_actor, _acted_offensively) {
    if (!_actor.alive) return;
    var _names = struct_get_names(_actor.statuses);
    for (var i = 0; i < array_length(_names); i++) {
        if (!_actor.alive) break;
        var _k = _names[i];
        var _turns = _actor.statuses[$ _k];

        if (_k == "burn" && _acted_offensively && !_actor.defending) {
            var _bdmg = max(1, floor(_actor.hp_max * 0.10));
            scr_battle_apply_damage(_actor, _bdmg, "burn");
            _actor.flash_timer = 8;
            _actor.hurt_shake  = 10;
            scr_spawn_damage_number(_actor.screen_x, _actor.screen_y - 12, _bdmg);
            scr_spawn_status_popup(_actor.screen_x, _actor.screen_y - 30, "burn");
        } else if (_k == "poison") {
            var _pdmg = max(1, floor(_actor.hp_max * 0.10));
            scr_battle_apply_damage(_actor, _pdmg, "poison");
            _actor.flash_timer = 8;
            _actor.hurt_shake  = 8;
            scr_spawn_damage_number(_actor.screen_x, _actor.screen_y - 12, _pdmg);
            scr_spawn_status_popup(_actor.screen_x, _actor.screen_y - 30, "poison");
        }

        _turns--;
        if (_turns <= 0) struct_remove(_actor.statuses, _k);
        else _actor.statuses[$ _k] = _turns;
    }
}

function scr_battle_make_sorcery_tick(_user, _action) {
    var _is_dc = variable_struct_exists(_action, "doublecast") && _action.doublecast;
    return {
        user: _user,
        spell: _action.spell,
        hit_entries: _action.hit_entries,
        no_falloff: _action.no_falloff,
        casts_left: _is_dc ? 2 : 1,
        is_doublecast: _is_dc,
        phase: 0, // 0=cast focus, 1=spawn VFX & wait for impact, 2=settle / loop doublecast
        t: 0,
        impact_delay: 10,
        started: false,
        start: function() {
            started = true;
            // Check Freeze before casting
            if (variable_struct_exists(user.statuses, "freeze")) {
                obj_battle_controller.menu_message = user.name + " is frozen solid!";
                scr_spawn_status_popup(user.screen_x, user.screen_y - 26, "freeze");
                scr_battle_tick_end_of_action_statuses(user, false);
                phase = 98;
                t = 24;
                return;
            }

            var _vp = variable_struct_exists(spell, "vp_cost") ? spell.vp_cost : 0;
            var _eff_vp = is_doublecast ? (_vp * 2) : _vp;
            user.vp_current = max(0, user.vp_current - _eff_vp);
            user.anim_state = "cast";
            obj_battle_controller.menu_message = user.name
                + (is_doublecast ? " doublecasts " : " casts ")
                + spell.name + "!";
            scr_battle_cam_set_preset(user.is_party ? eBattleCamPreset.PARTY_FOCUS : eBattleCamPreset.ENEMY_FOCUS);
            phase = 0;
            t = 0;
        },
        tick: function() {
            if (!started) start();
            if (!user.alive) return true;

            if (phase == 98) { t--; return (t <= 0); }

            // Phase 0: Caster wind-up focus
            if (phase == 0) {
                t++;
                if (t >= 14) {
                    scr_battle_cam_set_preset(eBattleCamPreset.ACTION);

                    // Auto-retarget if every queued target already fell
                    var _eff = variable_struct_exists(spell, "effect") ? string(spell.effect) : "damage_pure";
                    var _is_heal = (_eff == "heal_flat" || _eff == "heal_percent");
                    var _alive_count = 0;
                    for (var c = 0; c < array_length(hit_entries); c++) {
                        if (hit_entries[c].battler.alive) _alive_count++;
                    }
                    if (_alive_count == 0 && !_is_heal) {
                        var _pool = user.is_party
                            ? scr_battle_living(obj_battle_controller.enemy_battlers)
                            : scr_battle_living(obj_battle_controller.party_battlers);
                        hit_entries = (array_length(_pool) > 0) ? [{ battler: _pool[0], dist: 0 }] : [];
                    }

                    var _vfx = variable_struct_exists(spell, "vfx") ? spell.vfx : "";
                    impact_delay = scr_battle_spawn_spell_vfx(_vfx, hit_entries);
                    phase = 1;
                    t = 0;
                }
                return false;
            }

            // Phase 1: Wait for VFX impact frame, then apply damage/heal/status + hitstop
            if (phase == 1) {
                t++;
                if (t >= impact_delay) {
                    var _eff  = variable_struct_exists(spell, "effect") ? string(spell.effect) : "damage_pure";
                    var _elem = string_lower(variable_struct_exists(spell, "element") ? string(spell.element) : "");
                    var _is_heal = (_eff == "heal_flat" || _eff == "heal_percent");
                    var _st_name = variable_struct_exists(spell, "status") ? spell.status : "";
                    var _st_rate = variable_struct_exists(spell, "status_chance") ? spell.status_chance : 0;

                    for (var i = 0; i < array_length(hit_entries); i++) {
                        var _t = hit_entries[i].battler;
                        var _d = hit_entries[i].dist;
                        if (!_t.alive) continue;

                        if (_is_heal) {
                            var _amt = (_eff == "heal_percent") ? floor(_t.hp_max * (spell.power / 100)) : spell.power;
                            _t.hp_current = min(_t.hp_max, _t.hp_current + _amt);
                            _t.flash_timer = 8;
                            scr_spawn_heal_number(_t.screen_x, _t.screen_y - 12, _amt);
                        } else {
                            var _dmg = scr_battle_calc_sorcery_damage(user, _t, spell, _d, no_falloff);
                            _t.hp_current  = max(0, _t.hp_current - _dmg);
                            _t.flash_timer = 10;
                            _t.hurt_shake  = 14;
                            _t.anim_state  = (_t.hp_current <= 0) ? "down" : "hit";
                            if (_t.hp_current <= 0) _t.alive = false;

                            // Fire damage thaws Freeze immediately
                            if (_elem == "fire" && variable_struct_exists(_t.statuses, "freeze")) {
                                struct_remove(_t.statuses, "freeze");
                            }

                            scr_spawn_damage_number(_t.screen_x, _t.screen_y - 12, _dmg);
                            scr_battle_apply_ailment(_t, _st_name, _st_rate);
                        }
                    }

                    if (!_is_heal) {
                        scr_battle_cam_shake(6);
                        scr_battle_hitstop(4);
                    }
                    casts_left = max(0, casts_left - 1);
                    phase = 2;
                    t = 0;
                }
                return false;
            }

            // Phase 2: Run second cast if Doublecast remains, otherwise settle & tick statuses
            t++;
            var _settle_frames = (casts_left > 0) ? 14 : 34;
            if (t >= _settle_frames) {
                if (casts_left > 0) {
                    user.anim_state = "cast";
                    obj_battle_controller.menu_message = user.name + " casts " + spell.name + " again!";
                    phase = 0;
                    t = 0;
                    return false;
                }
                user.anim_state = "idle";
                for (var j = 0; j < array_length(hit_entries); j++) {
                    if (hit_entries[j].battler.alive) hit_entries[j].battler.anim_state = "idle";
                }
                scr_battle_tick_end_of_action_statuses(user, true);
                return true;
            }
            return false;
        }
    };
}

function scr_battle_make_item_tick(_user, _action) {
    return {
        user: _user,
        item: _action.item,
        target: _action.targets[0],
        t: 0,
        done_apply: false,
        started: false,
        start: function() {
            started = true;
            obj_battle_controller.menu_message = user.name + " uses " + item.item_name + "!";
            t = 0;
        },
        tick: function() {
            if (!started) start();
            t++;
            if (t == 14 && !done_apply) {
                done_apply = true;
                item.item_amt_held = max(0, item.item_amt_held - 1);
                if (target.alive && item.item_restore_hp > 0) {
                    target.hp_current = min(target.hp_max, target.hp_current + item.item_restore_hp);
                    target.flash_timer = 8;
                    scr_spawn_heal_number(target.screen_x, target.screen_y - 12, item.item_restore_hp);
                }
            }
            return (t >= 34);
        }
    };
}

function scr_battle_make_faefolk_reset_tick(_user, _action) {
    return {
        user: _user,
        fae: _action.faefolk,
        t: 0,
        started: false,
        start: function() {
            started = true;
            fae.state = "set";
            scr_battler_recalc_stats(user);
            user.flash_timer = 10;
            scr_spawn_status_popup(user.screen_x, user.screen_y - 26, "SET!");
            obj_battle_controller.menu_message = user.name + " sets " + fae.name + "!";
            t = 0;
        },
        tick: function() {
            if (!started) start();
            t++;
            return (t >= 26);
        }
    };
}

function scr_battle_make_faefolk_tick(_user, _action) {
    return {
        user: _user,
        fae: _action.faefolk,
        hit_entries: _action.hit_entries,
        phase: 0,
        t: 0,
        impact_delay: 10,
        started: false,
        start: function() {
            started = true;
            user.anim_state = "cast";
            obj_battle_controller.menu_message = user.name + " unleashes " + fae.name + "!";
            scr_battle_cam_set_preset(eBattleCamPreset.PARTY_FOCUS);
            phase = 0;
            t = 0;
        },
        tick: function() {
            if (!started) start();
            if (!user.alive) return true;

            if (phase == 0) {
                t++;
                if (t >= 14) {
                    scr_battle_cam_set_preset(eBattleCamPreset.ACTION);
                    var _fd = fae.data;
                    var _eff = (is_struct(_fd) && variable_struct_exists(_fd, "effect")) ? _fd.effect : "damage_hybrid";
                    if (_eff != "heal_party") {
                        var _alive = 0;
                        for (var c = 0; c < array_length(hit_entries); c++) if (hit_entries[c].battler.alive) _alive++;
                        if (_alive == 0) {
                            var _pool = scr_battle_living(obj_battle_controller.enemy_battlers);
                            hit_entries = (array_length(_pool) > 0) ? [{ battler: _pool[0], dist: 0 }] : [];
                        }
                    }
                    var _vfx = (is_struct(_fd) && variable_struct_exists(_fd, "vfx")) ? _fd.vfx : "";
                    impact_delay = scr_battle_spawn_spell_vfx(_vfx, hit_entries);
                    phase = 1;
                    t = 0;
                }
                return false;
            }

            if (phase == 1) {
                t++;
                if (t >= impact_delay) {
                    var _fd  = fae.data;
                    var _eff = (is_struct(_fd) && variable_struct_exists(_fd, "effect")) ? _fd.effect : "damage_hybrid";
                    var _pow = (is_struct(_fd) && variable_struct_exists(_fd, "power") && is_real(_fd.power)) ? _fd.power : 20;

                    for (var i = 0; i < array_length(hit_entries); i++) {
                        var _t = hit_entries[i].battler;
                        if (!_t.alive) continue;

                        if (_eff == "heal_party") {
                            _t.hp_current = min(_t.hp_max, _t.hp_current + _pow);
                            _t.flash_timer = 8;
                            scr_spawn_heal_number(_t.screen_x, _t.screen_y - 12, _pow);
                        } else {
                            var _fake = { element: fae.element, effect: (_eff == "damage_hybrid") ? "damage_hybrid" : "damage_pure", power: _pow };
                            var _dmg  = scr_battle_calc_sorcery_damage(user, _t, _fake, 0, true);
                            scr_battle_apply_damage(_t, _dmg, "hit");
							_t.flash_timer = 10;
							_t.hurt_shake  = 14;
                            scr_spawn_damage_number(_t.screen_x, _t.screen_y - 12, _dmg);

                            if (_eff == "debuff_def_agi" && _t.alive) {
                                _t.defense_stage = max(-2, _t.defense_stage - 1);
                                _t.agility_stage = max(-2, _t.agility_stage - 1);
                                scr_battler_recalc_stats(_t);
                                scr_spawn_status_popup(_t.screen_x, _t.screen_y - 28, "DEF/AGI-");
                            } else if (_eff == "damage_status" && _t.alive) {
                                scr_battle_apply_ailment(_t, _fd.status, _fd.status_chance);
                            }
                        }
                    }

                    // Shift Faefolk Set -> Standby & recalculate hero stats immediately
                    fae.state = "standby";
                    scr_battler_recalc_stats(user);
                    scr_spawn_status_popup(user.screen_x, user.screen_y - 28, "STBY");

                    if (_eff != "heal_party") {
                        scr_battle_cam_shake(7);
                        scr_battle_hitstop(4);
                    }
                    phase = 2;
                    t = 0;
                }
                return false;
            }

            t++;
            if (t >= 32) {
                user.anim_state = "idle";
                for (var j = 0; j < array_length(hit_entries); j++) {
                    if (hit_entries[j].battler.alive) hit_entries[j].battler.anim_state = "idle";
                }
                scr_battle_tick_end_of_action_statuses(user, true);
                return true;
            }
            return false;
        }
    };
}

function scr_battle_make_summon_tick(_user, _action) {
    return {
        user: _user,
        sm: _action.summon,
        phase: 0, // 0=sky arrival, 1=return & VFX, 2=canonical impact, 3=settle
        t: 0,
        impact_delay: 10,
        started: false,
        start: function() {
            started = true;
            // Verify Standby pool still available
            var _pool = scr_battle_count_standby(false);
            if (_pool.earth < sm.req_earth_fae || _pool.fire < sm.req_fire_fae
                || _pool.wind < sm.req_wind_fae || _pool.water < sm.req_water_fae) {
                obj_battle_controller.menu_message = "Not enough Standby Faefolk for " + sm.name + "!";
                phase = 98;
                t = 24;
                return;
            }

            // Spend Standby Faefolk -> staggered Recovery
            scr_battle_spend_standby(sm.req_earth_fae, sm.req_fire_fae, sm.req_wind_fae, sm.req_water_fae);

            user.anim_state = "cast";
            obj_battle_controller.menu_message = user.name + " summons " + sm.name + "!";
            scr_battle_cam_set_preset(eBattleCamPreset.SUMMON_SKY);

            obj_battle_controller.summon_visual = {
                name:    sm.name,
                desc:    sm.description,
                element: sm.element,
                sprite:  variable_struct_exists(sm, "summon_sprite") ? asset_get_index(sm.summon_sprite) : -1,
                t:       0,
                dur:     58
            };
            phase = 0;
            t = 0;
        },
        tick: function() {
            if (!started) start();
            if (!user.alive) { obj_battle_controller.summon_visual = undefined; return true; }
            if (phase == 98) { t--; return (t <= 0); }

            // Phase 0: Sky tilt + dimmed arena + Summon crest/sprite reveal
            if (phase == 0) {
                t++;
                if (obj_battle_controller.summon_visual != undefined) obj_battle_controller.summon_visual.t = t;
                if (t >= 58) {
                    obj_battle_controller.summon_visual = undefined;
                    scr_battle_cam_set_preset(eBattleCamPreset.ACTION);

                    var _foes = scr_battle_living(obj_battle_controller.enemy_battlers);
                    var _entries = [];
                    for (var i = 0; i < array_length(_foes); i++) array_push(_entries, { battler: _foes[i], dist: 0 });

                    var _vkey = "quake";
                    var _el = string_lower(sm.element);
                    if (_el == "fire") _vkey = "ignite";
                    else if (_el == "wind") _vkey = "spark";

                    impact_delay = scr_battle_spawn_spell_vfx(_vkey, _entries);
                    phase = 1;
                    t = 0;
                }
                return false;
            }

            // Phase 1: Wait for impact frame -> apply canonical Caster-HP Summon damage
            if (phase == 1) {
                t++;
                if (t >= impact_delay) {
                    var _foes = scr_battle_living(obj_battle_controller.enemy_battlers);
                    var _pow   = scr_battle_get_elem_stat(user, sm.element, true);
					var _b_dmg = variable_struct_exists(sm, "base_damage") ? sm.base_damage : 0;
					var _h_mlt = variable_struct_exists(sm, "hp_mult")     ? sm.hp_mult     : 0;
					var _base  = _b_dmg + floor(user.hp_max * _h_mlt);
					var _bonus = variable_struct_exists(sm, "summon_bonus") ? sm.summon_bonus : "";
                    var _total_dealt = 0;

                    for (var i = 0; i < array_length(_foes); i++) {
                        var _ft  = _foes[i];
                        var _res = scr_battle_get_elem_stat(_ft, sm.element, false);
                        var _rel = clamp(_pow - _res, -200, 200);
                        var _dmg = max(1, floor(_base * (1 + _rel / 200)));
                        _total_dealt += scr_battle_apply_damage(_ft, _dmg, "hit");
						_ft.flash_timer = 14;
						_ft.hurt_shake  = 18;
                        scr_spawn_damage_number(_ft.screen_x, _ft.screen_y - 16, _dmg);

                        if (sm.summon_bonus == "poison_enemy" && _ft.alive) {
                            scr_battle_apply_ailment(_ft, "poison", 85);
                        }
                    }

                    // Phoenix bonus: heal living allies evenly for 50% of actual damage dealt
                    if (sm.summon_bonus == "drain_hp_half" && _total_dealt > 0) {
                        var _allies = scr_battle_living(obj_battle_controller.party_battlers);
                        var _each = max(1, floor((_total_dealt * 0.5) / max(1, array_length(_allies))));
                        for (var a = 0; a < array_length(_allies); a++) {
                            _allies[a].hp_current = min(_allies[a].hp_max, _allies[a].hp_current + _each);
                            _allies[a].flash_timer = 8;
                            scr_spawn_heal_number(_allies[a].screen_x, _allies[a].screen_y - 14, _each);
                        }
                    }

                    // Apply caster elemental power boost from summon
                    user.ele_boost_earth += variable_struct_exists(sm, "power_boost_earth") ? sm.power_boost_earth : 0;
					user.ele_boost_fire  += variable_struct_exists(sm, "power_boost_fire")  ? sm.power_boost_fire  : 0;
					user.ele_boost_water += variable_struct_exists(sm, "power_boost_water") ? sm.power_boost_water : 0;
					user.ele_boost_wind  += variable_struct_exists(sm, "power_boost_wind")  ? sm.power_boost_wind  : 0;
                    scr_spawn_status_popup(user.screen_x, user.screen_y - 30, sm.element + " UP!");

                    scr_battle_cam_shake(10);
                    scr_battle_hitstop(6);
                    phase = 2;
                    t = 0;
                }
                return false;
            }

            t++;
            if (t >= 38) {
                user.anim_state = "idle";
                var _eall = obj_battle_controller.enemy_battlers;
                for (var e = 0; e < array_length(_eall); e++) if (_eall[e].alive) _eall[e].anim_state = "idle";
                scr_battle_tick_end_of_action_statuses(user, true);
                return true;
            }
            return false;
        }
    };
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
        } else if (_b.action.type == "sorcery") {
            array_push(_mgr.action_queue, scr_battle_make_sorcery_tick(_b, _b.action));
        } else if (_b.action.type == "item") {
            array_push(_mgr.action_queue, scr_battle_make_item_tick(_b, _b.action));
        } else if (_b.action.type == "faefolk") {
            array_push(_mgr.action_queue, scr_battle_make_faefolk_tick(_b, _b.action));
        } else if (_b.action.type == "faefolk_reset") {
            array_push(_mgr.action_queue, scr_battle_make_faefolk_reset_tick(_b, _b.action));
        } else if (_b.action.type == "summon") {
            array_push(_mgr.action_queue, scr_battle_make_summon_tick(_b, _b.action));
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
        phase: 0, // 0=dash in, 1=strike & hold, 2=dash back, 98=blocked, 99=no target
        t: 0,
        dash_dur: 14,
        strike_dur: 20,
        return_dur: 12,
        dest_x: 0,
        dest_y: 0,
        started: false,
        start: function() {
            started = true;

            // 1. Check Freeze / Paralyze before dashing
            if (variable_struct_exists(user.statuses, "freeze") || variable_struct_exists(user.statuses, "paralyze")) {
                var _blk = variable_struct_exists(user.statuses, "freeze") ? "freeze" : "paralyze";
                obj_battle_controller.menu_message = user.name + " cannot move!";
                scr_spawn_status_popup(user.screen_x, user.screen_y - 26, _blk);
                scr_battle_tick_end_of_action_statuses(user, false);
                phase = 98;
                t = 22;
                return;
            }

            // 2. Pick target (auto-retarget if original target fell earlier this round)
            target = (array_length(targets) > 0 && targets[0].alive) ? targets[0] : undefined;
            if (target == undefined) {
                var _pool = user.is_party
                    ? scr_battle_living(obj_battle_controller.enemy_battlers)
                    : scr_battle_living(obj_battle_controller.party_battlers);
                if (array_length(_pool) > 0) target = _pool[0];
            }
            if (target == undefined) { phase = 99; return; }

            // 3. Protect / Curse Mark redirection for enemy attacks
            if (!user.is_party) {
                var _tank = scr_battle_get_redirect_tank();
                if (_tank != undefined && _tank.alive) {
                    target = _tank;
                    scr_spawn_status_popup(_tank.screen_x, _tank.screen_y - 34, "PROTECT!");
                }
            }

            // 4. Dash destination right in front of target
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
            if (!user.alive) return true;
            if (phase == 98) { t--; return (t <= 0); }
            if (phase == 99 || target == undefined) return true;

            // Phase 0: Leap-dash across the 3D arena to target
            if (phase == 0) {
                t++;
                var _u = min(1, t / dash_dur);
                var _ease = 1 - power(1 - _u, 2);
                user.wx = lerp(user.home_wx, dest_x, _ease);
                user.wy = lerp(user.home_wy, dest_y, _ease);
                user.wz = sin(_u * pi) * 18;

                if (t >= dash_dur) {
                    user.anim_state = "attack2";

                    // Roll Physical / Crit / Unleash & apply via centralized lethal resolver
                    var _hit = scr_battle_roll_physical_hit(user, target);
                    scr_battle_apply_damage(target, _hit.dmg, "hit");
                    target.flash_timer = _hit.is_crit ? 14 : 10;
                    target.hurt_shake  = _hit.is_crit ? 16 : 12;

                    if (_hit.is_unleash) {
                        scr_battle_cam_shake(8);
                        scr_battle_hitstop(6);
                        scr_spawn_crit_number(target.screen_x, target.screen_y - 14, _hit.dmg);
                        scr_spawn_status_popup(user.screen_x, user.screen_y - 30, string_upper(_hit.unleash_name) + "!");
                        obj_battle_controller.menu_message = user.name + " unleashes " + _hit.unleash_name + " for " + string(_hit.dmg) + "!";
                    } else if (_hit.is_crit) {
                        scr_battle_cam_shake(7);
                        scr_battle_hitstop(6);
                        scr_spawn_crit_number(target.screen_x, target.screen_y - 14, _hit.dmg);
                        scr_spawn_status_popup(target.screen_x, target.screen_y - 30, "CRIT!");
                        obj_battle_controller.menu_message = "Critical hit! " + user.name + " strikes " + target.name + " for " + string(_hit.dmg) + "!";
                    } else {
                        scr_battle_cam_shake(5);
                        scr_battle_hitstop(4);
                        scr_spawn_damage_number(target.screen_x, target.screen_y - 12, _hit.dmg);
                        obj_battle_controller.menu_message = user.name + " hits " + target.name + " for " + string(_hit.dmg) + "!";
                    }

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

            // Phase 2: Hop back to home slot + tick end-of-action statuses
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
                    scr_battle_tick_end_of_action_statuses(user, true);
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
				scr_battle_round_end_recovery();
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
    var _hp_b = 0, _vp_b = 0, _atk_b = 0, _def_b = 0, _agi_b = 0, _luk_b = 0;

    if (variable_struct_exists(_b, "faefolk") && is_array(_b.faefolk)) {
        for (var i = 0; i < array_length(_b.faefolk); i++) {
            var _f = _b.faefolk[i];
            if (_f.state != "set" || !is_struct(_f.data)) continue;
            _hp_b  += variable_struct_exists(_f.data, "hp_bonus")      ? _f.data.hp_bonus      : 0;
            _vp_b  += variable_struct_exists(_f.data, "vp_bonus")      ? _f.data.vp_bonus      : 0;
            _atk_b += variable_struct_exists(_f.data, "attack_bonus")  ? _f.data.attack_bonus  : 0;
            _def_b += variable_struct_exists(_f.data, "defense_bonus") ? _f.data.defense_bonus : 0;
            _agi_b += variable_struct_exists(_f.data, "agility_bonus") ? _f.data.agility_bonus : 0;
            _luk_b += variable_struct_exists(_f.data, "luck_bonus")    ? _f.data.luck_bonus    : 0;
        }
    }

    _b.hp_max = max(1, _b.hp_max_base + _hp_b);
    _b.vp_max = max(0, _b.vp_max_base + _vp_b);
    _b.hp_current = min(_b.hp_current, _b.hp_max);
    _b.vp_current = min(_b.vp_current, _b.vp_max);

    var _atk_m = max(0.5, 1.0 + 0.25 * clamp(_b.attack_stage,  -2, 4));
    var _def_m = max(0.5, 1.0 + 0.25 * clamp(_b.defense_stage, -2, 4));
    var _agi_m = max(0.5, 1.0 + 0.25 * clamp(_b.agility_stage, -2, 4));
    var _luk_m = max(0.5, 1.0 + 0.25 * clamp(_b.luck_stage,    -2, 4));

    _b.attack_current  = max(1, floor((_b.attack_orig  + _atk_b) * _atk_m));
    _b.defense_current = max(0, floor((_b.defense_orig + _def_b) * _def_m));
    _b.agility_current = max(1, floor((_b.agility_orig + _agi_b) * _agi_m));
    _b.luck_current    = max(0, floor((_b.luck_orig    + _luk_b) * _luk_m));
}

function scr_battle_count_standby(_subtract_reserved) {
    _subtract_reserved = _subtract_reserved ?? false;
    var _mgr = obj_battle_controller;
    var _c = { earth: 0, fire: 0, water: 0, wind: 0 };

    for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
        var _b = _mgr.party_battlers[i];
        if (!_b.alive) continue;
        for (var f = 0; f < array_length(_b.faefolk); f++) {
            var _fae = _b.faefolk[f];
            if (_fae.state != "standby") continue;
            switch (string_lower(_fae.element)) {
                case "earth": _c.earth++; break;
                case "fire":  _c.fire++;  break;
                case "water": _c.water++; break;
                case "wind":  _c.wind++;  break;
            }
        }
    }

    if (_subtract_reserved) {
        _c.earth = max(0, _c.earth - _mgr.standby_reserved.earth);
        _c.fire  = max(0, _c.fire  - _mgr.standby_reserved.fire);
        _c.water = max(0, _c.water - _mgr.standby_reserved.water);
        _c.wind  = max(0, _c.wind  - _mgr.standby_reserved.wind);
    }
    return _c;
}

function scr_battle_spend_standby(_req_e, _req_f, _req_wi, _req_wa) {
    var _mgr = obj_battle_controller;
    var _need = { earth: _req_e, fire: _req_f, wind: _req_wi, water: _req_wa };

    for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
        var _b = _mgr.party_battlers[i];
        if (!_b.alive) continue;

        // Count existing recovery slots on this hero so recovery staggers cleanly (1 per round)
        var _rec_count = 0;
        for (var r = 0; r < array_length(_b.faefolk); r++) {
            if (_b.faefolk[r].state == "recovery") _rec_count++;
        }

        for (var f = 0; f < array_length(_b.faefolk); f++) {
            var _fae = _b.faefolk[f];
            if (_fae.state != "standby") continue;
            var _ek = string_lower(_fae.element);
            if (variable_struct_exists(_need, _ek) && _need[$ _ek] > 0) {
                _need[$ _ek]--;
                _rec_count++;
                _fae.state = "recovery";
                _fae.recovery_turns = _rec_count;
            }
        }
    }
}

function scr_battle_round_end_recovery() {
    var _mgr = obj_battle_controller;
    for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
        var _b = _mgr.party_battlers[i];
        if (!_b.alive) continue;
        var _recovered_any = false;
        for (var f = 0; f < array_length(_b.faefolk); f++) {
            var _fae = _b.faefolk[f];
            if (_fae.state == "recovery") {
                _fae.recovery_turns--;
                if (_fae.recovery_turns <= 0) {
                    _fae.state = "set";
                    _fae.recovery_turns = 0;
                    _recovered_any = true;
                }
            }
        }
        if (_recovered_any) {
            scr_battler_recalc_stats(_b);
            _b.flash_timer = 10;
            scr_spawn_status_popup(_b.screen_x, _b.screen_y - 26, "SET!");
        }
    }
}
function scr_apply_element(_dmg, _element, _target) { return max(0, _dmg); }
function end_battle() {
    if (instance_exists(obj_battle_controller)) {
        obj_battle_controller.battle_state = eBattleState.EXIT;
        scr_battle_exit();
    }
}