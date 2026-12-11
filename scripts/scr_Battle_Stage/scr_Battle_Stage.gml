/// scr_Battle_Stage
/// 2.5D Orbital Battle Camera, 3D Perspective Arena Floor, Ground Shadows,
/// Cylindrical Sprite Billboards, and World-to-Screen Projection.
///
/// Coordinate System (Z-up):
///   XY plane (z = 0) = arena floor
///   +Z               = up into the sky
///   +X               = party side (right in Action view, foreground-right in Command view)
///   -X               = enemy side (left in Action view, upper-left in Command view)

enum eBattleCamPreset {
    INTRO,
    COMMAND,
    ACTION,
    ENEMY_FOCUS,
    PARTY_FOCUS,
    SUMMON_SKY,
    VICTORY
}

// =====================================================================
// 1. CAMERA INIT, PRESETS & UPDATE
// =====================================================================

function scr_battle_cam_init() {
    battle_view_w = 960;
    battle_view_h = 540;
    battle_fov    = 38;
    battle_znear  = 8;
    battle_zfar   = 8000;

    // Current spherical camera state (orbiting look point)
    cam_yaw    = -60;
    cam_pitch  = 30;
    cam_dist   = 460;
    cam_look_x = 0;
    cam_look_y = 0;
    cam_look_z = 26;

    // Target spherical camera state
    cam_tar_yaw    = 44;
    cam_tar_pitch  = 20;
    cam_tar_dist   = 315;
    cam_tar_look_x = -12;
    cam_tar_look_y = 10;
    cam_tar_look_z = 26;

    cam_damp = 0.09; // Higher = snappier transition (60fps)

    // Subtle secondary offsets (target peeking, idle breathing, hit shake)
    cam_peek_x = 0;
    cam_peek_y = 0;
    cam_shake_mag   = 0;
    cam_shake_decay = 0.84;
    cam_idle_phase  = 0;
    cam_debug_orbit = false;

    // Stage dimming (for Summons / dramatic skills)
    stage_dim_alpha = 0;
    stage_dim_tar   = 0;

    // Cached matrices for Draw + World-to-Screen
    cam_view_mat = matrix_build_identity();
    cam_proj_mat = matrix_build_identity();
    cam_vp_mat   = matrix_build_identity();
    cam_eye_x    = 0;
    cam_eye_y    = 320;
    cam_eye_z    = 110;
    cam_right_x  = 1;
    cam_right_y  = 0;

    // 3D Vertex buffers (lazily built)
    vb_format = undefined;
    vb_floor  = undefined;
    vb_shadow = undefined;
}

function scr_battle_cam_set_preset(_preset, _instant) {
    var _mgr = obj_battle_controller;
    if (!instance_exists(_mgr)) return;
    _instant = _instant ?? false;

    with (_mgr) {
        cam_debug_orbit = false;
        switch (_preset) {
            case eBattleCamPreset.INTRO:
                cam_tar_yaw    = -62;
                cam_tar_pitch  = 30;
                cam_tar_dist   = 460;
                cam_tar_look_x = 0;
                cam_tar_look_y = 0;
                cam_tar_look_z = 26;
                cam_damp       = 0.06;
                stage_dim_tar  = 0;
                break;

            case eBattleCamPreset.COMMAND:
                // Over-the-shoulder behind party, framing all 4 heroes + enemies + horizon
                cam_tar_yaw    = 34;
                cam_tar_pitch  = 13;
                cam_tar_dist   = 355;
                cam_tar_look_x = 0;
                cam_tar_look_y = 8;
                cam_tar_look_z = 34;
                cam_damp       = 0.085;
                stage_dim_tar  = 0;
                break;

            case eBattleCamPreset.ACTION:
                // Low 3/4 Golden Sun side-profile across the arena
                cam_tar_yaw    = -6;
                cam_tar_pitch  = 8.5;
                cam_tar_dist   = 350;
                cam_tar_look_x = 0;
                cam_tar_look_y = 6;
                cam_tar_look_z = 36;
                cam_damp       = 0.095;
                stage_dim_tar  = 0;
                break;

            case eBattleCamPreset.ENEMY_FOCUS:
                cam_tar_yaw    = -22;
                cam_tar_pitch  = 12;
                cam_tar_dist   = 305;
                cam_tar_look_x = -38;
                cam_tar_look_y = -4;
                cam_tar_look_z = 28;
                cam_damp       = 0.09;
                stage_dim_tar  = 0;
                break;

            case eBattleCamPreset.PARTY_FOCUS:
                cam_tar_yaw    = 14;
                cam_tar_pitch  = 12;
                cam_tar_dist   = 305;
                cam_tar_look_x = 32;
                cam_tar_look_y = 16;
                cam_tar_look_z = 26;
                cam_damp       = 0.09;
                stage_dim_tar  = 0;
                break;

            case eBattleCamPreset.SUMMON_SKY:
                cam_tar_yaw    = 4;
                cam_tar_pitch  = -10;
                cam_tar_dist   = 350;
                cam_tar_look_x = 0;
                cam_tar_look_y = 0;
                cam_tar_look_z = 72;
                cam_damp       = 0.06;
                stage_dim_tar  = 0.55;
                break;

            case eBattleCamPreset.VICTORY:
                cam_tar_yaw    = 28;
                cam_tar_pitch  = 14;
                cam_tar_dist   = 275;
                cam_tar_look_x = 85;
                cam_tar_look_y = 20;
                cam_tar_look_z = 26;
                cam_damp       = 0.06;
                stage_dim_tar  = 0;
                break;
        }

        if (_instant) {
            cam_yaw    = cam_tar_yaw;
            cam_pitch  = cam_tar_pitch;
            cam_dist   = cam_tar_dist;
            cam_look_x = cam_tar_look_x;
            cam_look_y = cam_tar_look_y;
            cam_look_z = cam_tar_look_z;
            stage_dim_alpha = stage_dim_tar;
        }
    }
}

function scr_battle_cam_shake(_magnitude) {
    if (instance_exists(obj_battle_controller)) {
        obj_battle_controller.cam_shake_mag = max(obj_battle_controller.cam_shake_mag, _magnitude);
    }
}

function scr_battle_cam_update() {
    var _mgr = obj_battle_controller;
    if (!instance_exists(_mgr)) return;

    with (_mgr) {
        // Optional Pass 1 debug hotkeys to preview camera presets live
        if (keyboard_check_pressed(vk_f1)) scr_battle_cam_set_preset(eBattleCamPreset.COMMAND);
        if (keyboard_check_pressed(vk_f2)) scr_battle_cam_set_preset(eBattleCamPreset.ACTION);
        if (keyboard_check_pressed(vk_f3)) scr_battle_cam_set_preset(eBattleCamPreset.SUMMON_SKY);
        if (keyboard_check_pressed(vk_f4)) cam_debug_orbit = !cam_debug_orbit;

        if (cam_debug_orbit) {
            cam_tar_yaw += 0.7;
        }

        // Subtle idle drift so the arena always feels alive (like Golden Sun)
        cam_idle_phase += 0.018;
        var _drift_yaw   = sin(cam_idle_phase) * 1.6;
        var _drift_pitch = cos(cam_idle_phase * 0.7) * 0.5;

        // Smooth damping toward target preset
        cam_yaw    = lerp(cam_yaw,    cam_tar_yaw,    cam_damp);
        cam_pitch  = lerp(cam_pitch,  cam_tar_pitch,  cam_damp);
        cam_dist   = lerp(cam_dist,   cam_tar_dist,   cam_damp);
        cam_look_x = lerp(cam_look_x, cam_tar_look_x + cam_peek_x, cam_damp);
        cam_look_y = lerp(cam_look_y, cam_tar_look_y + cam_peek_y, cam_damp);
        cam_look_z = lerp(cam_look_z, cam_tar_look_z, cam_damp);
        stage_dim_alpha = lerp(stage_dim_alpha, stage_dim_tar, 0.08);

        // Camera shake decay
        var _sx = 0, _sy = 0, _sz = 0;
        if (cam_shake_mag > 0.15) {
            _sx = random_range(-cam_shake_mag, cam_shake_mag);
            _sy = random_range(-cam_shake_mag, cam_shake_mag);
            _sz = random_range(-cam_shake_mag, cam_shake_mag);
            cam_shake_mag *= cam_shake_decay;
        } else {
            cam_shake_mag = 0;
        }

        // Convert spherical coordinates -> 3D eye position
        var _y_ang = cam_yaw + _drift_yaw;
        var _p_ang = clamp(cam_pitch + _drift_pitch, -45, 75);
        var _cp    = dcos(_p_ang);
        var _sp    = dsin(_p_ang);

        cam_eye_x = cam_look_x + dsin(_y_ang) * _cp * cam_dist + _sx;
        cam_eye_y = cam_look_y + dcos(_y_ang) * _cp * cam_dist + _sy;
        cam_eye_z = max(14, cam_look_z + _sp * cam_dist) + _sz;

        // Build View & Perspective Projection matrices (Z-up, GMS2 -fov/-aspect)
        var _aspect = battle_view_w / battle_view_h;
        cam_view_mat = matrix_build_lookat(
            cam_eye_x, cam_eye_y, cam_eye_z,
            cam_look_x + _sx * 0.4, cam_look_y + _sy * 0.4, cam_look_z + _sz * 0.4,
            0, 0, 1
        );
        cam_proj_mat = matrix_build_projection_perspective_fov(
            battle_fov, _aspect, battle_znear, battle_zfar
        );
        cam_vp_mat = matrix_multiply(cam_view_mat, cam_proj_mat);

        // Extract horizontal Camera Right vector for cylindrical billboards
        var _rx = cam_view_mat[0];
        var _ry = cam_view_mat[4];
        var _rlen = sqrt(_rx * _rx + _ry * _ry);
        if (_rlen > 0.0001) {
            cam_right_x = _rx / _rlen;
            cam_right_y = _ry / _rlen;
        } else {
            cam_right_x = 1;
            cam_right_y = 0;
        }
    }
}

// =====================================================================
// 2. 3D -> 2D PROJECTION (Locks UI Arrows & Damage Numbers to 3D Actors)
// =====================================================================

function scr_battle_world_to_screen(_wx, _wy, _wz) {
    var _mgr = obj_battle_controller;
    var _m   = _mgr.cam_vp_mat;

    var _cx = _wx * _m[0] + _wy * _m[4] + _wz * _m[8]  + _m[12];
    var _cy = _wx * _m[1] + _wy * _m[5] + _wz * _m[9]  + _m[13];
    var _cz = _wx * _m[2] + _wy * _m[6] + _wz * _m[10] + _m[14];
    var _cw = _wx * _m[3] + _wy * _m[7] + _wz * _m[11] + _m[15];

    if (_cw <= 0.001) {
        return { x: -999, y: -999, depth: 99999, visible: false };
    }

    var _ndc_x = _cx / _cw;
    var _ndc_y = _cy / _cw;

    var _sx = (_ndc_x * 0.5 + 0.5) * _mgr.battle_view_w;
    var _sy = (0.5 - _ndc_y * 0.5) * _mgr.battle_view_h;

    return {
        x: _sx,
        y: _sy,
        depth: _cw, // Distance along view depth (larger = farther)
        visible: true
    };
}

// =====================================================================
// 3. DYNAMIC FORMATION SLOTS (4 Party + 1..7 Enemies)
// =====================================================================

function scr_battle_get_party_slot(_index, _count) {
    // Clean diagonal stagger on the +X side (reads great in both Command & Action views)
    var _base_x = 76;
    var _base_y = 72;
    var _step_x = 30;
    var _step_y = -32;
    return {
        wx: _base_x + _index * _step_x,
        wy: _base_y + _index * _step_y,
        wz: 0
    };
}

function scr_battle_get_enemy_slot(_index, _count) {
    // Centered arc on the -X side supporting 1..7 enemies with zero overlap
    var _cx = -96;
    var _cy = -16;
    if (_count <= 1) return { wx: _cx, wy: _cy, wz: 0 };

    // Spacing tightens automatically for larger packs (4..7)
    var _step = (_count <= 3) ? 58 : ((_count <= 5) ? 44 : 34);
    var _mid  = (_count - 1) * 0.5;
    var _off  = _index - _mid; // negative = left/front, positive = right/back

    // Parallel to party line (-0.64, +0.76) with subtle concave curve toward party
    var _dir_x = -0.64;
    var _dir_y =  0.76;
    var _arc   = -abs(_off) * 7;

    return {
        wx: _cx + _off * _step * _dir_x + _arc,
        wy: _cy + _off * _step * _dir_y + _arc * 0.4,
        wz: 0
    };
}

// =====================================================================
// 4. PROCEDURAL 3D ARENA FLOOR & SHADOW VERTEX BUFFERS
// =====================================================================

function scr_battle_stage_ensure_buffers() {
    var _mgr = obj_battle_controller;
    with (_mgr) {
        if (vb_format == undefined) {
            vertex_format_begin();
            vertex_format_add_position_3d();
            vertex_format_add_colour();
            vb_format = vertex_format_end();
        }

        if (vb_floor == undefined) {
            vb_floor = vertex_create_buffer();
            vertex_begin(vb_floor, vb_format);

            // Outer ground plane reaches all the way to the true horizon
            var _outer = 5000;
            var _c_far = make_color_rgb(52, 68, 56);
            scr_vb_add_quad_z(vb_floor, -_outer, -_outer, _outer, _outer, -1.0, _c_far, _c_far, 1);

            // Checkerboard tiled inner arena so 3D perspective & orbital motion read immediately
            var _grid_half = 280;
            var _tile = 40;
            var _c_a = make_color_rgb(154, 142, 108);
            var _c_b = make_color_rgb(138, 126, 94);
            var _c_rim = make_color_rgb(112, 100, 74);

            for (var _gx = -_grid_half; _gx < _grid_half; _gx += _tile) {
                for (var _gy = -_grid_half; _gy < _grid_half; _gy += _tile) {
                    var _cx = _gx + _tile * 0.5;
                    var _cy = _gy + _tile * 0.5;
                    var _dist = sqrt(_cx * _cx + _cy * _cy);
                    if (_dist > 275) continue;

                    var _even = ((floor((_gx + _grid_half) / _tile) + floor((_gy + _grid_half) / _tile)) mod 2) == 0;
                    var _col = (_dist > 225) ? _c_rim : (_even ? _c_a : _c_b);
                    scr_vb_add_quad_z(vb_floor, _gx, _gy, _gx + _tile, _gy + _tile, 0, _col, _col, 1);
                }
            }

            // Concentric Golden Sun-style temple arena ring accent
            var _segs = 36;
            var _r_in = 222;
            var _r_out = 230;
            var _c_ring = make_color_rgb(198, 178, 124);
            for (var _s = 0; _s < _segs; _s++) {
                var _a0 = (_s / _segs) * 360;
                var _a1 = ((_s + 1) / _segs) * 360;
                var _x0i = dcos(_a0) * _r_in,  _y0i = dsin(_a0) * _r_in;
                var _x0o = dcos(_a0) * _r_out, _y0o = dsin(_a0) * _r_out;
                var _x1i = dcos(_a1) * _r_in,  _y1i = dsin(_a1) * _r_in;
                var _x1o = dcos(_a1) * _r_out, _y1o = dsin(_a1) * _r_out;

                vertex_position_3d(vb_floor, _x0i, _y0i, 0.2); vertex_colour(vb_floor, _c_ring, 1);
                vertex_position_3d(vb_floor, _x0o, _y0o, 0.2); vertex_colour(vb_floor, _c_ring, 1);
                vertex_position_3d(vb_floor, _x1o, _y1o, 0.2); vertex_colour(vb_floor, _c_ring, 1);

                vertex_position_3d(vb_floor, _x0i, _y0i, 0.2); vertex_colour(vb_floor, _c_ring, 1);
                vertex_position_3d(vb_floor, _x1o, _y1o, 0.2); vertex_colour(vb_floor, _c_ring, 1);
                vertex_position_3d(vb_floor, _x1i, _y1i, 0.2); vertex_colour(vb_floor, _c_ring, 1);
            }

            vertex_end(vb_floor);
            vertex_freeze(vb_floor);
        }

        if (vb_shadow == undefined) {
            vb_shadow = vertex_create_buffer();
            vertex_begin(vb_shadow, vb_format);
            var _ssegs = 18;
            for (var _k = 0; _k < _ssegs; _k++) {
                var _sa0 = (_k / _ssegs) * 360;
                var _sa1 = ((_k + 1) / _ssegs) * 360;
                vertex_position_3d(vb_shadow, 0, 0, 0);                     vertex_colour(vb_shadow, c_black, 0.45);
                vertex_position_3d(vb_shadow, dcos(_sa0), dsin(_sa0), 0);   vertex_colour(vb_shadow, c_black, 0.0);
                vertex_position_3d(vb_shadow, dcos(_sa1), dsin(_sa1), 0);   vertex_colour(vb_shadow, c_black, 0.0);
            }
            vertex_end(vb_shadow);
            vertex_freeze(vb_shadow);
        }
    }
}

function scr_vb_add_quad_z(_vb, _x1, _y1, _x2, _y2, _z, _c1, _c2, _a) {
    vertex_position_3d(_vb, _x1, _y1, _z); vertex_colour(_vb, _c1, _a);
    vertex_position_3d(_vb, _x2, _y1, _z); vertex_colour(_vb, _c1, _a);
    vertex_position_3d(_vb, _x2, _y2, _z); vertex_colour(_vb, _c2, _a);

    vertex_position_3d(_vb, _x1, _y1, _z); vertex_colour(_vb, _c1, _a);
    vertex_position_3d(_vb, _x2, _y2, _z); vertex_colour(_vb, _c2, _a);
    vertex_position_3d(_vb, _x1, _y2, _z); vertex_colour(_vb, _c2, _a);
}

function scr_battle_stage_cleanup() {
    if (vb_floor != undefined)  { vertex_delete_buffer(vb_floor);  vb_floor  = undefined; }
    if (vb_shadow != undefined) { vertex_delete_buffer(vb_shadow); vb_shadow = undefined; }
    if (vb_format != undefined) { vertex_format_delete(vb_format); vb_format = undefined; }
}

// =====================================================================
// 5. FULL 2.5D STAGE DRAW PASS (Called from obj_battle_controller Draw_0)
// =====================================================================

function scr_battle_stage_draw() {
    var _mgr = obj_battle_controller;
    scr_battle_stage_ensure_buffers();

    var _vw = _mgr.battle_view_w;
    var _vh = _mgr.battle_view_h;

    // --- A. 2D Sky Gradient + Parallaxing Panoramic Horizon ---
    var _sky_top = make_color_rgb(38, 68, 128);
    var _sky_bot = make_color_rgb(138, 178, 214);
    draw_rectangle_color(0, 0, _vw, _vh, _sky_top, _sky_top, _sky_bot, _sky_bot, false);

    if (sprite_exists(global.battle_bg)) {
        var _norm_yaw  = ((_mgr.cam_yaw mod 360) + 360) mod 360;
        var _scroll_x  = -(_norm_yaw / 360) * _vw * 2;
        var _wrap_x    = ((_scroll_x mod _vw) + _vw) mod _vw;

        var _hor_ndc   = dtan(_mgr.cam_pitch) / dtan(_mgr.battle_fov * 0.5);
        var _horizon_y = (0.5 - _hor_ndc * 0.5) * _vh;
        var _bg_h      = _vh * 0.62;
        var _bg_top    = _horizon_y - _bg_h + 44; // Overlaps behind the far floor edge (zero gap)

        draw_sprite_stretched(global.battle_bg, 0, _wrap_x - _vw, _bg_top, _vw, _bg_h);
        draw_sprite_stretched(global.battle_bg, 0, _wrap_x,       _bg_top, _vw, _bg_h);
    }

    // --- B. Enter 3D Perspective Pass ---
    var _prev_filter = gpu_get_tex_filter();
    gpu_set_tex_filter(false); // Crisp pixel art
    gpu_set_cullmode(cull_noculling);
    gpu_set_ztestenable(true);
    gpu_set_zwriteenable(true);

    matrix_set(matrix_view, _mgr.cam_view_mat);
    matrix_set(matrix_projection, _mgr.cam_proj_mat);
    matrix_set(matrix_world, matrix_build_identity());

    // 1. Draw 3D Arena Floor
    vertex_submit(_mgr.vb_floor, pr_trianglelist, -1);

    // 2. Draw Ground Shadows (no z-write so shadows never clip sprites)
    gpu_set_zwriteenable(false);
    var _all = array_concat(_mgr.party_battlers, _mgr.enemy_battlers);
    for (var _s = 0; _s < array_length(_all); _s++) {
        var _sb = _all[_s];
        if (!_sb.alive) continue;
        var _rad = _sb.world_height * 0.34;
        var _smat = matrix_build(_sb.wx, _sb.wy, 0.6, 0, 0, 0, _rad, _rad, 1);
        matrix_set(matrix_world, _smat);
        vertex_submit(_mgr.vb_shadow, pr_trianglelist, -1);
    }

    // 3. Sort All Battlers Back-to-Front by Camera Depth & Draw Billboards
    var _sorted = array_create(array_length(_all));
    array_copy(_sorted, 0, _all, 0, array_length(_all));
    scr_array_sort_depth(_sorted);

    var _rx = _mgr.cam_right_x;
    var _ry = _mgr.cam_right_y;

    for (var _i = 0; _i < array_length(_sorted); _i++) {
        var _b = _sorted[_i];
        if (!_b.alive) continue;

        var _spr = scr_battler_get_active_sprite(_b);
        var _sw  = max(1, sprite_get_width(_spr));
        var _sh  = max(1, sprite_get_height(_spr));
        var _xo  = sprite_get_xoffset(_spr);
        var _yo  = sprite_get_yoffset(_spr);

        // Normalize every sprite to its target world height
        var _scale = _b.world_height / _sh;
        var _flip  = _b.facing_flip;

        // Hurt vibration offset along camera-right axis
        var _jitter = (_b.hurt_shake > 0) ? choose(-3, 3) : 0;
        var _bx = _b.wx + _rx * _jitter;
        var _by = _b.wy + _ry * _jitter;
        var _bz = _b.wz;

        // Cylindrical billboard matrix: local +X -> cam right, local -Y -> world +Z (up)
        // Row 2 is [0,0,0,0] so GMS2's implicit draw_sprite_ext z=depth never shifts billboards off their shadows
        var _bb_mat = [
             _rx,  _ry,  0, 0,
               0,    0, -1, 0,
               0,    0,  0, 0,
             _bx,  _by, _bz, 1
        ];
        matrix_set(matrix_world, _bb_mat);

        // Bottom-center anchor in local sprite space regardless of sprite origin
        var _draw_ox = (_xo - _sw * 0.5) * _flip * _scale;
        var _draw_oy = (_yo - _sh) * _scale;

        var _flashing = (_b.flash_timer > 0);
        if (_flashing) {
            gpu_set_fog(true, c_white, 0, 0);
        }

        var _col = variable_struct_exists(_b, "blend_color") ? _b.blend_color : c_white;
        draw_sprite_ext(
            _spr,
            floor(_b.image_index),
            _draw_ox,
            _draw_oy,
            _flip * _scale,
            _scale,
            0,
            _col,
            1
        );

        if (_flashing) {
            gpu_set_fog(false, c_white, 0, 0);
        }
    }

    // --- C. Cleanly Restore 2D Ortho State for VFX / Numbers / GUI ---
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_ztestenable(false);
    gpu_set_zwriteenable(false);
    gpu_set_fog(false, c_white, 0, 0);
    gpu_set_tex_filter(_prev_filter);
    camera_apply(view_camera[0]);

    // Optional arena dimmer overlay (e.g. during Summons)
    if (_mgr.stage_dim_alpha > 0.01) {
        draw_set_alpha(_mgr.stage_dim_alpha);
        draw_set_color(c_black);
        draw_rectangle(0, 0, _vw, _vh, false);
        draw_set_alpha(1);
        draw_set_color(c_white);
    }
}