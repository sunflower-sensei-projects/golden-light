queue = [];
index = 0;
waiting = true;
finished = false;
hud = noone;
phase = "command";

function living_actors(_slots) {
    var out = [];
    for (var i = 0; i < array_length(_slots); i++) {
        var slot = _slots[i];
        if (!instance_exists(slot) || !instance_exists(slot.actor)) continue;
        if (slot.actor.alive) array_push(out, slot.actor);
    }
    return out;
}

function first_living(_slots) {
    var list = living_actors(_slots);
    if (array_length(list) <= 0) return noone;
    return list[0];
}

function build_queue() {
    var f = instance_find(obj_battle_formation, 0);
    var actors = [];
    var allies = living_actors(f.allies);
    var enemies = living_actors(f.enemies);
    for (var i = 0; i < array_length(allies); i++) array_push(actors, allies[i]);
    for (var j = 0; j < array_length(enemies); j++) array_push(actors, enemies[j]);

    for (var a = 0; a < array_length(actors); a++) {
        var actor = actors[a];
        if (actor.slot.side == "enemy") {
            actor.command = "attack";
            actor.target = first_living(f.allies);
        }
    }

    for (var n = 0; n < array_length(actors) - 1; n++) {
        for (var m = n + 1; m < array_length(actors); m++) {
            var an = actors[n].data.agi;
            var am = actors[m].data.agi;
            var swap = am > an;
            if (am == an) swap = irandom(1) == 0;
            if (swap) {
                var tmp = actors[n];
                actors[n] = actors[m];
                actors[m] = tmp;
            }
        }
    }
    queue = actors;
    index = 0;
}

function begin_round() {
    phase = "resolve";
    build_queue();
    if (instance_exists(hud)) hud.message = "Space to resolve";
}

function resolve_next() {
    if (finished) return;
    hud = instance_find(obj_battle_hud, 0);
    var f = instance_find(obj_battle_formation, 0);

    if (array_length(living_actors(f.allies)) <= 0) {
        finished = true;
        hud.message = "Defeat";
        return;
    }
    if (array_length(living_actors(f.enemies)) <= 0) {
        finished = true;
        hud.message = "Victory";
        return;
    }

    if (index >= array_length(queue)) {
        for (var c = 0; c < array_length(f.allies); c++) {
            if (instance_exists(f.allies[c].actor)) f.allies[c].actor.command = "";
        }
        phase = "command";
        hud.message = "Choose a command";
        return;
    }

    var actor = queue[index];
    index += 1;
    if (!instance_exists(actor) || !actor.alive) {
        hud.message = "Skipped";
        return;
    }
    if (actor.command == "defend") {
        hud.message = actor.data.name + " defends";
        return;
    }
    if (actor.command != "attack") {
        hud.message = actor.data.name + " does nothing";
        return;
    }
    if (!instance_exists(actor.target) || !actor.target.alive) {
        if (actor.slot.side == "ally") actor.target = first_living(f.enemies);
        else actor.target = first_living(f.allies);
    }
    if (!instance_exists(actor.target)) {
        hud.message = actor.data.name + " has no target";
        return;
    }

    var dmg = max(0, floor((actor.data.atk - actor.target.data.def) / 2));
    actor.target.data.hp -= dmg;
    if (actor.target.data.hp <= 0) {
        actor.target.data.hp = 0;
        actor.target.alive = false;
        actor.target.image_alpha = 0.4;
    }
    hud.message = actor.data.name + " hits " + actor.target.data.name + " for " + string(dmg);
}

hud = instance_find(obj_battle_hud, 0);
if (instance_exists(hud)) hud.message = "Choose a command";