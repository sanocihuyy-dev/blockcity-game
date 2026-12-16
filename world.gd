extends Node3D

const P := 60.0
const CH := 2
const ROAD := 14.0
var main
var player
var W = 80
var H = 56
var rows: Array = []
var hr: Array = []
var vr: Array = []
var LM = {}
var chunks = {}
var queue: Array = []
var radius = 1
var t_up = 0.0
var npc_target = 10
var car_target = 6
var kit_density = 0.25
var last_safe = Vector3(0, 2, 0)
var map_tex: ImageTexture
var b
var lnd

func _ground(t):
	if t == "D":
		return ["concrete", Color(0.9, 0.92, 0.95)]
	if t == "O":
		return ["concrete", Color(0.85, 0.84, 0.78)]
	if t == "H":
		return ["concrete", Color(0.75, 0.78, 0.8)]
	if t == "I":
		return ["concrete", Color(0.7, 0.7, 0.7)]
	if t == "A":
		return ["concrete", Color(0.8, 0.8, 0.8)]
	if t == "b":
		return ["sand", Color(1, 1, 1)]
	if t == "S":
		return ["grass", Color(0.9, 1, 0.9)]
	if t == "P":
		return ["grass", Color(0.8, 1, 0.8)]
	if t == "F":
		return ["grass", Color(0.95, 1, 0.85)]
	if t == "T":
		return ["grass", Color(0.55, 0.75, 0.6)]
	if t == "M":
		return ["grass", Color(0.5, 0.65, 0.5)]
	return ["grass", Color(1, 1, 1)]

func load_map() -> void:
	b = load("res://wb_basic.gd").new()
	lnd = load("res://wb_land.gd").new()
	lnd.main = main
	lnd.b = b
	W = MapData.W
	H = MapData.H
	rows = MapData.ROWS
	hr = MapData.HR
	vr = MapData.VR
	for id in MapData.LM:
		LM[id] = {"c": Vector2i(int(MapData.LM[id][0]), int(MapData.LM[id][1]))}
	var cols = {"~": Color(0.1, 0.3, 0.55), "r": Color(0.2, 0.45, 0.7), "b": Color(0.9, 0.82, 0.55), "D": Color(0.6, 0.6, 0.65), "O": Color(0.7, 0.65, 0.55), "S": Color(0.55, 0.75, 0.5), "H": Color(0.5, 0.55, 0.6), "I": Color(0.45, 0.45, 0.45), "P": Color(0.3, 0.7, 0.3), "F": Color(0.8, 0.78, 0.4), "T": Color(0.2, 0.45, 0.2), "M": Color(0.4, 0.35, 0.3), "A": Color(0.75, 0.75, 0.75), "L": Color(0.4, 0.6, 0.35)}
	var img = Image.create(W, H, false, Image.FORMAT_RGB8)
	for y in H:
		for x in W:
			var col: Color = cols.get(rows[y][x], Color.BLACK)
			if hr[y][x] == "1" or vr[y][x] == "1":
				col = col.lerp(Color(0.12, 0.12, 0.15), 0.55)
			img.set_pixel(x, y, col)
	map_tex = ImageTexture.create_from_image(img)

func terrain(i: int, j: int) -> String:
	var mx = i + W / 2
	var mz = j + H / 2
	if mx < 0 or mx >= W or mz < 0 or mz >= H:
		return "~"
	return rows[mz][mx]

func _hr(i: int, j: int) -> bool:
	var mx = i + W / 2
	var mz = j + H / 2
	return mx >= 0 and mx < W and mz >= 0 and mz < H and hr[mz][mx] == "1"

func _vr(i: int, j: int) -> bool:
	var mx = i + W / 2
	var mz = j + H / 2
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
	var x0 = -(W / 2) * P - 20.0
	var x1 = (W / 2 - 1) * P + 20.0
	var z0 = -(H / 2) * P - 20.0
	var z1 = (H / 2 - 1) * P + 20.0
	return Vector3(clampf(p.x, x0, x1), p.y, clampf(p.z, z0, z1))

func load_now() -> void:
	_update_chunks()
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func start() -> void:
	load_now()
	var j = 0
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
		var tt = terrain(_ci(p.x), _ci(p.z))
		if tt != "~" and tt != "r" and p.y > 0.0 and p.y < 3.0:
			last_safe = Vector3(p.x, 1.8, p.z)
	if not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not chunks.has(k):
			_gen_chunk(k)

func _chunk_ok(k: Vector2i) -> bool:
	for a in CH:
		for b in CH:
			var i = k.x * CH + a
			var j = k.y * CH + b
			var mx = i + W / 2
			var mz = j + H / 2
			if mx >= 0 and mx < W and mz >= 0 and mz < H:
				return true
	return false

func _update_chunks() -> void:
	var pc = _ck(player.global_position.x, player.global_position.z)
	var need = {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var k = pc + Vector2i(dx, dz)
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
	var node = Node3D.new()
	add_child(node)
	chunks[k] = node
	for a in CH:
		for b in CH:
			var i = k.x * CH + a
			var j = k.y * CH + b
			var mx = i + W / 2
			var mz = j + H / 2
			if mx >= 0 and mx < W and mz >= 0 and mz < H:
				_cell(i, j, node)

func _cell(i: int, j: int, par: Node3D) -> void:
	var c = Vector3(i * P, 0, j * P)
	var t = terrain(i, j)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(i, j)) + 4242
	var rh = _hr(i, j)
	var rv = _vr(i, j)
	if t == "~" or t == "r":
		Util.box(par, c + Vector3(0, -0.45, 0), Vector3(P, 0.2, P), Color(0.1, 0.35, 0.6) if t == "~" else Color(0.18, 0.42, 0.65))
		Util.box(par, c + Vector3(0, -6, 0), Vector3(P, 1, P), Color(0.25, 0.22, 0.18), true)
		if rh:
			Util.box(par, c + Vector3(0, 0.0, P / 2), Vector3(P, 0.12, ROAD), Color.WHITE, true, "asphalt", 0.12)
		if rv:
			Util.box(par, c + Vector3(P / 2, 0.0, 0), Vector3(ROAD, 0.12, P), Color.WHITE, true, "asphalt", 0.12)
		return
	var g = _ground(t)
	Util.box(par, c + Vector3(0, -0.5, 0), Vector3(P, 1, P), g[1], true, g[0], 0.1)
	if rh:
		Util.box(par, c + Vector3(0, 0.03, P / 2), Vector3(P, 0.06, ROAD), Color.WHITE, false, "asphalt", 0.12)
	if rv:
		Util.box(par, c + Vector3(P / 2, 0.035, 0), Vector3(ROAD, 0.06, P), Color.WHITE, false, "asphalt", 0.12)
	var lid = _lm_at(i, j)
	if lid != "":
		lnd._landmark(lid, c, par, rng)
		return
	var p = rng.randf()
	var f = c + Vector3(0, 0, 8)
	match t:
		"D":
			b._lamp(c, par)
			if rng.randf() < kit_density and b._kit(c, par, rng, true):
				pass
			elif p < 0.3 and b._mod(c, par, rng, true):
				pass
			elif p < 0.45:
				b._tower(c, par, rng, 25.0, 50.0)
			elif p < 0.8:
				b._house(f, 22.0, 18.0, 6.0, b._col(rng), true, par)
			else:
				b._house(f, 20.0, 16.0, 5.5, b._col(rng), false, par)
		"O":
			b._lamp(c, par)
			if rng.randf() < kit_density * 0.5 and b._kit(c, par, rng, false):
				pass
			elif p < 0.35 and b._mod(c, par, rng, false):
				pass
			elif p < 0.2:
				b._tower(c, par, rng, 12.0, 22.0)
			elif p < 0.5:
				b._house(f, 22.0, 18.0, 6.0, b._col(rng), true, par)
			else:
				b._house(f, 18.0, 15.0, 5.0, b._col(rng), false, par)
		"S":
			if p < 0.35 and b._mod(c, par, rng, false):
				pass
			elif p < 0.75:
				b._house(f, 16.0, 14.0, 4.5, b._col(rng), false, par)
			else:
				b._forest(c, par, rng, 4)
		"H":
			b._warehouse(c, par, rng, true)
		"I":
			b._warehouse(c, par, rng, false)
		"P":
			b._park(c, par, rng)
		"F":
			b._field(c, par, rng)
		"T":
			b._forest(c, par, rng, 9)
		"L":
			b._forest(c, par, rng, 2)
		"M":
			b._mountain(c, par, rng)
		"b":
			if rng.randf() < 0.4:
				var u = c + Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 5))
				Util.box(par, u + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2), Color(0.8, 0.8, 0.8))
				Util.box(par, u + Vector3(0, 2.7, 0), Vector3(3, 0.3, 3), Color.from_hsv(rng.randf(), 0.8, 0.95))
		"A":
			Util.box(par, c + Vector3(0, 0.1, 0), Vector3(P - 6, 0.04, 2.5), Color(0.95, 0.95, 0.95))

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
		var a = randf() * TAU
		var d = randf_range(rmin, rmax)
		var x = center.x + cos(a) * d
		var z = center.z + sin(a) * d
		var i = _ci(x)
		var j = _ci(z)
		var tt = terrain(i, j)
		if tt == "~" or tt == "r" or tt == "M" or not chunks.has(_ck(x, z)):
			continue
		var hor = _hr(i, j)
		var ver = _vr(i, j)
		var s = 1.0 if randf() < 0.5 else -1.0
		if hor and (not ver or randf() < 0.5):
			var lane = j * P + P / 2 - 3.5 * s
			return {"pos": Vector3(x, 1.4, lane), "yaw": -s * PI / 2, "dir": Vector3(s, 0, 0), "lane": lane}
		if ver:
			var lane2 = i * P + P / 2 + 3.5 * s
			return {"pos": Vector3(lane2, 1.4, z), "yaw": PI if s > 0 else 0.0, "dir": Vector3(0, 0, s), "lane": lane2}
	return null

func _update_actors() -> void:
	var pp: Vector3 = player.global_position
	var lim = radius * P * CH * 0.9
	var nc = 0
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.giver or n.shop != "" or n.store != "":
			continue
		if n.global_position.distance_to(pp) > lim:
			n.queue_free()
		else:
			nc += 1
	var tries = 0
	while nc < npc_target and tries < 3:
		tries += 1
		var rp = road_pos(pp, 30.0, lim * 0.8)
		if rp:
			spawn_npc(rp["pos"])
			nc += 1
	var cc = 0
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
