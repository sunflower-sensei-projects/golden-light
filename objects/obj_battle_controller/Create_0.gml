/// obj_battle_controller Create
/// Persistent owner of the 2.5D battle system.

persistent = true;
visible = false;
depth = 100; // Draw 3D stage behind 2D VFX & damage numbers (depth -200)

global.player_battle = false;
global.battle_bg = spr_battlebg_test;
global.enemy_buffer = [];
global.protag_buffer = [];
global.battle_log_buffer = [];
global.battle_log = [];

// Initialize 2.5D orbital camera & vertex buffer handles
scr_battle_cam_init();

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
last_state   = undefined;
action_queue   = [];
action_current = undefined;

enum eMenuStage {
    ROOT,
    SUB,
    TARGET
}
menu_stage         = eMenuStage.ROOT;
menu_cursor        = 0;
menu_options       = ["Attack", "Defend"];
menu_message       = "";
message_waiting    = false;
command_char_index = 0;
target_cursor      = 0;

party_battlers = [];
enemy_battlers = [];

turn_count     = 0;
turn_queue     = [];
active_battler = undefined;

end_timer   = 0;
enter_timer = 0;

summon_current_action = undefined;
summon_data_active    = undefined;
summon_targets        = [];
summon_queue          = [];

if (!variable_global_exists("combat_abilities_loaded") || !global.combat_abilities_loaded) {
    load_ability_data();
    global.combat_abilities_loaded = true;
}