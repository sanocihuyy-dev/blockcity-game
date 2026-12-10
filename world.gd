extends Node3D

const P := 60.0
const CH := 2
const A := 3250.0
const B := 2000.0
const ROAD := 14.0
const LM := {
	"alun": {"n": "Alun-alun Subang", "c": Vector2i(0, 0)},
	"masjid": {"n": "Masjid Agung", "c": Vector2i(1, 0)},
	"pendopo": {"n": "Kantor Bupati", "c": Vector2i(-1, 0)},
	"museum": {"n": "Museum Wisma Karya", "c": Vector2i(-1, 1)},
	"pasar": {"n": "Pasar Subang", "c": Vector2i(0, -1)},
	"rs": {"n": "Puskesmas Kota", "c": Vector2i(1, 1)},
	"terminal": {"n": "Terminal Subang", "c": Vector2i(0, -8)},
	"teh": {"n": "Kebun Teh Ciater", "c": Vector2i(-6, 22)},
	"sawah": {"n": "Saung Sawah", "c": Vector2i(14, -12)},
	"pantura": {"n": "Jalur Pantura", "c": Vector2i(-10, -25)},
}

var main
var player
var chunks := {}
var queue: Array = []
var radius := 2
var t_up := 0.0
var npc_target := 22
var car_target := 8

func shape(x: float, z: float) -> float:
	var th := atan2(z / B, x / A)
	var n := 1.0 + 0.10 * sin(3.0 * th + 1.0) + 0.06 * sin(5.0 * th + 2.0)
	return sqrt(x * x / (A * A) + z * z / (B * B)) / n

func lm_pos(id: String) -> Vector3:
	var c: Vector2i = LM[id]["c"]
	return Vector3(c.x * P, 0, c.y * P)

func _lm_at(i: int, j: int) -> String:
	for id in LM:
		if LM[id]["c"] == Vector2i(i, j):
			return id
	return ""

func _ci(v: float) -> int:
	return floori(v / P + 0.5)

func _ck(x: float, z: float) -> Vector2i:
	return Vector2i(floori(float(_ci(x)) / CH), floori(float(_ci(z)) / CH))

func load_now() -> void:
	_update_chunks()
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func start() -> void:
	load_now()
	var j := 0
	for kd in ["sedan", "sport", "truck", "bike"]:
		spawn_car(kd, Vector3(-16 + j * 12, 1.8, 34), PI / 2)
		j += 1
	for i in 12:
		_update_actors()

func _process(delta: float) -> void:
	t_up -= delta
	if t_up <= 0.0:
		t_up = 0.4
		_update_chunks()
		_update_actors()
	if not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func _update_chunks() -> void:
	var pc := _ck(player.global_position.x, player.global_position.z)
	var need := {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var k := pc + Vector2i(dx, dz)
			if shape((k.x * CH + (CH - 1) / 2.0) * P, (k.y * CH + (CH - 1) / 2.0) * P) < 1.25:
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
			_cell(k.x * CH + a, k.y * CH + b, node)

func _col(rng: RandomNumberGenerator) -> Color:
	return Color.from_hsv(rng.randf(), 0.3, 0.9)

func _cell(i: int, j: int, par: Node3D) -> void:
	var c := Vector3(i * P, 0, j * P)
	var r := shape(c.x, c.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(i, j)) + 77
	var south := c.z > 300.0
	var gcol := Color(0.3, 0.5, 0.25)
	if r < 0.35:
		gcol = Color(0.45, 0.5, 0.4)
	elif r < 0.65:
		gcol = Color(0.35, 0.5, 0.3)
	elif south:
		gcol = Color(0.15, 0.42, 0.2)
	Util.box(par, c + Vector3(0, -0.5, 0), Vector3(P, 1, P), gcol, true)
	if r > 1.0:
		_forest(c, par, rng, 6)
		return
	var rc := Color(0.16, 0.16, 0.18)
	if r < 0.65 or j % 4 == 0:
		Util.box(par, c + Vector3(0, 0.03, P / 2), Vector3(P, 0.06, ROAD), rc)
	if r < 0.65 or i % 4 == 0:
		Util.box(par, c + Vector3(P / 2, 0.035, 0), Vector3(ROAD, 0.06, P), rc)
	var lid := _lm_at(i, j)
	if lid != "":
		_landmark(lid, c, par, rng)
		return
	var p := rng.randf()
	var f := c + Vector3(0, 0, 8)
	if r < 0.12:
		if p < 0.35:
			_tower(c, par, rng, 25.0, 45.0)
		elif p < 0.75:
			_house(f, 22.0, 18.0, 6.0, _col(rng), true, par)
		else:
			_house(f, 20.0, 16.0, 5.5, _col(rng), false, par)
	elif r < 0.35:
		if p < 0.15:
			_tower(c, par, rng, 12.0, 24.0)
		elif p < 0.5:
			_house(f, 22.0, 18.0, 6.0, _col(rng), true, par)
		else:
			_house(f, 18.0, 15.0, 5.0, _col(rng), false, par)
	elif r < 0.65:
		if p < 0.55:
			_house(f, 16.0, 14.0, 4.5, _col(rng), false, par)
		elif p < 0.7:
			_house(f, 18.0, 15.0, 5.0, _col(rng), true, par)
		else:
			_sawah(c, par, rng)
	elif south:
		if p < 0.5:
			_teh(c, par, rng)
		else:
			_forest(c, par, rng, 8)
	else:
		if p < 0.7:
			_sawah(c, par, rng)
		elif p < 0.8:
			_house(f, 14.0, 12.0, 4.0, _col(rng), false, par)
		else:
			_forest(c, par, rng, 4)

func _house(c: Vector3, W: float, D: float, h: float, col: Color, shop: bool, par: Node3D) -> void:
	var t := 0.5
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(W - 1, 0.06, D - 1), Color(0.55, 0.4, 0.25))
	Util.box(par, c + Vector3(0, h / 2, -D / 2), Vector3(W, h, t), col, true)
	Util.box(par, c + Vector3(-W / 2, h / 2, 0), Vector3(t, h, D), col, true)
	Util.box(par, c + Vector3(W / 2, h / 2, 0), Vector3(t, h, D), col, true)
	Util.box(par, c + Vector3(0, h + 0.2, 0), Vector3(W + 1, 0.4, D + 1), Color(0.55, 0.25, 0.2), true)
	var gap := 3.0
	var side := (W - gap) / 2.0
	Util.box(par, c + Vector3(-gap / 2 - side / 2, h / 2, D / 2), Vector3(side, h, t), col, true)
	Util.box(par, c + Vector3(gap / 2 + side / 2, h / 2, D / 2), Vector3(side, h, t), col, true)
	Util.box(par, c + Vector3(0, 3.4 + (h - 3.4) / 2, D / 2), Vector3(gap, h - 3.4, t), col, true)
	var d := Node3D.new()
	d.set_script(load("res://door.gd"))
	par.add_child(d)
	d.position = c + Vector3(-gap / 2, 0, D / 2)
	d.add_to_group("doors")
	Util.box(d, Vector3(gap / 2, 1.7, 0), Vector3(gap, 3.4, 0.2), Color(0.4, 0.25, 0.12), true)
	Util.box(par, c + Vector3(0, 3.9, D / 2 + 0.3), Vector3(5, 0.8, 0.2), Color(0.9, 0.3, 0.2) if shop else Color(0.3, 0.5, 0.9))
	if shop:
		Util.box(par, c + Vector3(-W * 0.2, 0.6, -D * 0.1), Vector3(W * 0.4, 1.2, 1.2), Color(0.5, 0.35, 0.2), true)
		Util.box(par, c + Vector3(0, 1.1, -D / 2 + 1.0), Vector3(W - 4, 2.2, 0.8), Color(0.8, 0.8, 0.3), true)
	else:
		Util.box(par, c + Vector3(-W * 0.3, 0.4, -D * 0.25), Vector3(3, 0.6, 2), Color(0.8, 0.3, 0.3), true)
		Util.box(par, c + Vector3(W * 0.2, 0.5, -D * 0.1), Vector3(2.2, 0.8, 2.2), Color(0.5, 0.35, 0.2), true)

func _tower(c: Vector3, par: Node3D, rng: RandomNumberGenerator, h0: float, h1: float) -> void:
	var hgt := rng.randf_range(h0, h1)
	var w := rng.randf_range(16.0, 24.0)
	Util.box(par, c + Vector3(0, hgt / 2, 0), Vector3(w, hgt, w), Color.from_hsv(rng.randf_range(0.5, 0.65), 0.2, rng.randf_range(0.5, 0.8)), true)
	var y := 4.0
	while y < hgt:
		Util.box(par, c + Vector3(0, y, w / 2 + 0.05), Vector3(w * 0.8, 1.2, 0.1), Color(0.6, 0.8, 1.0))
		Util.box(par, c + Vector3(0, y, -w / 2 - 0.05), Vector3(w * 0.8, 1.2, 0.1), Color(0.6, 0.8, 1.0))
		y += 5.0

func _sawah(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var col := Color(0.5, 0.75, 0.2).lerp(Color(0.85, 0.78, 0.3), rng.randf())
	Util.box(par, c + Vector3(0, 0.04, 0), Vector3(P - 10, 0.08, P - 10), col)
	Util.box(par, c + Vector3(0, 0.08, -12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))
	Util.box(par, c + Vector3(0, 0.08, 12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))

func _teh(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	Util.box(par, c + Vector3(0, 0.04, 0), Vector3(P - 6, 0.08, P - 6), Color(0.1, 0.45, 0.15))
	for k in range(-2, 3):
		Util.box(par, c + Vector3(0, 0.4, k * 10.0), Vector3(P - 12, 0.7, 1.6), Color(0.12, 0.58, 0.2))
	_forest(c, par, rng, 2)

func _forest(c: Vector3, par: Node3D, rng: RandomNumberGenerator, n: int) -> void:
	for t in n:
		var p := c + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24))
		Util.box(par, p + Vector3(0, 2, 0), Vector3(0.9, 4, 0.9), Color(0.35, 0.22, 0.1), true)
		Util.box(par, p + Vector3(0, 5.5, 0), Vector3(3.5, 3.5, 3.5), Color(0.1, 0.45, 0.15), true)

func _pavilion(c: Vector3, par: Node3D, w: float, d: float, col: Color) -> void:
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(w, 0.2, d), Color(0.7, 0.7, 0.65))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Util.box(par, c + Vector3(sx * (w / 2 - 1), 2.5, sz * (d / 2 - 1)), Vector3(0.8, 5, 0.8), Color(0.8, 0.8, 0.75), true)
	Util.box(par, c + Vector3(0, 5.3, 0), Vector3(w + 2, 0.6, d + 2), col, true)

func _landmark(id: String, c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var lb := Label3D.new()
	lb.text = LM[id]["n"]
	lb.font_size = 64
	lb.pixel_size = 0.04
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(1, 1, 0.6)
	lb.outline_size = 16
	lb.position = c + Vector3(0, 18, 0)
	par.add_child(lb)
	var gz := 10.0
	match id:
		"alun":
			Util.box(par, c + Vector3(0, 0.08, 0), Vector3(44, 0.1, 44), Color(0.25, 0.65, 0.25))
			Util.box(par, c + Vector3(0, 0.6, -14), Vector3(10, 1.2, 5), Color(0.6, 0.4, 0.3), true)
			Util.box(par, c + Vector3(15, 6, 15), Vector3(0.3, 12, 0.3), Color(0.8, 0.8, 0.8), true)
			Util.box(par, c + Vector3(16.2, 11, 15), Vector3(2, 0.7, 0.1), Color(0.9, 0.1, 0.1))
			Util.box(par, c + Vector3(16.2, 10.3, 15), Vector3(2, 0.7, 0.1), Color.WHITE)
			_forest(c + Vector3(-12, 0, 8), par, rng, 3)
		"masjid":
			Util.box(par, c + Vector3(0, 0.3, 0), Vector3(40, 0.6, 40), Color(0.85, 0.85, 0.8))
			Util.box(par, c + Vector3(0, 5, -4), Vector3(20, 9, 14), Color(0.97, 0.97, 0.95), true)
			Util.box(par, c + Vector3(0, 11.5, -4), Vector3(10, 4, 10), Color(0.1, 0.6, 0.4), true)
			Util.box(par, c + Vector3(-13, 14, -12), Vector3(2.5, 28, 2.5), Color(0.97, 0.97, 0.95), true)
			Util.box(par, c + Vector3(-13, 29, -12), Vector3(3.5, 2, 3.5), Color(0.1, 0.6, 0.4), true)
			gz = 12.0
		"pendopo":
			_pavilion(c + Vector3(0, 0, -4), par, 32.0, 16.0, Color(0.45, 0.28, 0.15))
		"museum":
			_house(c + Vector3(0, 0, 6), 26.0, 16.0, 7.0, Color(0.96, 0.96, 0.9), false, par)
			gz = 18.0
		"rs":
			_house(c + Vector3(0, 0, 6), 26.0, 16.0, 7.0, Color(0.95, 0.97, 1.0), false, par)
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(4, 1.2, 0.2), Color(0.9, 0.1, 0.1))
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(1.2, 4, 0.2), Color(0.9, 0.1, 0.1))
			gz = 18.0
		"pasar":
			Util.box(par, c + Vector3(0, 0.08, -2), Vector3(44, 0.1, 36), Color(0.55, 0.55, 0.5))
			_pavilion(c + Vector3(0, 0, -4), par, 42.0, 28.0, Color(0.6, 0.3, 0.2))
			for k in 8:
				Util.box(par, c + Vector3(-16 + (k % 4) * 10.0, 0.6, -10 + (k / 4) * 8.0), Vector3(3, 1.2, 2), _col(rng), true)
		"terminal":
			Util.box(par, c + Vector3(0, 0.07, 0), Vector3(46, 0.1, 40), Color(0.2, 0.2, 0.22))
			_pavilion(c + Vector3(0, 0, -10), par, 40.0, 14.0, Color(0.2, 0.4, 0.7))
			Util.box(par, c + Vector3(-8, 0.4, -10), Vector3(6, 0.8, 1), Color(0.5, 0.35, 0.2), true)
		"teh":
			_teh(c, par, rng)
			_pavilion(c + Vector3(0, 0, -6), par, 8.0, 8.0, Color(0.5, 0.3, 0.15))
		"sawah":
			_sawah(c, par, rng)
			Util.box(par, c + Vector3(0, 0.6, -6), Vector3(5, 1.2, 5), Color(0.6, 0.45, 0.25), true)
			_pavilion(c + Vector3(0, 0, -6), par, 6.0, 6.0, Color(0.7, 0.6, 0.3))
		"pantura":
			Util.box(par, c + Vector3(0, 0.6, -8), Vector3(8, 1.2, 2), Color(0.6, 0.4, 0.3), true)
			Util.box(par, c + Vector3(0, 2.5, -8), Vector3(10, 0.4, 5), Color(0.8, 0.3, 0.2), true)
	var g = load("res://npc.gd").new()
	g.main = main
	g.giver = true
	g.gid = id
	g.nm = Dlg.pick_name()
	g.shirt = Color(1, 0.85, 0.1)
	par.add_child(g)
	g.position = c + Vector3(3, 1.0, gz)

func spawn_car(kind: String, pos: Vector3, yaw: float) -> void:
	var c = load("res://car.gd").new()
	c.setup(kind, Color.from_hsv(randf(), 0.7, 0.85))
	add_child(c)
	c.position = pos
	c.rotation.y = yaw
	c.add_to_group("cars")

func spawn_npc(pos: Vector3) -> void:
	var n = load("res://npc.gd").new()
	n.main = main
	n.shirt = Color.from_hsv(randf(), 0.6, 0.8)
	n.pants = Color.from_hsv(randf(), 0.4, 0.4)
	n.nm = Dlg.pick_name()
	n.role = Dlg.pick_role(pos.z < -600.0 and shape(pos.x, pos.z) > 0.5)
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
		var r := shape(i * P, j * P)
		if r >= 1.0 or not chunks.has(_ck(x, z)):
			continue
		if r < 0.65 or j % 4 == 0:
			return {"pos": Vector3(x, 1.4, j * P + P / 2 + randf_range(-3, 3)), "yaw": PI / 2}
		if i % 4 == 0:
			return {"pos": Vector3(i * P + P / 2 + randf_range(-3, 3), 1.4, z), "yaw": 0.0}
	return null

func _update_actors() -> void:
	var pp: Vector3 = player.global_position
	var lim := radius * P * CH * 0.9
	var nc := 0
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.giver:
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
			spawn_car(["sedan", "sport", "truck", "bike"].pick_random(), rp["pos"] + Vector3(0, 0.4, 0), rp["yaw"])
			cc += 1
