# Shadow Rift (Godot 4)

A fast-paced 2D top-down roguelike assassin arena game built in **Godot 4.7 (GDScript)** with a strict modular architecture separating gameplay logic, central configuration, visuals/VFX, audio, and UI.

## How to Run

1. Open **Godot 4.7+** (or click **Import** in the Godot Project Manager).
2. Select `godot-game/project.godot`.
3. Enable or verify the **Godot AI** plugin (**Project > Project Settings > Plugins > Godot AI**) if using MCP.
4. Press **F5** (Play Project) to launch `res://scenes/main.tscn`.

## Controls

| Action | Input |
| :--- | :--- |
| Move | `W` `A` `S` `D` |
| Normal Attack | `Left Click` (hold or tap) |
| Skill 1 — Rift Dagger | `Q` (Throw -> press `Q` again to Blink) |
| Skill 2 — Hunter Dagger | `E` (2 charges, piercing Mark shot) |
| Skill 3 — Shadow Dash | `Space` or `Shift` (dash to cursor; resets CD on Marked pass-through) |
| Ult — Blade Storm | `R` (AoE spin + unlimited Dash while active) |
| Pause / Settings / Dev UI | `Esc` |

## Project Overview

- **5 Progressive Areas** in a fixed `1280x720` dark shadow-neon arena, culminating in the Final Guardian encounter in Area 5.
- **Dodging-first combat:** Enemies deal zero passive contact damage and telegraph every lunge, shot, and slam with bright red ground warnings and slow turn speeds.
- **Backstab & Mark loops:** Blink behind enemies with Skill 1 or outmaneuver their turn speed for close-range **Backstabs**, and chain **Shadow Dash** resets by dashing through **Marked** enemies.
- **Persistent Ult Charge:** Ult charge carries over across Areas and across death (`user://save_state.cfg`) so you can break through tough encounters.
- **Dev UI Switcher (`Esc`):** Test 3 HUD layouts, 2 Ult meter styles, floating damage numbers, and debug Backstab/stab cones live at runtime.
