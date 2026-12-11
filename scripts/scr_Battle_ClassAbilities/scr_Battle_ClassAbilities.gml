/// scr_Battle_ClassAbilities
/// Starter Class Abilities: Strong Will, Doublecast, Protect, Sleight of Hand
/// Plus centralized lethal-event resolution & physical Crit / Weapon Unleash rolls.

function scr_class_ability_for_class(_class_name) {
    switch (string(_class_name)) {
        case "Shepherd":
        case "Keeper":
        case "Monk":
        case "Hero":
        case "Prince":
        case "Saint":
            return {
                id:   "strong_will",
                name: "Strong Will",
                kind: "passive",
                desc: "Survive first lethal blow each fight with 1 HP."
            };

        case "Battlemagi":
        case "War Magi":
        case "Pyromancer":
        case "Dromon":
        case "Vulcan":
        case "Inferno":
            return {
                id:   "doublecast",
                name: "Doublecast",
                kind: "toggle",
                desc: "Sorceries cost 2x VP and cast twice."
            };

        case "War Priestess":
        case "Shieldmaiden":
        case "Defender":
        case "Guardian":
        case "Valkyrie":
        case "Idisi":
            return {
                id:   "protect",
                name: "Protect",
                kind: "toggle",
                desc: "Redirect all enemy harmful attacks to yourself."
            };

        case "Tramp":
        case "Juggler":
        case "Clown":
        case "Jester":
        case "Auguste":
        case "White Face":
            return {
                id:   "sleight_of_hand",
                name: "Sleight of Hand",
                kind: "passive",
                desc: "+10% Critical Hit and Weapon Unleash chance."
            };

        default:
            return undefined;
    }
}

function scr_battler_has_class_ability(_b, _ability_id) {
    return (is_struct(_b)
        && variable_struct_exists(_b, "class_ability")
        && is_struct(_b.class_ability)
        && _b.class_ability.id == _ability_id);
}

/// Toggle 0-action-cost class abilities (Doublecast / Protect) during PLAYER_TURN
function scr_battle_toggle_class_ability(_actor) {
    if (!is_struct(_actor) || !is_struct(_actor.class_ability)) return false;
    if (_actor.class_ability.kind != "toggle") return false;

    if (_actor.class_ability.id == "doublecast") {
        _actor.doublecast_on = !_actor.doublecast_on;
        obj_battle_controller.menu_message = _actor.name + "'s Doublecast: " + (_actor.doublecast_on ? "ON (2x VP, casts twice)" : "OFF");
        return true;
    }

    if (_actor.class_ability.id == "protect") {
        _actor.protect_on = !_actor.protect_on;
        obj_battle_controller.menu_message = _actor.name + "'s Protect: " + (_actor.protect_on ? "ON (redirecting enemy attacks)" : "OFF");
        return true;
    }

    return false;
}

/// Returns the living party member currently redirecting enemy offense
/// Priority: Curse Mark > Protect
function scr_battle_get_redirect_tank() {
    var _party = obj_battle_controller.party_battlers;

    // 1. Curse Mark always wins over Protect
    for (var i = 0; i < array_length(_party); i++) {
        if (_party[i].alive && scr_battler_has_class_ability(_party[i], "curse_mark")) {
            return _party[i];
        }
    }

    // 2. Active Protect toggle
    for (var j = 0; j < array_length(_party); j++) {
        if (_party[j].alive && variable_struct_exists(_party[j], "protect_on") && _party[j].protect_on) {
            return _party[j];
        }
    }

    return undefined;
}

/// Centralized damage & lethal-event resolver.
/// _source_kind: "hit" | "burn" | "poison" | "script"
/// Returns actual HP lost (capped at pre-hit HP).
function scr_battle_apply_damage(_target, _dmg, _source_kind) {
    _source_kind = _source_kind ?? "hit";
    if (!_target.alive) return 0;

    var _pre_hp = _target.hp_current;
    var _raw_next = _pre_hp - max(0, _dmg);

    // Poison cannot finish the 1 HP leftover from Strong Will
    if (_source_kind == "poison" && _raw_next <= 0 && scr_battler_has_class_ability(_target, "strong_will")) {
        _target.hp_current = 1;
        return max(0, _pre_hp - 1);
    }

    if (_raw_next > 0) {
        _target.hp_current = _raw_next;
        _target.anim_state = "hit";
        return _dmg;
    }

    // --- LETHAL EVENT RESOLUTION ---
    if (_source_kind != "script") {
        // 1. Auto-Raise takes priority over Strong Will (preserves Strong Will for later)
        if (variable_struct_exists(_target.statuses, "boon_auto_raise")) {
            struct_remove(_target.statuses, "boon_auto_raise");
            _target.hp_current  = max(1, floor(_target.hp_max * 0.5));
            _target.alive       = true;
            _target.anim_state  = "idle";
            _target.flash_timer = 14;
            scr_spawn_status_popup(_target.screen_x, _target.screen_y - 30, "AUTO-RAISE!");
            return _pre_hp;
        }

        // 2. Strong Will: survive first lethal event per battle at 1 HP
        if (scr_battler_has_class_ability(_target, "strong_will") && !_target.strong_will_used) {
            _target.strong_will_used = true;
            _target.hp_current       = 1;
            _target.alive            = true;
            _target.anim_state       = "hit";
            _target.flash_timer      = 14;
            scr_spawn_status_popup(_target.screen_x, _target.screen_y - 30, "STRONG WILL!");
            obj_battle_controller.menu_message = _target.name + " endures with Strong Will!";
            return max(0, _pre_hp - 1);
        }
    }

    // 3. Target is downed
    _target.hp_current = 0;
    _target.alive      = false;
    _target.anim_state = "down";
    _target.protect_on = false; // Protect drops immediately if Freya is downed
    return _pre_hp;
}

/// Physical Attack roll with Critical Hits, Weapon Unleashes, and Sleight of Hand (+10/+10)
function scr_battle_roll_physical_hit(_user, _target) {
    var _base_phys = max(1, floor((_user.attack_current - _target.defense_current) * 0.5));

    var _soh_bonus = scr_battler_has_class_ability(_user, "sleight_of_hand") ? 10 : 0;

    // 1. Weapon Unleash check (only if equipped weapon actually has an unleash)
    var _weap = variable_struct_exists(_user, "weapon_ref") ? _user.weapon_ref : undefined;
    if (is_struct(_weap) && variable_struct_exists(_weap, "weap_unleash")) {
        var _uname = string(_weap.weap_unleash);
        if (_uname != "" && string_lower(_uname) != "none") {
            var _raw_rate = variable_struct_exists(_weap, "weap_unleash_rate") ? _weap.weap_unleash_rate : 0;
            // Supports both decimal (0.15 -> 15%) and integer (35 -> 35%) in items.json
            var _urate = (_raw_rate > 0 && _raw_rate <= 1) ? (_raw_rate * 100) : _raw_rate;
            _urate += _soh_bonus;

            if (random(100) < _urate) {
                var _ubase = variable_struct_exists(_weap, "weap_unleash_damage_base") ? _weap.weap_unleash_damage_base : 0;
                var _umult = variable_struct_exists(_weap, "weap_unleash_damage_mult") ? max(1, _weap.weap_unleash_damage_mult) : 1;
                var _uelem = variable_struct_exists(_weap, "weap_ele_affinity") ? string(_weap.weap_ele_affinity) : "none";

                var _udmg = (_base_phys * _umult) + _ubase;
                if (_uelem != "" && string_lower(_uelem) != "none") {
                    var _pow = scr_battle_get_elem_stat(_user, _uelem, true);
                    var _res = scr_battle_get_elem_stat(_target, _uelem, false);
                    var _rel = clamp(_pow - _res, -200, 200);
                    _udmg *= (1 + _rel / 400);
                }
                if (_target.defending) _udmg *= 0.5;
                return { dmg: max(1, floor(_udmg)), is_crit: true, is_unleash: true, unleash_name: _uname };
            }
        }
    }

    // 2. Critical Hit check (base 5% + LUK/2 + Sleight of Hand +10%)
    var _crit_chance = 5 + floor(_user.luck_current * 0.5) + _soh_bonus;
    var _is_crit     = (random(100) < _crit_chance);
    var _dmg         = _is_crit ? floor(_base_phys * 1.5) : _base_phys;
    if (_target.defending) _dmg *= 0.5;

    return { dmg: max(1, floor(_dmg)), is_crit: _is_crit, is_unleash: false, unleash_name: "" };
}