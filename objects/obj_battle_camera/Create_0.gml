state = "idle";
busy = false;
idle_x = 960;
idle_y = 540;
cam_x = 960;
cam_y = 540;
zoom = 1;
punch_t = 0;
punch_mag = 4;
stage_queue = [];
stage_i = 0;
stage_t = 0;
stage_from_x = 960;
stage_from_y = 540;
stage_from_zoom = 1;
view_w = 960;
view_h = 540;
room_w = 1920;
room_h = 1080;

view_camera[0] = camera_create_view(480, 270, 960, 540, 0, -1, -1, -1, 0, 0);
view_visible[0] = true;
view_wport[0] = 960;
view_hport[0] = 540;
view_xport[0] = 0;
view_yport[0] = 0;

aim = function(_x, _y, _zoom) {
    var z = max(_zoom, 0.25);
    var vw = view_w / z;
    var vh = view_h / z;
    var vx = floor(_x - vw * 0.5);
    var vy = floor(_y - vh * 0.5);
    vx = clamp(vx, 0, room_w - vw);
    vy = clamp(vy, 0, room_h - vh);
    camera_set_view_size(view_camera[0], vw, vh);
    camera_set_view_pos(view_camera[0], vx, vy);
};

set_idle_target = function(_point) {
    idle_x = _point.x;
    idle_y = _point.y;
    if (state == "idle") aim(idle_x, idle_y, 1);
};

request_punch = function(_frames) {
    if (state == "stage") return;
    state = "punch";
    punch_t = _frames;
};

request_stage = function(_keyframes) {
    if (array_length(_keyframes) <= 0) return;
    state = "stage";
    busy = true;
    stage_queue = _keyframes;
    stage_i = 0;
    stage_t = _keyframes[0].frames;
    stage_from_x = idle_x;
    stage_from_y = idle_y;
    stage_from_zoom = 1;
    cam_x = idle_x;
    cam_y = idle_y;
    zoom = 1;
};

release = function() {
    state = "idle";
    busy = false;
    zoom = 1;
    cam_x = idle_x;
    cam_y = idle_y;
    punch_t = 0;
    aim(idle_x, idle_y, 1);
};

aim(idle_x, idle_y, 1);