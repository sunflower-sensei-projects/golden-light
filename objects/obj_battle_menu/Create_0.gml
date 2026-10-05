entries = ["Attack", "Defend", "Item", "Flee"];
cursor = 0;
mode = "command";
target_i = 0;
actor = noone;
resolver = noone;

pick_actor = function() {
    var f = instance_find(obj_battle_formation, 0);
    if (!instance_exists(f)) return noone;
    for (var i = 0; i < array_length(f.allies); i++) {
        var slot = f.allies[i];
        if (!instance_exists(slot) || !instance_exists(slot.actor)) continue;
        if (!slot.actor.alive) continue;
        if (slot.actor.command == "") return slot.actor;
    }
    return noone;
};