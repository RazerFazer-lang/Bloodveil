extends Node
## Bloodveil UI system: restrained obsidian surfaces, warm ivory type, and blood-red accents.

var theme: Theme

const FONT_UI: Font = preload("res://assets/fonts/Inter[opsz,wght].ttf")
const FONT_DISPLAY: Font = preload("res://assets/fonts/Cinzel[wght].ttf")

const COL_BG_DARK := Color(0.026, 0.028, 0.044, 0.97)
const COL_BG_MID := Color("17181ff7")
const COL_BG_HOVER := Color(0.12, 0.046, 0.071, 0.98)
const COL_BG_PRESS := Color(0.21, 0.035, 0.058, 1.0)
const COL_CRIMSON := Color(0.74, 0.075, 0.16, 1.0)
const COL_CRIMSON_GLOW := Color(0.98, 0.20, 0.27, 1.0)
const COL_GOLD := Color("ebc78e")
const COL_IRON := Color("665541")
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
	st.set_corner_radius_all(3)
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
	st.set_corner_radius_all(3)
	st.border_width_bottom = bw + 1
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
	var focus := _make_btn_box(Color.TRANSPARENT, COL_GOLD, 1)
	focus.draw_center = false
	focus.shadow_size = 0
	t.set_stylebox("focus", "Button", focus)
	for tab in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var selected: bool = tab == "tab_selected"
		t.set_stylebox(tab, "TabContainer", _make_btn_box(COL_BG_PRESS if selected else COL_BG_MID, COL_GOLD if selected else COL_IRON, 1))
	t.set_color("font_selected_color", "TabContainer", COL_GOLD)
	t.set_stylebox("panel", "TabContainer", make_panel_style(COL_IRON, COL_BG_DARK, 1, 8))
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

## Paired corner inlays and a cut garnet. Drawn with the panel, behind its
## children, so the ornament follows content size and never intercepts clicks.
func illuminate(panel: PanelContainer, accent := COL_GOLD, pad := 16) -> void:
	panel.theme = theme
	var plate := make_panel_style(accent.darkened(.54), Color("101119f5"), 1, pad)
	panel.add_theme_stylebox_override("panel", plate)
	panel.draw.connect(_inlay.bind(panel, accent))

func _inlay(panel: PanelContainer, accent: Color) -> void:
	var size := panel.size
	if size.x < 80 or size.y < 38:
		return
	for sx in [-1,1]:
		for sy in [-1,1]:
			var p := Vector2(5 if sx==1 else size.x-5,5 if sy==1 else size.y-5)
			var x := Vector2(sx,0)
			var y := Vector2(0,sy)
			panel.draw_polyline(PackedVector2Array([p+y*15,p+y*6,p+x*6,p+x*23]),accent,1,true)
			panel.draw_line(p+x*5+y*9,p+x*11+y*3,accent.darkened(.24),1,true)
	var c := Vector2(size.x/2,1)
	for s in [-1,1]:
		panel.draw_line(c+Vector2(9*s,0),c+Vector2(minf(size.x*.31,112)*s,0),accent,1)
		panel.draw_line(c+Vector2(8*s,4),c+Vector2(30*s,4),accent.darkened(.5),1)
	var jewel := PackedVector2Array([c+Vector2(-7,0),c+Vector2(0,-5),c+Vector2(7,0),c+Vector2(0,8),c+Vector2(-7,0)])
	panel.draw_colored_polygon(jewel.slice(0,4),Color("8f1936"))
	panel.draw_polyline(jewel,accent,1.3,true)
	panel.draw_line(c+Vector2(-3,0),c+Vector2(0,-2),Color.WHITE,1.2,true)
