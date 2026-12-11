function scr_Battle_Project(_fx, _fz, _fy_height) {
    var _z = _fy_height ?? 0;
    return scr_battle_world_to_screen(_fx, _fz, _z);
}