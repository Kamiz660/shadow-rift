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


func test_audio_manager_music_tracks_and_settings_persistence() -> void:
	for track_file in ["menu_theme.ogg", "combat_theme.ogg", "void_combat_theme.ogg", "boss_theme.ogg"]:
		var path := "res://assets/audio/music/%s" % track_file
		assert_true(ResourceLoader.exists(path), "Expected music track: %s" % path)
		var stream := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
		assert_true(stream != null, "Music track must load as AudioStreamOggVorbis: %s" % path)
		assert_true(stream.loop, "Music track must have seamless loop enabled in .import: %s" % path)
		assert_gt(stream.get_length(), 45.0, "Music track should be a full composed loop (>45s): %s" % path)

	var temp_path := "user://test_audio_settings_tmp.cfg"
	var settings := {
		"master_volume": 0.9,
		"sfx_volume": 0.8,
		"music_volume": 0.65,
		"muted": false,
	}
	assert_eq(SaveSystem.save_settings(settings, temp_path), OK)
	var loaded := SaveSystem.load_settings(temp_path)
	assert_true(absf(float(loaded.get("music_volume", 0.0)) - 0.65) < 0.001, "music_volume should persist via SaveSystem")
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))

	var pause_packed := ResourceLoader.load("res://scenes/ui/PauseMenu.tscn") as PackedScene
	assert_true(pause_packed != null, "PauseMenu.tscn must load cleanly")
	var pause_inst := pause_packed.instantiate()
	track(pause_inst)
	var music_slider := pause_inst.get_node_or_null("Center/Panel/VBox/SettingsGrid/MusicSlider") as HSlider
	assert_true(music_slider != null, "PauseMenu must expose MusicSlider in SettingsGrid")
