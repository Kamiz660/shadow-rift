@tool
class_name GameConfig
extends RefCounted

## Non-balance game constants: arena geometry, area progression themes, and UI presets.

const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const ARENA_RECT := Rect2(Vector2(64.0, 54.0), Vector2(1152.0, 488.0))
const TOTAL_AREAS := 5

enum HudLayoutPreset {
	CLASSIC_BOTTOM_CENTER = 0,
	TACTICAL_BOTTOM_LEFT = 1,
	MINIMAL_TOP_CORNER = 2,
}

enum UltMeterStyle {
	FLASHY_REACTOR_BAR = 0,
	CIRCULAR_RIFT_CORE = 1,
}

enum ArenaVisualStyle {
	AUTO_BY_AREA = 0,
	STYLE_A_CYBER_OBSIDIAN = 1,
	STYLE_B_REACTIVE_VOID = 2,
}

enum PlayerSkin {
	CYBER_NINJA = 0,
	SPECTRAL_HOLOGRAM = 1,
	VOID_RONIN = 2,
	NEON_WIREFRAME = 3,
}

enum BossVariant {
	COMBINED_REGENT = 0,
	APEX_CHIMERA = 1,
	VOID_EXECUTIONER = 2,
}

enum CombatMusicMode {
	OFF = 0,
	SUBTLE = 1,
	PROMINENT = 2,
}

const AREA_THEMES := {
	1: {
		"name": "Shadow Courtyard",
		"floor": Color("#0b0d14"),
		"grid": Color("#192033"),
		"border": Color("#38bdf8"),
		"accent": Color("#22d3ee"),
	},
	2: {
		"name": "Abyssal Vault",
		"floor": Color("#0e0b1a"),
		"grid": Color("#231c3d"),
		"border": Color("#818cf8"),
		"accent": Color("#a78bfa"),
	},
	3: {
		"name": "Crimson Sanctum",
		"floor": Color("#140b12"),
		"grid": Color("#2e1828"),
		"border": Color("#fb7185"),
		"accent": Color("#f43f5e"),
	},
	4: {
		"name": "Phantom Mire",
		"floor": Color("#091312"),
		"grid": Color("#142b29"),
		"border": Color("#34d399"),
		"accent": Color("#10b981"),
	},
	5: {
		"name": "Throne of Fractures",
		"floor": Color("#120c18"),
		"grid": Color("#2b1c36"),
		"border": Color("#fbbf24"),
		"accent": Color("#c084fc"),
	},
}


static func get_area_theme(area_index: int) -> Dictionary:
	var clamped := clampi(area_index, 1, TOTAL_AREAS)
	return AREA_THEMES.get(clamped, AREA_THEMES[1])
