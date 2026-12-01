@tool
class_name UpgradeSelector
extends RefCounted

## Rolls non-duplicate roguelike upgrade choices from UpgradeData resources.

const UPGRADES_DIR := "res://resources/upgrades/"


static func load_all_upgrades() -> Array[UpgradeData]:
	var list: Array[UpgradeData] = []
	var dir := DirAccess.open(UPGRADES_DIR)
	if dir == null:
		return list
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var res := load(UPGRADES_DIR + file_name)
			if res is UpgradeData:
				list.append(res)
		file_name = dir.get_next()
	dir.list_dir_end()
	return list


static func roll_choices(
	pool: Array[UpgradeData],
	manager: UpgradeManager,
	hp_ratio: float,
	count: int = 3,
	rng: RandomNumberGenerator = null
) -> Array[UpgradeData]:
	var local_rng := rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()

	var non_heal: Array[UpgradeData] = []
	var heal_cards: Array[UpgradeData] = []
	for upg in pool:
		if upg == null:
			continue
		if upg.category == "heal":
			heal_cards.append(upg)
			continue
		if manager != null and manager.get_stack_count(upg.id) >= upg.max_stacks:
			continue
		non_heal.append(upg)

	_shuffle_with_rng(non_heal, local_rng)
	var picked: Array[UpgradeData] = []

	var include_heal := hp_ratio < 0.99 and not heal_cards.is_empty()
	var target_non_heal := count - 1 if include_heal else count
	for upg in non_heal:
		if picked.size() >= target_non_heal:
			break
		picked.append(upg)

	if include_heal:
		picked.append(heal_cards[local_rng.randi() % heal_cards.size()])

	while picked.size() < count and non_heal.size() > picked.size():
		for upg in non_heal:
			if not picked.has(upg):
				picked.append(upg)
				break

	if picked.size() < count and not heal_cards.is_empty() and not picked.has(heal_cards[0]):
		picked.append(heal_cards[0])

	return picked


static func _shuffle_with_rng(items: Array[UpgradeData], rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := items[i]
		items[i] = items[j]
		items[j] = tmp
