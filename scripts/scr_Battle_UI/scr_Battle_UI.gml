/// scr_Battle_UI
/// Golden Sun-inspired Battle HUD, Icon Command Bar, Submenus & 3D-Projected AoE Targeting.

// =====================================================================
// 1. UI STYLE HELPERS (Panels, Shadow Text, Element Colors)
// =====================================================================

function scr_battle_ui_font() {
    if (variable_global_exists("sprite_font") && font_exists(global.sprite_font)) {
        draw_set_font(global.sprite_font);
    } else if (font_exists(fnt_menu_font)) {
        draw_set_font(fnt_menu_font);
    } else if (variable_global_exists("font") && font_exists(global.font)) {
        draw_set_font(global.font);
    }
}

function scr_battle_ui_element_color(_elem) {
    switch (string_lower(string(_elem))) {
        case "earth": return make_color_rgb(232, 186, 78);
        case "fire":  return make_color_rgb(245, 98, 66);
        case "water": return make_color_rgb(82, 178, 250);
        case "wind":  return make_color_rgb(98, 224, 152);
        case "holy":  return make_color_rgb(255, 245, 190);
        case "dark":  return make_color_rgb(176, 112, 232);
        default:      return c_ltgray;
    }
}

function scr_battle_ui_draw_panel(_x1, _y1, _x2, _y2, _border_col, _alpha) {
    _border_col = _border_col ?? make_color_rgb(220, 188, 106);
    _alpha      = _alpha ?? 0.90;

    var _bg_top = make_color_rgb(18, 30, 64);
    var _bg_bot = make_color_rgb(10, 18, 40);

    // Soft drop shadow
    draw_set_alpha(0.45);
    draw_set_color(c_black);
    draw_rectangle(_x1 + 3, _y1 + 3, _x2 + 3, _y2 + 3, false);

    // Main navy gradient fill
    draw_set_alpha(_alpha);
    draw_rectangle_color(_x1, _y1, _x2, _y2, _bg_top, _bg_top, _bg_bot, _bg_bot, false);

    // Outer dark rim + crisp gold frame
    draw_set_alpha(1);
    draw_set_color(make_color_rgb(12, 14, 24));
    draw_rectangle(_x1 - 1, _y1 - 1, _x2 + 1, _y2 + 1, true);

    draw_set_color(_border_col);
    draw_rectangle(_x1, _y1, _x2, _y2, true);
    draw_rectangle(_x1 + 1, _y1 + 1, _x2 - 1, _y2 - 1, true);

    // Subtle inner highlight line
    draw_set_alpha(0.28);
    draw_set_color(c_white);
    draw_line(_x1 + 3, _y1 + 2, _x2 - 3, _y1 + 2);

    draw_set_alpha(1);
    draw_set_color(c_white);
}

function scr_battle_ui_text(_x, _y, _str, _col) {
    _col = _col ?? c_white;
    draw_set_color(c_black);
    draw_text(_x + 1, _y + 1, _str);
    draw_set_color(_col);
    draw_text(_x, _y, _str);
    draw_set_color(c_white);
}

function scr_battle_ui_bar(_x, _y, _w, _h, _ratio, _fill_col) {
    _ratio = clamp(_ratio, 0, 1);
    draw_set_color(make_color_rgb(8, 12, 26));
    draw_rectangle(_x - 1, _y - 1, _x + _w + 1, _y + _h + 1, false);
    draw_set_color(make_color_rgb(36, 44, 68));
    draw_rectangle(_x, _y, _x + _w, _y + _h, false);
    if (_ratio > 0) {
        var _fw = max(1, floor(_w * _ratio));
        draw_set_color(_fill_col);
        draw_rectangle(_x, _y, _x + _fw, _y + _h, false);
        // Gloss top pixel
        draw_set_alpha(0.35);
        draw_set_color(c_white);
        draw_line(_x, _y, _x + _fw, _y);
        draw_set_alpha(1);
    }
    draw_set_color(c_white);
}
function scr_battle_ui_draw_standby_pool(_mgr) {
    var _p = scr_battle_count_standby(false);
    if (_p.earth + _p.fire + _p.water + _p.wind <= 0) return;

    scr_battle_ui_draw_panel(12, 10, 232, 42, make_color_rgb(230, 198, 114), 0.88);
    scr_battle_ui_text(20, 18, "STBY:", c_yellow);

    var _elems = [
        { k: "E",  v: _p.earth, c: scr_battle_ui_element_color("earth") },
        { k: "F",  v: _p.fire,  c: scr_battle_ui_element_color("fire")  },
        { k: "Wa", v: _p.water, c: scr_battle_ui_element_color("water") },
        { k: "Wi", v: _p.wind,  c: scr_battle_ui_element_color("wind")  }
    ];
    for (var i = 0; i < 4; i++) {
        var _ex = 68 + i * 40;
        scr_battle_ui_text(_ex, 18, _elems[i].k + ":" + string(_elems[i].v), (_elems[i].v > 0) ? _elems[i].c : c_gray);
    }
}

function scr_battle_ui_draw_summon_overlay(_mgr, _gui_w, _gui_h) {
    var _sv = _mgr.summon_visual;
    if (_sv == undefined) return;

    var _u   = clamp(_sv.t / max(1, _sv.dur), 0, 1);
    var _col = scr_battle_ui_element_color(_sv.element);
    var _cx  = _gui_w * 0.5;
    var _cy  = _gui_h * 0.44;
    var _a   = sin(clamp(_u, 0, 1) * pi);

    // Expanding elemental magic circles
    gpu_set_blendmode(bm_add);
    draw_set_alpha(_a * 0.55);
    draw_set_color(_col);
    draw_circle(_cx, _cy, 45 + _u * 130, true);
    draw_circle(_cx, _cy, 25 + _u * 95,  true);
    draw_set_alpha(_a * 0.22);
    draw_circle(_cx, _cy, 35 + _u * 80,  false);
    gpu_set_blendmode(bm_normal);

    // Summon artwork (or glowing crest fallback)
    draw_set_alpha(min(1, _a * 1.4));
    if (sprite_exists(_sv.sprite)) {
        var _scl = 1.6 + _u * 0.5;
        draw_sprite_ext(_sv.sprite, 0, _cx, _cy, _scl, _scl, 0, c_white, min(1, _a * 1.4));
    } else {
        draw_set_color(_col);
        draw_circle(_cx, _cy, 46, false);
        draw_set_color(c_white);
        draw_circle(_cx, _cy, 38, true);
    }
    draw_set_alpha(1);

    // Golden title plate
    var _pw = 340;
    scr_battle_ui_draw_panel(_cx - _pw * 0.5, _gui_h - 110, _cx + _pw * 0.5, _gui_h - 52, c_yellow, 0.94);
    draw_set_halign(fa_center);
    scr_battle_ui_text(_cx, _gui_h - 100, string_upper(_sv.name), c_yellow);
    scr_battle_ui_text(_cx, _gui_h - 76,  _sv.desc, c_white);
    draw_set_halign(fa_left);
}

// =====================================================================
// 2. RANGE-AWARE TARGET RESOLUTION (1 / 3 / 5 / 7 / ALL)
// =====================================================================

function scr_battle_get_range_targets(_living_list, _primary_idx, _range) {
    var _out = [];
    var _n = array_length(_living_list);
    if (_n <= 0) return _out;

    if (is_string(_range)) {
        var _rlow = string_lower(_range);
        if (_rlow == "all" || _rlow == "party" || _rlow == "all foes" || _rlow == "allallies" || _rlow == "allenemies") {
            for (var i = 0; i < _n; i++) {
                array_push(_out, { battler: _living_list[i], dist: 0 });
            }
            return _out;
        }
        _range = real(string_digits(_range));
        if (_range <= 0) _range = 1;
    }

    _primary_idx = clamp(_primary_idx, 0, _n - 1);
    array_push(_out, { battler: _living_list[_primary_idx], dist: 0 });

    var _half = floor((max(1, _range) - 1) / 2);
    for (var _d = 1; _d <= _half; _d++) {
        if (_primary_idx - _d >= 0) array_push(_out, { battler: _living_list[_primary_idx - _d], dist: _d });
        if (_primary_idx + _d < _n) array_push(_out, { battler: _living_list[_primary_idx + _d], dist: _d });
    }
    return _out;
}

// =====================================================================
// 3. TOP-RIGHT 4-CARD PARTY HUD
// =====================================================================

function scr_battle_ui_draw_party_cards(_mgr, _gui_w) {
    var _count = array_length(_mgr.party_battlers);
    if (_count <= 0) return;

    var _card_w = 136;
    var _card_h = 62;
    var _gap    = 6;
    var _total  = _count * _card_w + (_count - 1) * _gap;
    var _start_x = _gui_w - 12 - _total;
    var _base_y  = 10;

    for (var i = 0; i < _count; i++) {
        var _b = _mgr.party_battlers[i];
        var _is_active = (_mgr.battle_state == eBattleState.PLAYER_TURN
            && _mgr.menu_stage != eMenuStage.PARTY_ROOT
            && i == _mgr.command_char_index);

        var _cx = _start_x + i * (_card_w + _gap);
        var _cy = _base_y + (_is_active ? 8 : 0);
        var _border = _is_active
            ? make_color_rgb(255, 224, 102)
            : (_b.alive ? make_color_rgb(168, 154, 112) : make_color_rgb(130, 64, 64));

        scr_battle_ui_draw_panel(_cx, _cy, _cx + _card_w, _cy + _card_h, _border, _is_active ? 0.96 : 0.86);

        // Name + state tag
        var _name_col = !_b.alive ? make_color_rgb(230, 90, 90) : (_is_active ? c_yellow : c_white);
        draw_set_halign(fa_left);
        scr_battle_ui_text(_cx + 7, _cy + 5, _b.name, _name_col);

        if (!_b.alive || _b.defending || _b.action != undefined) {
            draw_set_halign(fa_right);
            var _tag = !_b.alive ? "DOWN" : (_b.defending ? "DEF" : "RDY");
            var _tcol = !_b.alive ? c_red : (_b.defending ? c_aqua : make_color_rgb(140, 235, 160));
            scr_battle_ui_text(_cx + _card_w - 6, _cy + 5, _tag, _tcol);
            draw_set_halign(fa_left);
        }

        // HP Bar
        var _hp_ratio = (_b.hp_max > 0) ? (_b.hp_current / _b.hp_max) : 0;
        var _hp_col = (_hp_ratio > 0.5)
            ? make_color_rgb(76, 214, 108)
            : ((_hp_ratio > 0.25) ? make_color_rgb(245, 200, 68) : make_color_rgb(235, 76, 76));

        scr_battle_ui_text(_cx + 7, _cy + 20, "HP", make_color_rgb(180, 210, 240));
        draw_set_halign(fa_right);
        scr_battle_ui_text(_cx + _card_w - 6, _cy + 20, string(_b.hp_current) + "/" + string(_b.hp_max), c_white);
        draw_set_halign(fa_left);
        scr_battle_ui_bar(_cx + 7, _cy + 32, _card_w - 14, 4, _hp_ratio, _hp_col);

        // VP Bar
        var _vp_ratio = (_b.vp_max > 0) ? (_b.vp_current / _b.vp_max) : 0;
        scr_battle_ui_text(_cx + 7, _cy + 39, "VP", make_color_rgb(150, 215, 255));
        draw_set_halign(fa_right);
        scr_battle_ui_text(_cx + _card_w - 6, _cy + 39, string(_b.vp_current) + "/" + string(_b.vp_max), c_white);
        draw_set_halign(fa_left);
        scr_battle_ui_bar(_cx + 7, _cy + 51, _card_w - 14, 4, _vp_ratio, make_color_rgb(74, 174, 248));

        // Faefolk pips tucked in the top-right corner of the card if present
        if (variable_struct_exists(_b, "faefolk") && array_length(_b.faefolk) > 0) {
            var _fx = _cx + 7;
            var _fy = _cy + _card_h - 4;
            for (var _f = 0; _f < min(array_length(_b.faefolk), 8); _f++) {
                var _fae = _b.faefolk[_f];
                var _fcol = scr_battle_ui_element_color(_fae.element);
                draw_set_color(_fcol);
                draw_circle(_fx + _f * 9, _fy, 3, (_fae.state != "set"));
            }
            draw_set_color(c_white);
        }
    }
}

// =====================================================================
// 4. BOTTOM-RIGHT GOLDEN SUN ICON COMMAND BAR
// =====================================================================

function scr_battle_ui_draw_icon_bar(_mgr, _gui_w, _gui_h) {
    var _is_party_root = (_mgr.menu_stage == eMenuStage.PARTY_ROOT);
    var _items = _is_party_root
        ? [
            { label: "Fight",  spr: "spr_option_fight",    col: make_color_rgb(235, 110, 75) },
            { label: "Switch", spr: "spr_option_switch",   col: make_color_rgb(110, 200, 235) },
            { label: "Flee",   spr: "spr_option_flee",     col: make_color_rgb(160, 220, 120) },
            { label: "Status", spr: "spr_option_settings", col: make_color_rgb(220, 195, 110) }
          ]
        : [
            { label: "Attack",  spr: "spr_option_attack",   col: make_color_rgb(235, 100, 80) },
            { label: "Sorcery", spr: "spr_option_psynergy", col: make_color_rgb(120, 185, 255) },
            { label: "Faefolk", spr: "spr_option_djinni",   col: make_color_rgb(245, 205, 88) },
            { label: "Summon",  spr: "spr_option_summon",   col: make_color_rgb(215, 125, 255) },
            { label: "Items",   spr: "spr_option_items",    col: make_color_rgb(110, 225, 150) },
            { label: "Defend",  spr: "spr_option_defend",   col: make_color_rgb(175, 195, 220) }
          ];

    var _cur  = _is_party_root ? _mgr.party_root_cursor : _mgr.menu_cursor;
    var _n    = array_length(_items);
    var _step = 48;
    var _box_w = 138;
    var _box_h = 34;

    // Label plate anchored bottom-right; icon row extends to its left (classic Golden Sun!)
    var _plate_x2 = _gui_w - 16;
    var _plate_x1 = _plate_x2 - _box_w;
    var _plate_y2 = _gui_h - 46;
    var _plate_y1 = _plate_y2 - _box_h;

    var _icons_right = _plate_x1 - 24;
    var _icon_y      = (_plate_y1 + _plate_y2) * 0.5;

    // Draw label plate
    scr_battle_ui_draw_panel(_plate_x1, _plate_y1, _plate_x2, _plate_y2, make_color_rgb(240, 208, 118), 0.94);

    // Header tag above label plate showing whose turn it is
    var _hdr = _is_party_root ? "Party Command" : _mgr.party_battlers[_mgr.command_char_index].name;
    scr_battle_ui_text(_plate_x1 + 10, _plate_y1 - 15, _hdr, c_yellow);

    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    scr_battle_ui_text((_plate_x1 + _plate_x2) * 0.5, (_plate_y1 + _plate_y2) * 0.5, _items[_cur].label, c_white);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);

    // Pass 1: Draw unselected icons, then Pass 2: Draw selected icon on top (popped + bouncing)
    for (var _pass = 0; _pass < 2; _pass++) {
        for (var i = 0; i < _n; i++) {
            var _sel = (i == _cur);
            if ((_pass == 0 && _sel) || (_pass == 1 && !_sel)) continue;

            var _ix  = _icons_right - (_n - 1 - i) * _step;
            var _bob = _sel ? sin(current_time * 0.012) * 3.5 : 0;
            var _iy  = _icon_y - (_sel ? 6 : 0) + _bob;
            var _scl = _sel ? 1.45 : 1.0;

            // Golden aura glow under selected icon
            if (_sel) {
                draw_set_alpha(0.38);
                draw_set_color(c_yellow);
                draw_circle(_ix, _iy, 21, false);
                draw_set_alpha(1);
                draw_set_color(c_white);
            }

            var _sidx = asset_get_index(_items[i].spr);
            if (sprite_exists(_sidx)) {
                var _sw = sprite_get_width(_sidx);
                var _sh = sprite_get_height(_sidx);
                var _xo = sprite_get_xoffset(_sidx);
                var _yo = sprite_get_yoffset(_sidx);
                // Center regardless of sprite origin
                var _dx = _ix + (_xo - _sw * 0.5) * _scl;
                var _dy = _iy + (_yo - _sh * 0.5) * _scl;
                draw_sprite_ext(_sidx, 0, _dx, _dy, _scl, _scl, 0, _sel ? c_white : make_color_rgb(195, 200, 215), 1);
            } else {
                // Clean vector badge fallback if sprite asset isn't found
                var _r = 14 * _scl;
                scr_battle_ui_draw_panel(_ix - _r, _iy - _r, _ix + _r, _iy + _r, _sel ? c_yellow : _items[i].col, 0.95);
                draw_set_halign(fa_center);
                draw_set_valign(fa_middle);
                scr_battle_ui_text(_ix, _iy, string_copy(_items[i].label, 1, 1), c_white);
                draw_set_halign(fa_left);
                draw_set_valign(fa_top);
            }
        }
    }
}

// =====================================================================
// 5. SORCERY / ITEMS / FAEFOLK SUBMENU PANEL
// =====================================================================

function scr_battle_ui_draw_submenu(_mgr, _gui_w, _gui_h) {
    var _list = _mgr.sub_list;
    var _n    = array_length(_list);
    var _actor = _mgr.party_battlers[_mgr.command_char_index];

    var _pw = 440;
    var _ph = 148;
    var _x2 = _gui_w - 16;
    var _x1 = _x2 - _pw;
    var _y2 = _gui_h - 46;
    var _y1 = _y2 - _ph;

    scr_battle_ui_draw_panel(_x1, _y1, _x2, _y2, make_color_rgb(235, 202, 114), 0.95);

    // Header
    var _title = _actor.name + " - " + string_upper(string_copy(_mgr.sub_mode, 1, 1)) + string_copy(_mgr.sub_mode, 2, 20);
    scr_battle_ui_text(_x1 + 12, _y1 + 8, _title, c_yellow);
    draw_set_halign(fa_right);
    scr_battle_ui_text(_x2 - 12, _y1 + 8, "VP " + string(_actor.vp_current) + "/" + string(_actor.vp_max), make_color_rgb(130, 210, 255));
    draw_set_halign(fa_left);

    draw_set_color(make_color_rgb(90, 115, 165));
    draw_line(_x1 + 10, _y1 + 24, _x2 - 10, _y1 + 24);
    draw_set_color(c_white);

    if (_n <= 0) {
        scr_battle_ui_text(_x1 + 16, _y1 + 42, "None available.", c_ltgray);
        return;
    }

    // 2-column grid (up to 8 visible entries)
    var _cols   = 2;
    var _col_w  = (_pw - 24) / _cols;
    var _row_h  = 22;
    var _grid_y = _y1 + 32;

    for (var i = 0; i < min(_n, 8); i++) {
        var _entry = _list[i];
        var _sel   = (i == _mgr.sub_cursor);
        var _col_i = i mod _cols;
        var _row_i = floor(i / _cols);
        var _ex    = _x1 + 14 + _col_i * _col_w;
        var _ey    = _grid_y + _row_i * _row_h;

        if (_sel) {
            draw_set_alpha(0.32);
            draw_set_color(make_color_rgb(255, 215, 95));
            draw_rectangle(_ex - 4, _ey - 2, _ex + _col_w - 10, _ey + 16, false);
            draw_set_alpha(1);
        }

        // Element dot
        if (variable_struct_exists(_entry, "element") && _entry.element != "") {
            draw_set_color(scr_battle_ui_element_color(_entry.element));
            draw_circle(_ex + 4, _ey + 6, 4, false);
            draw_set_color(c_white);
        }

        var _can = _entry.usable;
        var _tcol = !_can ? c_gray : (_sel ? c_yellow : c_white);
        scr_battle_ui_text(_ex + 13, _ey, _entry.label, _tcol);

        draw_set_halign(fa_right);
        scr_battle_ui_text(_ex + _col_w - 14, _ey, _entry.cost_text, _can ? make_color_rgb(140, 215, 255) : c_gray);
        draw_set_halign(fa_left);
    }

    // Footer tooltip for highlighted entry
    var _cur = _list[clamp(_mgr.sub_cursor, 0, _n - 1)];
    draw_set_color(make_color_rgb(90, 115, 165));
    draw_line(_x1 + 10, _y2 - 26, _x2 - 10, _y2 - 26);
    scr_battle_ui_text(_x1 + 12, _y2 - 20, _cur.desc, make_color_rgb(225, 232, 248));
}

// =====================================================================
// 6. 3D-PROJECTED MULTI-TARGET AoE ARROWS
// =====================================================================

function scr_battle_ui_draw_targeting(_mgr, _gui_w, _gui_h) {
    var _gx = _gui_w / _mgr.battle_view_w;
    var _gy = _gui_h / _mgr.battle_view_h;

    var _pool = (_mgr.target_side == "ally")
        ? scr_battle_living(_mgr.party_battlers)
        : scr_battle_living(_mgr.enemy_battlers);
    if (array_length(_pool) <= 0) return;

    var _hits = scr_battle_get_range_targets(_pool, _mgr.target_cursor, _mgr.target_range);
    var _bob  = sin(current_time * 0.015) * 5;

    for (var i = 0; i < array_length(_hits); i++) {
        var _h = _hits[i];
        var _b = _h.battler;
        var _is_primary = (_h.dist == 0);

        var _tx = _b.head_screen_x * _gx;
        var _ty = _b.head_screen_y * _gy + _bob;

        var _arrow_col = _is_primary ? c_yellow : make_color_rgb(255, 155, 65);
        var _aw = _is_primary ? 9 : 6;
        var _ah = _is_primary ? 13 : 9;

        // Outline + bouncing arrow locked directly to 3D actor head
        draw_set_color(c_black);
        draw_triangle(_tx, _ty + 2, _tx - _aw - 1, _ty - _ah - 1, _tx + _aw + 1, _ty - _ah - 1, false);
        draw_set_color(_arrow_col);
        draw_triangle(_tx, _ty, _tx - _aw, _ty - _ah, _tx + _aw, _ty - _ah, false);

        // Falloff / Name badge above target
        draw_set_halign(fa_center);
        if (_is_primary) {
            var _lbl = _b.name;
            if (!_b.is_party) _lbl += " (" + string(_b.hp_current) + "/" + string(_b.hp_max) + ")";
            var _lw = max(72, string_width(_lbl) + 16);
            scr_battle_ui_draw_panel(_tx - _lw * 0.5, _ty - 38, _tx + _lw * 0.5, _ty - 18, c_yellow, 0.90);
            scr_battle_ui_text(_tx, _ty - 34, _lbl, c_white);
        } else {
            var _pct = _mgr.target_no_falloff ? 100 : max(25, 100 - _h.dist * 25);
            scr_battle_ui_text(_tx, _ty - 24, string(_pct) + "%", _arrow_col);
        }
        draw_set_halign(fa_left);
    }
    draw_set_color(c_white);
}

// =====================================================================
// 7. MASTER BATTLE GUI ENTRY POINT
// =====================================================================

function scr_battle_ui_draw() {
    var _mgr   = obj_battle_controller;
    var _gui_w = display_get_gui_width();
    var _gui_h = display_get_gui_height();
    var _gx    = _gui_w / _mgr.battle_view_w;
    var _gy    = _gui_h / _mgr.battle_view_h;

    scr_battle_ui_font();
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);

    // 1. Top-Right 4-Card Party HUD
    scr_battle_ui_draw_party_cards(_mgr, _gui_w);
	scr_battle_ui_draw_standby_pool(_mgr);

    // 2. Top-Center Action Banner (clean & unobtrusive during combat actions)
    if (_mgr.battle_state == eBattleState.ACTION || _mgr.battle_state == eBattleState.ENTER) {
        if (_mgr.menu_message != "") {
            var _bw = max(240, string_width(_mgr.menu_message) + 36);
            var _bx1 = (_gui_w - _bw) * 0.5;
            var _by1 = 84;
            scr_battle_ui_draw_panel(_bx1, _by1, _bx1 + _bw, _by1 + 28, make_color_rgb(228, 196, 114), 0.88);
            draw_set_halign(fa_center);
            scr_battle_ui_text(_gui_w * 0.5, _by1 + 7, _mgr.menu_message, c_white);
            draw_set_halign(fa_left);
        }
    }

    // 3. Player Turn UI (Active Hero Pointer, Icon Bar, Submenu, or 3D Target Arrows)
    if (_mgr.battle_state == eBattleState.PLAYER_TURN) {
        if (_mgr.menu_stage != eMenuStage.PARTY_ROOT
            && _mgr.command_char_index >= 0
            && _mgr.command_char_index < array_length(_mgr.party_battlers)) {
            var _act = _mgr.party_battlers[_mgr.command_char_index];
            var _abob = sin(current_time * 0.01) * 4;
            var _ax = _act.head_screen_x * _gx;
            var _ay = _act.head_screen_y * _gy + _abob;
            draw_set_color(c_black);
            draw_triangle(_ax, _ay + 2, _ax - 7, _ay - 10, _ax + 7, _ay - 10, false);
            draw_set_color(c_aqua);
            draw_triangle(_ax, _ay, _ax - 6, _ay - 9, _ax + 6, _ay - 9, false);
            draw_set_color(c_white);
        }

        if (_mgr.menu_stage == eMenuStage.PARTY_ROOT || _mgr.menu_stage == eMenuStage.CHAR_ROOT) {
            scr_battle_ui_draw_icon_bar(_mgr, _gui_w, _gui_h);
        } else if (_mgr.menu_stage == eMenuStage.SUB) {
            scr_battle_ui_draw_submenu(_mgr, _gui_w, _gui_h);
        } else if (_mgr.menu_stage == eMenuStage.TARGET) {
            scr_battle_ui_draw_targeting(_mgr, _gui_w, _gui_h);
        }

        // Sleek bottom hint / status strip during command input
        scr_battle_ui_draw_panel(10, _gui_h - 34, _gui_w - 10, _gui_h - 6, make_color_rgb(130, 145, 185), 0.85);
        scr_battle_ui_text(22, _gui_h - 26, _mgr.menu_message, c_white);
        draw_set_halign(fa_right);
        scr_battle_ui_text(_gui_w - 22, _gui_h - 26, "[Z] OK  [X] Back  [F1-F4] Cam", make_color_rgb(175, 190, 220));
        draw_set_halign(fa_left);
    }
	
	scr_battle_ui_draw_summon_overlay(_mgr, _gui_w, _gui_h);

    // 4. Victory / Defeat Center Banner
    if (_mgr.battle_state == eBattleState.WIN && _mgr.victory_summary != undefined) {
	    var _vs   = _mgr.victory_summary;
	    var _lcnt = array_length(_vs.level_ups);
	    var _bw   = 470;
	    var _bh   = 112 + _lcnt * 22;
	    var _vx1  = (_gui_w - _bw) * 0.5;
	    var _vy1  = (_gui_h - _bh) * 0.44;

	    scr_battle_ui_draw_panel(_vx1, _vy1, _vx1 + _bw, _vy1 + _bh, c_yellow, 0.95);
	    draw_set_halign(fa_center);
	    scr_battle_ui_text(_gui_w * 0.5, _vy1 + 12, "VICTORY!", c_yellow);
	    scr_battle_ui_text(
	        _gui_w * 0.5, _vy1 + 36,
	        "Gained " + string(_vs.exp) + " EXP   |   Found " + string(_vs.gp) + " GP (Total: " + string(_vs.total_gp) + " GP)",
	        c_white
	    );
	    draw_set_halign(fa_left);

	    for (var l = 0; l < _lcnt; l++) {
	        var _lu = _vs.level_ups[l];
	        var _ltxt = _lu.name + " LV " + string(_lu.old_lv) + "->" + string(_lu.new_lv)
	                  + "  +" + string(_lu.hp) + "HP +" + string(_lu.vp) + "VP +" + string(_lu.atk) + "ATK +" + string(_lu.def) + "DEF";
	        scr_battle_ui_text(_vx1 + 16, _vy1 + 64 + l * 22, _ltxt, make_color_rgb(145, 245, 165));
	    }

	    draw_set_halign(fa_center);
	    scr_battle_ui_text(_gui_w * 0.5, _vy1 + _bh - 22, "Press [Z] to continue", make_color_rgb(200, 215, 240));
	    draw_set_halign(fa_left);
	} else if (_mgr.battle_state == eBattleState.LOSE) {
	    var _vw_box = 360;
	    var _vx1 = (_gui_w - _vw_box) * 0.5;
	    var _vy1 = _gui_h * 0.36;
	    scr_battle_ui_draw_panel(_vx1, _vy1, _vx1 + _vw_box, _vy1 + 76, c_red, 0.94);
	    draw_set_halign(fa_center);
	    scr_battle_ui_text(_gui_w * 0.5, _vy1 + 16, "DEFEAT...", c_red);
	    scr_battle_ui_text(_gui_w * 0.5, _vy1 + 44, "Press [Z] to return", c_white);
	    draw_set_halign(fa_left);
	}
}