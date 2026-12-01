# Changelog

## [0.5.0] - 2026-12-01

### Changed
- Deliberate combat pacing rebalance in `BalanceConfig.gd` / `default_balance.tres`:
  - Slowed player walk speed (`310 -> 225`), normal projectile speed (`920 -> 620`), and basic attack interval (`0.24s -> 0.46s`) so basic kiting no longer dominates over abilities.
  - Tuned abilities for deliberate combo play: faster Rift Dagger repositioning CD (`4.5s -> 3.4s`) & stick window (`4.8s`), Hunter Dagger recharge (`4.0s -> 3.2s`) & dmg (`26 -> 30`), Shadow Dash CD (`6.5s -> 5.5s`) + `0.30s` i-frames, and stronger Mark pop payoff (`+52` burst, `-1.6s` CD, `+18` Ult).
  - Slowed enemy speeds, turn rates, projectile speed (`430 -> 295`), and extended telegraph/recovery windows (`MeleeHunter`, `RangedShooter`, `HeavyGuardian`) for fair, readable dodging.
- Adjusted `GameConfig.ARENA_RECT` (`y = 54..542`) and `HUD` layout presets (`y = 558..696`) so the bottom HUD never overlaps the playable arena floor.

## [0.4.0] - 2026-12-01

### Changed & Added
- Asymmetric Cyber-Ninja Main Menu (`MainMenu.tscn` / `MainMenu.gd`) with left-to-right dark gradient scrim, left-aligned `Continue` / `New Run` / `Settings` / `Quit` stack, and bottom-right compact Controls & Skills card.
- Living right-side `MenuShowcase` featuring cursor-tracking Cyber-Ninja silhouette, drifting spectral embers, rotating cyber-ritual sigils, and orbiting Rift Dagger.
- Targeted `cyber_glitch.gdshader` slice distortion triggered on menu option clicks on both the `SHADOW RIFT` logo and the character showcase.
- Reused `PauseMenu` cleanly in Settings mode from the Main Menu (`Back` button without mid-run actions), plus `SaveSystem.save_has_played` persistence for `Continue`.

## [0.3.0] - 2026-12-01

### Changed & Added
- Cohesive low-glare dark slate UI palette via shared `UITheme.gd`, custom styled buttons, progress bars, and aligned keybind table in `MainMenu`.
- Moved HP bar directly above the centered Skill Bar (`Classic Bottom-Center`) and replaced separate Ult bar with a `liquid_fill.gdshader` animated liquid Ult icon (`R`).
- Added skill slot hover tooltips (`SkillTooltip`), skill-ready flash + `skill_ready.wav` audio chime, soft crimson `danger_vignette.gdshader`, and 30ms micro-hitstop on Backstabs and Mark pops.
- Added tactical cursor `ReticleOverlay` and conditional rear Backstab crescent glint when inside stab cone & range.
- Added top-center Boss Health Bar and reusable SUPERHOT-inspired bold typographic `BossIntroOverlay` (`boss_glitch.gdshader` + `boss_slam.wav`).
- Added Gold `Reroll (20g)` and `[1/2/3]` keyboard card selection on `UpgradeScreen`, plus hiding HUD behind modal screens.

## [0.2.0] - 2026-12-01

### Added
- Progressive 4-step interactive tutorial (`TutorialManager` + `TutorialOverlay`) with safe Training Dummy, Skip button, and Settings replay toggle.
- Smooth `TransitionOverlay` curtain & banner between Areas plus `1.25s` breathing delay before Wave 1 spawns.
- Smooth fade/scale transition animations on `Esc` `PauseMenu` open and resume.
- `ability_icon.gdshader` desaturation + blur + dimmed styling for skills with 0 charges / cooldown, contrasted against crisp glowing ready icons.
- Cognitive upgrade card redesign with rarity tiers (`Common`–`Epic`), type icons, green benefit / red drawback color coding, `glass_assassin.tres`, and a subtle **"Decline all (+15 Gold)"** option.
- Rollback snapshot at `.checkpoints/godot-game-v0.1.0-baseline.zip`.

### Verified
- `test_run` passed 7/7 tests across `combat_systems` and `upgrades_and_save` in Godot 4.7.2.
- Live gameplay, tutorial UI, cooldown shader desaturation/blur, upgrade screen, Area 2 transition + gold reward, Game Over Ult carryover, and `Esc` Pause/Settings verified via `game_manage` and `editor_screenshot`.

## [0.1.0] - 2026-12-01

### Added
- Modular Godot 4.7 project scaffold under `godot-game/` with separated core, config, entities, abilities, combat, enemies, upgrades, effects, UI, and tests.
- Procedural dark shadow-neon arena across 5 progressive areas with Area 5 Final Guardian encounter.
- Non-blocking 1.35s supernatural Rebirth sequence on run start and Retry respawn.
- Player combat kit: projectile Normal Attack (close-range stab + rear-cone Backstab with crimson crit particles), Skill 1 Rift Dagger (sticky enemy/ground + blink), Skill 2 Hunter Dagger (2 charges, piercing Mark), Skill 3 Shadow Dash (cursor-targeted, i-frames, full CD reset on Marked pop), and Ult Blade Storm (AoE spin + unlimited Dash, charge persisted across death).
- Three dodging-focused enemy archetypes (`MeleeHunter`, `RangedShooter`, `HeavyGuardian`) with zero passive contact damage, red telegraphs, slow turn rates, and separated `EnemyVisuals`.
- Data-driven `.tres` upgrade system, dropped heal orbs, 19 synthesized `.wav` SFX assets, roguelike HUD, and `Esc` Pause/Settings menu with live Dev UI Switcher.
- Automated `McpTestSuite` unit tests in `tests/`.

### Known Issues
- Live Godot MCP runtime verification (`test_run`, `project_run`, `game_manage`, `editor_screenshot`) pending active Godot editor connection on `godot-game/`.
