class_name TutorialManager
extends Node

## Progressive 4-step interactive tutorial run before Area 1 Wave 1.
## Teaches: (1) WASD movement, (2) Basic dagger + Backstab,
## (3) Skill 1 Rift Blink & Skill 2 Hunter Mark, (4) Skill 3 Dash Mark-Pop Reset.

signal tutorial_finished(skipped: bool)

enum Step { INACTIVE, MOVE, ATTACK_BACKSTAB, SKILLS_MARK, DASH_RESET }

var step: Step = Step.INACTIVE
var active: bool = false

var _player: Player = null
var _enemy_manager: EnemyManager = null
var _ability_manager: AbilityManager = null
var _dummy: EnemyBase = null

var _last_player_pos: Vector2 = Vector2.ZERO
var _moved_distance: float = 0.0
var _normal_hits: int = 0
var _step_cooldown: float = 0.0


func start_tutorial(p_player: Player, p_enemies: EnemyManager, p_abilities: AbilityManager) -> void:
	_player = p_player
	_enemy_manager = p_enemies
	_ability_manager = p_abilities
	active = true
	_moved_distance = 0.0
	_normal_hits = 0
	_step_cooldown = 0.0
	_last_player_pos = _player.global_position

	_connect_signals()
	_enter_step(Step.MOVE)


func cancel_tutorial() -> void:
	_cleanup_dummy()
	active = false
	step = Step.INACTIVE
	_disconnect_signals()
	GameEvents.tutorial_step_changed.emit(false, 0, 4, "", "")


func skip_tutorial() -> void:
	if not active:
		return
	cancel_tutorial()
	tutorial_finished.emit(true)


func _process(delta: float) -> void:
	if not active or _player == null or not is_instance_valid(_player):
		return
	if _step_cooldown > 0.0:
		_step_cooldown -= delta
		return

	if step == Step.MOVE:
		var delta_dist := _player.global_position.distance_to(_last_player_pos)
		_last_player_pos = _player.global_position
		_moved_distance += delta_dist
		if _moved_distance >= 190.0:
			GameEvents.emit_sfx("ui_click")
			_enter_step(Step.ATTACK_BACKSTAB)
	elif step == Step.DASH_RESET:
		# Keep dummy Marked so player can practice Dash Mark-pop anytime
		if _dummy != null and is_instance_valid(_dummy) and _ability_manager != null:
			if not _ability_manager.mark_system.is_marked(_dummy):
				_ability_manager.mark_system.apply_mark(_dummy, 6.0, "tutorial")


func _enter_step(next_step: Step) -> void:
	step = next_step
	_step_cooldown = 0.28
	match step:
		Step.MOVE:
			GameEvents.tutorial_step_changed.emit(
				true, 1, 4,
				"STEP 1/4  •  MOVEMENT",
				"Use [W A S D] to move freely around the arena."
			)
		Step.ATTACK_BACKSTAB:
			_spawn_dummy()
			GameEvents.tutorial_step_changed.emit(
				true, 2, 4,
				"STEP 2/4  •  RIFLE, SLASH & BACKSTAB",
				"[Left Click] fires your 6-shot Rifle (slashes up close to reload +2!). Slash or shoot BEHIND the dummy for Backstab!"
			)
		Step.SKILLS_MARK:
			GameEvents.tutorial_step_changed.emit(
				true, 3, 4,
				"STEP 3/4  •  DROPPED BLADE & HUNTER DART",
				"Throw [Q] to drop a Rift Blade (press [Q] to blink+slide or walk its AoE to grab), then throw [E] Dart to MARK!"
			)
		Step.DASH_RESET:
			if _dummy != null and is_instance_valid(_dummy) and _ability_manager != null:
				_ability_manager.mark_system.apply_mark(_dummy, 6.0, "tutorial")
				_ability_manager.cooldown_system.reset_cooldown("skill_3")
			GameEvents.tutorial_step_changed.emit(
				true, 4, 4,
				"STEP 4/4  •  DASH RESET & ULT",
				"Press [SPACE] toward the Marked dummy to Dash through it & RESET Dash CD! ([R] = Blade Storm Ult)"
			)


func _spawn_dummy() -> void:
	_cleanup_dummy()
	if _enemy_manager == null:
		return
	_dummy = _enemy_manager.spawn_enemy("heavy_guardian", Vector2(880, GameConfig.ARENA_RECT.get_center().y), 1, false)
	if _dummy != null:
		_dummy.is_tutorial_dummy = true
		_dummy.facing_dir = Vector2.RIGHT


func _cleanup_dummy() -> void:
	if _enemy_manager != null:
		_enemy_manager.clear_all()
	_dummy = null


func _complete_tutorial() -> void:
	_cleanup_dummy()
	if _ability_manager != null:
		_ability_manager.reset_between_areas()
	active = false
	step = Step.INACTIVE
	_disconnect_signals()
	GameEvents.tutorial_step_changed.emit(false, 4, 4, "", "")
	GameEvents.emit_sfx("area_clear")
	tutorial_finished.emit(false)


func _on_damage_dealt(target: Node, _amount: float, is_backstab: bool, _is_mark_pop: bool, _hit_pos: Vector2) -> void:
	if not active or _step_cooldown > 0.0:
		return
	if step == Step.ATTACK_BACKSTAB and target == _dummy:
		_normal_hits += 1
		if is_backstab or _normal_hits >= 3:
			GameEvents.emit_sfx("ui_click")
			_enter_step(Step.SKILLS_MARK)


func _on_mark_applied(_target_id: int, _duration: float) -> void:
	if not active or _step_cooldown > 0.0:
		return
	if step == Step.SKILLS_MARK:
		GameEvents.emit_sfx("ui_click")
		_enter_step(Step.DASH_RESET)


func _on_vfx_requested(effect_name: String, _pos: Vector2, params: Dictionary) -> void:
	if not active or _step_cooldown > 0.0:
		return
	if step == Step.SKILLS_MARK and effect_name == "teleport" and str(params.get("phase", "")) == "arrive":
		GameEvents.emit_sfx("ui_click")
		_enter_step(Step.DASH_RESET)


func _on_mark_popped(_target_id: int, _world_pos: Vector2) -> void:
	if not active or _step_cooldown > 0.0:
		return
	if step == Step.DASH_RESET:
		_complete_tutorial()


func _connect_signals() -> void:
	if not GameEvents.damage_dealt.is_connected(_on_damage_dealt):
		GameEvents.damage_dealt.connect(_on_damage_dealt)
	if not GameEvents.mark_applied.is_connected(_on_mark_applied):
		GameEvents.mark_applied.connect(_on_mark_applied)
	if not GameEvents.vfx_requested.is_connected(_on_vfx_requested):
		GameEvents.vfx_requested.connect(_on_vfx_requested)
	if not GameEvents.mark_popped.is_connected(_on_mark_popped):
		GameEvents.mark_popped.connect(_on_mark_popped)


func _disconnect_signals() -> void:
	if GameEvents.damage_dealt.is_connected(_on_damage_dealt):
		GameEvents.damage_dealt.disconnect(_on_damage_dealt)
	if GameEvents.mark_applied.is_connected(_on_mark_applied):
		GameEvents.mark_applied.disconnect(_on_mark_applied)
	if GameEvents.vfx_requested.is_connected(_on_vfx_requested):
		GameEvents.vfx_requested.disconnect(_on_vfx_requested)
	if GameEvents.mark_popped.is_connected(_on_mark_popped):
		GameEvents.mark_popped.disconnect(_on_mark_popped)
