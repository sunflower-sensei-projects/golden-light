if (state == "idle") {
    aim(idle_x, idle_y, 1);
}
else if (state == "punch") {
    var mag = (punch_t > 0) ? punch_mag : 0;
    aim(idle_x + irandom_range(-mag, mag), idle_y + irandom_range(-mag, mag), 1);
    punch_t -= 1;
    if (punch_t <= 0) state = "idle";
}
else if (state == "stage") {
    var kf = stage_queue[stage_i];
    var dur = max(kf.frames, 1);
    var u = 1 - (stage_t / dur);
    cam_x = lerp(stage_from_x, kf.x, u);
    cam_y = lerp(stage_from_y, kf.y, u);
    zoom = lerp(stage_from_zoom, kf.zoom, u);
    aim(cam_x, cam_y, zoom);
    stage_t -= 1;
    if (stage_t <= 0) {
        stage_from_x = kf.x;
        stage_from_y = kf.y;
        stage_from_zoom = kf.zoom;
        stage_i += 1;
        if (stage_i >= array_length(stage_queue)) {
            release();
        } else {
            stage_t = stage_queue[stage_i].frames;
        }
    }
}