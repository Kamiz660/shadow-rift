# Balance Values — Shadow Rift

All gameplay numbers below are read directly from `res://resources/balance/default_balance.tres` (`BalanceConfig`) and `res://resources/upgrades/*.tres` (`UpgradeData`).

## Player & Normal Attack

| Stat | Value |
| :--- | :--- |
| Move Speed | `225.0` px/s |
| Max Health | `100.0` |
| Hurtbox Radius | `14.0` px |
| Rebirth Duration | `1.35` s |
| Normal Attack Damage | `16.0` |
| Normal Attack Interval | `0.46` s |
| Normal Projectile Speed / Range | `620.0` px/s / `520.0` px |
| Close Stab Range / Multiplier | `155.0` px / `1.35x` |
| Backstab Multiplier / Rear Cone | `2.75x` / `125.0°` |

## Abilities, Mark & Ult

| Ability / System | Parameter | Value |
| :--- | :--- | :--- |
| **Skill 1: Rift Dagger** | Speed / Max Range | `920.0` px/s / `500.0` px |
| | Stick Duration / Cooldown | `4.8` s / `3.4` s |
| | Hit Damage / Blink Behind Offset | `20.0` / `48.0` px |
| | Blink Mark AoE Radius | `115.0` px |
| **Skill 2: Hunter Dagger** | Speed / Max Range | `980.0` px/s / `950.0` px |
| | Max Charges / Recharge Cooldown | `2` / `3.2` s |
| | Base Damage / Marked Target Bonus | `30.0` / `1.35x` |
| **Skill 3: Shadow Dash** | Dash Speed / Duration / I-Frames | `860.0` px/s / `0.22` s / `0.30` s |
| | Base Cooldown / Hit Radius / Damage | `5.5` s / `34.0` px / `14.0` |
| **Mark System** | Mark Duration | `6.5` s |
| | Pop Burst Damage / CD Reduction / Ult Gain | `52.0` / `1.6` s / `+18.0` |
| **Ult: Blade Storm** | Charge Required | `100.0` |
| | Charge Per Hit / Kill | `+2.5` / `+11.0` |
| | Duration / Radius | `5.5` s / `140.0` px |
| | Tick Interval / Damage Per Tick | `0.24` s / `20.0` |

## Enemies (Area 1 Base + Scaling)

Per-area scaling: `+22%` HP (`enemy_area_hp_scale = 0.22`) and `+12%` Damage (`enemy_area_damage_scale = 0.12`) per area past Area 1.

| Archetype | Base HP | Speed | Base Damage | Turn Speed | Telegraph | Recover | Cooldown |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **MeleeHunter** | `55.0` | `170.0` | `14.0` | `3.0` rad/s | `0.72` s | `0.62` s | `1.9` s |
| **RangedShooter** | `46.0` | `120.0` | `13.0` | `2.6` rad/s | `0.85` s | `0.60` s | `2.4` s |
| **HeavyGuardian** | `155.0` | `90.0` | `24.0` | `1.35` rad/s | `1.10` s | `0.85` s | `2.8` s |
| **Area 5 Final Boss** | `2.6x` Guardian HP | `90.0` | `1.2x` Guardian Dmg | `1.35` rad/s | `1.10` s | `0.85` s | `2.24` s |

## Healing, Pacing & Economy

- `area_intro_breather`: `1.25` s before Wave 1 spawns in each area
- `heal_pickup_amount`: `25.0` HP (`heal_drop_chance`: `22%` on enemy death)
- `spectral_elixir` upgrade card: `40.0` HP
- `upgrade_decline_gold`: `15` Gold when declining all offered upgrades
- `upgrade_reroll_cost`: `20` Gold to reroll offered upgrades

## Upgrades (`resources/upgrades/*.tres`)

| ID | Rarity | Category | Max Stacks | Effect |
| :--- | :--- | :--- | :--- | :--- |
| `crimson_edge` | Common | Stat | 4 | `+18%` damage |
| `phantom_stride` | Common | Stat | 3 | `+40` move speed, `+15%` attack speed |
| `void_vitality` | Common | Stat | 3 | `+30` max HP, `+25` HP heal |
| `spectral_elixir` | Common | Heal | 99 | Restores `40` HP |
| `ambush_mastery` | Uncommon | Stat | 3 | `+40%` backstab bonus multiplier |
| `temporal_flux` | Uncommon | Stat | 3 | `+22%` cooldown haste |
| `rift_shockwave` | Rare | Skill | 1 | Blink shockwave + knockback |
| `twin_quiver` | Rare | Skill | 2 | `+1` Hunter Dagger max charge, `+25%` Mark pop burst |
| `shadow_echo` | Rare | Skill | 1 | `+80%` Dash damage, applies Mark on unmarked targets |
| `soul_siphon` | Epic | Skill | 1 | Blade Storm heals `6` HP/kill, `+25%` Mark pop burst |
| `glass_assassin` | Epic | Stat | 1 | `+32%` damage, `+35%` backstab crit, `-20` max HP |
