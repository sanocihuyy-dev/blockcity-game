extends Node3D

const P := 60.0
const CH := 2
const ROAD := 14.0
const GROUND := {
	"D": ["concrete", Color(0.9, 0.92, 0.95)], "O": ["concrete", Color(0.85, 0.84, 0.78)],
	"H": ["concrete", Color(0.75, 0.78, 0.8)], "I": ["concrete", Color(0.7, 0.7, 0.7)],
	"A": ["concrete", Color(0.8, 0.8, 0.8)], "b": ["sand", Color.WHITE],
	"S": ["grass", Color(0.9, 1, 0.9)], "P": ["grass", Color(0.8, 1, 0.8)],
	"F": ["grass", Color(0.95, 1, 0.85)], "T": ["grass", Color(0.55, 0.75, 0.6)],
	"M": ["grass", Color(0.5, 0.65, 0.5)], "L": ["grass", Color.WHITE],
}

var main
var player
var W := 80
var H := 56
var rows: Array = []
var hr: Array = []
var vr: Array = []
var LM := {}
var chunks := {}
var queue: Array = []
var radius := 1
var t_up := 0.0
var npc_target := 10
var car_target := 6
var kit_density := 0.25
var last_safe := Vector3(0, 2, 0)
var map_tex: ImageTexture

func load_map() -> void:
	W = MapData.W
	H = MapData.H
	rows = MapData.ROWS
	hr = MapData.HR
	vr = MapData.VR
	for id in MapData.LM:
		LM[id] = {"c": Vector2i(int(MapData.LM[id][0]), int(MapData.LM[id][1]))}
	var cols := {"~": Color(0.1, 0.3, 0.55), "r": Color(0.2, 0.45, 0.7), "b": Color(0.9, 0.82, 0.55), "D": Color(0.6, 0.6, 0.65), "O": Color(0.7, 0.65, 0.55), "S": Color(0.55, 0.75, 0.5), "H": Color(0.5, 0.55, 0.6), "I": Color(0.45, 0.45, 0.45), "P": Color(0.3, 0.7, 0.3), "F": Color(0.8, 0.78, 0.4), "T": Color(0.2, 0.45, 0.2), "M": Color(0.4, 0.35, 0.3), "A": Color(0.75, 0.75, 0.75), "L": Color(0.4, 0.6, 0.35)}
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	for y in H:
		for x in W:
			var col: Color = cols.get(rows[y][x], Color.BLACK)
			if hr[y][x] == "1" or vr[y][x] == "1":
				col = col.lerp(Color(0.12, 0.12, 0.15), 0.55)
			img.set_pixel(x, y, col)
	map_tex = ImageTexture.create_from_image(img)

func terrain(i: int, j: int) -> String:
	var mx := i + W / 2
	var mz := j + H / 2
	if mx < 0 or mx >= W or mz < 0 or mz >= H:
		return "~"
	return rows[mz][mx]

func _hr(i: int, j: int) -> bool:
	var mx := i + W / 2
	var mz := j + H / 2
	return mx >= 0 and mx < W and mz >= 0 and mz < H and hr[mz][mx] == "1"

func _vr(i: int, j: int) -> bool:
	var mx := i + W / 2
	var mz := j + H / 2
	return mx >= 0 and mx < W and mz >= 0 and mz < H and vr[mz][mx] == "1"

func lm_pos(id: String) -> Vector3:
	var c: Vector2i = LM[id]["c"]
	return Vector3(c.x * P, 0, c.y * P)

func start_pos() -> Vector3:
	return lm_pos("plaza") + Vector3(0, 1.0, 30)

func _lm_at(i: int, j: int) -> String:
	for id in LM:
		if LM[id]["c"] == Vector2i(i, j):
			return id
	return ""

func _ci(v: float) -> int:
	return floori(v / P + 0.5)

func _ck(x: float, z: float) -> Vector2i:
	return Vector2i(floori(float(_ci(x)) / CH), floori(float(_ci(z)) / CH))

func clamp_pos(p: Vector3) -> Vector3:
	var x0 := -(W / 2) * P - 20.0
	var x1 := (W / 2 - 1) * P + 20.0
	var z0 := -(H / 2) * P - 20.0
	var z1 := (H / 2 - 1) * P + 20.0
	return Vector3(clampf(p.x, x0, x1), p.y, clampf(p.z, z0, z1))

func load_now() -> void:
	_update_chunks()
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func start() -> void:
	load_now()
	var j := 0
	for kd in ["sedan", "sport", "suv", "taxi"]:
		spawn_car(kd, player.global_position + Vector3(-16 + j * 12, 0.8, 4), PI / 2)
		j += 1
	for i in 10:
		_update_actors()

func _process(delta: float) -> void:
	t_up -= delta
	if t_up <= 0.0:
		t_up = 0.4
		_update_chunks()
		_update_actors()
		var b = player.car if player.car else player
		var p: Vector3 = b.global_position
		var tt := terrain(_ci(p.x), _ci(p.z))
		if tt != "~" and tt != "r" and p.y > 0.0 and p.y < 3.0:
			last_safe = Vector3(p.x, 1.8, p.z)
	if not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func _chunk_ok(k: Vector2i) -> bool:
	for a in CH:
		for b in CH:
			var i := k.x * CH + a
			var j := k.y * CH + b
			var mx := i + W / 2
			var mz := j + H / 2
			if mx >= 0 and mx < W and mz >= 0 and mz < H:
				return true
	return false

func _update_chunks() -> void:
	var pc := _ck(player.global_position.x, player.global_position.z)
	var need := {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var k := pc + Vector2i(dx, dz)
			if _chunk_ok(k):
				need[k] = true
				if not chunks.has(k) and not queue.has(k):
					queue.append(k)
	for k in chunks.keys():
		if absi(k.x - pc.x) > radius + 1 or absi(k.y - pc.y) > radius + 1:
			chunks[k].queue_free()
			chunks.erase(k)
	queue.sort_custom(func(a, b): return (a - pc).length_squared() < (b - pc).length_squared())

func _gen_chunk(k: Vector2i) -> void:
	var node := Node3D.new()
	add_child(node)
	chunks[k] = node
	for a in CH:
		for b in CH:
			var i := k.x * CH + a
			var j := k.y * CH + b
			var mx := i + W / 2
			var mz := j + H / 2
			if mx >= 0 and mx < W and mz >= 0 and mz < H:
				_cell(i, j, node)

func _col(rng: RandomNumberGenerator) -> Color:
	return Color.from_hsv(rng.randf(), 0.3, 0.9)

func _cell(i: int, j: int, par: Node3D) -> void:
	var c := Vector3(i * P, 0, j * P)
	var t := terrain(i, j)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(i, j)) + 4242
	var rh := _hr(i, j)
	var rv := _vr(i, j)
	if t == "~" or t == "r":
		Util.box(par, c + Vector3(0, -0.45, 0), Vector3(P, 0.2, P), Color(0.1, 0.35, 0.6) if t == "~" else Color(0.18, 0.42, 0.65))
		Util.box(par, c + Vector3(0, -6, 0), Vector3(P, 1, P), Color(0.25, 0.22, 0.18), true)
		if rh:
			Util.box(par, c + Vector3(0, 0.0, P / 2), Vector3(P, 0.12, ROAD), Color.WHITE, true, "asphalt", 0.12)
		if rv:
			Util.box(par, c + Vector3(P / 2, 0.0, 0), Vector3(ROAD, 0.12, P), Color.WHITE, true, "asphalt", 0.12)
		return
	var g: Array = GROUND.get(t, ["grass", Color.WHITE])
	Util.box(par, c + Vector3(0, -0.5, 0), Vector3(P, 1, P), g[1], true, g[0], 0.1)
	if rh:
		Util.box(par, c + Vector3(0, 0.03, P / 2), Vector3(P, 0.06, ROAD), Color.WHITE, false, "asphalt", 0.12)
	if rv:
		Util.box(par, c + Vector3(P / 2, 0.035, 0), Vector3(ROAD, 0.06, P), Color.WHITE, false, "asphalt", 0.12)
	var lid := _lm_at(i, j)
	if lid != "":
		_landmark(lid, c, par, rng)
		return
	var p := rng.randf()
	var f := c + Vector3(0, 0, 8)
	match t:
		"D":
			_lamp(c, par)
			if rng.randf() < kit_density and _kit(c, par, rng, true):
				pass
			elif p < 0.3 and _mod(c, par, rng, true):
				pass
			elif p < 0.45:
				_tower(c, par, rng, 25.0, 50.0)
			elif p < 0.8:
				_house(f, 22.0, 18.0, 6.0, _col(rng), true, par)
			else:
				_house(f, 20.0, 16.0, 5.5, _col(rng), false, par)
		"O":
			_lamp(c, par)
			if rng.randf() < kit_density * 0.5 and _kit(c, par, rng, false):
				pass
			elif p < 0.35 and _mod(c, par, rng, false):
				pass
			elif p < 0.2:
				_tower(c, par, rng, 12.0, 22.0)
			elif p < 0.5:
				_house(f, 22.0, 18.0, 6.0, _col(rng), true, par)
			else:
				_house(f, 18.0, 15.0, 5.0, _col(rng), false, par)
		"S":
			if p < 0.35 and _mod(c, par, rng, false):
				pass
			elif p < 0.75:
				_house(f, 16.0, 14.0, 4.5, _col(rng), false, par)
			else:
				_forest(c, par, rng, 4)
		"H":
			_warehouse(c, par, rng, true)
		"I":
			_warehouse(c, par, rng, false)
		"P":
			_park(c, par, rng)
		"F":
			_field(c, par, rng)
		"T":
			_forest(c, par, rng, 9)
		"L":
			_forest(c, par, rng, 2)
		"M":
			_mountain(c, par, rng)
		"b":
			if rng.randf() < 0.4:
				var u := c + Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 5))
				Util.box(par, u + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2), Color(0.8, 0.8, 0.8))
				Util.box(par, u + Vector3(0, 2.7, 0), Vector3(3, 0.3, 3), Color.from_hsv(rng.randf(), 0.8, 0.95))
		"A":
			Util.box(par, c + Vector3(0, 0.1, 0), Vector3(P - 6, 0.04, 2.5), Color(0.95, 0.95, 0.95))

func _house(c: Vector3, W_: float, D: float, h: float, col: Color, shop: bool, par: Node3D) -> void:
	var t := 0.5
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(W_ - 1, 0.06, D - 1), Color.WHITE, false, "wood", 0.3)
	Util.box(par, c + Vector3(0, h / 2, -D / 2), Vector3(W_, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(-W_ / 2, h / 2, 0), Vector3(t, h, D), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(W_ / 2, h / 2, 0), Vector3(t, h, D), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(0, h + 0.2, 0), Vector3(W_ + 1, 0.4, D + 1), Color(1, 0.8, 0.75), true, "roof", 0.25)
	var gap := 3.0
	var side := (W_ - gap) / 2.0
	Util.box(par, c + Vector3(-gap / 2 - side / 2, h / 2, D / 2), Vector3(side, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(gap / 2 + side / 2, h / 2, D / 2), Vector3(side, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(0, 3.4 + (h - 3.4) / 2, D / 2), Vector3(gap, h - 3.4, t), col, true, "plaster", 0.2)
	var d := Node3D.new()
	d.set_script(load("res://door.gd"))
	par.add_child(d)
	d.position = c + Vector3(-gap / 2, 0, D / 2)
	d.add_to_group("doors")
	Util.box(d, Vector3(gap / 2, 1.7, 0), Vector3(gap, 3.4, 0.2), Color(0.4, 0.25, 0.12), true)
	var glass := Color(0.55, 0.75, 0.9)
	for sx in [-1.0, 1.0]:
		Util.box(par, c + Vector3(sx * (gap / 2 + side / 2), 2.0, D / 2 + 0.28), Vector3(side * 0.5, 1.3, 0.1), glass)
		Util.box(par, c + Vector3(sx * (W_ / 2 + 0.28), 2.0, 0), Vector3(0.1, 1.3, D * 0.4), glass)
	Util.box(par, c + Vector3(0, 3.9, D / 2 + 0.3), Vector3(5, 0.8, 0.2), Color(0.9, 0.3, 0.2) if shop else Color(0.3, 0.5, 0.9))
	if shop:
		Util.box(par, c + Vector3(-W_ * 0.2, 0.6, -D * 0.1), Vector3(W_ * 0.4, 1.2, 1.2), Color(0.5, 0.35, 0.2), true)
		Util.box(par, c + Vector3(0, 1.1, -D / 2 + 1.0), Vector3(W_ - 4, 2.2, 0.8), Color(0.8, 0.8, 0.3), true)
	else:
		Util.box(par, c + Vector3(-W_ * 0.3, 0.4, -D * 0.25), Vector3(3, 0.6, 2), Color(0.8, 0.3, 0.3), true)
		Util.box(par, c + Vector3(W_ * 0.2, 0.5, -D * 0.1), Vector3(2.2, 0.8, 2.2), Color(0.5, 0.35, 0.2), true)

func _tower(c: Vector3, par: Node3D, rng: RandomNumberGenerator, h0: float, h1: float) -> void:
	var hgt := rng.randf_range(h0, h1)
	var w := rng.randf_range(16.0, 24.0)
	Util.box(par, c + Vector3(0, hgt / 2, 0), Vector3(w, hgt, w), Color.from_hsv(rng.randf_range(0.5, 0.65), 0.15, rng.randf_range(0.8, 1.0)), true, "facade", 0.1)

func _lamp(c: Vector3, par: Node3D) -> void:
	Util.prop(par, "res://assets/props/retro/detail-light-single.glb", c + Vector3(21, 0, 21), 0.0, 7.0)

func _mod(c: Vector3, par: Node3D, rng: RandomNumberGenerator, tall: bool) -> bool:
	var names := ["building-sample-house-a", "building-sample-house-b", "building-sample-house-c"]
	var tgt := 14.0
	if tall:
		names = ["building-sample-tower-a", "building-sample-tower-b", "building-sample-tower-c", "building-sample-tower-d"]
		tgt = 24.0
	var nm: String = names[rng.randi() % names.size()]
	return Util.prop(par, "res://assets/props/modular/%s.glb" % nm, c + Vector3(0, 0, 6), 0.0, tgt, true) != null

func _kit(c: Vector3, par: Node3D, rng: RandomNumberGenerator, big: bool) -> bool:
	var nm := "Building_Small_1"
	if big:
		var r := rng.randf()
		if r < 0.3:
			nm = "Building_Large_2"
		elif r < 0.65:
			nm = "Building_Medium_2_001"
	return Util.kit(par, nm, c + Vector3(0, 0, 4), 0.0)

func _warehouse(c: Vector3, par: Node3D, rng: RandomNumberGenerator, port: bool) -> void:
	var w := rng.randf_range(34.0, 44.0)
	var d := rng.randf_range(20.0, 28.0)
	Util.box(par, c + Vector3(0, 5, -6), Vector3(w, 10, d), Color.from_hsv(rng.randf_range(0.5, 0.62), 0.25, 0.8), true, "plaster", 0.15)
	Util.box(par, c + Vector3(0, 10.3, -6), Vector3(w + 1, 0.6, d + 1), Color(0.35, 0.37, 0.4), true)
	Util.box(par, c + Vector3(0, 3, -6 + d / 2 + 0.05), Vector3(8, 6, 0.2), Color(0.3, 0.3, 0.35))
	for k in (4 if port else 2):
		Util.box(par, c + Vector3(-18 + k * 9.0, 1.3, 19.0), Vector3(8, 2.6, 2.4), Color.from_hsv(rng.randf(), 0.7, 0.8), true)
	if not port and rng.randf() < 0.3:
		Util.box(par, c + Vector3(18, 15, -10), Vector3(3, 30, 3), Color(0.5, 0.5, 0.5), true)

func _park(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	Util.box(par, c + Vector3(0, 0.08, 0), Vector3(P - 8, 0.06, P - 8), Color(0.75, 1, 0.75), false, "grass", 0.1)
	Util.box(par, c + Vector3(0, 0.12, 0), Vector3(3, 0.04, P - 8), Color(0.8, 0.75, 0.65))
	Util.box(par, c + Vector3(4, 0.5, 6), Vector3(3, 0.5, 0.8), Color(0.5, 0.35, 0.2), true)
	_forest(c, par, rng, 6)

func _field(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var pal := [Color(0.8, 1.0, 0.6), Color(1.0, 0.92, 0.5), Color(0.75, 0.6, 0.45)]
	Util.box(par, c + Vector3(0, 0.04, 0), Vector3(P - 10, 0.08, P - 10), pal[rng.randi() % 3], false, "paddy", 0.1)
	Util.box(par, c + Vector3(0, 0.08, -12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))
	Util.box(par, c + Vector3(0, 0.08, 12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))
	if rng.randf() < 0.2:
		Util.box(par, c + Vector3(10, 1.0, 0), Vector3(3, 2, 3), Color(0.85, 0.7, 0.3), true)

func _forest(c: Vector3, par: Node3D, rng: RandomNumberGenerator, n: int) -> void:
	for t in n:
		var p := c + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24))
		Util.box(par, p + Vector3(0, 2, 0), Vector3(0.9, 4, 0.9), Color(0.35, 0.22, 0.1), true)
		Util.box(par, p + Vector3(0, 5.5, 0), Vector3(3.5, 3.5, 3.5), Color(0.1, 0.45, 0.15), true)

func _mountain(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var h1 := rng.randf_range(10.0, 16.0)
	var h2 := rng.randf_range(8.0, 14.0)
	Util.box(par, c + Vector3(0, h1 / 2, 0), Vector3(P - 4, h1, P - 4), Color(0.6, 0.55, 0.45), true, "concrete", 0.1)
	Util.box(par, c + Vector3(rng.randf_range(-4, 4), h1 + h2 / 2, rng.randf_range(-4, 4)), Vector3(38, h2, 38), Color(0.5, 0.6, 0.45), true, "grass", 0.1)
	Util.box(par, c + Vector3(0, h1 + h2 + 4, 0), Vector3(20, 8, 20), Color(0.88, 0.9, 0.92), true)

func _pavilion(c: Vector3, par: Node3D, w: float, d: float, col: Color) -> void:
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(w, 0.2, d), Color(0.7, 0.7, 0.65))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Util.box(par, c + Vector3(sx * (w / 2 - 1), 2.5, sz * (d / 2 - 1)), Vector3(0.8, 5, 0.8), Color(0.8, 0.8, 0.75), true)
	Util.box(par, c + Vector3(0, 5.3, 0), Vector3(w + 2, 0.6, d + 2), col, true)

func _npc_at(par: Node3D, pos: Vector3, nm: String, shirt: Color, gid := "", shopid := "", store := "") -> Node:
	var n = load("res://npc.gd").new()
	n.main = main
	n.gid = gid
	n.giver = gid != ""
	n.shop = shopid
	n.store = store
	if store != "":
		n.role = "clerk"
	n.nm = nm
	n.shirt = shirt
	par.add_child(n)
	n.position = pos
	return n

func _landmark(id: String, c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var lb := Label3D.new()
	lb.text = Lang.t("lm_" + id)
	lb.font_size = 64
	lb.pixel_size = 0.04
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(1, 1, 0.6)
	lb.outline_size = 16
	lb.position = c + Vector3(0, 18, 0)
	lb.set_meta("id", id)
	lb.add_to_group("lm_labels")
	par.add_child(lb)
	var f := c + Vector3(0, 0, 8)
	var gz := 10.0
	match id:
		"plaza":
			Util.box(par, c + Vector3(0, 0.08, 0), Vector3(44, 0.1, 44), Color(0.8, 1, 0.8), false, "grass", 0.1)
			Util.box(par, c + Vector3(0, 0.4, -6), Vector3(9, 0.8, 9), Color(0.85, 0.85, 0.85), true)
			Util.box(par, c + Vector3(0, 0.9, -6), Vector3(7, 0.6, 7), Color(0.25, 0.55, 0.85))
			Util.box(par, c + Vector3(0, 2.5, -6), Vector3(1, 3, 1), Color(0.85, 0.85, 0.85), true)
			_forest(c + Vector3(-12, 0, 8), par, rng, 3)
		"cityhall":
			_house(c + Vector3(0, 0, 4), 30.0, 18.0, 9.0, Color(0.92, 0.9, 0.82), false, par)
			for k in 4:
				Util.box(par, c + Vector3(-9 + k * 6.0, 4, 14.5), Vector3(0.9, 8, 0.9), Color(0.95, 0.95, 0.92), true)
			gz = 20.0
		"dealer":
			_house(f, 26.0, 18.0, 6.0, Color(0.85, 0.9, 1.0), true, par)
			var kinds := ["sedan-sports", "suv", "taxi"]
			for k in 3:
				Util.prop(par, "res://assets/cars/%s.glb" % kinds[k], c + Vector3(-12 + k * 12.0, 0, 21), PI, 4.2, true)
			_npc_at(par, f + Vector3(2.0, 1.0, -3.0), "Vic", Color(0.2, 0.5, 0.9), "", "dealer")
			return
		"burger", "diner":
			_store(id, c, par, true)
			return
		"minimart", "clothes":
			_store(id, c, par, false)
			return
		"gunshop":
			_house(f, 22.0, 16.0, 5.5, Color(0.35, 0.42, 0.35), true, par)
			var wf := [["res://assets/weapons/Pistol.glb", 0.26], ["res://assets/weapons/q/SubmachineGun_1.fbx", 0.5], ["res://assets/weapons/Shutgun.glb", 0.85], ["res://assets/weapons/Gun.glb", 0.9], ["res://assets/weapons/Sniper.glb", 1.1], ["res://assets/weapons/RocketLauncher.glb", 1.0], ["res://assets/weapons/Bat.glb", 0.9]]
			for k in wf.size():
				var wn = Util.weapon_node(wf[k][0], wf[k][1])
				if wn:
					par.add_child(wn)
					wn.position = f + Vector3(-8.0 + k * 2.6, 2.5, -7.55)
			Util.box(par, f + Vector3(0, 2.2, -7.2), Vector3(14, 0.2, 0.5), Color(0.15, 0.15, 0.15))
			for k in 5:
				Util.box(par, f + Vector3(-6 + k * 3.0, 2.5, -7.2), Vector3(1.4, 0.3, 0.2), Color(0.05, 0.05, 0.05))
			_npc_at(par, f + Vector3(2.0, 1.0, -2.5), "Dex", Color(0.8, 0.2, 0.2), "", "gunshop")
			return
		"garage":
			_house(f, 24.0, 18.0, 6.0, Color(0.3, 0.32, 0.38), true, par)
			Util.box(par, f + Vector3(4, 0.25, -3), Vector3(5, 0.5, 3), Color(0.9, 0.7, 0.1), true)
			for k in 3:
				Util.prop(par, "res://assets/cars/wheel-default.glb", f + Vector3(-9, k * 0.45, -6), 0.0, 0.75)
			Util.prop(par, "res://assets/props/retro/detail-dumpster-closed.glb", f + Vector3(10, 0, 5), 0.0, 2.2, true)
			_npc_at(par, f + Vector3(2.0, 1.0, -3.0), "Mack", Color(0.9, 0.5, 0.1), "", "garage")
			return
		"hospital":
			_house(c + Vector3(0, 0, 6), 26.0, 16.0, 7.0, Color(0.95, 0.97, 1.0), false, par)
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(4, 1.2, 0.2), Color(0.9, 0.1, 0.1))
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(1.2, 4, 0.2), Color(0.9, 0.1, 0.1))
			gz = 18.0
		"harbor":
			_warehouse(c, par, rng, true)
			Util.box(par, c + Vector3(0, 0.3, -38), Vector3(6, 0.5, 32), Color(0.5, 0.38, 0.25), true)
			Util.box(par, c + Vector3(16, 12, 14), Vector3(2, 24, 2), Color(0.9, 0.7, 0.1), true)
			Util.box(par, c + Vector3(8, 24, 14), Vector3(18, 2, 2), Color(0.9, 0.7, 0.1), true)
		"lighthouse":
			Util.box(par, c + Vector3(0, 4, -4), Vector3(7, 8, 7), Color(0.95, 0.95, 0.95), true)
			Util.box(par, c + Vector3(0, 12, -4), Vector3(6, 8, 6), Color(0.85, 0.15, 0.15), true)
			Util.box(par, c + Vector3(0, 20, -4), Vector3(5, 8, 5), Color(0.95, 0.95, 0.95), true)
			Util.box(par, c + Vector3(0, 25.5, -4), Vector3(5, 3, 5), Color(1, 0.95, 0.5))
			Util.box(par, c + Vector3(0, 27.5, -4), Vector3(6.5, 1, 6.5), Color(0.2, 0.2, 0.25), true)
		"beach":
			for k in 4:
				var u := c + Vector3(-15 + k * 10.0, 0, rng.randf_range(-8, 6))
				Util.box(par, u + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2), Color(0.8, 0.8, 0.8))
				Util.box(par, u + Vector3(0, 2.7, 0), Vector3(3.2, 0.3, 3.2), Color.from_hsv(rng.randf(), 0.8, 0.95))
			Util.box(par, c + Vector3(14, 2.5, -14), Vector3(5, 3, 5), Color(0.9, 0.9, 0.85), true)
			Util.box(par, c + Vector3(14, 4.3, -14), Vector3(6, 0.5, 6), Color(0.85, 0.2, 0.2), true)
		"steelyard":
			_warehouse(c, par, rng, false)
			Util.box(par, c + Vector3(-18, 17, -10), Vector3(4, 34, 4), Color(0.45, 0.45, 0.48), true)
		"farm":
			Util.box(par, c + Vector3(-8, 4, -8), Vector3(20, 8, 14), Color(0.7, 0.15, 0.12), true)
			Util.box(par, c + Vector3(-8, 8.6, -8), Vector3(22, 1.2, 16), Color(0.3, 0.2, 0.15), true)
			Util.box(par, c + Vector3(12, 7, -8), Vector3(5, 14, 5), Color(0.75, 0.75, 0.78), true)
			_field(c + Vector3(0, 0, 0), par, rng)
		"airfield":
			Util.box(par, c + Vector3(0, 0.1, 0), Vector3(P - 2, 0.06, P - 2), Color(0.8, 0.8, 0.8), false, "concrete", 0.1)
			_warehouse(c + Vector3(-10, 0, -14), par, rng, false)
			Util.box(par, c + Vector3(18, 7, 4), Vector3(6, 14, 6), Color(0.9, 0.9, 0.92), true)
			Util.box(par, c + Vector3(18, 15, 4), Vector3(8, 2.5, 8), Color(0.3, 0.55, 0.7), true)
		"observatory":
			Util.box(par, c + Vector3(0, 3, -6), Vector3(12, 6, 12), Color(0.9, 0.9, 0.92), true, "plaster", 0.2)
			Util.box(par, c + Vector3(0, 8, -6), Vector3(9, 4, 9), Color(0.75, 0.78, 0.85), true)
	_npc_at(par, c + Vector3(3, 1.0, gz), Dlg.pick_name(), Color(1, 0.85, 0.1), id)

func _atm(par: Node3D, pos: Vector3, id: String) -> void:
	var n := Node3D.new()
	par.add_child(n)
	n.position = pos
	n.add_to_group("atms")
	n.set_meta("id", id)
	Util.box(n, Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.6), Color(0.35, 0.37, 0.42), true)
	Util.box(n, Vector3(0, 1.4, 0.31), Vector3(0.6, 0.4, 0.02), Color(0.3, 1.0, 0.6))
	Util.box(n, Vector3(0, 1.9, 0), Vector3(0.9, 0.2, 0.6), Color(0.1, 0.4, 0.8))

func _store(id: String, c: Vector3, par: Node3D, food: bool) -> void:
	var f := c + Vector3(0, 0, 8)
	var W_ := 22.0
	var D := 18.0
	_house(f, W_, D, 6.0, Color(1.0, 0.85, 0.7) if food else Color(0.75, 0.9, 1.0), true, par)
	var cp := f + Vector3(-W_ * 0.2, 1.2, -D * 0.1)
	var reg := cp + Vector3(1.5, 0, 0)
	Util.prop(par, "res://assets/props/shop/cash-register.glb", reg, 0.0, 0.55)
	var rg := Node3D.new()
	par.add_child(rg)
	rg.position = reg
	rg.add_to_group("registers")
	rg.set_meta("store", id)
	_npc_at(par, f + Vector3(-W_ * 0.2 + 1.5, 1.0, -D * 0.1 - 1.6), "Sam", Color(0.9, 0.9, 0.9), "", "", id)
	_atm(par, f + Vector3(5.0, 0, D / 2 + 0.7), id)
	var back := f + Vector3(0, 0, -D / 2 + 1.0)
	if food:
		var foods := ["burger", "fries", "donut-sprinkles", "hot-dog", "cup-coffee"]
		for k in foods.size():
			Util.prop(par, "res://assets/props/food/%s.glb" % foods[k], cp + Vector3(-3.0 + k * 0.9, 0, 0), 0.0, 0.25)
		for k in 3:
			Util.prop(par, "res://assets/props/shop/display-bread.glb", back + Vector3(-6 + k * 3.5, 0, 0), 0.0, 1.8, true)
		Util.prop(par, "res://assets/props/shop/freezer.glb", back + Vector3(7, 0, 0), 0.0, 1.9, true)
	elif id == "clothes":
		for k in 3:
			Util.prop(par, "res://assets/props/shop/clothing-rack.glb", back + Vector3(-6 + k * 3.5, 0, 0), 0.0, 1.8, true)
		Util.prop(par, "res://assets/props/shop/mannequin.glb", back + Vector3(7, 0, 0), 0.0, 1.8)
		Util.prop(par, "res://assets/props/shop/clothing-table.glb", f + Vector3(4, 0, -2), 0.0, 1.8, true)
	else:
		for k in 3:
			Util.prop(par, "res://assets/props/shop/shelf-boxes.glb", back + Vector3(-6 + k * 3.5, 0, 0), 0.0, 2.0, true)
		Util.prop(par, "res://assets/props/shop/freezers-standing.glb", back + Vector3(7, 0, 0), 0.0, 2.0, true)
		Util.prop(par, "res://assets/props/food/can.glb", cp + Vector3(-2.0, 0, 0), 0.0, 0.2)
		Util.prop(par, "res://assets/props/food/candy-bar.glb", cp + Vector3(-1.2, 0, 0), 0.0, 0.2)

func spawn_cop(pos: Vector3):
	var n = load("res://npc.gd").new()
	n.main = main
	n.cop = true
	n.nm = "Officer"
	n.hp = 60.0
	add_child(n)
	n.position = pos
	return n

func spawn_car(kind: String, pos: Vector3, yaw: float):
	var c = load("res://car.gd").new()
	c.setup(kind, Color.from_hsv(randf(), 0.7, 0.85))
	add_child(c)
	c.position = pos
	c.rotation.y = yaw
	c.add_to_group("cars")
	return c

func spawn_npc(pos: Vector3) -> void:
	var n = load("res://npc.gd").new()
	n.main = main
	n.shirt = Color.from_hsv(randf(), 0.6, 0.8)
	n.pants = Color.from_hsv(randf(), 0.4, 0.4)
	n.nm = Dlg.pick_name()
	n.role = Dlg.pick_role(terrain(_ci(pos.x), _ci(pos.z)) == "F")
	add_child(n)
	n.position = pos

func road_pos(center: Vector3, rmin: float, rmax: float):
	for t in 25:
		var a := randf() * TAU
		var d := randf_range(rmin, rmax)
		var x := center.x + cos(a) * d
		var z := center.z + sin(a) * d
		var i := _ci(x)
		var j := _ci(z)
		var tt := terrain(i, j)
		if tt == "~" or tt == "r" or tt == "M" or not chunks.has(_ck(x, z)):
			continue
		var hor := _hr(i, j)
		var ver := _vr(i, j)
		var s := 1.0 if randf() < 0.5 else -1.0
		if hor and (not ver or randf() < 0.5):
			var lane := j * P + P / 2 - 3.5 * s
			return {"pos": Vector3(x, 1.4, lane), "yaw": -s * PI / 2, "dir": Vector3(s, 0, 0), "lane": lane}
		if ver:
			var lane2 := i * P + P / 2 + 3.5 * s
			return {"pos": Vector3(lane2, 1.4, z), "yaw": PI if s > 0 else 0.0, "dir": Vector3(0, 0, s), "lane": lane2}
	return null

func _update_actors() -> void:
	var pp: Vector3 = player.global_position
	var lim := radius * P * CH * 0.9
	var nc := 0
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.giver or n.shop != "" or n.store != "":
			continue
		if n.global_position.distance_to(pp) > lim:
			n.queue_free()
		else:
			nc += 1
	var tries := 0
	while nc < npc_target and tries < 3:
		tries += 1
		var rp = road_pos(pp, 30.0, lim * 0.8)
		if rp:
			spawn_npc(rp["pos"])
			nc += 1
	var cc := 0
	for c in get_tree().get_nodes_in_group("cars"):
		if c.occupied:
			continue
		if c.global_position.distance_to(pp) > lim:
			c.queue_free()
		else:
			cc += 1
	tries = 0
	while cc < car_target and tries < 2:
		tries += 1
		var rp = road_pos(pp, 40.0, lim * 0.8)
		if rp:
			var cr = spawn_car(["sedan", "sport", "hatch", "suv", "taxi", "van", "truck"].pick_random(), rp["pos"] + Vector3(0, 0.4, 0), rp["yaw"])
			cr.ai = true
			cr.ai_dir = rp["dir"]
			cr.ai_lane = rp["lane"]
			cc += 1
