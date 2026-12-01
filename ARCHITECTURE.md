# Architecture — Shadow Rift

## Directory Structure

```text
godot-game/
  project.godot
  addons/godot_ai/           # Godot AI MCP plugin + McpTestRunner
  scenes/
    main.tscn                # Root coordinator + Managers + UI layers
    arena/Arena.tscn         # Arena bounds, grid renderer, entity layers, Camera2D
    entities/                # Player, Projectile, RiftDaggerProjectile, HealPickup
    enemies/                 # EnemyBase + inherited MeleeHunter, RangedShooter, HeavyGuardian
    effects/                 # TeleportEffect, DashEffect, HitEffect, BackstabCritEffect, BladeStormEffect
    ui/                      # HUD (+ ability_icon.gdshader), MainMenu, PauseMenu (animated), TutorialOverlay, TransitionOverlay, UpgradeScreen, GameOverScreen, VictoryScreen
  scripts/
    main.gd
    arena/Arena.gd
    core/                    # GameEvents (Autoload), AudioManager (Autoload), SaveSystem, RunManager, WaveManager, TutorialManager, VFXManager
    config/                  # BalanceConfig, GameConfig, ControlsConfig
    entities/                # Player, Projectile, RiftDaggerObject, HealPickup
    abilities/               # AbilityBase, AbilityManager, RiftDagger, HunterDagger, ShadowDash, BladeStorm
    combat/                  # DamageSystem, CollisionSystem, MarkSystem, CooldownSystem, MovementSystem
    enemies/                 # EnemyBase, MeleeHunterAI, RangedShooterAI, HeavyGuardianAI, EnemyVisuals, EnemyManager
    effects/                 # Effect node scripts
    upgrades/                # UpgradeData, UpgradeManager, UpgradeSelector
    ui/                      # UI controllers (presentation only)
    utils/                   # MathUtils, VectorUtils
  resources/
    balance/default_balance.tres
    upgrades/*.tres
  assets/audio/sfx/*.wav
  tests/                     # McpTestSuite automated tests
```

## System Responsibilities & Communication

- **`GameEvents` (Autoload):** Decoupled signal bus carrying VFX, SFX, camera shake, damage/kill notifications, mark events, HP/Ult updates, wave events, and live Dev UI settings.
- **`BalanceConfig` (`default_balance.tres`):** Single source of truth for all gameplay tuning constants.
- **`AbilityManager`:** Owns the 4 ability objects (`RiftDagger`, `HunterDagger`, `ShadowDash`, `BladeStorm`), `CooldownSystem`, `MarkSystem`, and persistent `ult_charge`.
- **`DamageSystem` + `CollisionSystem`:** Shared static combat pipeline. Normal attacks, Hunter Daggers, Rift Daggers, Blade Storm, and Dash Mark pops all call `DamageSystem` rather than reimplementing hit math.
- **`EnemyBase` + `*AI.gd` + `EnemyVisuals.gd`:** Strict MVC/ECS-like split—`EnemyBase` owns physics/HP/facing, `*AI.gd` implements state transitions and telegraph data, and `EnemyVisuals.gd` only reads state to render shapes, telegraphs, HP bars, and Mark indicators.
- **`UpgradeData` + `UpgradeManager` + `UpgradeSelector`:** Purely resource-driven progression; abilities query `UpgradeManager` multipliers/augments uniformly.
- **`UI` (`HUD`, `PauseMenu`, `UpgradeScreen`, etc.):** Zero combat math; reads state/signals and emits player intents (`start_requested`, `upgrade_selected`, `retry_requested`).
