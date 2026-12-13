extends Node3D

const QUAL := [{"r": 1, "s": 0.6, "sh": false}, {"r": 2, "s": 0.8, "sh": false}, {"r": 3, "s": 1.0, "sh": true}]
const GUN_PRICE := [0, 600, 900, 1500, 2500]
const CARS := [["sedan", 1500], ["taxi", 1800], ["van", 2200], ["hatch", 2500], ["suv", 3500], ["sport", 4000]]
const PAINTS := [Color(0.85, 0.1, 0.1), Color(0.1, 0.3, 0.9), Color(0.95, 0.8, 0.1), Color(0.08, 0.08, 0.1), Color(0.95, 0.95, 0.95)]

var ui
var player
var world
var marker
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var sfx
var ready_ok := false
var money := 0
var kills := 0
var total_kills := 0
var qi := -1
var q_next := 0
var msg_t := 0.0
var msg_txt := ""
var tod := 0.15
var day_k := 1.0
var qual := 0
var save_t := 20.0
var auto_aim := true
var blood := true
var wanted := 0
var wanted_t := 0.0
var cops_hostile := false
var cop_t := 0.0
var rob := {}
var closed := {}
var atm := {}
var taxi_t := -1.0
var dead_t := -1.0

func _ready() -> void:
	_env()
	sfx = load("res://sfx.gd").new()
	add_child(sfx)
	ui = load("res://ui.gd").new()
	ui.main = self
	add_child(ui)
	ui.boot_text = "Loading map..."
	await get_tree().process_frame
	world = load("res://world.gd").new()
	world.main = self
	world.load_map()
	ui.boot_text = "Creating player..."
	await get_tree().process_frame
	player = load("res://player.gd").new()
	player.ui = ui
	player.main = self
	add_child(player)
	player.position = world.start_pos()
	world.player = player
	add_child(world)
	_load()
	apply_quality()
	ui.boot_text = "Building city..."
	await get_tree().process_frame
	world.start()
	ui.boot_text = "Almost ready..."
	await get_tree().process_frame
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
	ui.boot_text = ""
	ready_ok = true

func _env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	sky_mat = psm
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func set_fog() -> void:
	env.fog_density = 1.4 / (world.radius * 120.0)

func apply_quality() -> void:
	var q: Dictionary = QUAL[qual]
	world.radius = q["r"]
	world.kit_density = [0.25, 0.5, 0.8][qual]
	Util.hd_on = qual == 2
	sun.shadow_enabled = q["sh"]
	set_fog()

func _daynight(delta: float) -> void:
	tod = fposmod(tod + delta / 480.0, 1.0)
	var h := sin(tod * TAU)
	var k := clampf(h * 2.0 + 0.5, 0.0, 1.0)
	day_k = k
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
	var d := {"money": money, "q_next": q_next, "qi": qi, "kills": kills, "tk": total_kills, "qual": qual, "tod": tod, "x": gp.x, "z": gp.z, "guns": owned, "wi": player.wi, "lang": Lang.code, "aim": auto_aim, "blood": blood, "grip": player.grip, "closed": closed}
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
	total_kills = int(d.get("tk", 0))
	qual = clampi(int(d.get("qual", 0)), 0, 2)
	tod = float(d.get("tod", 0.15))
	auto_aim = bool(d.get("aim", true))
	blood = bool(d.get("blood", true))
	player.grip = clampi(int(d.get("grip", 0)), 0, 3)
	var cl = d.get("closed", {})
	if typeof(cl) == TYPE_DICTIONARY:
		closed = cl
	var lg := str(d.get("lang", "en"))
	Lang.code = lg if (lg == "en" or lg == "id") else "en"
	var g: Array = d.get("guns", [])
	for i in mini(g.size(), player.weapons.size()):
		player.weapons[i]["owned"] = bool(g[i])
	player.wi = clampi(int(d.get("wi", 0)), 0, player.weapons.size() - 1)
	if not player.weapons[player.wi]["owned"]:
		player.wi = 0
	var x := float(d.get("x", 0.0))
	var z := float(d.get("z", 0.0))
	var t: String = world.terrain(world._ci(x), world._ci(z))
	if t != "~" and t != "r" and t != "M":
		player.position = Vector3(x, 1.5, z)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if ready_ok:
			_save()

func clock_text() -> String:
	return "%02d:%02d" % [int(fposmod(tod * 24.0 + 6.0, 24.0)), int(fposmod(tod * 1440.0, 60.0))]

func qual_name() -> String:
	return Lang.t("gfx_%d" % qual)

func snd_name() -> String:
	return Lang.t("off" if sfx.muted else "on")

func player_pos() -> Vector3:
	return player.car.global_position if player.car else player.global_position

func player_speed() -> float:
	if player.car:
		return player.car.linear_velocity.length()
	return Vector2(player.velocity.x, player.velocity.z).length()

func can_see(from: Node3D, pp: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from.global_position + Vector3(0, 1.4, 0), pp + Vector3(0, 1.0, 0))
	q.exclude = [from.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return true
	return r.collider == player or r.collider == player.car

func jobs_text() -> String:
	var s := ""
	if qi >= 0:
		s = Lang.t("j_active") % Lang.t("q%d_t" % qi)
	elif q_next < Dlg.QUESTS.size():
		s = Lang.t("j_none") + "\n" + Lang.t("j_next") % Lang.t("lm_" + str(Dlg.QUESTS[q_next]["giver"]))
	else:
		s = Lang.t("j_none")
	return s + "\n\n" + Lang.t("j_count") % [q_next, Dlg.QUESTS.size()]

func stats_text() -> String:
	var n := 0
	for w in player.weapons:
		if w["owned"]:
			n += 1
	return Lang.t("s_money") % money + "\n" + Lang.t("s_kills") % total_kills + "\n" + Lang.t("s_time") % clock_text() + "\n" + Lang.t("s_guns") % [n, player.weapons.size()]

func on_npc_killed(n) -> void:
	total_kills += 1
	if qi >= 0 and Dlg.QUESTS[qi]["type"] == "kill" and not n.cop:
		kills += 1
	if not rob.is_empty() and rob.get("clerk") == n:
		_rob_end(false)

func on_player_hit() -> void:
	sfx.voice("hit")

func on_player_shot(c) -> void:
	alarm(c.global_position)

func alarm(pos: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.global_position.distance_to(pos) < 28.0:
			n.fear(pos)
	if rob.is_empty():
		add_wanted(1)

func chat(n) -> void:
	ui.show_dialog(Dlg.chat(n.nm, n.role))

func talk_giver(n) -> void:
	var nm: String = n.nm
	if qi >= 0:
		ui.show_dialog([Lang.t("g_busy") % [nm, Lang.t("q%d_t" % qi)]])
		return
	if q_next >= Dlg.QUESTS.size():
		ui.show_dialog(Dlg.chat(nm, "citizen"))
		return
	var q: Dictionary = Dlg.QUESTS[q_next]
	if q["giver"] == n.gid:
		var ls: Array = []
		for l in Lang.a("q%d_l" % q_next):
			ls.append(nm + ": " + l)
		ui.show_dialog(ls, _start_quest)
	else:
		ui.show_dialog([Lang.t("g_wrong1") % nm, Lang.t("g_wrong2") % [nm, Lang.t("lm_" + str(q["giver"]))]])

func _start_quest() -> void:
	qi = q_next
	kills = 0

func _complete() -> void:
	var rw: int = Dlg.QUESTS[qi]["reward"]
	money += rw
	sfx.play("quest")
	qi = -1
	q_next += 1
	ui.show_dialog([Lang.t("job_done") % rw])

func _dir(a: Vector3, b: Vector3) -> String:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var names: Array = Lang.a("dirs")
	var idx := int(round(rad_to_deg(atan2(d.x, -d.y)) / 45.0)) % 8
	if idx < 0:
		idx += 8
	var dist := d.length()
	return "%s %s" % [names[idx], ("%d m" % int(dist)) if dist < 1000.0 else ("%.1f km" % (dist / 1000.0))]

func _zero(b) -> void:
	if b is RigidBody3D:
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	else:
		b.velocity = Vector3.ZERO

func banner(txt: String, secs := 2.5) -> void:
	ui.banner = txt
	ui.banner_t = secs

func _process(delta: float) -> void:
	if not ready_ok:
		return
	msg_t -= delta
	_daynight(delta)
	var car = player.car
	var spd0 := 0.0
	var lat := 0.0
	if car:
		spd0 = car.linear_velocity.length()
		lat = absf(car.linear_velocity.dot(car.global_transform.basis.x))
	sfx.set_engine(car != null, spd0)
	sfx.set_ambient(day_k)
	sfx.car_audio(car != null, spd0, maxf(-ui.get_move().y, 1.0 if ui.is_held("cross") else 0.0), lat, delta)
	save_t -= delta
	if save_t <= 0.0:
		save_t = 20.0
		_save()
	var body = car if car else player
	var gp: Vector3 = body.global_position
	var cp: Vector3 = world.clamp_pos(gp)
	if cp.x != gp.x or cp.z != gp.z:
		body.global_position = cp
		_zero(body)
		msg_t = 2.5
		msg_txt = Lang.t("edge")
	if gp.y < -1.5:
		body.global_position = world.last_safe
		_zero(body)
		msg_t = 2.5
		msg_txt = Lang.t("water")
	var sp := ""
	if car:
		sp = "%d %s" % [int(spd0 * 3.6), Lang.t("kmh")]
	ui.info = "$%d   %s   %s   %s%s" % [money, player.weapons[player.wi]["n"], sp, clock_text(), ("   " + msg_txt) if msg_t > 0.0 else ""]
	_quest_hint(gp)
	ui.mm_pos = Vector2(gp.x, gp.z)
	ui.mm_yaw = player.yaw
	ui.mm_has_goal = marker.visible
	ui.mm_goal = Vector2(marker.position.x, marker.position.z)
	ui.wanted = wanted
	_rob_tick(delta)
	_atm_tick(delta)
	_cops_tick(delta)
	if taxi_t > 0.0:
		taxi_t -= delta
		if taxi_t <= 0.0:
			var t := Vector3(marker.position.x, 1.8, marker.position.z + 24.0)
			body.global_position = t
			_zero(body)
			player.global_position = t
			world.load_now()
	if dead_t > 0.0:
		dead_t -= delta
		if dead_t <= 0.0:
			_respawn("hosp")

func _quest_hint(gp: Vector3) -> void:
	var hint := ""
	marker.visible = false
	if qi >= 0:
		var q: Dictionary = Dlg.QUESTS[qi]
		if q["type"] == "reach":
			var to: Vector3 = world.lm_pos(q["to"])
			marker.position = Vector3(to.x, 30, to.z)
			marker.visible = true
			hint = Lang.t("hint_job") % [Lang.t("q%d_t" % qi), _dir(gp, to)]
			if (player.car != null) == q["car"] and Vector2(to.x - gp.x, to.z - gp.z).length() < 9.0:
				_complete()
		else:
			hint = Lang.t("hint_kill") % [Lang.t("q%d_t" % qi), kills, q["n"]]
			if kills >= q["n"]:
				_complete()
	elif q_next < Dlg.QUESTS.size():
		var gid: String = Dlg.QUESTS[q_next]["giver"]
		var gl: Vector3 = world.lm_pos(gid)
		marker.position = Vector3(gl.x, 30, gl.z)
		marker.visible = true
		hint = Lang.t("hint_meet") % [Lang.t("lm_" + gid), _dir(gp, gl)]
	ui.quest_text = hint

# ---------------- Polisi dan buronan ----------------
func add_wanted(n: int) -> void:
	wanted = mini(3, maxi(wanted, n))
	wanted_t = 30.0

func _grace() -> bool:
	if not atm.is_empty() and atm.get("state") == "stay":
		return true
	return not rob.is_empty() and rob.get("state") in ["hands", "open", "pick", "stay"]

func _cops_tick(delta: float) -> void:
	cops_hostile = wanted > 0 and not _grace() and atm.is_empty()
	if wanted > 0:
		if not _grace():
			wanted_t -= delta
			if wanted_t <= 0.0:
				wanted -= 1
				wanted_t = 25.0
		cop_t -= delta
		if cop_t <= 0.0:
			cop_t = 2.5
			var cops := get_tree().get_nodes_in_group("cops")
			if cops.size() < wanted * 2:
				var rp = world.road_pos(player_pos(), 45.0, 75.0)
				if rp:
					world.spawn_cop(rp["pos"] + Vector3(0, 0.3, 0))
			if wanted >= 2:
				var has := false
				for c in get_tree().get_nodes_in_group("cars"):
					if c.kind == "police" and c.chase:
						has = true
				if not has:
					var rp2 = world.road_pos(player_pos(), 70.0, 100.0)
					if rp2:
						var pc = world.spawn_car("police", rp2["pos"] + Vector3(0, 0.4, 0), rp2["yaw"])
						pc.chase = true
	else:
		for c in get_tree().get_nodes_in_group("cops"):
			c.queue_free()
		for c in get_tree().get_nodes_in_group("cars"):
			if c.kind == "police" and c.chase:
				c.chase = false
				c.ai = false

func busted() -> void:
	var fine := mini(money, 300 + 150 * wanted)
	money -= fine
	banner(Lang.t("busted"))
	_respawn("city")
	ui.show_dialog([Lang.t("fine") % fine])

func player_died() -> void:
	if dead_t > 0.0:
		return
	banner(Lang.t("wasted"), 3.0)
	dead_t = 3.0

func _respawn(where: String) -> void:
	var pos: Vector3 = world.lm_pos("hospital" if where == "hosp" else "cityhall") + Vector3(0, 1.8, 40)
	if player.car:
		player._exit_car()
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.hp = 100.0
	wanted = 0
	_rob_end(false)
	atm.clear()
	ui.atm_on = false
	ui._recalc()
	if where == "hosp":
		var bill := mini(money, 200)
		money -= bill
		ui.show_dialog([Lang.t("hosp") % bill])
	world.load_now()

# ---------------- Rampok toko ----------------
func spawn_money(pos: Vector3, amount: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	n.add_to_group("pickups")
	n.set_meta("amount", amount)
	Util.box(n, Vector3(0, 0.2, 0), Vector3(0.45, 0.4, 0.3), Color(0.2, 0.7, 0.3))
	Util.box(n, Vector3(0, 0.45, 0), Vector3(0.2, 0.12, 0.2), Color(0.9, 0.85, 0.3))

func store_open(id: String) -> bool:
	return float(closed.get(id, 0.0)) < Time.get_unix_time_from_system()

func _rob_tick(delta: float) -> void:
	if rob.is_empty():
		if player.aim and not player.car and not ui.ui_blocked:
			var cl = player._nearest("clerk", 7.0)
			if cl and not cl.dead and store_open(cl.store):
				var f := -player.cam.global_transform.basis.z
				if f.angle_to((cl.global_position + Vector3(0, 1.2, 0) - player.cam.global_position).normalized()) < 0.5:
					rob = {"state": "hands", "t": 1.6, "clerk": cl, "store": cl.store, "amount": 0}
					cl.set_hands(true)
					add_wanted(1)
		ui.timer_text = ""
		return
	var cl = rob.get("clerk")
	if cl == null or not is_instance_valid(cl) or cl.dead:
		_rob_end(false)
		return
	rob["t"] -= delta
	match rob["state"]:
		"hands":
			if not player.aim or player_pos().distance_to(cl.global_position) > 10.0:
				_rob_end(false)
			elif rob["t"] <= 0.0:
				cl.set_hands(false)
				cl.play_once("Interact", 1.4)
				rob["state"] = "open"
				rob["t"] = 1.4
		"open":
			if rob["t"] <= 0.0:
				var reg = null
				for r in get_tree().get_nodes_in_group("registers"):
					if r.get_meta("store") == rob["store"]:
						reg = r
				if reg:
					var amt := randi_range(250, 650)
					spawn_money(reg.global_position + Vector3(0, 0.1, 0.9), amt)
					rob["amount"] = amt
				rob["state"] = "pick"
				rob["t"] = 25.0
		"pick":
			ui.timer_text = Lang.t("rob_take")
			if rob["t"] <= 0.0:
				_rob_end(false)
		"stay":
			ui.timer_text = Lang.t("rob_stay") % int(ceil(rob["t"]))
			if rob["t"] <= 0.0:
				var near: bool = player_pos().distance_to(rob["pos"]) < 20.0
				_rob_end(near)

func pickup(p) -> void:
	var amt: int = int(p.get_meta("amount"))
	p.queue_free()
	sfx.play("quest")
	if not rob.is_empty() and rob["state"] == "pick":
		rob["amount"] = amt
		rob["state"] = "stay"
		rob["t"] = 15.0
		rob["pos"] = player_pos()
		wanted_t = 30.0
	else:
		money += amt

func _rob_end(success: bool) -> void:
	if rob.is_empty():
		return
	var cl = rob.get("clerk")
	if cl and is_instance_valid(cl) and not cl.dead:
		cl.set_hands(false)
	if success:
		money += int(rob["amount"])
		closed[rob["store"]] = Time.get_unix_time_from_system() + 3600.0
		banner(Lang.t("rob_done") % int(rob["amount"]))
		add_wanted(2)
	elif rob.get("state") in ["stay", "pick"]:
		add_wanted(2)
	rob = {}
	ui.timer_text = ""

# ---------------- ATM ----------------
func atm_active() -> bool:
	return not atm.is_empty() and atm.get("on", false)

func atm_start(a) -> void:
	var key := "atm_%d_%d" % [int(a.global_position.x), int(a.global_position.z)]
	if not store_open(key):
		banner(Lang.t("atm_used") % int((float(closed[key]) - Time.get_unix_time_from_system()) / 60.0))
		return
	atm = {"on": true, "key": key, "prog": 0, "fails": 0, "dir": randi() % 4, "t": 1.6, "state": "game"}
	ui.atm_on = true
	ui.atm_total = 5
	ui._recalc()

func _atm_tick(delta: float) -> void:
	if atm.is_empty():
		return
	if atm["state"] == "stay":
		atm["t"] -= delta
		ui.timer_text = Lang.t("rob_stay") % int(ceil(atm["t"]))
		if atm["t"] <= 0.0:
			var near: bool = player_pos().distance_to(atm["pos"]) < 20.0
			if near:
				var amt: int = atm["amount"]
				money += amt
				banner(Lang.t("rob_done") % amt)
			closed[atm["key"]] = Time.get_unix_time_from_system() + 3600.0
			add_wanted(2)
			atm.clear()
			ui.timer_text = ""
		return
	atm["t"] -= delta
	ui.atm_dir = atm["dir"]
	ui.atm_prog = atm["prog"]
	ui.atm_frac = clampf(atm["t"] / (1.6 - 0.12 * atm["prog"]), 0.0, 1.0)
	var pressed := -1
	for i in 4:
		if ui.consume(["up", "down", "left", "right"][i]):
			pressed = i
	var fail := false
	if pressed >= 0:
		if pressed == atm["dir"]:
			atm["prog"] += 1
			sfx.play("quest", 1.6)
			atm["dir"] = randi() % 4
			atm["t"] = 1.6 - 0.12 * atm["prog"]
		else:
			fail = true
	elif atm["t"] <= 0.0:
		fail = true
	if fail:
		atm["fails"] += 1
		atm["t"] = 1.6 - 0.12 * atm["prog"]
		atm["dir"] = randi() % 4
		if atm["fails"] >= 3:
			banner(Lang.t("atm_fail"))
			add_wanted(2)
			closed[atm["key"]] = Time.get_unix_time_from_system() + 3600.0
			atm.clear()
			ui.atm_on = false
			ui._recalc()
			return
	if atm["prog"] >= 5:
		ui.atm_on = false
		ui._recalc()
		banner(Lang.t("atm_ok"))
		add_wanted(1)
		atm["state"] = "stay"
		atm["t"] = 15.0
		atm["pos"] = player_pos()
		atm["amount"] = randi_range(300, 900)

# ---------------- Toko ----------------
func open_shop(kind: String, msg := "") -> void:
	var rows: Array = []
	if kind == "gunshop":
		for k in player.weapons.size():
			var w: Dictionary = player.weapons[k]
			var row := {"t": "%s   dmg %d" % [w["n"], int(w["dmg"])], "on": true}
			if w["owned"]:
				row["b"] = Lang.t("equipped") if player.wi == k else Lang.t("equip")
				row["cb"] = _equip.bind(k)
			else:
				row["b"] = Lang.t("buy") % GUN_PRICE[k]
				row["on"] = money >= GUN_PRICE[k]
				row["cb"] = _buy_gun.bind(k)
			rows.append(row)
		ui.show_shop(Lang.t("shop_gun"), money, rows, msg)
		return
	if kind == "dealer":
		for c in CARS:
			rows.append({"t": c[0].capitalize(), "b": Lang.t("buy") % c[1], "on": money >= c[1], "cb": _buy_car.bind(c[0], c[1])})
		ui.show_shop(Lang.t("shop_dealer"), money, rows, msg)
		return
	var car = player._nearest("cars", 20.0)
	if car == null:
		ui.show_shop(Lang.t("shop_gar"), money, rows, Lang.t("gar_nocar"))
		return
	var names: Array = Lang.a("paint")
	for p in names.size():
		rows.append({"t": Lang.t("gar_paint") % names[p], "b": "OK", "on": true, "cb": _paint.bind(p)})
	if car.lvl >= 3:
		rows.append({"t": Lang.t("gar_max"), "b": "-", "on": false, "cb": _engine})
	else:
		var price: int = 500 * (car.lvl + 1)
		rows.append({"t": Lang.t("gar_engine") % [car.lvl + 1, price], "b": Lang.t("buy") % price, "on": money >= price, "cb": _engine})
	ui.show_shop(Lang.t("shop_gar"), money, rows, msg)

func _equip(k: int) -> void:
	player.wi = k
	open_shop("gunshop")

func _buy_gun(k: int) -> void:
	if money < GUN_PRICE[k]:
		open_shop("gunshop", Lang.t("poor"))
		return
	money -= GUN_PRICE[k]
	player.weapons[k]["owned"] = true
	player.wi = k
	sfx.play("quest")
	open_shop("gunshop", Lang.t("bought") % player.weapons[k]["n"])

func _buy_car(kind: String, price: int) -> void:
	if money < price:
		open_shop("dealer", Lang.t("poor"))
		return
	money -= price
	var pos: Vector3 = player.global_position + Vector3(7, 1.5, 4)
	world.spawn_car(kind, pos, 0.0)
	sfx.play("quest")
	open_shop("dealer", Lang.t("car_bought"))

func _paint(p: int) -> void:
	var car = player._nearest("cars", 20.0)
	if car:
		car.paint(PAINTS[p])
	open_shop("garage", Lang.t("gar_done"))

func _engine() -> void:
	var car = player._nearest("cars", 20.0)
	if car and car.lvl < 3:
		var price: int = 500 * (car.lvl + 1)
		if money >= price:
			money -= price
			car.power *= 1.2
			car.lvl += 1
			open_shop("garage", Lang.t("gar_done"))
			return
	open_shop("garage", Lang.t("poor"))

# ---------------- Menu Start dan HP ----------------
func toggle_menu() -> void:
	if ui.menu:
		ui.close_menu(true)
	else:
		_show_menu()

func _onoff(v: bool) -> String:
	return Lang.t("on" if v else "off")

func _show_menu() -> void:
	var rows := [
		{"t": Lang.t("set_aim") % _onoff(auto_aim), "cb": menu_do.bind("aim")},
		{"t": Lang.t("set_blood") % _onoff(blood), "cb": menu_do.bind("blood")},
		{"t": "Language: " + ("English" if Lang.code == "en" else "Bahasa Indonesia"), "cb": menu_do.bind("lang")},
		{"t": Lang.t("st_gfx") % qual_name(), "cb": menu_do.bind("gfx")},
		{"t": Lang.t("st_snd") % snd_name(), "cb": menu_do.bind("snd")},
		{"t": Lang.t("set_grip") % player.grip, "cb": menu_do.bind("grip")},
		{"t": Lang.t("set_credits"), "cb": menu_do.bind("credits")},
		{"t": Lang.t("resume"), "cb": toggle_menu},
	]
	ui.show_menu(Lang.t("set_title"), rows, "")

func menu_do(a: String) -> void:
	var extra := ""
	match a:
		"aim":
			auto_aim = not auto_aim
		"blood":
			blood = not blood
		"lang":
			set_lang("id" if Lang.code == "en" else "en")
		"gfx":
			qual = (qual + 1) % 3
			apply_quality()
		"snd":
			sfx.toggle_mute()
		"grip":
			player.set_grip((player.grip + 1) % 4)
		"credits":
			extra = Lang.t("credits_txt")
	_show_menu()
	if extra != "":
		ui.show_menu(Lang.t("set_title"), [{"t": Lang.t("resume"), "cb": toggle_menu}], extra)

func set_lang(c: String) -> void:
	Lang.code = c
	for l in get_tree().get_nodes_in_group("lm_labels"):
		l.text = Lang.t("lm_" + str(l.get_meta("id")))
	_save()

func phone_do(a: String) -> String:
	match a:
		"taxi":
			if money < 100:
				return Lang.t("t_poor")
			if not marker.visible:
				return Lang.t("t_nogoal")
			money -= 100
			taxi_t = 2.6
			return Lang.t("t_ok")
		"cam_cycle":
			player.cam_mode = (player.cam_mode + 1) % 3
		"cam_slow":
			Engine.time_scale = 0.3 if Engine.time_scale > 0.9 else 1.0
		"cam_hud":
			ui.hud_visible = not ui.hud_visible
		"cam_time":
			tod = fposmod(tod + 0.125, 1.0)
		"lang_en":
			set_lang("en")
			return ""
		"lang_id":
			set_lang("id")
			return ""
		"gfx":
			qual = (qual + 1) % 3
			apply_quality()
			return ""
		"snd":
			sfx.toggle_mute()
			return ""
	return Lang.t("c_ok")
