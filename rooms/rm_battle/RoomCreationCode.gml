var f = instance_find(obj_battle_formation, 0);
f.build(
    [ { object: obj_battle_actor, data: { name: "Joshua", hp: 40, max_hp: 40, atk: 20, def: 6, agi: 8, luk: 5 } } ],
    [
        { object: obj_battle_actor, data: { name: "Goose", hp: 30, max_hp: 30, atk: 8, def: 2, agi: 4, luk: 1 } },
        { object: obj_battle_actor, data: { name: "Gander", hp: 30, max_hp: 30, atk: 8, def: 10, agi: 3, luk: 1 } }
    ]
);