-- Runtime personality & appearance persistence for the Lua entrypoint.
-- Loaded last by hyprland.lua (after static.lua, animations.lua,
-- smart-colors.lua, and plugins.lua) so `hyprctl reload` always preserves
-- active personality geometry, blur, shadow, opacity, and animation profile.
-- luacheck: globals hl

local cache = os.getenv("HORNERO_SMART_COLORS_DIR")
if not cache or cache == "" then
	local cache_home = os.getenv("XDG_CACHE_HOME")
	if not cache_home or cache_home == "" then
		cache_home = (os.getenv("HOME") or "") .. "/.cache"
	end
	cache = cache_home .. "/hornero/smart-colors"
end

-- Applying a personality or nest renders appearance-hyprland.lua into the
-- Smart Colors cache. Load it on every evaluation (never via require's cache)
-- so `hyprctl reload` picks up changes; a missing or malformed file leaves
-- the factory defaults in effect.
local generated = loadfile(cache .. "/appearance-hyprland.lua")
if generated then
	pcall(generated)
end
