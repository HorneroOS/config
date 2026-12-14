-- Kawaii animation profile: playful lively spring curves with gentle bounce
-- overshoot, soft popin 75%, and smooth slidefade transitions.
-- Keep one profile module selected at startup; loading multiple profiles
-- would overwrite curves and animation leaves with colliding names.
-- Speed values are deciseconds (1 ds = 100 ms).
-- luacheck: globals hl

hl.curve("mochi", {
	type = "bezier",
	points = { { 0.18, 1.24 }, { 0.32, 1.0 } },
})

hl.curve("puffy", {
	type = "bezier",
	points = { { 0.22, 1.16 }, { 0.36, 1.0 } },
})

hl.curve("sparkle", {
	type = "bezier",
	points = { { 0.14, 0.92 }, { 0.28, 1.0 } },
})

hl.curve("ribbon", {
	type = "bezier",
	points = { { 0.24, 0.96 }, { 0.34, 1.0 } },
})

hl.curve("pastel", {
	type = "bezier",
	points = { { 0.12, 0.86 }, { 0.26, 1.0 } },
})

hl.animation({
	leaf = "windows",
	enabled = true,
	speed = 7,
	bezier = "mochi",
	style = "popin 75%",
})

hl.animation({
	leaf = "windowsIn",
	enabled = true,
	speed = 7,
	bezier = "mochi",
	style = "popin 75%",
})

hl.animation({
	leaf = "windowsOut",
	enabled = true,
	speed = 6,
	bezier = "pastel",
	style = "popin 75%",
})

hl.animation({
	leaf = "windowsMove",
	enabled = true,
	speed = 7,
	bezier = "puffy",
	style = "slide",
})

hl.animation({
	leaf = "border",
	enabled = true,
	speed = 9,
	bezier = "sparkle",
})

hl.animation({
	leaf = "borderangle",
	enabled = true,
	speed = 45,
	bezier = "ribbon",
	style = "loop",
})

hl.animation({
	leaf = "fade",
	enabled = true,
	speed = 6,
	bezier = "pastel",
})

hl.animation({
	leaf = "fadeIn",
	enabled = true,
	speed = 7,
	bezier = "sparkle",
})

hl.animation({
	leaf = "fadeOut",
	enabled = true,
	speed = 6,
	bezier = "pastel",
})

hl.animation({
	leaf = "fadeSwitch",
	enabled = true,
	speed = 6,
	bezier = "sparkle",
})

hl.animation({
	leaf = "fadeShadow",
	enabled = true,
	speed = 7,
	bezier = "pastel",
})

hl.animation({
	leaf = "fadeDim",
	enabled = true,
	speed = 7,
	bezier = "pastel",
})

hl.animation({
	leaf = "workspaces",
	enabled = true,
	speed = 8,
	bezier = "puffy",
	style = "slidefade 20%",
})

hl.animation({
	leaf = "specialWorkspace",
	enabled = true,
	speed = 7,
	bezier = "mochi",
	style = "slidefadevert 20%",
})

hl.animation({
	leaf = "layers",
	enabled = true,
	speed = 5,
	bezier = "sparkle",
	style = "popin 85%",
})

hl.animation({
	leaf = "layersIn",
	enabled = true,
	speed = 6,
	bezier = "puffy",
	style = "popin 85%",
})

hl.animation({
	leaf = "layersOut",
	enabled = true,
	speed = 5,
	bezier = "pastel",
	style = "fade",
})

hl.animation({
	leaf = "fadeLayersIn",
	enabled = true,
	speed = 5,
	bezier = "sparkle",
})

hl.animation({
	leaf = "fadeLayersOut",
	enabled = true,
	speed = 5,
	bezier = "pastel",
})

hl.animation({
	leaf = "fadePopupsIn",
	enabled = true,
	speed = 4,
	bezier = "sparkle",
})

hl.animation({
	leaf = "fadePopupsOut",
	enabled = true,
	speed = 4,
	bezier = "pastel",
})

-- Prevent compositor layer animations from double-animating QuickShell surfaces.
hl.layer_rule({
	name = "hornero-shell-no-anim",
	match = { namespace = "^hornero-.*$" },
	no_anim = true,
})
