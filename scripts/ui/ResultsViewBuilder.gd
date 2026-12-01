@tool
class_name ResultsViewBuilder
extends RefCounted

## Shared builder for VictoryScreen and GameOverScreen End-of-Level Results UI.
## Prioritizes Time Taken & Attack Accuracy %, highlights Highest DPS, Damage Taken,
## Backstabs, and Dash Resets, de-emphasizes Enemies Defeated, and renders a
## Cyber-Glitch 1-5 Skull Threat Level gauge.


static func get_threat_palette(skulls: int, is_victory: bool) -> Dictionary:
	var tier := clampi(skulls, 1, 5)
	if tier >= 5:
		return {
			"accent": Color("#00e5ff"),
			"fill": Color("#061830"),
			"eye": Color("#a5f3fc"),
			"shadow": Color("#040b1e"),
			"is_highest": true,
		}
	if tier == 4:
		return {
			"accent": Color("#fbbf24"),
			"fill": Color("#1b130a"),
			"eye": Color("#fef08a"),
			"shadow": Color("#120b05"),
			"is_highest": false,
		}
	if tier == 3 and is_victory:
		return {
			"accent": Color("#c084fc"),
			"fill": Color("#1a1026"),
			"eye": Color("#f5d0fe"),
			"shadow": Color("#0d0816"),
			"is_highest": false,
		}
	if is_victory:
		return {
			"accent": Color("#cbd5e1"),
			"fill": Color("#101726"),
			"eye": Color("#e2e8f0"),
			"shadow": Color("#080d18"),
			"is_highest": false,
		}
	return {
		"accent": Color("#fb7185"),
		"fill": Color("#1d0c16"),
		"eye": Color("#fecdd3"),
		"shadow": Color("#10060c"),
		"is_highest": false,
	}


static func populate_results(
	host: VBoxContainer,
	summary: Dictionary,
	is_victory: bool,
	footer_extra: String = ""
) -> void:
	for child in host.get_children():
		child.queue_free()

	var skulls := int(summary.get("skulls", 1))
	var threat_title := str(summary.get("threat_title", "INITIATE"))
	var palette := get_threat_palette(skulls, is_victory)
	var accent: Color = palette["accent"]

	# 1. Cyber-Glitch Threat Skulls strip
	var threat_hdr := Label.new()
	threat_hdr.text = "THREAT LEVEL  //  %s" % threat_title
	threat_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	threat_hdr.add_theme_font_size_override("font_size", 14)
	threat_hdr.add_theme_color_override("font_color", accent)
	host.add_child(threat_hdr)

	var skull_strip := _CyberSkullStrip.new(skulls, palette)
	skull_strip.custom_minimum_size = Vector2(360, 48)
	host.add_child(skull_strip)

	# 2. Primary Highlight Row: Time Taken + Attack Accuracy %
	var hero_row := HBoxContainer.new()
	hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_row.add_theme_constant_override("separation", 14)
	host.add_child(hero_row)

	hero_row.add_child(_make_stat_card(
		"TIME TAKEN",
		str(summary.get("time_text", "00:00.0")),
		Color("#22d3ee"),
		true
	))
	var acc_val := "%.0f%%" % float(summary.get("accuracy_pct", 0.0))
	var shots_sub := "%d / %d hits" % [int(summary.get("shots_landed", 0)), int(summary.get("shots_fired", 0))]
	hero_row.add_child(_make_stat_card(
		"ATTACK ACCURACY",
		acc_val,
		Color("#a855f7"),
		true,
		shots_sub
	))

	# 3. Core Combat Performance Grid (2x2)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	host.add_child(grid)

	var peak_dps := "%.0f /s" % float(summary.get("highest_dps", 0.0))
	var dmg_taken := "%.0f" % float(summary.get("damage_taken", 0.0))
	var bs_count := "%d" % int(summary.get("backstabs", 0))
	var reset_count := "%d" % int(summary.get("dash_resets", 0))

	grid.add_child(_make_stat_card("HIGHEST DPS", peak_dps, Color("#f59e0b"), false))
	grid.add_child(_make_stat_card("DAMAGE TAKEN", dmg_taken, Color("#fb7185"), false))
	grid.add_child(_make_stat_card("BACKSTABS", bs_count, Color("#34d399"), false))
	grid.add_child(_make_stat_card("DASH RESETS", reset_count, Color("#38bdf8"), false))

	# 4. De-emphasized Secondary Footer (Enemies Defeated + Mark Pops + Extras)
	var killed := int(summary.get("enemies_defeated", 0))
	var pops := int(summary.get("mark_pops", 0))
	var footer_text := "Enemies Defeated: %d   •   Mark Pops: %d" % [killed, pops]
	if footer_extra != "":
		footer_text += "   •   " + footer_extra
	var footer := Label.new()
	footer.text = footer_text
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	host.add_child(footer)


static func _make_stat_card(
	title: String,
	value_text: String,
	accent: Color,
	is_priority: bool,
	subtitle: String = ""
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(220, 74) if is_priority else Vector2(220, 58)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := UITheme.make_panel_style(Color(accent.r, accent.g, accent.b, 0.78 if is_priority else 0.42), 14.0, 8.0, 9, 2 if is_priority else 1)
	if is_priority:
		st.bg_color = Color(accent.r * 0.14 + 0.05, accent.g * 0.14 + 0.07, accent.b * 0.14 + 0.12, 0.96)
	panel.add_theme_stylebox_override("panel", st)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var lbl_t := Label.new()
	lbl_t.text = title
	lbl_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_t.add_theme_font_size_override("font_size", 11)
	lbl_t.add_theme_color_override("font_color", accent if is_priority else UITheme.TEXT_SECONDARY)
	vbox.add_child(lbl_t)

	var lbl_v := Label.new()
	lbl_v.text = value_text
	lbl_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_v.add_theme_font_size_override("font_size", 24 if is_priority else 19)
	lbl_v.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	vbox.add_child(lbl_v)

	if subtitle != "":
		var lbl_s := Label.new()
		lbl_s.text = subtitle
		lbl_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_s.add_theme_font_size_override("font_size", 10)
		lbl_s.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		vbox.add_child(lbl_s)
	return panel


class _CyberSkullStrip extends Control:
	var _skulls: int = 1
	var _accent: Color = Color("#00e5ff")
	var _fill: Color = Color("#061830")
	var _eye: Color = Color("#a5f3fc")
	var _shadow: Color = Color("#040b1e")
	var _is_highest: bool = false
	var _time: float = 0.0

	func _init(skulls: int, palette: Dictionary) -> void:
		_skulls = clampi(skulls, 1, 5)
		_accent = palette.get("accent", Color("#00e5ff"))
		_fill = palette.get("fill", Color("#061830"))
		_eye = palette.get("eye", Color("#a5f3fc"))
		_shadow = palette.get("shadow", Color("#040b1e"))
		_is_highest = bool(palette.get("is_highest", false))

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var count := 5
		var spacing := 54.0
		var start_x := size.x * 0.5 - spacing * 2.0
		var cy := size.y * 0.5
		for i in range(count):
			var lit := i < _skulls
			var glitch_x := 0.0
			if lit and sin(_time * 13.0 + float(i) * 2.3) > 0.92:
				glitch_x = 2.4 * sin(_time * 47.0)
			var pos := Vector2(start_x + float(i) * spacing + glitch_x, cy)
			_draw_cyber_skull(pos, lit, glitch_x != 0.0)

	func _draw_cyber_skull(c: Vector2, lit: bool, glitching: bool) -> void:
		var fill := _fill if lit else Color("#0b0f1c")
		var rim := _accent if lit else Color("#334155")
		if lit and _is_highest:
			draw_colored_polygon(_skull_cranium_poly(c + Vector2(3.0, 3.0)), _shadow)
			_draw_skull_outline(c + Vector2(-1.8, 1.0), Color(1.0, 0.16, 0.44, 0.56))
			_draw_skull_outline(c + Vector2(2.0, 2.0), Color(0.0, 0.88, 1.0, 0.82))
		if glitching:
			# Chromatic split shadow layer on cyber-glitch frame
			_draw_skull_outline(c + Vector2(-2.2, 0.0), Color(0.0, 0.90, 1.0, 0.88))
			_draw_skull_outline(c + Vector2(2.2, 0.0), Color(1.0, 0.16, 0.44, 0.82))

		var cranium := _skull_cranium_poly(c)
		draw_colored_polygon(cranium, fill)
		draw_polyline(cranium + PackedVector2Array([cranium[0]]), rim, 2.2 if (lit and _is_highest) else (2.0 if lit else 1.3))

		var eye_col := _eye if lit else Color("#1e293b")
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-7.0, -4.0), c + Vector2(-2.0, -2.0), c + Vector2(-6.0, 1.0)
		]), eye_col)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(7.0, -4.0), c + Vector2(2.0, -2.0), c + Vector2(6.0, 1.0)
		]), eye_col)
		for tx in [-3.0, 0.0, 3.0]:
			draw_line(c + Vector2(tx, 7.5), c + Vector2(tx, 11.5), rim, 1.3)

	func _skull_cranium_poly(c: Vector2) -> PackedVector2Array:
		return PackedVector2Array([
			c + Vector2(-11.0, -4.0),
			c + Vector2(-8.0, -13.0),
			c + Vector2(8.0, -13.0),
			c + Vector2(11.0, -4.0),
			c + Vector2(8.0, 5.0),
			c + Vector2(6.0, 12.0),
			c + Vector2(-6.0, 12.0),
			c + Vector2(-8.0, 5.0),
		])

	func _draw_skull_outline(c: Vector2, col: Color) -> void:
		var poly := _skull_cranium_poly(c)
		poly.append(poly[0])
		draw_polyline(poly, col, 1.4)
