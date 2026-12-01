@tool
class_name MarkSystem
extends RefCounted

## Independently tracks marked enemies and remaining mark durations.

signal mark_applied(target: Node, duration: float)
signal mark_popped(target: Node)
signal mark_expired(target_id: int)

var _marks: Dictionary = {}


func apply_mark(target: Node, duration: float, source: String = "") -> void:
	if target == null or not is_instance_valid(target):
		return
	var id := target.get_instance_id()
	_marks[id] = {
		"target": weakref(target),
		"remaining": maxf(0.1, duration),
		"duration": maxf(0.1, duration),
		"source": source,
	}
	mark_applied.emit(target, duration)
	var bus := _get_event_bus()
	if bus != null:
		bus.mark_applied.emit(id, duration)


func is_marked(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	return _marks.has(target.get_instance_id())


func get_remaining(target: Node) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var id := target.get_instance_id()
	if not _marks.has(id):
		return 0.0
	return float(_marks[id]["remaining"])


func get_ratio(target: Node) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var id := target.get_instance_id()
	if not _marks.has(id):
		return 0.0
	var entry: Dictionary = _marks[id]
	return clampf(float(entry["remaining"]) / maxf(0.01, float(entry["duration"])), 0.0, 1.0)


func pop_mark(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var id := target.get_instance_id()
	if not _marks.has(id):
		return false
	_marks.erase(id)
	mark_popped.emit(target)
	var bus := _get_event_bus()
	if bus != null:
		var pos := (target as Node2D).global_position if target is Node2D else Vector2.ZERO
		bus.mark_popped.emit(id, pos)
	return true


func clear_target(target: Node) -> void:
	if target == null:
		return
	_marks.erase(target.get_instance_id())


func clear_all() -> void:
	_marks.clear()


func active_count() -> int:
	return _marks.size()


func tick(delta: float) -> void:
	if delta <= 0.0 or _marks.is_empty():
		return
	var expired_ids: Array[int] = []
	for id in _marks.keys():
		var entry: Dictionary = _marks[id]
		var ref: WeakRef = entry["target"]
		var node: Variant = ref.get_ref()
		if node == null or not is_instance_valid(node):
			expired_ids.append(id)
			continue
		var rem := float(entry["remaining"]) - delta
		if rem <= 0.0:
			expired_ids.append(id)
		else:
			entry["remaining"] = rem
	var bus := _get_event_bus()
	for id in expired_ids:
		_marks.erase(id)
		mark_expired.emit(id)
		if bus != null:
			bus.mark_expired.emit(id)


static func _get_event_bus() -> Node:
	if Engine.is_editor_hint():
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameEvents")
