# Changelog

## [0.8.0] - 2026-12-02

### Changed & Added (Weapon Identity, Rifle Ammo, Dropped Q Blade, Clean Dash & AI Clarity)
- **Debug Level & Arena Style Selectors (`MainMenu.tscn/.gd`, `PauseMenu.tscn/.gd`, `RunManager.gd`, `WaveManager.gd`):** Added top-right Menu `Arena Style` + `Area/Boss` selector (`Style A: Cyber-Obsidian` listed first) and Pause Menu `Debug Jump to Level` (`Go`) for instant area testing (`Areas 1–5 + Malakor Boss`).
- **6-Bullet High-Action Rifle & Melee Slash Loop (`Player.gd`, `PlayerVisuals.gd`, `MeleeSlashEffect.gd/.tscn`, `HUD.gd`):** Added a 6-round Rifle magazine displayed in the lower-left HUD (`AmmoPanel`). Distant `LMB` shots fire fast supersonic tracer rounds with gun recoil + muzzle flash; close-range `LMB` (`<= 130px` or `0/6` ammo) executes a visible wide `MeleeSlashEffect` arc that restores `+2` bullets per hit (full `3.0x` Backstabs preserved), while `Shadow Dash` through any enemy restores `+3` bullets (full `6` on Mark pop).
- **Distinct Weapon Identity & Reworked `Q` Dropped Blade (`RiftDagger.gd`, `RiftDaggerObject.gd`, `Projectile.gd`):**
  - **`Q` Rift Blade:** Fast launch slowing smoothly with distance with a lighter flight trail, passing through enemies and resting on the floor as a wide spectral shortblade encircled by its tight AoE zone (`85px`, `20 dmg`). Second `[Q]` teleports + slides with slight inertia; walking into the AoE collects with the same AoE slash and refunds `40%` cooldown.
  - **`E` Hunter Dart:** Distinct needle-slim violet throwing dart silhouette with wide stabilizing fins.
- **Clean Behind-Only Dash Line Trails (`ShadowDash.gd`, `DashEffect.gd`):** Removed erroneous ahead-of-player / over-wall trail projection; `DashEffect` now renders strictly along `start_pos -> current_pos` so chained Mark-pop dashes trace sharp geometric lines across the arena.
- **Body-Matched Clear Enemy Telegraphs & AI Rework (`EnemyVisuals.gd`, `RangedShooterAI.gd`, `VoidCleaverAI.gd`, `MeleeHunterAI.gd`, `BalanceConfig.gd`):** Matched attack zones to enemy body hues (`coral`, `crimson`, `violet-magenta`, `amber`, `gold`) with translucent floor washes (`~5%`) so hero readability never drops when overlapping. Reworked Archers into slower/stationary Snipers with a 2-phase wide lock-on -> fast wider Sniper bolt, gave Cleavers a telegraphed **Jump-Cleave**, and gave Stalkers faster chase speed + gap-close micro-dash.

## [0.7.2] - 2026-12-02

### Changed & Added (Interactive Main Menu & Two-Layer Cyber Glitch)
- **Clean Italic Title + Divider (`ArcadeTitleLogo.gd`, `PixelGlitchFX.gd`):** Removed both subtitles under `SHADOW RIFT`, added a clean thin divider line beneath the wordmark, applied a `~9°` forward italic slant (`italic_tan = 0.16`), and added an irregular timed (`~2.8s–4.3s`) two-layer digital glitch effect (horizontal pixel-slice displacement + independent scattered rectangular dash fragmentation).
- **Spaced Hover-Glitch Menu Stack & Skull Emblem (`MainMenu.tscn/.gd`, `CyberGlitchButton.gd`, `MenuSkullLogo.gd`, `ResultsViewBuilder.gd`):** Increased title-to-button and button-to-button spacing (`18px`), added two-layer hover glitch bursts on buttons via `CyberGlitchButton`, added a single Cyber-Blue two-layer glitch skull crest in the empty bottom-left corner reusing `ResultsViewBuilder.draw_cyber_skull()`, and removed `ESC` from `CONTROLS & SKILLS`.
- **Interactive Menu Shooting, Pulsing Sigils & 7s Map Cycling (`MenuShowcase.gd`, `ArenaEnvironment.gd`, `GameEvents.gd`):** Expanded `MenuShowcase` to full-screen behind UI cards so clicking/holding LMB in open menu space fires cursor-aimed cyan daggers with `attack_throw` SFX and pixel border sparks, added hybrid sigil pulsing (breathing rings + double-heartbeat flares + sonar waves + shot kicks), and added smooth 7-second cycling across all 5 in-game map themes on the Main Menu.

## [0.7.1] - 2026-12-02

### Changed
- **Krillion-Inspired Main Menu Title (`ArcadeTitleLogo.gd`, `MainMenu.tscn/.gd`, `MenuShowcase.gd`):** Replaced the thin blurred/glitched label header with a heavy uppercase monospaced arcade display wordmark (`SHADOW RIFT`) featuring squared pixel-chamfered letterforms, generous horizontal tracking, crisp layered displacement shadows (midnight navy, electric cyan, and restrained hot-pink/crimson fringe), and a wide-tracked uppercase subtitle underneath (`CYBER-NINJA ACTION ROGUELITE`).
- **Cyber Blue Apex Threat Skulls (`ResultsViewBuilder.gd`):** Updated Rank 5 (`APEX PHANTOM`) Threat Level header and skulls to electric Cyber Blue (`#00e5ff`) with deep cyber-navy fill and subtle cyan/magenta displacement borders.
- **Audio Cleanup (`AudioManager.gd`, `PauseMenu.tscn/.gd`, `tools/generate_audio.py`):** Removed all procedural background music tracks (`assets/audio/music/*.wav`), dual music players, and `Music Volume` slider, retaining pooled Soulslike SFX cues.

## [0.7.0] - 2026-12-01

### Changed & Added (Soulslike Pacing, Pause Fix, Malakor Boss, Results Screen & Music)
- **True Pause & Boss Intro Freeze (`main.gd`, `main.tscn`, `WaveManager.gd`, `AudioManager.gd`):** Fixed `process_mode` inheritance so gameplay nodes (`Arena`, `RunManager`, `WaveManager`, `TutorialManager`, `AbilityManager`, `HUD`, `TutorialOverlay`) run as `PROCESS_MODE_PAUSABLE` while modal UIs and `AudioManager` run as `PROCESS_MODE_ALWAYS`, plus switched `WaveManager` timers to pause-aware `create_timer(..., false)`.
- **Methodical Soulslike Rebalance (`BalanceConfig.gd`, `default_balance.tres`, `Projectile.gd`):** Reduced player walk speed (`225 -> 130`), normal throw damage (`16 -> 9`), frequency (`0.46s -> 0.88s`), and speed (`620 -> 350`) while enlarging normal dagger hitbox (`1.6x` size scale / `radius 13`) and keeping lethal Stab (`1.45x`) & Backstab (`3.0x`) rewards. Lowered `Q` Rift Dagger CD (`3.4s -> 2.1s`), extended enemy windups (`1.15s–1.45s`) & recovery windows (`0.95s–1.25s`), and slowed enemy turning speeds.
- **Early Cleaver Enemy & Enemy Roster Clarity (`VoidCleaver.tscn`, `VoidCleaverAI.gd`, `CollisionSystem.gd`, `WaveManager.gd`):** Added `VoidCleaver` ("Cleaver") in Area 1 Wave 1 with a wide/long frontal arc cleave zone (`165px`, `128°`), widened `MeleeHunter` ("Stalker") lunge lane (`56px`), reduced `RangedShooter` ("Archer") spawn counts, and kept `HeavyGuardian` ("Juggernaut") wide slam telegraphs.
- **Ability Loop Separation (`RiftDagger.gd`, `RiftDaggerObject.gd`, `RiftSpinEffect.gd/.tscn`, `ShadowDash.gd`, `Player.gd`, `HUD.gd`):** Removed all Mark applications from `Q` Rift Dagger so `E` Hunter Dagger is the exclusive Mark source; `Q` arrival now unleashes a 360° spinning slash (`RiftSpinEffect` + `rift_spin` SFX). `Shadow Dash` now grants a `2.5s` one-hit `2.4x` basic-attack empowerment buff whenever dashing through any enemy (with HUD timer badge + hero aura) alongside upgraded silhouette afterimages (`DashEffect.gd`).
- **Malakor, The Severed Regent (`HeavyGuardianAI.gd`, `EnemyManager.gd`, `EnemyVisuals.gd`):** Renamed Area 5 Wave 2 Boss to **Malakor, The Severed Regent**, opening as a clean 1v1 duel with 4 alternating Soulslike patterns (*Regent's Verdict* cone cleave, *Shatter Slam* shockwave + sparse radial orbs, *Void Charge* lane dash, and bounded *Summon Vassals* anti-stall call) + Phase 2 (`<50% HP`) escalation and horned crimson-gold Sovereign visuals.
- **End-of-Level Results Screen (`RunMetrics.gd`, `ResultsViewBuilder.gd`, `VictoryScreen`, `GameOverScreen`):** Highlighted `Time Taken`, `Attack Accuracy %`, `Highest DPS` (2s rolling peak window), `Damage Taken`, `Backstabs`, and `Dash Resets`, de-emphasized fixed `Enemies Defeated`, added a procedural 1–5 **Cyber-Glitch Skull Threat Rating**, and added a disabled greyed-out `Next Level` button on Victory.
- **Energizing Music & Layered Soulslike SFX (`tools/generate_audio.py`, `AudioManager.gd`, `PauseMenu`):** Added dual-channel crossfading music playback with `Music Volume` slider (`combat_loop.wav` @ 142 BPM, `boss_malakor.wav` @ 152 BPM, `blade_storm_ult.wav` @ 166 BPM surge) plus distinct melee/ranged/heavy windup telegraphs, `rift_spin.wav`, `dash_empower.wav`, `malakor_summon.wav`, and hall-reverb `boss_slam.wav`.

## [0.6.0] - 2026-12-01

### Changed & Added (Code-Driven Visual Overhaul)
- **Git Version Control & Rollback:** Initialized local Git repository inside `godot-game/` with `.gitignore` (excluding `.godot/` cache), baseline commit `chore: baseline v0.5.0-rebalanced before visual overhaul`, and tag `v0.5.0-rebalanced` alongside `.checkpoints/RESTORE.md`.
- **Shared Procedural Texture & VFX Factories (`ProceduralTextures.gd`):** Synchronous `FastNoiseLite` seamless Perlin/Cellular textures, `GradientTexture2D` radial light/glow discs, tapered additive `Line2D` ribbon helper, and `ParticleProcessMaterial` burst builder with zero external PNGs.
- **Arena Environments (`ArenaEnvironment.gd` + Dev Switcher):** Extracted arena rendering out of `Arena.gd` into Style A (`arena_obsidian.gdshader`: cellular obsidian facets + sweeping circuit pulse) and Style B (`arena_void_fog.gdshader`: dual-octave void mist + combat-reactive ripple rings), framed with perimeter monoliths, corner brackets, rotating ritual sigils, and `GPUParticles2D` motes.
- **Player Visual Separation & 4 Rendering-Distinct Skins (`PlayerVisuals.gd`):** Extracted `_draw()` and Rebirth particles out of `Player.gd` into `PlayerVisuals` (shared with `MenuShowcase.gd`), adding Verlet `Line2D` cloth scarf, attack squash-stretch `Tween`, `AnimationPlayer` + `rebirth_dissolve.gdshader` Rebirth sequence, `GPUParticles2D` sparks, and 4 live-selectable skins (`CYBER_NINJA`, `SPECTRAL_HOLOGRAM` via `skin_hologram.gdshader`, `VOID_RONIN` via `FastNoiseLite` `Polygon2D` + `skin_void_ronin.gdshader`, `NEON_WIREFRAME` via additive gyroscope geometry).
- **Articulated Enemy Constructs & Death Dissolve (`EnemyVisuals.gd`, `EnemyBase.gd`):** Upgraded `MeleeHunter`, `RangedShooter`, and `HeavyGuardian` (+ Boss Sovereign) into multi-part animated constructs with flared fins/orbiting emitters/shield pauldrons + `enemy_dissolve_flash.gdshader` hit-flash and `0.24s` death dissolve without altering gameplay wave-clear timing.
- **Tapered `Line2D` Trails & `GPUParticles2D` VFX:** Replaced manual `draw_line` projectile trails with tapered `Line2D` ribbons (`Projectile.gd`), added oscillating energy tether + rotating rune rings to `RiftDaggerObject.gd`, and upgraded `BackstabCritEffect`, `HitEffect`, `TeleportEffect`, `DashEffect`, and `BladeStormEffect` with `GPUParticles2D`, `Line2D` arcs, and `Tween` choreography.
- **Embedded Subwindows (`project.godot`):** Enabled `window/subwindows/embed_subwindows=true` so `OptionButton` dropdowns scale natively inside the `1280x720` viewport.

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
