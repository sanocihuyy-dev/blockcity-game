extends Node3D

const QUAL := [{"r": 1, "s": 0.6, "sh": false}, {"r": 2, "s": 0.8, "sh": false}, {"r": 3, "s": 1.0, "sh": true}]
const GUN_PRICE := [0, 600, 900, 1500, 2500]
const PAINTS := [Color(0.85, 0.1, 0.1), Color(0.1, 0.3, 0.9), Color(0.95, 0.8, 0.1), Color(0.08, 0.08, 0.1), Color(0.95, 0.95, 0.95)]

var ui
var player
var world
var marker
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var sfx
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

func _ready() -> void:
	_env()
	sfx = load("res://sfx.gd").new()
	add_child(sfx)
	ui = load("res://ui.gd").new()
	ui.main = self
	add_child(ui)
	world = load("res://world.gd").new()
	world.main = self
	world.load_map()
	player = load("res://player.gd").new()
	player.ui = ui
	player.main = self
	add_child(player)
	player.position = world.start_pos()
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
	get_viewport().scaling_3d_scale = q["s"]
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
	var d := {"money": money, "q_next": q_next, "qi": qi, "kills": kills, "tk": total_kills, "qual": qual, "tod": tod, "x": gp.x, "z": gp.z, "guns": owned, "wi": player.wi, "lang": Lang.code}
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
		if player and world:
			_save()

func clock_text() -> String:
	return "%02d:%02d" % [int(fposmod(tod * 24.0 + 6.0, 24.0)), int(fposmod(tod * 1440.0, 60.0))]

func qual_name() -> String:
	return Lang.t("gfx_%d" % qual)

func snd_name() -> String:
	return Lang.t("off" if sfx.muted else "on")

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

func on_npc_killed() -> void:
	sfx.play("hit")
	total_kills += 1
	if qi >= 0 and Dlg.QUESTS[qi]["type"] == "kill":
		kills += 1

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

func _process(delta: float) -> void:
	msg_t -= delta
	_daynight(delta)
	var spd0 := 0.0
	if player.car:
		spd0 = player.car.linear_velocity.length()
	sfx.set_engine(player.car != null, spd0)
	sfx.set_ambient(day_k)
	save_t -= delta
	if save_t <= 0.0:
		save_t = 20.0
		_save()
	var body = player.car if player.car else player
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
	if player.car:
		sp = "%d %s" % [int(spd0 * 3.6), Lang.t("kmh")]
	ui.info = "$%d   %s   %s   %s%s" % [money, player.weapons[player.wi]["n"], sp, clock_text(), ("   " + msg_txt) if msg_t > 0.0 else ""]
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
	ui.mm_pos = Vector2(gp.x, gp.z)
	ui.mm_yaw = player.yaw
	ui.mm_has_goal = marker.visible
	ui.mm_goal = Vector2(marker.position.x, marker.position.z)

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
			var b = player.car if player.car else player
			var t := Vector3(marker.position.x, 1.8, marker.position.z + 24.0)
			b.global_position = t
			_zero(b)
			player.global_position = t
			world.load_now()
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

func _paint(p: int) -> void:
	var car = player._nearest("cars", 20.0)
	if car:
		car.body_mat.albedo_color = PAINTS[p]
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
