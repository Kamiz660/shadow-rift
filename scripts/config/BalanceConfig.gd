@tool
class_name BalanceConfig
extends Resource

## Central balance configuration. Editing values in default_balance.tres updates
## combat, skills, marks, ultimate, enemies, and drops without touching code.

@export_group("Player")
@export var player_move_speed: float = 225.0
@export var player_max_health: float = 100.0
@export var player_hurtbox_radius: float = 14.0
@export var rebirth_duration: float = 1.35

@export_group("Normal Attack & Backstab")
@export var normal_attack_damage: float = 16.0
@export var normal_attack_interval: float = 0.46
@export var normal_projectile_speed: float = 620.0
@export var normal_projectile_range: float = 520.0
@export var normal_stab_range: float = 155.0
@export var normal_stab_multiplier: float = 1.35
@export var backstab_multiplier: float = 2.75
@export var backstab_cone_angle_deg: float = 125.0

@export_group("Skill 1 - Rift Dagger")
@export var rift_dagger_speed: float = 920.0
@export var rift_dagger_max_range: float = 500.0
@export var rift_dagger_stick_duration: float = 4.8
@export var rift_dagger_cooldown: float = 3.4
@export var rift_dagger_damage: float = 20.0
@export var rift_blink_behind_offset: float = 48.0
@export var rift_blink_mark_radius: float = 115.0

@export_group("Skill 2 - Hunter Dagger")
@export var hunter_dagger_speed: float = 980.0
@export var hunter_dagger_max_range: float = 950.0
@export var hunter_dagger_cooldown: float = 3.2
@export var hunter_dagger_max_charges: int = 2
@export var hunter_dagger_damage: float = 30.0
@export var hunter_dagger_marked_bonus_multiplier: float = 1.35

@export_group("Skill 3 - Shadow Dash")
@export var dash_speed: float = 860.0
@export var dash_duration: float = 0.22
@export var dash_iframe_duration: float = 0.30
@export var dash_cooldown: float = 5.5
@export var dash_hit_radius: float = 34.0
@export var dash_base_damage: float = 14.0

@export_group("Mark System")
@export var mark_duration: float = 6.5
@export var mark_pop_burst_damage: float = 52.0
@export var mark_pop_cooldown_reduction: float = 1.6
@export var mark_pop_ult_charge: float = 18.0

@export_group("Ult - Blade Storm")
@export var ult_charge_required: float = 100.0
@export var ult_charge_per_hit: float = 2.5
@export var ult_charge_per_kill: float = 11.0
@export var blade_storm_duration: float = 5.5
@export var blade_storm_radius: float = 140.0
@export var blade_storm_tick_interval: float = 0.24
@export var blade_storm_damage_per_tick: float = 20.0

@export_group("Enemies - Scaling")
@export var enemy_area_hp_scale: float = 0.22
@export var enemy_area_damage_scale: float = 0.12

@export_group("Enemies - MeleeHunter")
@export var melee_hunter_hp: float = 55.0
@export var melee_hunter_speed: float = 170.0
@export var melee_hunter_damage: float = 14.0
@export var melee_hunter_turn_speed: float = 3.0
@export var melee_hunter_attack_cooldown: float = 1.9
@export var melee_hunter_telegraph_duration: float = 0.72
@export var melee_hunter_lunge_speed: float = 490.0
@export var melee_hunter_lunge_duration: float = 0.27
@export var melee_hunter_lunge_range: float = 205.0
@export var melee_hunter_recover_duration: float = 0.62

@export_group("Enemies - RangedShooter")
@export var ranged_shooter_hp: float = 46.0
@export var ranged_shooter_speed: float = 120.0
@export var ranged_shooter_damage: float = 13.0
@export var ranged_shooter_turn_speed: float = 2.6
@export var ranged_shooter_attack_cooldown: float = 2.4
@export var ranged_shooter_telegraph_duration: float = 0.85
@export var ranged_shooter_projectile_speed: float = 295.0
@export var ranged_shooter_preferred_range: float = 370.0
@export var ranged_shooter_recover_duration: float = 0.60

@export_group("Enemies - HeavyGuardian")
@export var heavy_guardian_hp: float = 155.0
@export var heavy_guardian_speed: float = 90.0
@export var heavy_guardian_damage: float = 24.0
@export var heavy_guardian_turn_speed: float = 1.35
@export var heavy_guardian_attack_cooldown: float = 2.8
@export var heavy_guardian_telegraph_duration: float = 1.10
@export var heavy_guardian_slam_radius: float = 135.0
@export var heavy_guardian_recover_duration: float = 0.85
@export var final_boss_hp_multiplier: float = 2.6
@export var final_boss_slam_radius: float = 175.0

@export_group("Pickups, Pacing & Economy")
@export var area_intro_breather: float = 1.25
@export var heal_pickup_amount: float = 25.0
@export var heal_drop_chance: float = 0.22
@export var upgrade_heal_amount: float = 40.0
@export var upgrade_decline_gold: int = 15
@export var upgrade_reroll_cost: int = 20
