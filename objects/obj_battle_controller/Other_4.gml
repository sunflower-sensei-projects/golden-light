/// Room Start — lock 960x540 battle viewport cleanly
if (room == rm_battle) {
    global.player_battle = true;
    visible = true;

    view_enabled = true;
    view_visible[0] = true;
    camera_set_view_size(view_camera[0], battle_view_w, battle_view_h);
    camera_set_view_pos(view_camera[0], 0, 0);

    scr_battle_stage_ensure_buffers();
    scr_battle_cam_update();
    scr_battle_project_all();
} else if (global.player_battle && room != rm_battle) {
    global.player_battle = false;
    visible = false;
}