if (phase != "resolve") exit;
if (keyboard_check_pressed(ord("Z")) || keyboard_check_pressed(vk_enter)) resolve_next();