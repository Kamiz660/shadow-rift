class_name WaveManager
extends Node

## Manages progressive waves within each Area (1..5), culminating in Area 5 Finale.

signal area_cleared(area_index: int)

const AREA_WAVES := {
	1: [
		[{"archetype": "melee_hunter"}, {"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}],
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}],
	],
	2: [
		[{"archetype": "melee_hunter"}, {"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}],
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}, {"archetype": "heavy_guardian"}],
	],
	3: [
		[{"archetype": "melee_hunter"}, {"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}],
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}, {"archetype": "heavy_guardian"}],
	],
	4: [
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}, {"archetype": "heavy_guardian"}],
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}, {"archetype": "heavy_guardian"}, {"archetype": "heavy_guardian"}],
	],
	5: [
		[{"archetype": "melee_hunter"}, {"archetype": "void_cleaver"}, {"archetype": "void_cleaver"}, {"archetype": "ranged_shooter"}, {"archetype": "heavy_guardian"}],
		[{"archetype": "heavy_guardian", "is_boss": true}],
	],
}

var current_area: int = 1
var current_wave: int = 0
var total_waves: int = 2
var _enemy_manager: EnemyManager = null
var _running: bool = false
var _generation: int = 0


func setup(enemy_manager: EnemyManager) -> void:
	_enemy_manager = enemy_manager
	if not _enemy_manager.all_enemies_cleared.is_connected(_on_all_enemies_cleared):
		_enemy_manager.all_enemies_cleared.connect(_on_all_enemies_cleared)


func start_area(area_index: int, initial_delay: float = 0.0, starting_wave_idx: int = 0) -> void:
	_generation += 1
	var gen := _generation
	current_area = clampi(area_index, 1, GameConfig.TOTAL_AREAS)
	var waves: Array = AREA_WAVES.get(current_area, AREA_WAVES[1])
	total_waves = waves.size()
	current_wave = clampi(starting_wave_idx, 0, maxi(0, total_waves - 1))
	_running = true
	GameEvents.area_started.emit(current_area, GameConfig.get_area_theme(current_area))
	if initial_delay > 0.05:
		GameEvents.wave_started.emit(current_area, current_wave, total_waves)
		var timer := get_tree().create_timer(initial_delay, false)
		timer.timeout.connect(func() -> void:
			if _generation == gen:
				_spawn_next_wave()
		)
	else:
		_spawn_next_wave()


func stop() -> void:
	_running = false
	_generation += 1


func _spawn_next_wave() -> void:
	if not _running or _enemy_manager == null:
		return
	var waves: Array = AREA_WAVES.get(current_area, AREA_WAVES[1])
	if current_wave >= waves.size():
		_running = false
		GameEvents.emit_sfx("area_clear")
		GameEvents.area_cleared.emit(current_area)
		area_cleared.emit(current_area)
		return

	var raw_specs: Array = waves[current_wave]
	var typed_specs: Array[Dictionary] = []
	for item in raw_specs:
		typed_specs.append(item)

	current_wave += 1
	GameEvents.wave_started.emit(current_area, current_wave, total_waves)
	_enemy_manager.spawn_wave(typed_specs, current_area)


func _on_all_enemies_cleared() -> void:
	if not _running:
		return
	var gen := _generation
	var timer := get_tree().create_timer(0.55, false)
	timer.timeout.connect(func() -> void:
		if _generation == gen:
			_spawn_next_wave()
	)
