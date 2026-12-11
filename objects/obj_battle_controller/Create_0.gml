/// obj_battle_controller Create
/// Persistent owner of the cohesive battle state machine.

persistent = true;
visible = false;

global.player_battle = false;
global.battle_bg = spr_battlebg_test;
global.enemy_buffer = [];
global.protag_buffer = [];
global.battle_log_buffer = [];
global.battle_log = [];

// Legacy buffers (kept empty; struct battlers own combat state)
enemy_actor_buffer = [];
protag_actor_buffer = [];

x_viewport = 0;
y_viewport = 0;

// Floor transform (world units → screen)
battle_angle = 0;
target_angle = 0;
floor_tilt = 0.55;
floor_scale = 1.0;
battle_center_x = 480;
battle_center_y = 310;

rotating = false;
rotate_duration = 45;
rotate_timer = 0;
rotate_from = 0;

enum eBattleState {
	ENTER,
	PLAYER_TURN,
	ENEMY_TURN,
	ACTION,
	ANIMATION,
	SUMMON,
	ROTATE,
	WIN,
	LOSE,
	EXIT
}
battle_state = eBattleState.ENTER;
last_state = undefined;
action_queue = [];
action_current = undefined;

enum eMenuStage {
	ROOT,
	SUB,
	TARGET
}
menu_stage = eMenuStage.ROOT;
menu_cursor = 0;
menu_options = ["Attack", "Defend"];
menu_message = "";
message_waiting = false; // battle log lines wait for Z before continuing
command_char_index = 0;
target_cursor = 0;

party_battlers = [];
enemy_battlers = [];

turn_count = 0;
turn_queue = [];
active_battler = undefined;

end_timer = 0;
enter_timer = 0;

// Party on the right (face left), enemies on the left (face right)
party_slots = [
	{ fx:  120, fz:  0  },
	{ fx:  120, fz:  40 },
	{ fx:  160, fz:  20 },
	{ fx:  160, fz: -20 }
];
enemy_slots = [
	{ fx: -120, fz:  0 },
	{ fx: -120, fz:  40 },
	{ fx: -160, fz:  20 },
	{ fx: -160, fz: -20 }
];

summon_current_action = undefined;
summon_data_active = undefined;
summon_targets = [];
summon_queue = [];

// Combat ability registry (formula-bearing structs)
if (!variable_global_exists("combat_abilities_loaded") || !global.combat_abilities_loaded) {
	load_ability_data();
	global.combat_abilities_loaded = true;
}

function scr_battle_rotate_to(_angle, _duration) {
	if (rotating) return;
	rotate_from = battle_angle;
	target_angle = _angle;
	rotate_duration = _duration ?? 45;
	rotate_timer = 0;
	rotating = true;
	last_state = battle_state;
	battle_state = eBattleState.ROTATE;
}

function scr_battle_rotate_delta(_delta, _duration) {
	scr_battle_rotate_to(battle_angle + _delta, _duration);
}

function scr_battle_tick_rotation() {
	rotate_timer++;
	var _t = rotate_timer / rotate_duration;
	var _ease = _t < 0.5
		? 4 * _t * _t * _t
		: 1 - power(-2 * _t + 2, 3) / 2;
	battle_angle = lerp(rotate_from, target_angle, _ease);
	if (rotate_timer >= rotate_duration) {
		battle_angle = target_angle;
		rotating = false;
		battle_state = last_state;
	}
}
