allies = [];
enemies = [];
ally_anchor = { x: 760, y: 540 };
enemy_anchor = { x: 1180, y: 540 };
ally_max = 4;
enemy_max = 7;
reflow_frames = 8;
pending_data = undefined;
cam = noone;

positions_for = function(_count, _side) {
    var front_x, front_y, step_x, step_y;
    if (_side == "ally") {
        front_x = 1040;
        front_y = 620;
        step_x = 100;
        step_y = -16;
    } else {
        front_x = 760;
        front_y = 580;
        if (_count <= 3) { step_x = -100; step_y = -16; }
        else if (_count <= 5) { step_x = -72; step_y = -14; }
        else { step_x = -44; step_y = -12; }
    }
    var list = [];
    for (var i = 0; i < _count; i++) {
        array_push(list, {
            x: front_x + i * step_x,
            y: front_y + i * step_y
        });
    }
    return list;
};

spawn_slot = function(_def, _pos, _side, _index) {
    var slot = instance_create_layer(_pos.x, _pos.y, "ly_slots", obj_battle_slot);
    slot.side = _side;
    slot.index = _index;
    slot.home_x = _pos.x;
    slot.home_y = _pos.y;
    slot.reflow_t = 0;

    pending_data = _def.data;
    var actor = instance_create_layer(_pos.x, _pos.y, "ly_actors", _def.object);
    actor.image_xscale = 2;
    actor.image_yscale = 2;
	actor.image_xscale = (_side == "ally") ? -2 : 2;
	actor.image_yscale = 2;
    actor.data = _def.data;
    actor.slot = slot;
    slot.actor = actor;
    pending_data = undefined;
    return slot;
};

clear = function() {
    for (var i = 0; i < array_length(allies); i++) {
        if (instance_exists(allies[i])) {
            if (instance_exists(allies[i].actor)) instance_destroy(allies[i].actor);
            instance_destroy(allies[i]);
        }
    }
    for (var j = 0; j < array_length(enemies); j++) {
        if (instance_exists(enemies[j])) {
            if (instance_exists(enemies[j].actor)) instance_destroy(enemies[j].actor);
            instance_destroy(enemies[j]);
        }
    }
    allies = [];
    enemies = [];
};

side_center = function(_list) {
    var n = array_length(_list);
    if (n <= 0) return { x: 960, y: 540 };
    var sx = 0;
    var sy = 0;
    for (var i = 0; i < n; i++) {
        sx += _list[i].x;
        sy += _list[i].y;
    }
    return { x: sx / n, y: sy / n };
};

cluster_midpoint = function() {
    var ac = side_center(allies);
    var ec = side_center(enemies);
    return { x: floor((ac.x + ec.x) * 0.5), y: floor((ac.y + ec.y) * 0.5) };
};

reflow = function(_side) {
    var list = (_side == "ally") ? allies : enemies;
    var n = array_length(list);
    if (n <= 0) return;
    var pts = positions_for(n, _side);
    for (var i = 0; i < n; i++) {
        list[i].index = i;
        list[i].home_x = pts[i].x;
        list[i].home_y = pts[i].y;
        list[i].reflow_t = reflow_frames;
    }
    if (instance_exists(cam)) cam.set_idle_target(cluster_midpoint());
};

build = function(_ally_defs, _enemy_defs) {
    var na = array_length(_ally_defs);
    var ne = array_length(_enemy_defs);
    if (na < 1 || na > ally_max) {
        show_debug_message("formation.build: ally count out of range");
        return;
    }
    if (ne < 1 || ne > enemy_max) {
        show_debug_message("formation.build: enemy count out of range");
        return;
    }
    clear();
    cam = instance_find(obj_battle_camera, 0);
    var ap = positions_for(na, "ally");
    var ep = positions_for(ne, "enemy");
    for (var i = 0; i < na; i++) {
        array_push(allies, spawn_slot(_ally_defs[i], ap[i], "ally", i));
    }
    for (var j = 0; j < ne; j++) {
        array_push(enemies, spawn_slot(_enemy_defs[j], ep[j], "enemy", j));
    }
    if (instance_exists(cam)) cam.set_idle_target(cluster_midpoint());
};

add_enemy = function(_def) {
    if (array_length(enemies) >= enemy_max) return undefined;
    var slot = spawn_slot(_def, { x: enemy_anchor.x, y: enemy_anchor.y }, "enemy", array_length(enemies));
    array_push(enemies, slot);
    reflow("enemy");
    return slot;
};

remove_slot = function(_slot) {
    if (!instance_exists(_slot)) return;
    var list = (_slot.side == "ally") ? allies : enemies;
    var kept = [];
    for (var i = 0; i < array_length(list); i++) {
        if (list[i] != _slot) array_push(kept, list[i]);
    }
    if (_slot.side == "ally") allies = kept;
    else enemies = kept;
    if (instance_exists(_slot.actor)) instance_destroy(_slot.actor);
    instance_destroy(_slot);
    reflow(_slot.side);
};

replace_actor = function(_slot, _def) {
    if (!instance_exists(_slot)) return;
    if (_slot.side != "ally") return;
    if (instance_exists(_slot.actor)) instance_destroy(_slot.actor);
    pending_data = _def.data;
    var actor = instance_create_layer(_slot.x, _slot.y, "ly_actors", _def.object);
    actor.image_xscale = 2;
    actor.image_yscale = 2;
    actor.data = _def.data;
    actor.slot = _slot;
    _slot.actor = actor;
    pending_data = undefined;
};