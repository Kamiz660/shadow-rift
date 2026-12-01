# Game Design — Shadow Rift

## Core Gameplay Loop

1. **Interactive Tutorial & Breathing Pacing:** First-time runs open with a compact 4-step interactive tutorial in a safe arena (`Move [WASD]` -> `Normal Attack & Backstab [LMB]` -> `Rift Blink & Hunter Mark [Q]/[E]` -> `Dash Mark-Pop Reset [Space]` + `[R] Ult`) with a `Skip` button and a Settings replay toggle. Each area also opens with a smooth dimensional transition curtain (`TransitionOverlay`) and a `1.25s` breather before enemies spawn.
2. **Supernatural Rebirth Entrance:** Every run (and respawn on Retry) opens with a 1.35s spectral dimensional rebirth sequence around the assassin while allowing immediate movement.
3. **Area Progression (Areas 1–5):** Clear 2 escalating enemy waves per area inside a fixed open arena.
4. **Cognitive Roguelike Upgrade Draft:** Clearing an area presents 3 color-coded upgrade cards (rarity badge, small procedural icon, green benefit lines, red drawback lines if applicable, and an optional Heal card when wounded) plus a subdued bottom **"Decline all (+15 Gold)"** option for optionality.
5. **Area 5 Finale & Ult Carryover:** Defeat the Final Guardian (`HeavyGuardian` boss variant with radial shockwave rings) to claim Victory. Dying opens the Game Over screen; **Retry (Rebirth)** restarts from Area 1 while preserving your saved Ult charge (`user://save_state.cfg`).

## Player Abilities

### Normal Attack (`Left Click`)
- Fires a fast dagger projectile toward the mouse cursor.
- **Close Stab:** Hitting within `normal_stab_range` (`165px`) deals `1.25x` stab damage.
- **Backstab:** Hitting within `normal_stab_range` inside the enemy's `125°` rear cone deals `2.4x` damage with crimson blood/crit particle bursts (`BackstabCritEffect`) and no text spam.

### Skill 1 — Rift Dagger (`Q`)
- **First Press:** Throws a dagger toward the cursor (`470px` max range). Sticks into the first hit enemy (moving with them) or into the ground for `4.2s`.
- **Second Press:** Blinks the player directly to the dagger (positioning behind a stuck enemy) and applies **Mark** to the target and nearby enemies.

### Skill 2 — Hunter Dagger (`E`)
- Holds up to **2 charges** (base).
- Fires a fast piercing straight-line dagger (`1320 px/s`) that applies **Mark** to every enemy hit and deals `1.35x` bonus damage to already-Marked targets.

### Skill 3 — Shadow Dash (`Space` / `Shift`)
- Dashes toward the **mouse cursor** (`980 px/s`, `0.19s` dash, `0.25s` i-frames), passing cleanly through enemies and enemy attacks.
- High base cooldown (`6.5s`).
- **Mark Pop & Reset:** Passing through a **Marked** enemy pops the Mark for burst damage (`+42`), `-1.5s` cooldown reduction on Skills 1 & 2, `+16` Ult charge, and **immediately resets Shadow Dash's cooldown to `0`**.

### Ult — Blade Storm (`R`)
- Requires `100` Ult charge (earned from hits, kills, and Mark pops).
- Activates a `5.0s` spinning AoE blade aura (`140px` radius, `18` dmg every `0.22s`) AND grants **unlimited Shadow Dashes (`0` cooldown)** while active.

## Enemy Archetypes

All enemies follow **Move -> Red Telegraph -> Attack -> Recovery / Slow Turn Rate** with **zero passive contact damage**:

- **MeleeHunter:** Fast pursuer; telegraphs a red dash lane (`0.52s`) before lunging at `640 px/s`.
- **RangedShooter:** Maintains `~380px` distance; telegraphs an aim laser (`0.65s`) before firing single shots (Areas 1–2) or 3-shot spreads (Areas 3–5).
- **HeavyGuardian:** High-HP armored bruiser with slow turn rate (`1.7 rad/s`); telegraphs a large red circle (`0.85s`) before slamming (`135px` radius, `175px` + 8-orb ring for the Area 5 Finale boss).

## Upgrade Mechanics

All upgrades are `.tres` `UpgradeData` resources rolled by `UpgradeSelector`:
- **Stat Upgrades:** `crimson_edge` (+18% damage), `ambush_mastery` (+40% backstab multiplier), `phantom_stride` (+40 speed / +15% attack speed), `temporal_flux` (+22% cooldown haste), `void_vitality` (+30 max HP & +25 heal).
- **Skill Augments:** `rift_shockwave` (Skill 1 blink blast + knockback), `twin_quiver` (+1 Skill 2 charge & +25% Mark pop damage), `shadow_echo` (+80% Dash damage & applies Mark to unmarked enemies), `soul_siphon` (Blade Storm heals 6 HP/kill & +25% Mark pop damage).
- **Heal Card:** `spectral_elixir` (+40 HP), offered automatically when below full HP.
