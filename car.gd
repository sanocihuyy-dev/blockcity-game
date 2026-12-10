extends VehicleBody3D

static var sgn := 1.0
static var calibrated := false

const TYPES := {
	"sedan": {"size": Vector3(1.8, 0.6, 4.0), "mass": 900.0, "acc": 3.5, "cab": Vector3(1.6, 0.55, 2.0), "r": 0.4},
	"sport": {"size": Vector3(1.9, 0.5, 4.2), "mass": 1100.0, "acc": 6.0, "cab": Vector3(1.5, 0.45, 1.6), "r": 0.4},
	"truck": {"size": Vector3(2.4, 1.0, 6.0), "mass": 3000.0, "acc": 2.4, "cab": Vector3(2.2, 1.0, 1.8), "r": 0.5},
	"bike": {"size": Vector3(0.7, 0.5, 2.0), "mass": 250.0, "acc": 6.0, "cab": Vector3(0.5, 0.5, 0.6), "r": 0.3},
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
var ai_dir := Vector3.ZERO
var ai_lane := 0.0
var stuck_t := 0.0

func setup(k: String, c: Color) -> void:
	kind = k
	var t: Dictionary = TYPES[k]
	var sz: Vector3 = t["size"]
	mass = t["mass"]
	power = mass * float(t["acc"]) * 0.5
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.2, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = Vector3(0, 0.55, 0)
	add_child(cs)
	body_mat = Util.mat(c, 0.35, true)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	body.mesh = bm
	body.material_override = body_mat
	body.position = Vector3(0, 0.55, 0)
	add_child(body)
	var cab: Vector3 = t["cab"]
	Util.box(self, Vector3(0, 0.55 + sz.y * 0.5 + cab.y * 0.5, sz.z * 0.05), cab, Color(0.12, 0.17, 0.25))
	for sx in [-1.0, 1.0]:
		Util.box(self, Vector3(sx * sz.x * 0.3, 0.6, -sz.z * 0.5), Vector3(0.3, 0.15, 0.06), Color(1, 1, 0.7))
		Util.box(self, Vector3(sx * sz.x * 0.3, 0.6, sz.z * 0.5), Vector3(0.3, 0.15, 0.06), Color(0.9, 0.1, 0.1))
		for zz in [-1.0, 1.0]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(sx * sz.x * 0.5, 0.35, zz * sz.z * 0.32)
			w.wheel_radius = t["r"]
			w.wheel_rest_length = 0.15
			w.suspension_travel = 0.4
			w.suspension_stiffness = 45.0
			w.suspension_max_force = mass * 8.0
			w.damping_compression = 2.3
			w.damping_relaxation = 2.8
			w.wheel_friction_slip = 4.0
			w.wheel_roll_influence = 0.15
			w.use_as_traction = zz > 0
			w.use_as_steering = zz < 0
			var wm := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = t["r"]
			cm.bottom_radius = t["r"]
			cm.height = 0.3
			cm.radial_segments = 12
			wm.mesh = cm
			wm.material_override = Util.mat(Color(0.05, 0.05, 0.05))
			wm.rotation_degrees = Vector3(0, 0, 90)
			w.add_child(wm)
			add_child(w)
	_use_model(k)

func _use_model(k: String) -> void:
	var mdl = Util.model("car_" + k)
	if mdl:
		for ch in get_children():
			if ch is MeshInstance3D:
				ch.visible = false
		add_child(mdl)

func _physics_process(delta: float) -> void:
	var thr := 0.0
	var st := 0.0
	var br := 0.0
	if occupied and ui:
		var m: Vector2 = ui.get_move()
		thr = -m.y
		st = -m.x
		if ui.is_held("jump"):
			br = 1.0
	elif ai:
		var v := _ai_inputs(delta)
		st = v.x
		thr = v.y
	var fv := linear_velocity.dot(-global_transform.basis.z)
	# kalibrasi arah maju otomatis (beda versi Godot bisa beda arah)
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
	var top := 28.0 + float(TYPES[kind]["acc"]) * 2.0
	engine_force = thr * power * sgn if linear_velocity.length() < top else 0.0
	brake = br * mass * 0.06 if br > 0.0 else (mass * 0.01 if absf(thr) < 0.05 else 0.0)
	# balik otomatis kalau terguling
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
	var horiz := absf(ai_dir.x) > 0.5
	var lat := (global_position.z - ai_lane) if horiz else (global_position.x - ai_lane)
	var corr := Vector3.ZERO
	var k := -clampf(lat * 0.12, -0.6, 0.6)
	if horiz:
		corr.z = k
	else:
		corr.x = k
	var want := (ai_dir + corr).normalized()
	var st := clampf(fwd.signed_angle_to(want, Vector3.UP) * 1.5, -1.0, 1.0)
	var spd := linear_velocity.length()
	var thr := clampf((9.0 - spd) / 4.0, 0.0, 0.7)
	if spd < 0.3:
		stuck_t += delta
	else:
		stuck_t = 0.0
	if stuck_t > 6.0:
		queue_free()
	return Vector2(st, thr)
