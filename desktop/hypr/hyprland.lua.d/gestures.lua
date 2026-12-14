-- Trackpad gesture configuration (Hyprland 0.57+ hl.gesture + gestures block).
-- 3-finger swipe up is reserved for plugins.lua (optional overview plugin).

-- luacheck: globals hl

hl.config({
	gestures = {
		workspace_swipe_distance = 300,
		workspace_swipe_cancel_ratio = 0.25,
		workspace_swipe_direction_lock = true,
		workspace_swipe_create_new = true,
		scrolling = {
			move_snap_to_grid = true,
			move_snap_cursor = true,
		},
	},
})

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

hl.gesture({
	fingers = 3,
	direction = "down",
	action = "special",
	workspace_name = "magic",
})

hl.gesture({
	fingers = 4,
	direction = "horizontal",
	action = "scroll_move",
})
