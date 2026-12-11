if (!global.player_battle) exit;
if (room != rm_battle) exit;

scr_battle_draw_floor();

var _all = array_concat(party_battlers, enemy_battlers);
var _sorted = array_create(array_length(_all));
array_copy(_sorted, 0, _all, 0, array_length(_all));
scr_array_sort_depth(_sorted);

for (var _i = 0; _i < array_length(_sorted); _i++) {
	var _b = _sorted[_i];
	if (!_b.alive) continue;
	var _spr = _b.sprite;
	if (_spr == -1 || _spr == undefined) _spr = spr_b_ERROR;
	// Party on right faces left (-); enemies on left face right (+)
	draw_sprite_ext(
		_spr,
		_b.image_index,
		_b.screen_x,
		_b.screen_y,
		_b.is_party ? -2 : 2,
		2, 0,
		c_white, 1
	);
}
