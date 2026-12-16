extends RefCounted

const P = 60.0

var main
var b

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
	var lb = Label3D.new()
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
	var f = c + Vector3(0, 0, 8)
	var gz = 10.0
	match id:
		"plaza":
			Util.box(par, c + Vector3(0, 0.08, 0), Vector3(44, 0.1, 44), Color(0.8, 1, 0.8), false, "grass", 0.1)
			Util.box(par, c + Vector3(0, 0.4, -6), Vector3(9, 0.8, 9), Color(0.85, 0.85, 0.85), true)
			Util.box(par, c + Vector3(0, 0.9, -6), Vector3(7, 0.6, 7), Color(0.25, 0.55, 0.85))
			Util.box(par, c + Vector3(0, 2.5, -6), Vector3(1, 3, 1), Color(0.85, 0.85, 0.85), true)
			b._forest(c + Vector3(-12, 0, 8), par, rng, 3)
		"cityhall":
			b._house(c + Vector3(0, 0, 4), 30.0, 18.0, 9.0, Color(0.92, 0.9, 0.82), false, par)
			for k in 4:
				Util.box(par, c + Vector3(-9 + k * 6.0, 4, 14.5), Vector3(0.9, 8, 0.9), Color(0.95, 0.95, 0.92), true)
			gz = 20.0
		"dealer":
			b._house(f, 26.0, 18.0, 6.0, Color(0.85, 0.9, 1.0), true, par)
			var kinds = ["sedan-sports", "suv", "taxi"]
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
			b._house(f, 22.0, 16.0, 5.5, Color(0.35, 0.42, 0.35), true, par)
			var wf = [["res://assets/weapons/Pistol.glb", 0.26], ["res://assets/weapons/q/SubmachineGun_1.fbx", 0.5], ["res://assets/weapons/Shutgun.glb", 0.85], ["res://assets/weapons/Gun.glb", 0.9], ["res://assets/weapons/Sniper.glb", 1.1], ["res://assets/weapons/RocketLauncher.glb", 1.0], ["res://assets/weapons/Bat.glb", 0.9]]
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
			b._house(f, 24.0, 18.0, 6.0, Color(0.3, 0.32, 0.38), true, par)
			Util.box(par, f + Vector3(4, 0.25, -3), Vector3(5, 0.5, 3), Color(0.9, 0.7, 0.1), true)
			for k in 3:
				Util.prop(par, "res://assets/cars/wheel-default.glb", f + Vector3(-9, k * 0.45, -6), 0.0, 0.75)
			Util.prop(par, "res://assets/props/retro/detail-dumpster-closed.glb", f + Vector3(10, 0, 5), 0.0, 2.2, true)
			_npc_at(par, f + Vector3(2.0, 1.0, -3.0), "Mack", Color(0.9, 0.5, 0.1), "", "garage")
			return
		"hospital":
			b._house(c + Vector3(0, 0, 6), 26.0, 16.0, 7.0, Color(0.95, 0.97, 1.0), false, par)
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(4, 1.2, 0.2), Color(0.9, 0.1, 0.1))
			Util.box(par, c + Vector3(0, 8.5, 14.3), Vector3(1.2, 4, 0.2), Color(0.9, 0.1, 0.1))
			gz = 18.0
		"harbor":
			b._warehouse(c, par, rng, true)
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
				var u = c + Vector3(-15 + k * 10.0, 0, rng.randf_range(-8, 6))
				Util.box(par, u + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2), Color(0.8, 0.8, 0.8))
				Util.box(par, u + Vector3(0, 2.7, 0), Vector3(3.2, 0.3, 3.2), Color.from_hsv(rng.randf(), 0.8, 0.95))
			Util.box(par, c + Vector3(14, 2.5, -14), Vector3(5, 3, 5), Color(0.9, 0.9, 0.85), true)
			Util.box(par, c + Vector3(14, 4.3, -14), Vector3(6, 0.5, 6), Color(0.85, 0.2, 0.2), true)
		"steelyard":
			b._warehouse(c, par, rng, false)
			Util.box(par, c + Vector3(-18, 17, -10), Vector3(4, 34, 4), Color(0.45, 0.45, 0.48), true)
		"farm":
			Util.box(par, c + Vector3(-8, 4, -8), Vector3(20, 8, 14), Color(0.7, 0.15, 0.12), true)
			Util.box(par, c + Vector3(-8, 8.6, -8), Vector3(22, 1.2, 16), Color(0.3, 0.2, 0.15), true)
			Util.box(par, c + Vector3(12, 7, -8), Vector3(5, 14, 5), Color(0.75, 0.75, 0.78), true)
			b._field(c + Vector3(0, 0, 0), par, rng)
		"airfield":
			Util.box(par, c + Vector3(0, 0.1, 0), Vector3(P - 2, 0.06, P - 2), Color(0.8, 0.8, 0.8), false, "concrete", 0.1)
			b._warehouse(c + Vector3(-10, 0, -14), par, rng, false)
			Util.box(par, c + Vector3(18, 7, 4), Vector3(6, 14, 6), Color(0.9, 0.9, 0.92), true)
			Util.box(par, c + Vector3(18, 15, 4), Vector3(8, 2.5, 8), Color(0.3, 0.55, 0.7), true)
		"observatory":
			Util.box(par, c + Vector3(0, 3, -6), Vector3(12, 6, 12), Color(0.9, 0.9, 0.92), true, "plaster", 0.2)
			Util.box(par, c + Vector3(0, 8, -6), Vector3(9, 4, 9), Color(0.75, 0.78, 0.85), true)
	_npc_at(par, c + Vector3(3, 1.0, gz), Dlg.pick_name(), Color(1, 0.85, 0.1), id)

func _atm(par: Node3D, pos: Vector3, id: String) -> void:
	var n = Node3D.new()
	par.add_child(n)
	n.position = pos
	n.add_to_group("atms")
	n.set_meta("id", id)
	Util.box(n, Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.6), Color(0.35, 0.37, 0.42), true)
	Util.box(n, Vector3(0, 1.4, 0.31), Vector3(0.6, 0.4, 0.02), Color(0.3, 1.0, 0.6))
	Util.box(n, Vector3(0, 1.9, 0), Vector3(0.9, 0.2, 0.6), Color(0.1, 0.4, 0.8))

func _store(id: String, c: Vector3, par: Node3D, food: bool) -> void:
	var f = c + Vector3(0, 0, 8)
	var W_ = 22.0
	var D = 18.0
	b._house(f, W_, D, 6.0, Color(1.0, 0.85, 0.7) if food else Color(0.75, 0.9, 1.0), true, par)
	var cp = f + Vector3(-W_ * 0.2, 1.2, -D * 0.1)
	var reg = cp + Vector3(1.5, 0, 0)
	Util.prop(par, "res://assets/props/shop/cash-register.glb", reg, 0.0, 0.55)
	var rg = Node3D.new()
	par.add_child(rg)
	rg.position = reg
	rg.add_to_group("registers")
	rg.set_meta("store", id)
	_npc_at(par, f + Vector3(-W_ * 0.2 + 1.5, 1.0, -D * 0.1 - 1.6), "Sam", Color(0.9, 0.9, 0.9), "", "", id)
	_atm(par, f + Vector3(5.0, 0, D / 2 + 0.7), id)
	var back = f + Vector3(0, 0, -D / 2 + 1.0)
	if food:
		var foods = ["burger", "fries", "donut-sprinkles", "hot-dog", "cup-coffee"]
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

