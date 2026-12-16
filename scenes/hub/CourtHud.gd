extends Control
## Canvas-space navigation. The gradient and vector ornaments never take input.
const INK := Color("080914")
const GOLD := Color("e6bd77")
const BONE := Color("fff1d7")
const TABS := [
	["portal","Welten"], ["smithy","Schmiede"], ["heroes","Helden"],
	["chest","Ausrüstung"], ["trophy_hall","Chronik"]
]
const GLYPHS := {
	"portal":[[0,-12,9,0,0,12,-9,0,0,-12],[0,-6,3,0,0,6,-3,0,0,-6],[-13,0,-9,0],[9,0,13,0]],
	"smithy":[[-12,-7,11,-7,10,-2,5,0,3,5,8,8,8,10,-7,10,-7,8,-2,5,-3,0,-9,-3,-12,-7],[-2,-3,9,-3],[3,-12,3,-10]],
	"heroes":[[-4,10,-9,6,-9,-4,-6,-9,0,-11,6,-9,9,-4,9,6,4,10,5,1,1,3,0,10,-1,3,-5,1,-4,10],[-9,-3,0,0,9,-3],[0,-11,0,0]],
	"chest":[[0,-8,5,-11,11,-6,9,1,6,0,6,9,0,11,-6,9,-6,0,-9,1,-11,-6,-5,-11,0,-8],[-6,-6,0,-1,6,-6],[-6,1,0,5,6,1],[0,-1,0,5]],
	"trophy_hall":[[-11,-9,-5,-9,0,-6,5,-9,11,-9,11,7,5,7,0,10,-5,7,-11,7,-11,-9],[0,-6,0,10],[-8,-4,-3,-2],[3,-2,8,-4],[-8,1,-3,3],[3,3,8,1]],
	"leave":[[-3,-10,8,-10,8,10,-3,10],[-11,0,3,0],[-5,-6,-11,0,-5,6]],
	"crest":[[-19,-19,-10,-14,0,-20,10,-14,19,-19,14,4,0,21,-14,4,-19,-19],[-14,-11,0,13,14,-11],[-20,-5,-10,1], [20,-5,10,1],[0,-14,6,-4,0,6,-6,-4,0,-14]]
}
var session: Label
var prompt: Label
var wallet: Button
var hints: HBoxContainer
var gold := 0
var shards := 0

func _draw() -> void:
	for i in range(164):
		var alpha := pow(1.0-i/164.0,1.65)
		draw_rect(Rect2(0,i,size.x,1), Color(INK,minf(1,alpha*1.48)))
		draw_rect(Rect2(0,size.y-i-1,size.x,1), Color(INK,alpha))
	_glyph(self,"crest",Vector2(48,43),GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(48,31),Vector2(52,39),Vector2(48,47),Vector2(44,39)]),Color("ff3851"))
	for side in [-1,1]:
		var origin := Vector2(size.x/2+side*305,45)
		draw_line(origin,origin+Vector2(side*42,0),Color(GOLD,.47))
		draw_circle(origin,2,GOLD)

func _glyph(c: Control, id: String, center: Vector2, tint: Color) -> void:
	for path in GLYPHS[id]:
		var pts := PackedVector2Array()
		for i in range(0,path.size(),2):
			pts.append(center+Vector2(path[i],path[i+1]))
		c.draw_polyline(pts,tint,1.55,true)

func _label(parent: Control, txt: String, px: int, color: Color, display := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",GothicTheme.FONT_DISPLAY if display else GothicTheme.FONT_UI)
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_color_override("font_shadow_color",Color(INK,.94))
	parent.add_child(l)
	return l

func _button(title: String) -> Button:
	var b := Button.new()
	b.tooltip_text = title
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(b)
	for event in [b.mouse_entered,b.mouse_exited,b.focus_entered,b.focus_exited]:
		event.connect(b.queue_redraw)
	return b

func _tab(b: Button, id: String, title: String) -> void:
	var lit := b.is_hovered() or b.has_focus()
	var featured := id=="portal"
	var x := b.size.x*.5
	if lit or featured:
		for i in range(78):
			var a := (1.-i/78.)*(.86 if lit else .63)
			b.draw_rect(Rect2(5,i,b.size.x-10,1),Color(.66,.035,.15,a))
		b.draw_line(Vector2(5,1),Vector2(b.size.x-5,1),GOLD,2)
	_glyph(b,id,Vector2(x,29),BONE if lit else GOLD)
	var f := GothicTheme.FONT_DISPLAY
	var width := f.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	b.draw_string(f,Vector2(x-width/2,64),title,HORIZONTAL_ALIGNMENT_LEFT,-1,15,BONE)

func _balance() -> void:
	var x := wallet.size.x-4
	for item in [[shards,Color("ff586e")],[gold,GOLD]]:
		var txt := str(item[0])
		var col: Color = item[1]
		x -= GothicTheme.FONT_UI.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		wallet.draw_string(GothicTheme.FONT_UI,Vector2(x,26),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,16,BONE)
		x -= 17
		var p := Vector2(x,20)
		if col==GOLD:
			wallet.draw_circle(p,8,GOLD)
			wallet.draw_circle(p,5,Color("a96d27"))
			wallet.draw_circle(p,3,GOLD)
		else:
			wallet.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-10),p+Vector2(7,-2),p+Vector2(0,10),p+Vector2(-7,-2)]),col)
			wallet.draw_line(p+Vector2(-4,-2),p+Vector2(0,-7),BONE,1.6,true)
		x -= 26
	if wallet.is_hovered() or wallet.has_focus():
		wallet.draw_line(Vector2(x+12,36),Vector2(wallet.size.x,36),GOLD)

func build(open: Callable, leave: Callable) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	_label(self,"Grauwacht",22,BONE,true).position = Vector2(79,15)
	session = _label(self,"",13,GOLD)
	session.position = Vector2(81,48)
	for i in TABS.size():
		var tab: Array = TABS[i]
		var b := _button(tab[1])
		b.set_anchors_preset(PRESET_CENTER_TOP)
		b.offset_left = (i-2.5)*118
		b.size = Vector2(118,78)
		b.draw.connect(_tab.bind(b,tab[0],tab[1]))
		b.pressed.connect(open.bind(tab[0]))
	wallet = _button("Konto öffnen · Gold und Blutsplitter")
	wallet.set_anchors_preset(PRESET_TOP_RIGHT)
	wallet.offset_left = -285
	wallet.offset_top = 23
	wallet.size = Vector2(193,40)
	wallet.draw.connect(_balance)
	wallet.pressed.connect(open.bind("wallet"))
	var exit := _button("Zurück zum Hauptmenü")
	exit.set_anchors_preset(PRESET_TOP_RIGHT)
	exit.offset_left = -73
	exit.offset_top = 14
	exit.size = Vector2(60,58)
	exit.draw.connect(func(): _glyph(exit,"leave",Vector2(30,29),BONE if exit.is_hovered() or exit.has_focus() else GOLD))
	exit.pressed.connect(leave)
	hints = HBoxContainer.new()
	add_child(hints)
	hints.mouse_filter = MOUSE_FILTER_IGNORE
	hints.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.offset_top = -50
	hints.offset_bottom = -27
	hints.add_theme_constant_override("separation",10)
	for pair in [["WASD","Bewegen"],["E","Interagieren"],["Leertaste","Ausweichen"],["R / F","Drehen"],["Mausrad","Zoom"],["1–4","Emotes"]]:
		_label(hints,pair[0],13,GOLD)
		_label(hints,pair[1]+"     ",13,BONE)
	prompt = _label(self,"",18,BONE)
	prompt.set_anchors_preset(PRESET_CENTER_BOTTOM)
	prompt.offset_left = -460
	prompt.offset_top = -54
	prompt.size = Vector2(920,32)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_constant_override("outline_size",5)
	prompt.add_theme_color_override("font_outline_color",INK)
