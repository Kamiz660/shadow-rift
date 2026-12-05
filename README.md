# Shadow Rift (Godot 4.7)

A fast-paced 2D top-down roguelike arena action game built in **Godot 4.7 (GDScript, GL Compatibility)** with a modular separation across config, combat logic, shaders/VFX, audio packs, and UI.

## Setup (Godot 4.7 · GL Compatibility)

1. Open **Godot 4.7+** and import `godot-game/project.godot` (uses the **GL Compatibility** renderer for broad desktop support).
2. Verify **Project > Project Settings > Plugins > Godot AI** is enabled if using the in-editor MCP helper or test runner.
3. Press **F5** (Play Project) to launch `res://scenes/main.tscn`.

## Controls

| Action | Input |
| :--- | :--- |
| Move | `W` `A` `S` `D` |
| Rifle / Melee Primary | `Left Click` (hold or tap; ranged throw/shot vs close-range stab & Backstab) |
| Rift Blade | `Q` (Throw blade -> press `Q` again to Blink + Spin) |
| Hunter Harpoon | `E` (2 charges, piercing Mark shot) |
| Shadow Dash | `Space` (or `Shift`; dashes to cursor and resets cooldown on Marked pass-through) |
| Blade Storm | `R` (Ultimate AoE spin + unrestricted Dash while active) |
| Pause / Settings | `Esc` (Sound Pack Preset, per-ability SFX variants, music track, HUD/skin options) |

## Audio Assets & Generator Scripts (`tools/`)

All synthesized `.wav` sound effects (`assets/audio/sfx/`, `assets/audio/music_sfx/`) and `.ogg` tracks (`assets/audio/music/`) are procedural and reproducible via Python scripts in `tools/`:

- `tools/generate_sekiro_sfx.py` — Steel & Blade (Sekiro-inspired) physical impact, parry, and blade SFX pack (`VARIANT_SEKIRO`).
- `tools/generate_musical_combat_audio.py` — Warm acoustic instrument samples (`pluck_koto`, `warm_keys`, `cello_bass`) and `reactive_score_theme.ogg` used by the `Musical (Acoustic)` pack (`VARIANT_MUSICAL`).
- `tools/generate_sfx_variants.py` — `Kinetic Pulse` and `Heavy Rail` ability SFX variations.
- `tools/generate_audio.py` — Core SFX and music assets.
- `tools/generate_alt_music.py` & `tools/generate_cyber_ninja_music.py` — Alternative arena and boss music tracks.

## Tests

Automated test suites live in `tests/` (`tests/test_combat_systems.gd` and `tests/test_upgrades_and_save.gd`) and run via `McpTestRunner` inside Godot 4.7 headless or from the Godot AI test panel.
