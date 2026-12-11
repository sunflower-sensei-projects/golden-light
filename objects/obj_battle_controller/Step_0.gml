if (!global.player_battle) exit;
if (room != rm_battle) exit;

if (hitstop_timer > 0) {
    hitstop_timer--;
    scr_battle_cam_update();
    scr_battle_project_all();
    exit;
}

switch (battle_state) {
    case eBattleState.ENTER:
        scr_battle_enter();
        break;
    case eBattleState.PLAYER_TURN:
        scr_battle_player_turn();
        break;
    case eBattleState.ENEMY_TURN:
        scr_battle_enemy_turn();
        break;
    case eBattleState.ACTION:
    case eBattleState.ANIMATION:
        scr_battle_tick_action();
        break;
    case eBattleState.SUMMON:
        scr_battle_tick_summon();
        break;
    case eBattleState.WIN:
    case eBattleState.LOSE:
        scr_battle_end();
        break;
    case eBattleState.EXIT:
        scr_battle_exit();
        break;
}

scr_battle_cam_update();
scr_battle_project_all();
scr_battle_tick_battler_anims();