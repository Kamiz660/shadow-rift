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
@export var normal_attack_damage: float = 11.0
@export var normal_attack_interval: float = 0.50
@export var normal_projectile_speed: float = 580.0
@export var normal_projectile_range: float = 560.0
@export var normal_projectile_size_scale: float = 1.0
@export var normal_stab_range: float = 130.0
@export var normal_stab_multiplier: float = 1.55
@export var backstab_multiplier: float = 3.0
@export var backstab_cone_angle_deg: float = 125.0
@export var rifle_max_ammo: int = 6
@export var rifle_reload_per_melee_hit: int = 2
@export var rifle_reload_per_dash_hit: int = 3
@export var rifle_recoil_kick: float = 140.0
@export var melee_slash_range: float = 130.0
@export var melee_slash_arc_deg: float = 135.0

@export_group("Skill 1 - Rift Dagger")
@export var rift_dagger_speed: float = 1150.0
@export var rift_dagger_min_speed: float = 140.0
@export var rift_dagger_max_range: float = 440.0
@export var rift_dagger_stick_duration: float = 5.5
@export var rift_dagger_cooldown: float = 2.2
@export var rift_dagger_damage: float = 12.0
@export var rift_blink_behind_offset: float = 52.0
@export var rift_blink_mark_radius: float = 115.0
@export var rift_spin_radius: float = 85.0
@export var rift_spin_damage: float = 20.0
@export var rift_pickup_cooldown_refund: float = 0.40
@export var rift_teleport_slide_speed: float = 260.0
@export var rift_teleport_slide_duration: float = 0.16

@export_group("Skill 2 - Hunter Dagger")
@export var hunter_dagger_speed: float = 840.0
@export var hunter_dagger_max_range: float = 950.0
@export var hunter_dagger_cooldown: float = 3.0
@export var hunter_dagger_max_charges: int = 2
@export var hunter_dagger_damage: float = 26.0
@export var hunter_dagger_marked_bonus_multiplier: float = 1.40

@export_group("Skill 3 - Shadow Dash")
@export var dash_speed: float = 720.0
@export var dash_duration: float = 0.25
@export var dash_iframe_duration: float = 0.36
@export var dash_cooldown: float = 5.2
@export var dash_hit_radius: float = 36.0
@export var dash_base_damage: float = 18.0
@export var dash_empower_multiplier: float = 2.4
@export var dash_empower_duration: float = 2.5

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
@export var enemy_area_hp_scale: float = 0.34
@export var enemy_area_damage_scale: float = 0.16
@export var enemy_area_cadence_scale: float = 0.08
@export var area45_nonboss_slowdown: float = 1.38
@export var boss_summon_hp_scale: float = 0.45

@export_group("Enemies - MeleeHunter")
@export var melee_hunter_hp: float = 55.0
@export var melee_hunter_speed: float = 142.0
@export var melee_hunter_damage: float = 14.0
@export var melee_hunter_turn_speed: float = 3.0
@export var melee_hunter_attack_cooldown: float = 1.9
@export var melee_hunter_telegraph_duration: float = 0.72
@export var melee_hunter_lunge_speed: float = 490.0
@export var melee_hunter_lunge_duration: float = 0.27
@export var melee_hunter_lunge_range: float = 205.0
@export var melee_hunter_recover_duration: float = 0.62
@export var melee_hunter_gap_dash_cooldown: float = 3.2
@export var melee_hunter_gap_dash_speed: float = 390.0

@export_group("Enemies - RangedShooter")
@export var ranged_shooter_hp: float = 46.0
@export var ranged_shooter_speed: float = 54.0
@export var ranged_shooter_damage: float = 13.0
@export var ranged_shooter_turn_speed: float = 2.6
@export var ranged_shooter_attack_cooldown: float = 2.6
@export var ranged_shooter_telegraph_duration: float = 0.85
@export var ranged_shooter_projectile_speed: float = 295.0
@export var ranged_shooter_preferred_range: float = 430.0
@export var ranged_shooter_reposition_min_range: float = 225.0
@export var ranged_shooter_recover_duration: float = 0.75
@export var sniper_track_duration: float = 0.95
@export var sniper_lock_duration: float = 0.42
@export var sniper_bolt_speed: float = 960.0
@export var sniper_bolt_radius: float = 12.0
@export var sniper_damage: float = 26.0

@export_group("Enemies - HeavyGuardian")
@export var heavy_guardian_hp: float = 245.0
@export var heavy_guardian_speed: float = 62.0
@export var heavy_guardian_damage: float = 32.0
@export var heavy_guardian_turn_speed: float = 1.1
@export var heavy_guardian_attack_cooldown: float = 2.55
@export var heavy_guardian_telegraph_duration: float = 1.75
@export var heavy_guardian_slam_radius: float = 165.0
@export var heavy_guardian_recover_duration: float = 1.0
@export var final_boss_hp_multiplier: float = 3.6
@export var final_boss_damage_multiplier: float = 0.65
@export var final_boss_slam_radius: float = 215.0

@export_group("Enemies - VoidCleaver")
@export var void_cleaver_hp: float = 136.0
@export var void_cleaver_speed: float = 96.0
@export var void_cleaver_damage: float = 28.0
@export var void_cleaver_turn_speed: float = 1.45
@export var void_cleaver_attack_cooldown: float = 2.0
@export var void_cleaver_telegraph_duration: float = 1.05
@export var void_cleaver_cleave_radius: float = 165.0
@export var void_cleaver_cleave_angle_deg: float = 128.0
@export var void_cleaver_recover_duration: float = 0.90
@export var void_cleaver_jump_speed: float = 420.0
@export var void_cleaver_jump_cooldown: float = 3.1

@export_group("Pickups, Pacing & Economy")
@export var area_intro_breather: float = 1.25
@export var heal_pickup_amount: float = 25.0
@export var heal_drop_chance: float = 0.22
@export var upgrade_heal_amount: float = 40.0
@export var upgrade_decline_gold: int = 15
@export var upgrade_reroll_cost: int = 20
