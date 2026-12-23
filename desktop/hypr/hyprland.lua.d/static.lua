-- Lua equivalent of the non-generated inline Hyprland settings and
-- debug.conf. Theme-generated border and shadow colors live in
-- smart-colors.lua (Hornero Signal roles). Signal geometry: 1 px borders,
-- 5 px corners, matte windows (no blur-behind glass, RFC 0001 §3.5).

-- luacheck: globals hl

hl.config({
	general = {
		gaps_in = 6,
		gaps_out = 18,
		border_size = 1,
		layout = "scrolling",
		allow_tearing = true,
		resize_on_border = true,
		extend_border_grab_area = 15,
		hover_icon_on_border = true,
		snap = {
			enabled = true,
			respect_gaps = true,
		},
	},
	decoration = {
		rounding = 5,
		active_opacity = 1.0,
		inactive_opacity = 1.0,
		fullscreen_opacity = 1.0,
		blur = {
			enabled = false,
			size = 8,
			passes = 3,
			new_optimizations = true,
			xray = true,
			ignore_opacity = false,
			noise = 0.0117,
			contrast = 1.0,
			brightness = 1.0,
			vibrancy = 0.2,
			vibrancy_darkness = 0.0,
		},
		shadow = {
			enabled = true,
			range = 12,
			render_power = 3,
			offset = "0 4",
			scale = 1.0,
		},
		dim_inactive = true,
		dim_strength = 0.08,
	},
	misc = {
		vrr = 3,
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		force_default_wallpaper = 0,
		enable_swallow = true,
		swallow_regex = "^(kitty|Alacritty|com[.]mitchellh[.]ghostty|com[.]witty_terminal[.]witty)$",
		focus_on_activate = true,
		mouse_move_enables_dpms = true,
		key_press_enables_dpms = true,
		always_follow_on_dnd = true,
		animate_manual_resizes = true,
		animate_mouse_windowdragging = true,
		disable_autoreload = false,
		initial_workspace_tracking = 1,
		middle_click_paste = true,
		close_special_on_empty = true,
		on_focus_under_fullscreen = 2,
		exit_window_retains_fullscreen = false,
	},
	binds = {
		movefocus_cycles_fullscreen = true,
		window_direction_monitor_fallback = true,
	},
	layers = {
		layers_hog_keyboard_focus = true,
	},
	xwayland = {
		force_zero_scaling = true,
	},
	debug = {
		overlay = false,
		damage_tracking = 2,
		damage_blink = false,
		suppress_errors = false,
	},
})
