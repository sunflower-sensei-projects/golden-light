var f = instance_find(obj_battle_formation, 0);
if (instance_exists(f)) {
    var label = "";
    for (var i = 0; i < array_length(f.allies); i++) {
        var actor = f.allies[i].actor;
        if (!instance_exists(actor)) continue;
        label += actor.data.name + " " + string(actor.data.hp) + "/" + string(actor.data.max_hp) + "  ";
    }
    draw_text(16, 16, label);
}

draw_set_color(c_black);
draw_rectangle(0, 500, 960, 540, false);
draw_set_color(c_white);
draw_text(16, 508, message);