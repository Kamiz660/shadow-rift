@tool
extends McpTestSuite


func suite_name() -> String:
	return "upgrades_and_save"


func test_upgrade_manager_stacks_and_augments() -> void:
	var mgr := UpgradeManager.new()

	var u1 := UpgradeData.new()
	u1.id = "dmg_up"
	u1.category = "stat"
	u1.max_stacks = 2
	u1.damage_mult_add = 0.2

	var u2 := UpgradeData.new()
	u2.id = "echo"
	u2.category = "skill"
	u2.max_stacks = 1
	u2.augments = PackedStringArray(["dash_shadow_echo"])

	mgr.apply_upgrade(u1)
	mgr.apply_upgrade(u1)
	mgr.apply_upgrade(u1) # Over max_stacks=2 should be ignored
	mgr.apply_upgrade(u2)

	assert_eq(mgr.get_stack_count("dmg_up"), 2)
	assert_true(absf(mgr.damage_mult - 1.4) < 0.001, "Expected 1.4x damage multiplier")
	assert_true(mgr.has_augment("dash_shadow_echo"))


func test_upgrade_selector_includes_heal_when_wounded() -> void:
	var pool := UpgradeSelector.load_all_upgrades()
	assert_gt(pool.size(), 9, "Expected upgrade resources in res://resources/upgrades/")
	for upg in pool:
		assert_false(upg.rarity.is_empty(), "Every upgrade must declare rarity")
		assert_false(upg.icon_id.is_empty(), "Every upgrade must declare icon_id")
		assert_gt(upg.benefits.size(), 0, "Every upgrade must declare concise scannable benefits")

	var mgr := UpgradeManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345

	var choices := UpgradeSelector.roll_choices(pool, mgr, 0.5, 3, rng)
	assert_eq(choices.size(), 3)

	var has_heal := false
	var ids: Array[String] = []
	for c in choices:
		assert_false(ids.has(c.id), "Rolled choices must not contain duplicates")
		ids.append(c.id)
		if c.category == "heal":
			has_heal = true
	assert_true(has_heal, "Wounded player should receive an optional heal choice")


func test_save_system_persists_ult_charge_to_temp_file() -> void:
	var temp_path := "user://test_save_state_tmp.cfg"
	var err := SaveSystem.save_ult_charge(67.5, temp_path)
	assert_eq(err, OK)
	var loaded := SaveSystem.load_ult_charge(temp_path)
	assert_true(absf(loaded - 67.5) < 0.01, "Ult charge should persist across save/load")
	assert_false(SaveSystem.load_has_played(temp_path), "Fresh save should default has_played=false")
	SaveSystem.save_has_played(true, temp_path)
	assert_true(SaveSystem.load_has_played(temp_path), "has_played flag should persist")
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
