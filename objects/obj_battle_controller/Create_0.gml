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
    PARTY_ROOT,
    CHAR_ROOT,
    SUB,
    TARGET
}
menu_stage         = eMenuStage.PARTY_ROOT;
party_root_cursor  = 0;
menu_cursor        = 0;
menu_options       = ["Attack", "Sorcery", "Faefolk", "Summon", "Items", "Defend"];
menu_message       = "";
message_waiting    = false;
command_char_index = 0;

// Submenu & multi-target state
sub_mode          = "";
sub_list          = [];
sub_cursor        = 0;
pending_action    = undefined;
target_cursor     = 0;
target_side       = "enemy";
target_range      = 1;
target_no_falloff = false;

party_battlers = [];
enemy_battlers = [];

turn_count     = 0;
turn_queue     = [];
active_battler = undefined;

end_timer   = 0;
enter_timer = 0;
hitstop_timer = 0;

summon_current_action = undefined;
summon_data_active    = undefined;
summon_targets        = [];
summon_queue          = [];

if (!variable_global_exists("party_gold")) global.party_gold = 0;

summon_visual    = undefined; // Active sky-takeover overlay struct during Summon
victory_summary  = undefined; // Populated on WIN: { exp, gp, total_gp, level_ups: [] }
standby_reserved = { earth: 0, fire: 0, water: 0, wind: 0 };

if (!variable_global_exists("combat_abilities_loaded") || !global.combat_abilities_loaded) {
    load_ability_data();
    global.combat_abilities_loaded = true;
}