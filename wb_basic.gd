extends RefCounted

const P = 60.0

func _col(rng: RandomNumberGenerator) -> Color:
	return Color.from_hsv(rng.randf(), 0.3, 0.9)

func _house(c: Vector3, W_: float, D: float, h: float, col: Color, shop: bool, par: Node3D) -> void:
	var t = 0.5
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(W_ - 1, 0.06, D - 1), Color.WHITE, false, "wood", 0.3)
	Util.box(par, c + Vector3(0, h / 2, -D / 2), Vector3(W_, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(-W_ / 2, h / 2, 0), Vector3(t, h, D), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(W_ / 2, h / 2, 0), Vector3(t, h, D), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(0, h + 0.2, 0), Vector3(W_ + 1, 0.4, D + 1), Color(1, 0.8, 0.75), true, "roof", 0.25)
	var gap = 3.0
	var side = (W_ - gap) / 2.0
	Util.box(par, c + Vector3(-gap / 2 - side / 2, h / 2, D / 2), Vector3(side, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(gap / 2 + side / 2, h / 2, D / 2), Vector3(side, h, t), col, true, "plaster", 0.2)
	Util.box(par, c + Vector3(0, 3.4 + (h - 3.4) / 2, D / 2), Vector3(gap, h - 3.4, t), col, true, "plaster", 0.2)
	var d = Node3D.new()
	d.set_script(load("res://door.gd"))
	par.add_child(d)
	d.position = c + Vector3(-gap / 2, 0, D / 2)
	d.add_to_group("doors")
	Util.box(d, Vector3(gap / 2, 1.7, 0), Vector3(gap, 3.4, 0.2), Color(0.4, 0.25, 0.12), true)
	var glass = Color(0.55, 0.75, 0.9)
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
	var hgt = rng.randf_range(h0, h1)
	var w = rng.randf_range(16.0, 24.0)
	Util.box(par, c + Vector3(0, hgt / 2, 0), Vector3(w, hgt, w), Color.from_hsv(rng.randf_range(0.5, 0.65), 0.15, rng.randf_range(0.8, 1.0)), true, "facade", 0.1)

func _lamp(c: Vector3, par: Node3D) -> void:
	Util.prop(par, "res://assets/props/retro/detail-light-single.glb", c + Vector3(21, 0, 21), 0.0, 7.0)

func _mod(c: Vector3, par: Node3D, rng: RandomNumberGenerator, tall: bool) -> bool:
	var names = ["building-sample-house-a", "building-sample-house-b", "building-sample-house-c"]
	var tgt = 14.0
	if tall:
		names = ["building-sample-tower-a", "building-sample-tower-b", "building-sample-tower-c", "building-sample-tower-d"]
		tgt = 24.0
	var nm: String = names[rng.randi() % names.size()]
	return Util.prop(par, "res://assets/props/modular/%s.glb" % nm, c + Vector3(0, 0, 6), 0.0, tgt, true) != null

func _kit(c: Vector3, par: Node3D, rng: RandomNumberGenerator, big: bool) -> bool:
	var nm = "Building_Small_1"
	if big:
		var r = rng.randf()
		if r < 0.3:
			nm = "Building_Large_2"
		elif r < 0.65:
			nm = "Building_Medium_2_001"
	return Util.kit(par, nm, c + Vector3(0, 0, 4), 0.0)

func _warehouse(c: Vector3, par: Node3D, rng: RandomNumberGenerator, port: bool) -> void:
	var w = rng.randf_range(34.0, 44.0)
	var d = rng.randf_range(20.0, 28.0)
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
	var pal = [Color(0.8, 1.0, 0.6), Color(1.0, 0.92, 0.5), Color(0.75, 0.6, 0.45)]
	Util.box(par, c + Vector3(0, 0.04, 0), Vector3(P - 10, 0.08, P - 10), pal[rng.randi() % 3], false, "paddy", 0.1)
	Util.box(par, c + Vector3(0, 0.08, -12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))
	Util.box(par, c + Vector3(0, 0.08, 12), Vector3(P - 10, 0.1, 0.8), Color(0.4, 0.3, 0.15))
	if rng.randf() < 0.2:
		Util.box(par, c + Vector3(10, 1.0, 0), Vector3(3, 2, 3), Color(0.85, 0.7, 0.3), true)

func _forest(c: Vector3, par: Node3D, rng: RandomNumberGenerator, n: int) -> void:
	for t in n:
		var p = c + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24))
		Util.box(par, p + Vector3(0, 2, 0), Vector3(0.9, 4, 0.9), Color(0.35, 0.22, 0.1), true)
		Util.box(par, p + Vector3(0, 5.5, 0), Vector3(3.5, 3.5, 3.5), Color(0.1, 0.45, 0.15), true)

func _mountain(c: Vector3, par: Node3D, rng: RandomNumberGenerator) -> void:
	var h1 = rng.randf_range(10.0, 16.0)
	var h2 = rng.randf_range(8.0, 14.0)
	Util.box(par, c + Vector3(0, h1 / 2, 0), Vector3(P - 4, h1, P - 4), Color(0.6, 0.55, 0.45), true, "concrete", 0.1)
	Util.box(par, c + Vector3(rng.randf_range(-4, 4), h1 + h2 / 2, rng.randf_range(-4, 4)), Vector3(38, h2, 38), Color(0.5, 0.6, 0.45), true, "grass", 0.1)
	Util.box(par, c + Vector3(0, h1 + h2 + 4, 0), Vector3(20, 8, 20), Color(0.88, 0.9, 0.92), true)

func _pavilion(c: Vector3, par: Node3D, w: float, d: float, col: Color) -> void:
	Util.box(par, c + Vector3(0, 0.1, 0), Vector3(w, 0.2, d), Color(0.7, 0.7, 0.65))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Util.box(par, c + Vector3(sx * (w / 2 - 1), 2.5, sz * (d / 2 - 1)), Vector3(0.8, 5, 0.8), Color(0.8, 0.8, 0.75), true)
	Util.box(par, c + Vector3(0, 5.3, 0), Vector3(w + 2, 0.6, d + 2), col, true)

