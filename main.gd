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
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var tod := 0.15
var qual := 0
var save_t := 20.0
const QUAL := [{"n": "Rendah", "r": 1, "s": 0.6, "sh": false}, {"n": "Sedang", "r": 2, "s": 0.8, "sh": false}, {"n": "Tinggi", "r": 3, "s": 1.0, "sh": true}]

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
	_load()
	apply_quality()
	world.start()
	var lms: Array = []
	for id in world.LM:
		var lp: Vector3 = world.lm_pos(id)
		lms.append(Vector2(lp.x, lp.z))
	ui.mm_lms = lms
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
	sky_mat = psm
	psm.sky_top_color = Color(0.25, 0.5, 0.9)
	psm.sky_horizon_color = Color(0.7, 0.8, 0.95)
	psm.ground_horizon_color = Color(0.7, 0.8, 0.95)
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.92)
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func apply_quality() -> void:
	var q: Dictionary = QUAL[qual]
	world.radius = q["r"]
	get_viewport().scaling_3d_scale = q["s"]
	sun.shadow_enabled = q["sh"]
	set_fog()

func _daynight(delta: float) -> void:
	tod = fposmod(tod + delta / 480.0, 1.0)
	var h := sin(tod * TAU)
	var k := clampf(h * 2.0 + 0.5, 0.0, 1.0)
	sun.rotation_degrees = Vector3(-h * 70.0, -30, 0)
	sun.light_energy = clampf(h * 1.6, 0.0, 1.1)
	env.ambient_light_color = Color(0.25, 0.28, 0.45).lerp(Color(0.75, 0.78, 0.85), k)
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.1).lerp(Color(0.25, 0.5, 0.9), k)
	sky_mat.sky_horizon_color = Color(0.05, 0.06, 0.15).lerp(Color(0.7, 0.8, 0.95), k)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	env.fog_light_color = sky_mat.sky_horizon_color

func _save() -> void:
	var b = player.car if player.car else player
	var gp: Vector3 = b.global_position
	var owned: Array = []
	for w in player.weapons:
		owned.append(w["owned"])
	var d := {"money": money, "q_next": q_next, "qi": qi, "kills": kills, "qual": qual, "tod": tod, "x": gp.x, "z": gp.z, "guns": owned}
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func _load() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	money = int(d.get("money", 0))
	q_next = clampi(int(d.get("q_next", 0)), 0, Dlg.QUESTS.size())
	qi = int(d.get("qi", -1))
	if qi >= Dlg.QUESTS.size():
		qi = -1
	kills = int(d.get("kills", 0))
	qual = clampi(int(d.get("qual", 0)), 0, 2)
	tod = float(d.get("tod", 0.15))
	var g: Array = d.get("guns", [])
	for i in mini(g.size(), player.weapons.size()):
		player.weapons[i]["owned"] = bool(g[i])
	var x := float(d.get("x", 0.0))
	var z := float(d.get("z", 30.0))
	if world.shape(x, z) < 0.95:
		player.position = Vector3(x, 1.5, z)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player and world:
			_save()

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
	_daynight(delta)
	save_t -= delta
	if save_t <= 0.0:
		save_t = 20.0
		_save()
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
	ui.mm_pos = Vector2(gp.x, gp.z)
	ui.mm_yaw = player.yaw
	ui.mm_has_goal = marker.visible
	ui.mm_goal = Vector2(marker.position.x, marker.position.z)

func refresh_phone(msg: String) -> void:
	var q := "-"
	if qi >= 0:
		q = Dlg.QUESTS[qi]["t"]
	var hr := int(fposmod(tod * 24.0 + 6.0, 24.0))
	var mn := int(fposmod(tod * 1440.0, 60.0))
	ui.phone_label.text = "HP - Kota Subang\nJam %02d:%02d   Uang: $%d\nMisi: %s (%d/%d)\nGrafik: %s\n%s" % [hr, mn, money, q, q_next, Dlg.QUESTS.size(), QUAL[qual]["n"], msg]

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
		"qual":
			qual = (qual + 1) % 3
			apply_quality()
			msg = "Grafik: %s" % QUAL[qual]["n"]
		"tp":
			if money < 100:
				msg = "Uang kurang."
			elif not marker.visible:
				msg = "Tidak ada tujuan."
			else:
				money -= 100
				var t := Vector3(marker.position.x, 1.6, marker.position.z + 24.0)
				var b = player.car if player.car else player
				b.global_position = t
				if b is RigidBody3D:
					b.linear_velocity = Vector3.ZERO
					b.angular_velocity = Vector3.ZERO
				player.global_position = t
				world.load_now()
				msg = "Sampai di tujuan!"
		"hud":
			ui.hud_visible = not ui.hud_visible
		"close":
			ui.toggle_phone()
			return
	refresh_phone(msg)
