resolver = instance_find(obj_battle_resolver, 0);
if (!instance_exists(resolver) || resolver.phase != "command" || resolver.finished) exit;

var confirm = keyboard_check_pressed(vk_enter) || keyboard_check_pressed(ord("Z"));

if (mode == "command") {
    actor = pick_actor();
    if (actor == noone) {
        resolver.begin_round();
        exit;
    }
    if (keyboard_check_pressed(vk_up)) cursor = (cursor + array_length(entries) - 1) mod array_length(entries);
    if (keyboard_check_pressed(vk_down)) cursor = (cursor + 1) mod array_length(entries);
    if (confirm) {
        var choice = entries[cursor];
        if (choice == "Attack") {
            mode = "target";
            target_i = 0;
        } else if (choice == "Defend") {
            actor.command = "defend";
            actor.target = noone;
            cursor = 0;
        } else {
            var hud = instance_find(obj_battle_hud, 0);
            if (instance_exists(hud)) hud.message = choice + " is not in yet";
        }
    }
    exit;
}

if (mode == "target") {
    var f = instance_find(obj_battle_formation, 0);
    var foes = resolver.living_actors(f.enemies);
    if (array_length(foes) <= 0) {
        mode = "command";
        exit;
    }
    target_i = clamp(target_i, 0, array_length(foes) - 1);
    if (keyboard_check_pressed(vk_up)) target_i = (target_i + array_length(foes) - 1) mod array_length(foes);
    if (keyboard_check_pressed(vk_down)) target_i = (target_i + 1) mod array_length(foes);
    if (keyboard_check_pressed(vk_escape)) mode = "command";
    if (confirm) {
        actor.command = "attack";
        actor.target = foes[target_i];
        mode = "command";
        cursor = 0;
    }
}