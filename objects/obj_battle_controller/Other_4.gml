/// Room Start — struct battlers are built in battle_begin.
if (room == rm_battle) {
	global.player_battle = true;
	visible = true;
	battle_center_x = room_width * 0.5;
	battle_center_y = room_height * 0.58;
} else if (global.player_battle && room != rm_battle) {
	global.player_battle = false;
	visible = false;
}
