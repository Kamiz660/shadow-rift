# Architecture — Shadow Rift

## Directory Structure

```text
godot-game/
  project.godot
  addons/godot_ai/           # Godot AI MCP plugin + McpTestRunner
  scenes/
    main.tscn                # Root coordinator + Managers + UI layers
    arena/Arena.tscn         # Arena bounds, ArenaEnvironment renderer, entity layers, Camera2D
    entities/                # Player (+ PlayerVisuals), Projectile, RiftDaggerProjectile, HealPickup
    enemies/                 # EnemyBase + inherited MeleeHunter (Stalker), VoidCleaver (Cleaver), RangedShooter (Archer), HeavyGuardian (Juggernaut / Boss Malakor)
    effects/                 # TeleportEffect, RiftSpinEffect, DashEffect, HitEffect, BackstabCritEffect, BladeStormEffect
    ui/                      # HUD, MainMenu (+ MenuShowcase sharing PlayerVisuals), PauseMenu (Settings + Music/SFX + Skin/Style switcher), TutorialOverlay, TransitionOverlay, UpgradeScreen, GameOverScreen, VictoryScreen (+ ResultsViewBuilder)
  scripts/
    main.gd
    arena/                   # Arena (physics/camera), ArenaEnvironment (Style A/B procedural renderer), ReticleOverlay
    core/                    # GameEvents (Autoload), AudioManager (Autoload SFX + Music crossfader), SaveSystem, RunManager, RunMetrics, WaveManager, TutorialManager, VFXManager
    config/                  # BalanceConfig, GameConfig, ControlsConfig
    entities/                # Player (logic + Dash Empower), PlayerVisuals (skins/scarf/Rebirth rig), Projectile, RiftDaggerObject, HealPickup
    abilities/               # AbilityBase, AbilityManager, RiftDagger (Movement + Arrival Spin), HunterDagger (Sole Mark source), ShadowDash, BladeStorm
    combat/                  # DamageSystem, CollisionSystem (+ cone queries), MarkSystem, CooldownSystem, MovementSystem
    enemies/                 # EnemyBase, MeleeHunterAI, VoidCleaverAI, RangedShooterAI, HeavyGuardianAI (Juggernaut + Malakor Boss), EnemyVisuals, EnemyManager
    effects/                 # GPUParticles2D + Line2D + Tween effect controllers
    upgrades/                # UpgradeData, UpgradeManager, UpgradeSelector
    ui/                      # UI controllers + ResultsViewBuilder (presentation only)
    utils/                   # MathUtils, VectorUtils, ProceduralTextures (FastNoiseLite, GradientTexture2D, Particle/Line2D factories)
  tools/
    generate_audio.py        # Offline procedural generator for high-paced synthwave BGM loops & layered SFX
  assets/
    shaders/                 # GL Compatibility CanvasItem shaders (arena_obsidian, arena_void_fog, rebirth_dissolve, skin_hologram, skin_void_ronin, enemy_dissolve_flash, ability_icon, liquid_fill, danger_vignette, boss_glitch, cyber_glitch)
    audio/
      music/*.wav            # combat_loop.wav, boss_malakor.wav, blade_storm_ult.wav
      sfx/*.wav              # Combat & enemy telegraph SFX
  resources/
    balance/default_balance.tres
    upgrades/*.tres
  tests/                     # McpTestSuite automated tests
```

## System Responsibilities & Communication

- **`GameEvents` (Autoload):** Decoupled signal bus carrying VFX, SFX, camera shake, damage/kill notifications, mark events, HP/Ult updates, wave events, and live Dev UI / Skin / Arena Style settings.
- **`BalanceConfig` (`default_balance.tres`):** Single source of truth for all gameplay tuning constants.
- **`AbilityManager`:** Owns the 4 ability objects (`RiftDagger`, `HunterDagger`, `ShadowDash`, `BladeStorm`), `CooldownSystem`, `MarkSystem`, and persistent `ult_charge`.
- **`Player` + `PlayerVisuals`:** `Player.gd` owns physics, combat inputs, HP, and ability triggers; `PlayerVisuals.gd` renders 4 selectable hero skins (`CYBER_NINJA`, `SPECTRAL_HOLOGRAM`, `VOID_RONIN`, `NEON_WIREFRAME`), physics `Line2D` scarf, `AnimationPlayer` + shader Rebirth sequence, and `GPUParticles2D` — and is shared directly with `MenuShowcase`.
- **`Arena` + `ArenaEnvironment`:** `Arena.gd` manages walls, entity layers, and screen-shake; `ArenaEnvironment.gd` renders Style A (`arena_obsidian.gdshader`) and Style B (`arena_void_fog.gdshader`) procedural backgrounds with combat-reactive ripples.
- **`DamageSystem` + `CollisionSystem`:** Shared static combat pipeline. Normal attacks, Hunter Daggers, Rift Daggers, Blade Storm, and Dash Mark pops all call `DamageSystem` rather than reimplementing hit math.
- **`EnemyBase` + `*AI.gd` + `EnemyVisuals.gd`:** Strict MVC/ECS-like split—`EnemyBase` owns physics/HP/facing, `*AI.gd` implements state transitions and telegraph data, and `EnemyVisuals.gd` renders articulated construct parts, `enemy_dissolve_flash.gdshader` hit-flash/death dissolve, telegraphs, HP bars, and Mark indicators.
- **`UpgradeData` + `UpgradeManager` + `UpgradeSelector`:** Purely resource-driven progression; abilities query `UpgradeManager` multipliers/augments uniformly.
- **`UI` (`HUD`, `PauseMenu`, `UpgradeScreen`, etc.):** Zero combat math; reads state/signals and emits player intents (`start_requested`, `upgrade_selected`, `retry_requested`).
