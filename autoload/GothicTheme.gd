extends Node
## Bloodveil UI system: restrained obsidian surfaces, warm ivory type, and blood-red accents.

var theme: Theme

const FONT_UI: Font = preload("res://assets/fonts/Inter[opsz,wght].ttf")
const FONT_DISPLAY: Font = preload("res://assets/fonts/Cinzel[wght].ttf")

const COL_BG_DARK := Color(0.026, 0.028, 0.044, 0.97)
const COL_BG_MID := Color(0.055, 0.048, 0.065, 0.96)
const COL_BG_HOVER := Color(0.12, 0.046, 0.071, 0.98)
const COL_BG_PRESS := Color(0.21, 0.035, 0.058, 1.0)
const COL_CRIMSON := Color(0.74, 0.075, 0.16, 1.0)
const COL_CRIMSON_GLOW := Color(0.98, 0.20, 0.27, 1.0)
const COL_GOLD := Color(0.82, 0.68, 0.39, 1.0)
const COL_IRON := Color(0.25, 0.22, 0.28, 1.0)
const COL_TEXT := Color(0.94, 0.92, 0.89, 1.0)
const COL_TEXT_MUTED := Color(0.64, 0.64, 0.68, 1.0)

func _ready() -> void:
	theme = _build_theme()

func apply_to(ctrl: Control) -> void:
	if ctrl:
		ctrl.theme = theme

func make_panel_style(border_col: Color = COL_CRIMSON, bg_col: Color = COL_BG_DARK, border_w: int = 2, pad: int = 18) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_width_top = border_w + 1
	st.set_corner_radius_all(10)
	st.set_content_margin_all(pad)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	st.shadow_size = 18
	st.shadow_offset = Vector2(0, 6)
	return st

func make_gothic_button(text: String, accent: bool = false, min_h: int = 44) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.theme = theme
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if accent:
		var norm := _make_btn_box(Color(0.25, 0.035, 0.075, 0.98), COL_CRIMSON, 1)
		var hov := _make_btn_box(Color(0.34, 0.055, 0.09, 1.0), COL_GOLD, 1)
		var prs := _make_btn_box(Color(0.16, 0.022, 0.05, 1.0), COL_CRIMSON_GLOW, 1)
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", prs)
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.88))
		b.add_theme_color_override("font_hover_color", COL_GOLD)
	b.mouse_entered.connect(func():
		if not b.disabled:
			AudioSynth.play_ui_hover()
	)
	b.pressed.connect(func():
		AudioSynth.play_ui_click()
	)
	return b

func _make_btn_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_corner_radius_all(8)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 9
	st.content_margin_bottom = 9
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 3)
	return st

func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT_UI
	t.default_font_size = 15

	# Buttons
	t.set_stylebox("normal", "Button", _make_btn_box(COL_BG_MID, COL_IRON, 1))
	t.set_stylebox("hover", "Button", _make_btn_box(COL_BG_HOVER, COL_CRIMSON_GLOW, 2))
	t.set_stylebox("pressed", "Button", _make_btn_box(COL_BG_PRESS, COL_GOLD, 2))
	t.set_stylebox("disabled", "Button", _make_btn_box(Color(0.05, 0.04, 0.06, 0.7), Color(0.2, 0.17, 0.22, 0.6), 1))
	t.set_stylebox("focus", "Button", _make_btn_box(COL_BG_HOVER, COL_GOLD, 2))
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", COL_GOLD)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.48))
	t.set_font_size("font_size", "Button", 15)

	# OptionButton
	t.set_stylebox("normal", "OptionButton", _make_btn_box(COL_BG_MID, COL_IRON, 1))
	t.set_stylebox("hover", "OptionButton", _make_btn_box(COL_BG_HOVER, COL_CRIMSON, 1))
	t.set_color("font_color", "OptionButton", COL_TEXT)

	# LineEdit
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.04, 0.025, 0.055, 0.95)
	le.border_color = COL_IRON
	le.set_border_width_all(1)
	le.set_corner_radius_all(3)
	le.set_content_margin_all(8)
	var le_f := le.duplicate() as StyleBoxFlat
	le_f.border_color = COL_CRIMSON_GLOW
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le_f)
	t.set_color("font_color", "LineEdit", COL_TEXT)

	# PanelContainer
	t.set_stylebox("panel", "PanelContainer", make_panel_style())

	# PopupMenu
	t.set_stylebox("panel", "PopupMenu", make_panel_style(COL_GOLD, Color(0.07, 0.035, 0.09, 0.98), 2, 8))
	t.set_color("font_color", "PopupMenu", COL_TEXT)
	t.set_color("font_hover_color", "PopupMenu", COL_GOLD)

	# ProgressBar
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.05, 0.02, 0.05, 0.92)
	pb_bg.border_color = COL_IRON
	pb_bg.set_border_width_all(1)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = COL_CRIMSON
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	# Labels
	t.set_color("font_color", "Label", COL_TEXT)
	return t
