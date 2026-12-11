/// scr_Battle
/// Cohesive battle system: enter → command → resolve → win/lose → exit.
/// Single source of truth: battler structs on obj_battle_controller.

// ---------------------------------------------------------------------
// Legacy enemy helpers (still used by data tooling / buffers)
// ---------------------------------------------------------------------

function loadEnemyData() {
	var _enemyBuffer = buffer_load("enemies.json");
	if (_enemyBuffer == -1) return -1;
	var _string = buffer_read(_enemyBuffer, buffer_string);
	buffer_delete(_enemyBuffer);

	var _data = json_parse(_string);
	var _enemies = variable_struct_get(_data, "enemies");
	var _bosses = variable_struct_get(_data, "bosses");

	global.enemy_data = array_concat(_enemies, _bosses);
	global.enemy_index = buildIndex(global.enemy_data);
	return 0;
}

function new_enemy(_name) constructor {
	var _index = 0;
	if (variable_struct_exists(global.enemy_index, _name)) {
		_index = global.enemy_index[$ _name];
	}

	char_name = _name;
	actor_type = "enemy";

	char_hp_max = variable_struct_get(global.enemy_data[_index], "enemy_hp");
	char_hp_current = char_hp_max;
	char_vp_max = variable_struct_get(global.enemy_data[_index], "enemy_vp");
	char_vp_current = char_vp_max;

	statuses = {};
	char_level = 0;
	char_exp = 0;
	char_class = undefined;

	attack = variable_struct_get(global.enemy_data[_index], "enemy_attack");
	defense = variable_struct_get(global.enemy_data[_index], "enemy_defense");
	agility = variable_struct_get(global.enemy_data[_index], "enemy_agility");
	luck = variable_struct_get(global.enemy_data[_index], "enemy_luck");

	ele_earth_pow = variable_struct_get(global.enemy_data[_index], "enemy_ele_earth_pow");
	ele_earth_res = variable_struct_get(global.enemy_data[_index], "enemy_ele_earth_res");
	ele_fire_pow = variable_struct_get(global.enemy_data[_index], "enemy_ele_fire_pow");
	ele_fire_res = variable_struct_get(global.enemy_data[_index], "enemy_ele_fire_res");
	ele_water_pow = variable_struct_get(global.enemy_data[_index], "enemy_ele_water_pow");
	ele_water_res = variable_struct_get(global.enemy_data[_index], "enemy_ele_water_res");
	ele_wind_pow = variable_struct_get(global.enemy_data[_index], "enemy_ele_wind_pow");
	ele_wind_res = variable_struct_get(global.enemy_data[_index], "enemy_ele_wind_res");

	skills = variable_struct_get(global.enemy_data[_index], "enemy_skills");
	enemy_ai = variable_struct_get(global.enemy_data[_index], "enemy_ai");
	creature_type = variable_struct_exists(global.enemy_data[_index], "creature_type")
		? variable_struct_get(global.enemy_data[_index], "creature_type")
		: "beast";
	status_resist = variable_struct_exists(global.enemy_data[_index], "status_resist")
		? variable_struct_get(global.enemy_data[_index], "status_resist")
		: {};
	strong_foe = variable_struct_exists(global.enemy_data[_index], "strong_foe")
		? variable_struct_get(global.enemy_data[_index], "strong_foe")
		: false;

	if (variable_struct_exists(global.enemy_data[_index], "enemy_sprite")) {
		standing_spr = asset_get_index(variable_struct_get(global.enemy_data[_index], "enemy_sprite"));
		enemy_type = "regular";
	} else {
		standing_spr = asset_get_index(variable_struct_get(global.enemy_data[_index], "enemy_standing_sprite"));
		enemy_type = "boss";
	}
	if (standing_spr < 0) standing_spr = spr_b_ERROR;
}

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

// ---------------------------------------------------------------------
// Encounter + sprites
// ---------------------------------------------------------------------

function scr_get_encounter_enemies(_encounter_id) {
	switch (_encounter_id) {
		case "test":
			return ["Test Enemy"];
		case "test_duo":
			return ["Test Enemy", "Test Enemy"];
		case "test_deadly":
			// High-attack foe for exercising the LOSE path quickly
			return ["Test Enemy"];
		default:
			show_debug_message("scr_get_encounter_enemies: unknown id '" + string(_encounter_id) + "', using test");
			return ["Test Enemy"];
	}
}

function scr_char_get_battle_sprite(_name, _is_party) {
	if (_is_party) {
		if (instance_exists(obj_party_controller)
			&& variable_struct_exists(obj_party_controller.char_sprites, _name)) {
			var _set = obj_party_controller.char_sprites[$ _name];
			if (variable_struct_exists(_set, "idle") && _set.idle != -1) return _set.idle;
		}
		var _guess = asset_get_index("spr_" + string_lower(_name) + "_stand");
		if (_guess != -1) return _guess;
		return spr_b_ERROR;
	}

	if (!variable_struct_exists(global.enemy_index, _name)) return spr_b_ERROR;
	var _idx = global.enemy_index[$ _name];
	var _edata = global.enemy_data[_idx];
	var _spr_name = "";
	if (variable_struct_exists(_edata, "enemy_sprite")) {
		_spr_name = _edata.enemy_sprite;
	} else if (variable_struct_exists(_edata, "enemy_standing_sprite")) {
		_spr_name = _edata.enemy_standing_sprite;
	}
	var _spr = asset_get_index(_spr_name);
	if (_spr < 0) return spr_b_ERROR;
	return _spr;
}

// ---------------------------------------------------------------------
// Battler construction (one schema for party + enemy)
// ---------------------------------------------------------------------

function scr_make_battler(_name, _is_party, _slot_index) {
	var _mgr = obj_battle_controller;
	var _slot = _is_party ? _mgr.party_slots[_slot_index] : _mgr.enemy_slots[_slot_index];

	var _hp_max = 1;
	var _hp_cur = 1;
	var _vp_max = 0;
	var _vp_cur = 0;
	var _atk = 1;
	var _def = 1;
	var _agi = 1;
	var _luk = 1;
	var _ele_ep = 0;
	var _ele_fp = 0;
	var _ele_wp = 0;
	var _ele_np = 0;
	var _ele_er = 0;
	var _ele_fr = 0;
	var _ele_wr = 0;
	var _ele_nr = 0;
	var _status_resist = {};
	var _strong_foe = false;
	var _creature = "human";
	var _party_ref = undefined;

	if (_is_party) {
		var _pi = isInParty(_name);
		if (_pi < 0) {
			show_debug_message("scr_make_battler: party member '" + _name + "' not found");
		} else {
			var _c = obj_party_controller._Party[_pi];
			_party_ref = _c;
			_hp_max = _c.char_hp_max;
			_hp_cur = _c.char_hp_current;
			_vp_max = _c.char_vp_max;
			_vp_cur = _c.char_vp_current;
			_atk = _c.attack;
			_def = _c.defense;
			_agi = _c.agility;
			_luk = _c.luck;
			_ele_ep = _c.ele_earth_pow;
			_ele_fp = _c.ele_fire_pow;
			_ele_wp = _c.ele_water_pow;
			_ele_np = _c.ele_wind_pow;
			_ele_er = _c.ele_earth_res;
			_ele_fr = _c.ele_fire_res;
			_ele_wr = _c.ele_water_res;
			_ele_nr = _c.ele_wind_res;
			_status_resist = is_struct(_c.status_resist) ? _c.status_resist : {};
			_creature = variable_struct_exists(_c, "creature_type") ? _c.creature_type : "human";
		}
	} else {
		if (!variable_struct_exists(global.enemy_index, _name)) {
			show_debug_message("scr_make_battler: enemy '" + _name + "' not found");
		} else {
			var _ei = global.enemy_index[$ _name];
			var _e = global.enemy_data[_ei];
			_hp_max = _e.enemy_hp;
			_hp_cur = _e.enemy_hp;
			_vp_max = _e.enemy_vp;
			_vp_cur = _e.enemy_vp;
			_atk = _e.enemy_attack;
			_def = _e.enemy_defense;
			_agi = _e.enemy_agility;
			_luk = _e.enemy_luck;
			_ele_ep = _e.enemy_ele_earth_pow;
			_ele_fp = _e.enemy_ele_fire_pow;
			_ele_wp = _e.enemy_ele_water_pow;
			_ele_np = _e.enemy_ele_wind_pow;
			_ele_er = _e.enemy_ele_earth_res;
			_ele_fr = _e.enemy_ele_fire_res;
			_ele_wr = _e.enemy_ele_water_res;
			_ele_nr = _e.enemy_ele_wind_res;
			_status_resist = variable_struct_exists(_e, "status_resist") ? _e.status_resist : {};
			_strong_foe = variable_struct_exists(_e, "strong_foe") ? _e.strong_foe : false;
			_creature = variable_struct_exists(_e, "creature_type") ? _e.creature_type : "beast";
		}
	}

	return {
		name: _name,
		is_party: _is_party,
		party_ref: _party_ref,

		floor_x: _slot.fx,
		floor_z: _slot.fz,
		screen_x: 0,
		screen_y: 0,
		depth: 0,

		hp_current: _hp_cur,
		hp_max: _hp_max,
		vp_current: _vp_cur,
		vp_max: _vp_max,

		attack_orig: _atk,
		attack_current: _atk,
		defense_orig: _def,
		defense_current: _def,
		agility_orig: _agi,
		agility_current: _agi,
		luck_orig: _luk,
		luck_current: _luk,

		ele_power_earth: _ele_ep,
		ele_power_fire: _ele_fp,
		ele_power_water: _ele_wp,
		ele_power_wind: _ele_np,
		ele_resist_earth: _ele_er,
		ele_resist_fire: _ele_fr,
		ele_resist_water: _ele_wr,
		ele_resist_wind: _ele_nr,

		status_resist: _status_resist,
		strong_foe: _strong_foe,
		creature_type: _creature,
		statuses: {},

		attack_stage: 0,
		defense_stage: 0,
		agility_stage: 0,
		luck_stage: 0,

		alive: _hp_cur > 0,
		defending: false,

		sprite: scr_char_get_battle_sprite(_name, _is_party),
		anim_state: "idle",
		image_index: 0,
		image_speed: 0.15,

		action: undefined
	};
}

function scr_battle_living(_list) {
	var _out = [];
	for (var i = 0; i < array_length(_list); i++) {
		if (_list[i].alive) array_push(_out, _list[i]);
	}
	return _out;
}

function scr_battle_first_living_index(_list) {
	for (var i = 0; i < array_length(_list); i++) {
		if (_list[i].alive) return i;
	}
	return -1;
}

function scr_battle_next_living_index(_list, _from) {
	for (var i = _from; i < array_length(_list); i++) {
		if (_list[i].alive) return i;
	}
	return -1;
}

function scr_battle_check_win() {
	return array_length(scr_battle_living(obj_battle_controller.enemy_battlers)) <= 0;
}

function scr_battle_check_lose() {
	return array_length(scr_battle_living(obj_battle_controller.party_battlers)) <= 0;
}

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

// ---------------------------------------------------------------------
// Projection / draw / anim
// ---------------------------------------------------------------------

function scr_battle_project_all() {
	var _mgr = obj_battle_controller;
	var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
	for (var _i = 0; _i < array_length(_all); _i++) {
		var _b = _all[_i];
		var _p = scr_Battle_Project(_b.floor_x, _b.floor_z);
		_b.screen_x = _p.x;
		_b.screen_y = _p.y;
		_b.depth = _p.depth;
	}
}

function scr_array_sort_depth(_arr) {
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
	}
}

function scr_battle_draw_floor() {
	var _mgr = obj_battle_controller;
	var _cx = _mgr.battle_center_x;
	var _cy = _mgr.battle_center_y;
	var _scale = _mgr.floor_scale;
	var _tilt = _mgr.floor_tilt;
	var _half_w = 220 * _scale;
	var _half_d = 140 * _scale * _tilt;

	draw_set_alpha(0.35);
	draw_set_color(make_color_rgb(40, 70, 90));
	draw_ellipse(_cx - _half_w, _cy - _half_d, _cx + _half_w, _cy + _half_d, false);
	draw_set_alpha(0.7);
	draw_set_color(make_color_rgb(90, 140, 160));
	draw_ellipse(_cx - _half_w, _cy - _half_d, _cx + _half_w, _cy + _half_d, true);
	draw_set_alpha(1);
	draw_set_color(c_white);
}

function scr_battle_draw_UI() {
	var _mgr = obj_battle_controller;
	var _gui_w = display_get_gui_width();
	var _gui_h = display_get_gui_height();

	draw_set_font(global.font);
	draw_set_halign(fa_left);
	draw_set_valign(fa_top);
	draw_set_color(c_white);

	// Enemy HP strip (left — matches enemy side)
	var _ey = 8;
	for (var j = 0; j < array_length(_mgr.enemy_battlers); j++) {
		var _e = _mgr.enemy_battlers[j];
		var _eline = _e.name + "  " + string(_e.hp_current) + "/" + string(_e.hp_max);
		if (!_e.alive) _eline += "  [DOWN]";
		draw_text(12, _ey, _eline);
		_ey += 16;
	}

	// Party HP strip (right — matches party side)
	var _py = 8;
	draw_set_halign(fa_right);
	for (var i = 0; i < array_length(_mgr.party_battlers); i++) {
		var _b = _mgr.party_battlers[i];
		var _line = _b.name + "  " + string(_b.hp_current) + "/" + string(_b.hp_max);
		if (!_b.alive) _line += "  [DOWN]";
		else if (_b.defending) _line += "  [DEF]";
		draw_text(_gui_w - 12, _py, _line);
		_py += 16;
	}
	draw_set_halign(fa_left);

	// Message bar
	draw_set_color(c_black);
	draw_set_alpha(0.65);
	draw_rectangle(0, _gui_h - 48, _gui_w, _gui_h, false);
	draw_set_alpha(1);
	draw_set_color(c_white);
	draw_text(12, _gui_h - 36, _mgr.menu_message);
	if (_mgr.message_waiting) {
		draw_set_halign(fa_right);
		draw_text(_gui_w - 12, _gui_h - 36, "[Z]");
		draw_set_halign(fa_left);
	}

	// Command menu during PLAYER_TURN (hidden while a message is waiting)
	if (_mgr.battle_state == eBattleState.PLAYER_TURN && !_mgr.message_waiting) {
		var _idx = _mgr.command_char_index;
		if (_idx >= 0 && _idx < array_length(_mgr.party_battlers)) {
			var _actor = _mgr.party_battlers[_idx];
			draw_text(12, _gui_h - 64, _actor.name + "'s turn");
		}

		if (_mgr.menu_stage == eMenuStage.ROOT) {
			var _mx = _gui_w - 140;
			var _my = _gui_h - 140;
			draw_set_color(c_black);
			draw_set_alpha(0.7);
			draw_rectangle(_mx - 8, _my - 8, _mx + 120, _my + array_length(_mgr.menu_options) * 18 + 8, false);
			draw_set_alpha(1);
			draw_set_color(c_white);
			for (var o = 0; o < array_length(_mgr.menu_options); o++) {
				var _prefix = (o == _mgr.menu_cursor) ? "> " : "  ";
				draw_text(_mx, _my + o * 18, _prefix + _mgr.menu_options[o]);
			}
		} else if (_mgr.menu_stage == eMenuStage.TARGET) {
			var _foes = scr_battle_living(_mgr.enemy_battlers);
			var _tx = 24;
			var _ty = _gui_h - 140;
			draw_set_color(c_black);
			draw_set_alpha(0.7);
			draw_rectangle(_tx - 8, _ty - 8, _tx + 160, _ty + array_length(_foes) * 18 + 8, false);
			draw_set_alpha(1);
			draw_set_color(c_white);
			draw_text(_tx, _ty - 18, "Select target");
			for (var t = 0; t < array_length(_foes); t++) {
				var _tprefix = (t == _mgr.target_cursor) ? "> " : "  ";
				draw_text(_tx, _ty + t * 18, _tprefix + _foes[t].name);
			}

			// Highlight selected foe (room coords match GUI at 960x540)
			if (array_length(_foes) > 0) {
				var _sel = _foes[clamp(_mgr.target_cursor, 0, array_length(_foes) - 1)];
				draw_set_color(c_yellow);
				draw_circle(_sel.screen_x, _sel.screen_y - 40, 8, true);
				draw_set_color(c_white);
			}
		}
	}

	if (_mgr.battle_state == eBattleState.WIN) {
		draw_set_halign(fa_center);
		draw_text(_gui_w * 0.5, _gui_h * 0.4, "Victory!");
		draw_set_halign(fa_left);
	} else if (_mgr.battle_state == eBattleState.LOSE) {
		draw_set_halign(fa_center);
		draw_text(_gui_w * 0.5, _gui_h * 0.4, "Defeat...");
		draw_set_halign(fa_left);
	}
}

// ---------------------------------------------------------------------
// Begin / enter / end / exit
// ---------------------------------------------------------------------

function battle_begin(_encounter_ID, _trigger_type) {
	if (!instance_exists(obj_battle_controller)) {
		instance_create_depth(0, 0, 0, obj_battle_controller);
	}
	if (!instance_exists(obj_party_controller) || array_length(obj_party_controller._Party) <= 0) {
		show_debug_message("battle_begin: no party — aborting");
		return;
	}

	var _mgr = obj_battle_controller;

	// Ensure combat ability registry (formula structs)
	load_ability_data();
	global.combat_abilities_loaded = true;

	global.last_room = room;
	global.player_battle = true;
	global.paused = true;
	global.game_state = gState.BATTLE;

	if (instance_exists(Player)) {
		Player.interact_locked = true;
		Player.state = pState.INTERACT;
	}

	if (instance_exists(obj_audio_controller)) {
		// Guard missing tracks (assets may not exist yet)
		var _bgm = asset_get_index("bgm_battle");
		if (_bgm != -1) obj_audio_controller.bgm_push(_bgm, 0);
		var _sting = asset_get_index("sting_battle_start");
		if (_sting != -1) obj_audio_controller.bgm_stinger(_sting);
	}

	_mgr.party_battlers = [];
	var _pcount = min(array_length(obj_party_controller._Party), PARTY_BATTLE_MAX);
	for (var _i = 0; _i < _pcount; _i++) {
		var _char = obj_party_controller._Party[_i];
		array_push(_mgr.party_battlers, scr_make_battler(_char.char_name, true, _i));
	}

	_mgr.enemy_battlers = [];
	var _enemies = scr_get_encounter_enemies(_encounter_ID);
	var _ecount = min(array_length(_enemies), array_length(_mgr.enemy_slots));
	for (var _j = 0; _j < _ecount; _j++) {
		array_push(_mgr.enemy_battlers, scr_make_battler(_enemies[_j], false, _j));
	}

	_mgr.battle_angle = 0;
	_mgr.target_angle = 0;
	_mgr.action_queue = [];
	_mgr.action_current = undefined;
	_mgr.turn_count = 0;
	_mgr.end_timer = 0;
	_mgr.enter_timer = 20;
	_mgr.menu_stage = eMenuStage.ROOT;
	_mgr.menu_cursor = 0;
	_mgr.message_waiting = false;
	_mgr.visible = true;
	_mgr.battle_state = eBattleState.ENTER;
	_mgr.last_state = eBattleState.ENTER;
	_mgr.end_timer = 0;
	_mgr.enter_timer = 0;
	write_to_battle_log("Battle start!");

	room_goto(rm_battle);
}

function scr_battle_enter() {
	var _mgr = obj_battle_controller;
	_mgr.battle_center_x = room_width * 0.5;
	_mgr.battle_center_y = room_height * 0.58;

	if (_mgr.message_waiting) {
		if (scr_battle_confirm_pressed()) {
			_mgr.message_waiting = false;
			scr_battle_start_player_turn();
		}
		return;
	}

	scr_battle_start_player_turn();
}

function scr_battle_end() {
	var _mgr = obj_battle_controller;

	// First frame: post result message and wait for Z
	if (_mgr.end_timer == 0) {
		_mgr.end_timer = 1;
		if (_mgr.battle_state == eBattleState.WIN) {
			write_to_battle_log("Victory!");
		} else {
			write_to_battle_log("Defeat...");
		}
		scr_battle_sync_party_hp();
		return;
	}

	if (_mgr.message_waiting) {
		if (scr_battle_confirm_pressed()) {
			_mgr.message_waiting = false;
			_mgr.battle_state = eBattleState.EXIT;
		}
		return;
	}

	_mgr.battle_state = eBattleState.EXIT;
}

function scr_battle_exit() {
	var _mgr = obj_battle_controller;
	scr_battle_sync_party_hp();

	global.player_battle = false;
	global.paused = false;
	if (instance_exists(Player)) {
		global.game_state = gState.OVERWORLD;
	} else {
		global.game_state = gState.TITLE;
	}
	_mgr.visible = false;
	_mgr.party_battlers = [];
	_mgr.enemy_battlers = [];
	_mgr.action_queue = [];
	_mgr.action_current = undefined;

	if (instance_exists(obj_audio_controller)) {
		obj_audio_controller.bgm_pop(30);
	}

	if (instance_exists(Player)) {
		Player.interact_locked = false;
		Player.state = pState.IDLE;
	}

	var _dest = global.last_room;
	if (_dest == -1 || _dest == rm_battle) _dest = rm_title;
	_mgr.battle_state = eBattleState.ENTER;
	room_goto(_dest);
}

// ---------------------------------------------------------------------
// Command phase
// ---------------------------------------------------------------------

function scr_battle_start_player_turn() {
	var _mgr = obj_battle_controller;
	var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
	for (var i = 0; i < array_length(_all); i++) {
		_all[i].action = undefined;
		_all[i].defending = false;
		if (_all[i].alive) _all[i].anim_state = "idle";
	}

	_mgr.command_char_index = scr_battle_first_living_index(_mgr.party_battlers);
	_mgr.menu_stage = eMenuStage.ROOT;
	_mgr.menu_cursor = 0;
	_mgr.target_cursor = 0;
	_mgr.message_waiting = false;
	_mgr.menu_message = "Choose a command";
	_mgr.battle_state = eBattleState.PLAYER_TURN;
	_mgr.last_state = eBattleState.PLAYER_TURN;
}

function scr_battle_player_turn() {
	var _mgr = obj_battle_controller;

	if (scr_battle_check_lose()) {
		_mgr.battle_state = eBattleState.LOSE;
		return;
	}
	if (scr_battle_check_win()) {
		_mgr.battle_state = eBattleState.WIN;
		return;
	}

	// Don't steal Z while a log line is waiting (shouldn't happen in command phase)
	if (_mgr.message_waiting) {
		if (scr_battle_confirm_pressed()) _mgr.message_waiting = false;
		return;
	}

	// Advance past downed allies
	_mgr.command_char_index = scr_battle_next_living_index(_mgr.party_battlers, _mgr.command_char_index);
	if (_mgr.command_char_index < 0) {
		_mgr.battle_state = eBattleState.ENEMY_TURN;
		return;
	}

	var _up = keyboard_check_pressed(vk_up);
	var _down = keyboard_check_pressed(vk_down);
	var _accept = scr_battle_confirm_pressed();
	var _back = keyboard_check_pressed(ord("X")) || keyboard_check_pressed(vk_escape);

	if (_mgr.menu_stage == eMenuStage.ROOT) {
		var _n = array_length(_mgr.menu_options);
		if (_up) _mgr.menu_cursor = (_mgr.menu_cursor + _n - 1) mod _n;
		if (_down) _mgr.menu_cursor = (_mgr.menu_cursor + 1) mod _n;

		if (_accept) {
			var _choice = _mgr.menu_options[_mgr.menu_cursor];
			if (_choice == "Attack") {
				_mgr.menu_stage = eMenuStage.TARGET;
				_mgr.target_cursor = 0;
				_mgr.menu_message = "Select a target";
			} else if (_choice == "Defend") {
				var _battler = _mgr.party_battlers[_mgr.command_char_index];
				_battler.action = { type: "defend", ability_id: "defend", targets: [_battler] };
				scr_battle_advance_command();
			}
		}
	} else if (_mgr.menu_stage == eMenuStage.TARGET) {
		var _foes = scr_battle_living(_mgr.enemy_battlers);
		if (array_length(_foes) <= 0) {
			_mgr.battle_state = eBattleState.WIN;
			return;
		}
		_mgr.target_cursor = clamp(_mgr.target_cursor, 0, array_length(_foes) - 1);
		if (_up) _mgr.target_cursor = (_mgr.target_cursor + array_length(_foes) - 1) mod array_length(_foes);
		if (_down) _mgr.target_cursor = (_mgr.target_cursor + 1) mod array_length(_foes);

		if (_back) {
			_mgr.menu_stage = eMenuStage.ROOT;
			_mgr.menu_message = "Choose a command";
		} else if (_accept) {
			var _user = _mgr.party_battlers[_mgr.command_char_index];
			_user.action = {
				type: "attack",
				ability_id: "attack",
				targets: [_foes[_mgr.target_cursor]]
			};
			scr_battle_advance_command();
		}
	}
}

function scr_battle_advance_command() {
	var _mgr = obj_battle_controller;
	var _next = scr_battle_next_living_index(_mgr.party_battlers, _mgr.command_char_index + 1);
	_mgr.menu_stage = eMenuStage.ROOT;
	_mgr.menu_cursor = 0;
	_mgr.target_cursor = 0;

	if (_next < 0) {
		_mgr.battle_state = eBattleState.ENEMY_TURN;
		_mgr.menu_message = "Enemies act...";
	} else {
		_mgr.command_char_index = _next;
		_mgr.menu_message = "Choose a command";
	}
}

// ---------------------------------------------------------------------
// Enemy AI + action queue build
// ---------------------------------------------------------------------

function scr_battle_enemy_turn() {
	var _mgr = obj_battle_controller;
	var _allies = scr_battle_living(_mgr.party_battlers);

	for (var i = 0; i < array_length(_mgr.enemy_battlers); i++) {
		var _e = _mgr.enemy_battlers[i];
		if (!_e.alive) {
			_e.action = undefined;
			continue;
		}
		if (array_length(_allies) <= 0) {
			_e.action = undefined;
			continue;
		}
		var _target = _allies[irandom(array_length(_allies) - 1)];
		_e.action = {
			type: "attack",
			ability_id: "attack",
			targets: [_target]
		};
	}

	scr_build_turn_queue();
	scr_battle_build_action_queue();
	_mgr.action_current = undefined;
	_mgr.battle_state = eBattleState.ACTION;
	_mgr.message_waiting = false;
	_mgr.menu_message = "";
}

function scr_build_turn_queue() {
	var _mgr = obj_battle_controller;
	var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
	var _n = array_length(_all);

	// Insertion sort by agility_current (highest first)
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
		if (!_b.alive) continue;
		if (_b.action == undefined) continue;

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
		phase: 0, // 0 = show message, 1 = confirmed
		started: false,
		start: function() {
			started = true;
			phase = 0;
			user.defending = true;
			user.anim_state = "idle";
			write_to_battle_log(user.name + " defends!");
		},
		tick: function() {
			if (!started) start();

			if (phase == 0) {
				if (!obj_battle_controller.message_waiting) {
					// Confirmed
					phase = 1;
					return true;
				}
				if (scr_battle_confirm_pressed()) {
					obj_battle_controller.message_waiting = false;
					phase = 1;
					return true;
				}
				return false;
			}
			return true;
		}
	};
}

function scr_battle_make_attack_tick(_user, _targets) {
	return {
		user: _user,
		targets: _targets,
		phase: 0, // 0 = announce, 1 = windup, 2 = result message, 3 = done
		started: false,
		fired: false,
		timer: 0,
		start: function() {
			started = true;
			fired = false;
			phase = 0;
			timer = 0;
			user.anim_state = "attack";
			write_to_battle_log(user.name + " attacks!");
		},
		tick: function() {
			if (!started) start();

			// Shared: wait for Z on any message phase
			if (obj_battle_controller.message_waiting) {
				if (scr_battle_confirm_pressed()) {
					obj_battle_controller.message_waiting = false;
				} else {
					return false;
				}
			}

			if (phase == 0) {
				// Attack announce confirmed — brief windup then resolve
				phase = 1;
				timer = 10;
				return false;
			}

			if (phase == 1) {
				timer--;
				if (timer > 0) return false;

				if (!fired) {
					fired = true;
					if (scr_battler_action_check(user)) {
						scr_execute_ability("attack", user, targets);
					} else {
						write_to_battle_log(user.name + " can't move!");
					}
					user.anim_state = "idle";
					phase = 2;
				}
				return false;
			}

			if (phase == 2) {
				// Result message confirmed
				return true;
			}

			return true;
		}
	};
}

function scr_battle_tick_action() {
	var _mgr = obj_battle_controller;

	if (_mgr.action_current == undefined) {
		if (array_length(_mgr.action_queue) <= 0) {
			if (scr_battle_check_win()) {
				_mgr.battle_state = eBattleState.WIN;
			} else if (scr_battle_check_lose()) {
				_mgr.battle_state = eBattleState.LOSE;
			} else {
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

	var _done = _mgr.action_current.tick();
	if (_done) {
		_mgr.action_current = undefined;

		// Early end if someone wiped mid-queue
		if (scr_battle_check_win()) {
			_mgr.action_queue = [];
			_mgr.battle_state = eBattleState.WIN;
		} else if (scr_battle_check_lose()) {
			_mgr.action_queue = [];
			_mgr.battle_state = eBattleState.LOSE;
		}
	}
}

function scr_next_turn() {
	scr_battle_start_player_turn();
}

// ---------------------------------------------------------------------
// Summon stubs (extend later without changing the main loop)
// ---------------------------------------------------------------------

function scr_battle_tick_summon() {
	var _mgr = obj_battle_controller;
	if (_mgr.summon_current_action == undefined) {
		if (array_length(_mgr.summon_queue) == 0) {
			scr_summon_end();
			return;
		}
		_mgr.summon_current_action = array_shift(_mgr.summon_queue);
		if (variable_struct_exists(_mgr.summon_current_action, "start")) {
			_mgr.summon_current_action.start();
		}
	}

	var _done = _mgr.summon_current_action.tick();
	if (_done) _mgr.summon_current_action = undefined;
}

function scr_summon_end() {
	var _mgr = obj_battle_controller;
	_mgr.summon_data_active = undefined;
	_mgr.summon_targets = [];
	if (scr_battle_check_win()) {
		_mgr.battle_state = eBattleState.WIN;
	} else if (scr_battle_check_lose()) {
		_mgr.battle_state = eBattleState.LOSE;
	} else {
		scr_next_turn();
	}
}

function scr_battler_recalc_stats(_battler) {
	_battler.attack_current = _battler.attack_orig;
	_battler.defense_current = _battler.defense_orig;
	_battler.agility_current = _battler.agility_orig;
	_battler.luck_current = _battler.luck_orig;
}

function scr_apply_element(_dmg, _element, _target) {
	// Physical and unknown elements pass through for the vertical slice.
	if (_element == "physical" || _element == "none" || _element == undefined) {
		return max(0, _dmg);
	}
	return max(0, _dmg);
}

function end_battle() {
	// Legacy entry point — route through cohesive exit.
	if (instance_exists(obj_battle_controller)) {
		obj_battle_controller.battle_state = eBattleState.EXIT;
		scr_battle_exit();
	}
}
