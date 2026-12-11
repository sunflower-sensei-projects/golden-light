/// Draw GUI — battle HUD uses the same sprite font as the rest of the game UI.
if (!global.player_battle) exit;
if (room != rm_battle) exit;

scr_battle_draw_UI();
