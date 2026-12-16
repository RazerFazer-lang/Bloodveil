extends Node2D
## Draw in the damage layer, projecting anchors every frame so camera motion
## and loot magnets can never leave a beacon behind.
var view: Node3D
var events: Array[Dictionary] = []
var drops := {}
var glow := GradientTexture2D.new()
var clock := 0.0
const COLORS := {
	"knight_sword":"ffd596", "blood_daggers":"ff4765", "crimson_scythe":"ff2846",
	"frost_crossbow":"6ae2ff", "moonbow":"78ffcb", "hellfire_nova":"ff7728",
	"lightning_storm":"87b4ff", "bone_minions":"c796ff", "plague_flask":"a5f755",
	"seraphic_bell":"ffdf87", "soul_orbitals":"c187ff", "dash":"bddeff"
}

func _ready() -> void:
	glow.width = 96
	glow.height = 96
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.34, 1.0])
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.34), Color(1,1,1,0)])

func burst(pos: Vector2, kind: String, tint := Color.WHITE) -> void:
	if events.size() >= 80:
		events.pop_front()
	var duration := 0.72 if kind == "drop" else (0.25 if kind == "xp" else 0.39)
	events.append({"at":pos,"kind":kind,"color":Color(COLORS[kind]) if COLORS.has(kind) else tint,"life":duration,"age":0.0})

func loot(pk: Pickup) -> void:
	drops.erase(pk)
	if pk.kind == "equipment":
		var rarity := int(pk.item_data.get("rarity", 0))
		var col := EquipmentData.get_rarity_color(rarity)
		drops[pk] = {"start":clock,"color":col,"rank":rarity}
		burst(pk.global_position, "drop", col)
	else:
		var col := Color("78ddff") if pk.kind == "xp" else Color("ff4563")
		burst(pk.global_position, "xp", col)

func _process(delta: float) -> void:
	clock += delta
	for i in range(events.size()-1,-1,-1):
		events[i].age += delta
		if events[i].age >= events[i].life:
			events.remove_at(i)
	for pk in drops.keys():
		if not is_instance_valid(pk) or not pk.active or pk.kind != "equipment":
			drops.erase(pk)
	queue_redraw()

func halo(p: Vector2, r: float, col: Color) -> void:
	draw_texture_rect(glow, Rect2(p - Vector2.ONE*r, Vector2.ONE*r*2), false, col)

func star(p: Vector2, r: float, col: Color) -> void:
	if r < 0.85:
		return
	var shape := PackedVector2Array()
	for i in range(8):
		var v := Vector2.from_angle(i*PI/4) * (r if i%2 == 0 else r*0.24)
		shape.append(p + v*Vector2(0.68,1.35))
	draw_colored_polygon(shape, col)

func _draw() -> void:
	var bounds := get_viewport_rect().grow(220)
	for pk in drops:
		if not pk.active:
			continue
		var point: Vector2 = view.project_px(pk.global_position,0.1)
		if not bounds.has_point(point):
			continue
		var data: Dictionary = drops[pk]
		var t: float = clock-data.start
		var col: Color = data.color
		var rank: int = data.rank
		var top := point - Vector2(0,(58+rank*15)*clampf(t*6,0.04,1.0))
		halo(point,35+rank*4,Color(col,0.68))
		for width in [22,10,3]:
			var w := float(width)
			draw_polygon(PackedVector2Array([point-Vector2(w,0),point+Vector2(w,0),top+Vector2(w*.33,0),top-Vector2(w*.33,0)]),
				PackedColorArray([Color(col,1.5/w),Color(col,1.5/w),Color(col,0),Color(col,0)]))
		var gem := top + Vector2(0,4*sin(4*t))
		halo(gem,24,Color(col,0.6))
		draw_polyline(PackedVector2Array([gem+Vector2.UP*10,gem+Vector2.RIGHT*7,gem+Vector2.DOWN*10,gem+Vector2.LEFT*7,gem+Vector2.UP*10]),col,1.6,true)
		star(gem,5,Color.WHITE)
		if rank >= EquipmentData.Rarity.EPIC:
			draw_arc(gem,15,clock,clock+PI*.76,20,col,1.3,true)
			draw_arc(gem,15,clock+PI,clock+PI*1.76,20,col,1.3,true)
		for j in range(6+rank):
			var phase := fposmod(t*0.74+j*0.618,1)
			var p := point.lerp(top,phase)+Vector2(17*sin(phase*5+j*4),0)
			star(p,2.7*sin(phase*PI)+0.1,Color(col,0.94))
	for event in events:
		var kind: String = event.kind
		var loot_fx := kind in ["drop","xp"]
		var p: Vector2 = view.project_px(event.at,0.12 if loot_fx else 1.0)
		if not bounds.has_point(p):
			continue
		var t: float = event.age/event.life
		var fade := 1.0-t
		var c := Color(event.color,fade)
		var r := (1.0-fade*fade)*65.0+4
		if kind == "soul_orbitals":
			halo(p,22,c)
			star(p,14*fade,c)
			continue
		if kind == "xp":
			for j in range(4):
				star(p+Vector2.from_angle(j*2.4)*r*0.26,2.7*fade,c)
			continue
		if kind == "drop":
			halo(p,46,Color(c,fade*.52))
			draw_arc(p,r,0,TAU,56,Color(c,fade*.42),2,true)
			for j in range(18):
				var a := j*2.399
				var v := Vector2.from_angle(a)*r*(.52+.46*sin(j*4.1))
				if loot_fx:
					v.y -= 46*sin(PI*t)
				draw_line(p+v*.78,p+v,c,1.4,true)
				star(p+v,(3+j%4)*fade,c.lerp(Color(Color.WHITE,fade),.36))
