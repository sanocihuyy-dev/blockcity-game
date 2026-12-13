extends VehicleBody3D

static var sgn := 1.0
static var calibrated := false

const S := 1.5
const T := {
	"sedan": {"m": "sedan", "dim": Vector3(1.5, 1.45, 2.55), "mass": 900.0, "acc": 3.5},
	"sport": {"m": "sedan-sports", "dim": Vector3(1.3, 1.25, 2.55), "mass": 1100.0, "acc": 6.0},
	"hatch": {"m": "hatchback-sports", "dim": Vector3(1.3, 1.25, 2.85), "mass": 950.0, "acc": 5.0},
	"suv": {"m": "suv", "dim": Vector3(1.5, 1.4, 2.55), "mass": 1300.0, "acc": 3.2},
	"taxi": {"m": "taxi", "dim": Vector3(1.5, 1.65, 2.75), "mass": 1000.0, "acc": 3.4},
	"van": {"m": "van", "dim": Vector3(1.5, 1.45, 2.75), "mass": 1400.0, "acc": 2.8},
	"truck": {"m": "truck", "dim": Vector3(1.5, 1.45, 2.95), "mass": 2200.0, "acc": 2.4},
	"police": {"m": "police", "dim": Vector3(1.5, 1.4, 2.9), "mass": 1100.0, "acc": 5.0},
	"ambulance": {"m": "ambulance", "dim": Vector3(1.5, 1.9, 3.25), "mass": 1800.0, "acc": 2.8},
	"kart": {"m": "kart-oobi", "dim": Vector3(1.2, 1.0, 1.8), "mass": 250.0, "acc": 6.0},
}

var ui
var kind := "sedan"
var power := 3000.0
var body_mat: StandardMaterial3D
var occupied := false
var t_cal := 0.0
var flip_t := 0.0
var lvl := 0
var ai := false
var chase := false
var ai_dir := Vector3.ZERO
var ai_lane := 0.0
var stuck_t := 0.0
var dim := Vector3(1.5, 1.45, 2.55) * S
var visual: Node3D = null
var tint_nodes: Array = []

func seat_pos() -> Vector3:
	return Vector3(dim.x * 0.2, 0.3, dim.z * 0.02)

func paint(c: Color) -> void:
	if body_mat:
		body_mat.albedo_color = c
	for m in tint_nodes:
		m.material_overlay = null
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(c.r, c.g, c.b, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_overlay = mat

func _wheel_info(mdl: Node3D) -> Array:
	var out: Array = []
	for n in mdl.find_children("wheel-*", "Node3D", true, false):
		var bb: AABB
		if n is MeshInstance3D and n.mesh:
			bb = n.mesh.get_aabb()
		else:
			bb = Util.aabb_of(n)
		var c: Vector3 = mdl.transform * (n.transform * bb.get_center())
		out.append({"node": n, "c": c, "r": bb.size.y / 2.0 * S, "front": String(n.name).contains("front")})
	return out

func setup(k: String, col: Color) -> void:
	if not T.has(k):
		k = "sedan"
	kind = k
	var t: Dictionary = T[k]
	dim = t["dim"] * S
	mass = t["mass"]
	power = mass * float(t["acc"]) * 0.5
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.1, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(dim.x * 0.92, dim.y * 0.55, dim.z * 0.95)
	cs.shape = bs
	cs.position = Vector3(0, dim.y * 0.6, 0)
	add_child(cs)
	var infos: Array = []
	var ps = Util.load_scene("res://assets/cars/%s.glb" % t["m"])
	if ps:
		var mdl: Node3D = ps.instantiate()
		mdl.rotation.y = PI
		mdl.scale = Vector3.ONE * S
		add_child(mdl)
		visual = mdl
		infos = _wheel_info(mdl)
		for w in infos:
			w["node"].visible = false
		for m in mdl.find_children("*", "MeshInstance3D", true, false):
			if not String(m.name).contains("wheel"):
				tint_nodes.append(m)
	else:
		body_mat = Util.mat(col, 0.35, true)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(dim.x, dim.y * 0.5, dim.z)
		body.mesh = bm
		body.material_override = body_mat
		body.position = Vector3(0, dim.y * 0.55, 0)
		add_child(body)
		Util.box(self, Vector3(0, dim.y * 0.95, dim.z * 0.05), Vector3(dim.x * 0.85, dim.y * 0.4, dim.z * 0.5), Color(0.12, 0.17, 0.25))
	if infos.size() < 4:
		infos.clear()
		for sx in [-1.0, 1.0]:
			for zz in [-1.0, 1.0]:
				infos.append({"node": null, "c": Vector3(sx * dim.x * 0.5 / S, 0.3, zz * dim.z * 0.32 / S), "r": 0.3 * S, "front": zz > 0})
	var wscene = Util.load_scene("res://assets/cars/wheel-default.glb")
	for w in infos:
		var c: Vector3 = w["c"] * S
		c = Vector3(-c.x, c.y, -c.z)
		var wh := VehicleWheel3D.new()
		var rest := 0.12
		wh.position = Vector3(c.x, c.y + rest, c.z)
		wh.wheel_radius = w["r"]
		wh.wheel_rest_length = rest
		wh.suspension_travel = 0.35
		wh.suspension_stiffness = 45.0
		wh.suspension_max_force = mass * 8.0
		wh.damping_compression = 2.3
		wh.damping_relaxation = 2.8
		wh.wheel_friction_slip = 4.0
		wh.wheel_roll_influence = 0.15
		wh.use_as_steering = bool(w["front"])
		wh.use_as_traction = not bool(w["front"])
		if wscene:
			var wm: Node3D = wscene.instantiate()
			wm.scale = Vector3.ONE * S
			if c.x < 0.0:
				wm.rotation.y = PI
			wh.add_child(wm)
		add_child(wh)
	if visual == null:
		paint(col)
	contact_monitor = true
	max_contacts_reported = 3
	body_entered.connect(_on_hit)

func _physics_process(delta: float) -> void:
	var thr := 0.0
	var st := 0.0
	var br := 0.0
	if occupied and ui:
		var m: Vector2 = ui.get_move()
		thr = -m.y
		st = -m.x
		if ui.is_held("cross"):
			thr = maxf(thr, 1.0)
		if ui.is_held("square"):
			br = 1.0
	elif ai or chase:
		var v := _ai_inputs(delta)
		st = v.x
		thr = v.y
	var fv := linear_velocity.dot(-global_transform.basis.z)
	if not calibrated and thr > 0.5:
		t_cal += delta
		if t_cal > 0.9:
			if fv < -0.5:
				sgn = -sgn
				calibrated = true
			elif fv > 0.5:
				calibrated = true
			t_cal = 0.0
	steering = move_toward(steering, st * 0.5 / (1.0 + linear_velocity.length() * 0.04), delta * 3.0)
	var top := 28.0 + float(T[kind]["acc"]) * 2.0
	engine_force = thr * power * sgn if linear_velocity.length() < top else 0.0
	brake = br * mass * 0.06 if br > 0.0 else (mass * 0.01 if absf(thr) < 0.05 else 0.0)
	if occupied and global_transform.basis.y.y < 0.3 and linear_velocity.length() < 2.0:
		flip_t += delta
		if flip_t > 2.0:
			flip_t = 0.0
			rotation = Vector3(0, rotation.y, 0)
			global_position += Vector3(0, 1.5, 0)
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		flip_t = 0.0

func _ai_inputs(delta: float) -> Vector2:
	var fwd := -global_transform.basis.z
	var want: Vector3
	var top := 9.0
	if chase:
		var pp: Vector3 = get_parent().main.player_pos()
		want = pp - global_position
		want.y = 0.0
		want = want.normalized()
		top = 16.0
		if global_position.distance_to(pp) < 9.0:
			top = 0.0
	else:
		var horiz := absf(ai_dir.x) > 0.5
		var lat := (global_position.z - ai_lane) if horiz else (global_position.x - ai_lane)
		var corr := Vector3.ZERO
		var k := -clampf(lat * 0.12, -0.6, 0.6)
		if horiz:
			corr.z = k
		else:
			corr.x = k
		want = (ai_dir + corr).normalized()
	var st := clampf(fwd.signed_angle_to(want, Vector3.UP) * 1.5, -1.0, 1.0)
	var spd := linear_velocity.length()
	var thr := clampf((top - spd) / 4.0, 0.0, 0.8)
	if spd < 0.3 and top > 0.0:
		stuck_t += delta
	else:
		stuck_t = 0.0
	if stuck_t > 7.0 and not chase:
		queue_free()
	return Vector2(st, thr)

var crash_cd := 0.0

func _on_hit(_b) -> void:
	if occupied and linear_velocity.length() > 7.0 and Time.get_ticks_msec() > crash_cd:
		crash_cd = Time.get_ticks_msec() + 800.0
		get_parent().main.sfx.play("crash")
		get_parent().main.player.take_damage(minf(12.0, linear_velocity.length() * 0.4))
