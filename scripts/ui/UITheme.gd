class_name UITheme
extends RefCounted

## Shared, low-glare dark slate UI styling helpers so all menus, cards,
## progress bars, and buttons share one cohesive visual language.

const BG_DARK := Color("#080b12")
const SURFACE := Color("#101624f2")
const SURFACE_ALT := Color("#161f32f2")
const BORDER_SUBTLE := Color("#2a364d")
const BORDER_FOCUS := Color("#475569")

const TEXT_PRIMARY := Color("#f1f5f9")
const TEXT_SECONDARY := Color("#94a3b8")
const TEXT_MUTED := Color("#64748b")

const ACCENT_PRIMARY := Color("#38bdf8")
const ACCENT_GOLD := Color("#e5b84b")
const ACCENT_SAGE := Color("#4ade80")
const ACCENT_ROSE := Color("#f87171")

const RARITY_PALETTE := {
	"Common": Color("#94a3b8"),
	"Uncommon": Color("#6ee7b7"),
	"Rare": Color("#7dd3fc"),
	"Epic": Color("#fcd34d"),
}


static func make_panel_style(border_col: Color = BORDER_SUBTLE, pad_h: float = 24.0, pad_v: float = 20.0, radius: int = 10, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SURFACE
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


static func style_button(btn: Button, variant: String = "secondary") -> void:
	if btn == null:
		return
	var normal_bg := Color("#182132")
	var hover_bg := Color("#233048")
	var press_bg := Color("#0f1522")
	var border := Color("#334155")
	var hover_border := Color("#64748b")
	var txt_col := TEXT_PRIMARY

	match variant:
		"primary":
			normal_bg = Color("#16394d")
			hover_bg = Color("#1e4d66")
			press_bg = Color("#0f2836")
			border = Color(ACCENT_PRIMARY, 0.55)
			hover_border = Color(ACCENT_PRIMARY, 0.9)
		"ghost":
			normal_bg = Color(0.08, 0.1, 0.16, 0.45)
			hover_bg = Color(0.14, 0.18, 0.27, 0.75)
			press_bg = Color(0.06, 0.08, 0.12, 0.8)
			border = Color(0.25, 0.31, 0.42, 0.45)
			hover_border = Color(0.45, 0.54, 0.68, 0.7)
			txt_col = TEXT_SECONDARY

	for state_name in ["normal", "hover", "pressed", "focus"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(7)
		st.set_border_width_all(1)
		st.content_margin_left = 14
		st.content_margin_right = 14
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		match state_name:
			"normal":
				st.bg_color = normal_bg
				st.border_color = border
			"hover", "focus":
				st.bg_color = hover_bg
				st.border_color = hover_border
			"pressed":
				st.bg_color = press_bg
				st.border_color = hover_border
		btn.add_theme_stylebox_override(state_name, st)

	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_progress_bar(bar: ProgressBar, fill_col: Color, track_col: Color = Color("#0b0f19")) -> void:
	if bar == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = track_col
	bg.border_color = Color("#1e293b")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(4)

	bar.modulate = Color.WHITE
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
