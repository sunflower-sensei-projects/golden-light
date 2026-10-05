if (reflow_t > 0) {
    var t = 1 / reflow_t;
    x = lerp(x, home_x, t);
    y = lerp(y, home_y, t);
    reflow_t -= 1;
    if (reflow_t <= 0) {
        x = home_x;
        y = home_y;
    }
}

if (instance_exists(actor)) {
    actor.x = x;
    actor.y = y;
}

depth = -y;
if (instance_exists(actor)) actor.depth = -y;