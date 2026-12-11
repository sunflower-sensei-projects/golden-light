if (!global.debug) exit;
if (global.player_battle) exit;

_up = keyboard_check_pressed(vk_up);
_down = keyboard_check_pressed(vk_down);
_accept = keyboard_check_pressed(ord("Z"));
_back = keyboard_check_pressed(ord("X"));

if (_up) {
	if (index_cur == 0) {
		index_cur = index_max;	
	} else {
		index_cur -= 1;	
	}
}
else if (_down) {
	if (index_cur == index_max) {
		index_cur = 0;	
	} else {
		index_cur += 1;	
	}
}
else if (_accept || _back) {
	switch (debug_menu_state) {
		case dState.BASE_MENU:
			if (_accept) {
				if (index_cur == 0) { // Actions
					debug_menu_state = dState.ACTIONS;
					index_cur = 0;
					index_max = array_length(actions_menu_options)-1;
				}
				else if (index_cur == 1) { // Maps
					maps_menu_options = [];
					for (var _i = room_first; _i <= room_last; _i++) {
						if (room_exists(_i)) {
							array_push(maps_menu_options, room_get_name(_i));	
						}
					}
					debug_menu_state = dState.MAPS;
					index_cur = 0;
					index_max = array_length(maps_menu_options)-1;
				}
				else if (index_cur == 2) { // Items
					debug_menu_state = dState.ITEMS;
					index_cur = 0;
					index_max = array_length(items_menu_options)-1;
				}
				else if (index_cur == 3) { // Characters
					debug_menu_state = dState.CHARS;
					index_cur = 0;
					index_max = array_length(chars_menu_options)-1;
				}
			}
			else if (_back) {
				debug_menu_state = dState.STATS;
				index_cur = 0;
				index_max = 0;
			}
			break;
		
		case dState.ACTIONS:
		    if (_accept) {
		        if (index_cur == 0) { // Start New Game
		            obj_game_controller.new_game();
		        } else if (index_cur == 1 || index_cur == 2) {
		            // Ensure full 4-hero test party
		            var _test_party = ["Joshua", "Ariadne", "Freya", "Janesh"];
		            for (var _p = 0; _p < array_length(_test_party); _p++) {
		                if (isInParty(_test_party[_p]) < 0) addProtagToParty(_test_party[_p]);
		            }
		            global.debug = false;
		            debug_menu_state = dState.OFF;
		            battle_begin((index_cur == 1) ? "test_trio" : "test_saturos", "event");
		        }
		    } else if (_back) {
		        debug_menu_state = dState.BASE_MENU;
		        index_cur = 0;
		        index_max = array_length(base_menu_options) - 1;
		    }
		    break;
		
		case dState.MAPS:
			if (_accept) {
				room_goto(asset_get_index(maps_menu_options[index_cur]));
			}
			else if (_back) {
				debug_menu_state = dState.BASE_MENU;
				index_cur = 0;
				index_max = array_length(base_menu_options)-1;
			}
			break;
		
		case dState.ITEMS:
			if (_accept) {
				
			}
			else if (_back) {
				debug_menu_state = dState.BASE_MENU;
				index_cur = 0;
				index_max = array_length(base_menu_options)-1;
			}
			break;
		
		case dState.CHARS:
			if (_accept) {
				
			}
			else if (_back) {
				debug_menu_state = dState.BASE_MENU;
				index_cur = 0;
				index_max = array_length(base_menu_options)-1;
			}
			break;
	}
}