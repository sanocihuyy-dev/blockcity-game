extends Node3D

var ui
var player
var world
var marker
var env: Environment
var money := 0
var kills := 0
var qi := -1
var q_next := 0
var edge_t := 0.0

func _ready() -> void:
	_env()
	ui = load("res://ui.gd").new()
	ui.main = self
	add_child(ui)
	player = load("res://player.gd").new()
	player.ui = ui
	player.main = self
	add_child(player)
	player.position = Vector3(0, 1.0, 30)
	world = load("res://world.gd").new()
	world.main = self
	world.player = player
	add_child(world)
	world.start()
	set_fog()
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.5
	cm.bottom_radius = 2.5
	cm.height = 60.0
	marker.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1, 0.1, 0.1, 0.4)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.disable_fog = true
	marker.material_override = mm
	marker.visible = false
	add_child(marker)

func _env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.5, 0.9)
	psm.sky_horizon_color = Color(0.7, 0.8, 0.95)
	psm.ground_horizon_color = Color(0.7, 0.8, 0.95)
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.92)
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func set_fog() -> void:
	env.fog_density = 1.4 / (world.radius * 120.0)

func on_npc_killed() -> void:
	if qi >= 0 and Dlg.QUESTS[qi]["type"] == "kill":
		kills += 1

func chat(n) -> void:
	ui.show_dialog(Dlg.chat(n.nm, n.role))

func talk_giver(n) -> void:
	var nm: String = n.nm
	if qi >= 0:
		ui.show_dialog([nm + ": Selesaikan dulu misimu ya: " + Dlg.QUESTS[qi]["t"] + "."])
		return
	if q_next >= Dlg.QUESTS.size():
		ui.show_dialog(Dlg.chat(nm, "warga"))
		return
	var q: Dictionary = Dlg.QUESTS[q_next]
	if q["giver"] == n.gid:
		var ls: Array = []
		for l in q["lines"]:
			ls.append(nm + ": " + l)
		ui.show_dialog(ls, func(): _start_quest())
	else:
		var gn: String = world.LM[q["giver"]]["n"]
		ui.show_dialog([nm + ": Halo! Aku belum ada kerjaan buat kamu.", nm + ": Coba temui orang berbaju kuning di " + gn + "."])

func _start_quest() -> void:
	qi = q_next
	kills = 0

func _complete() -> void:
	var rw: int = Dlg.QUESTS[qi]["reward"]
	money += rw
	qi = -1
	q_next += 1
	ui.show_dialog(["Misi selesai! Kamu dapat $%d." % rw])

func _dir(a: Vector3, b: Vector3) -> String:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var names := ["Utara", "Timur Laut", "Timur", "Tenggara", "Selatan", "Barat Daya", "Barat", "Barat Laut"]
	var idx := int(round(rad_to_deg(atan2(d.x, -d.y)) / 45.0)) % 8
	if idx < 0:
		idx += 8
	var dist := d.length()
	return "%s %s" % [names[idx], ("%d m" % int(dist)) if dist < 1000.0 else ("%.1f km" % (dist / 1000.0))]

func _process(delta: float) -> void:
	edge_t -= delta
	var body = player.car if player.car else player
	var gp: Vector3 = body.global_position
	if world.shape(gp.x, gp.z) > 1.03:
		body.global_position = Vector3(gp.x * 0.96, gp.y + 0.5, gp.z * 0.96)
		if body is RigidBody3D:
			body.linear_velocity = Vector3.ZERO
		else:
			body.velocity = Vector3.ZERO
		edge_t = 2.5
	var sp := ""
	if player.car:
		sp = "%d km/j" % int(player.car.linear_velocity.length() * 3.6)
	ui.info = "$%d   %s   %s%s" % [money, player.weapons[player.wi]["n"], sp, "   BATAS KOTA!" if edge_t > 0.0 else ""]
	var hint := ""
	marker.visible = false
	if qi >= 0:
		var q: Dictionary = Dlg.QUESTS[qi]
		if q["type"] == "reach":
			var to: Vector3 = world.lm_pos(q["to"])
			marker.position = Vector3(to.x, 30, to.z)
			marker.visible = true
			hint = "Misi: %s -> %s" % [q["t"], _dir(gp, to)]
			if (player.car != null) == q["car"] and Vector2(to.x - gp.x, to.z - gp.z).length() < 9.0:
				_complete()
		else:
			hint = "Misi: %s (%d/%d)" % [q["t"], kills, q["n"]]
			if kills >= q["n"]:
				_complete()
	elif q_next < Dlg.QUESTS.size():
		var gid: String = Dlg.QUESTS[q_next]["giver"]
		var gl: Vector3 = world.lm_pos(gid)
		marker.position = Vector3(gl.x, 30, gl.z)
		marker.visible = true
		hint = "Temui NPC kuning di %s -> %s" % [world.LM[gid]["n"], _dir(gp, gl)]
	ui.quest_text = hint

func refresh_phone(msg: String) -> void:
	var q := "-"
	if qi >= 0:
		q = Dlg.QUESTS[qi]["t"]
	ui.phone_label.text = "HP - Kota Subang\nUang: $%d\nMisi: %s (%d/%d selesai)\nRender: %d\n%s" % [money, q, q_next, Dlg.QUESTS.size(), world.radius, msg]

func phone_action(a: String) -> void:
	var msg := ""
	match a:
		"color":
			if player.car:
				player.car.body_mat.albedo_color = Color.from_hsv(randf(), 0.8, 0.9)
			else:
				msg = "Masuk kendaraan dulu."
		"power":
			if not player.car:
				msg = "Masuk kendaraan dulu."
			elif money >= 500:
				money -= 500
				player.car.power *= 1.2
				msg = "Tenaga naik!"
			else:
				msg = "Uang kurang."
		"gun":
			if money >= 400:
				for w in player.weapons:
					if not w["owned"]:
						w["owned"] = true
						money -= 400
						msg = "Dapat " + w["n"]
						break
				if msg == "":
					msg = "Semua senjata sudah dimiliki."
			else:
				msg = "Uang kurang."
		"rend":
			world.radius = world.radius % 3 + 1
			set_fog()
			msg = "Jarak render: %d (1 = ringan)" % world.radius
		"hud":
			ui.hud_visible = not ui.hud_visible
		"close":
			ui.toggle_phone()
			return
	refresh_phone(msg)
