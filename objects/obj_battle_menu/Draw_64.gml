if (!instance_exists(obj_battle_resolver)) exit;
if (obj_battle_resolver.phase != "command") exit;
if (obj_battle_resolver.finished) exit;

draw_set_color(c_black);
draw_rectangle(16, 80, 200, 200, false);
draw_set_color(c_white);
for (var i = 0; i < array_length(entries); i++) {
    var prefix = (i == cursor && mode == "command") ? "> " : "  ";
    draw_text(24, 88 + i * 24, prefix + entries[i]);
}

if (mode == "target" && instance_exists(actor)) {
    var f = instance_find(obj_battle_formation, 0);
    var foes = obj_battle_resolver.living_actors(f.enemies);
    draw_set_color(c_black);
    draw_rectangle(220, 80, 460, 80 + 16 + array_length(foes) * 24, false);
    draw_set_color(c_white);
    for (var t = 0; t < array_length(foes); t++) {
        var mark = (t == target_i) ? "> " : "  ";
        draw_text(228, 88 + t * 24, mark + foes[t].data.name);
    }
}