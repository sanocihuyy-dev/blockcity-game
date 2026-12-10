extends CharacterBody3D

var ui
var main
var cam: Camera3D
var model: Node3D
var yaw := 0.0
var pitch := -0.2
var cam_mode := 0
var orbit_t := 0.0
var car = null
var wi := 0
var cooldown := 0.0
var walk_t := 0.0
var weapons := [
	{"n": "Pistol", "dmg": 25.0, "rate": 0.35, "spread": 0.01, "pellets": 1, "owned": true},
	{"n": "SMG", "dmg": 12.0, "rate": 0.09, "spread": 0.04, "pellets": 1, "owned": false},
	{"n": "Shotgun", "dmg": 10.0, "rate": 0.8, "spread": 0.09, "pellets": 8, "owned": false},
	{"n": "Rifle", "dmg": 40.0, "rate": 0.2, "spread": 0.005, "pellets": 1, "owned": false},
	{"n": "Sniper", "dmg": 120.0, "rate": 1.2, "spread": 0.0, "pellets": 1, "owned": false},
]

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	model = Util.human(Color(0.2, 0.45, 0.9), Color(0.15, 0.15, 0.2), Color(0.9, 0.7, 0.55))
	add_child(model)
	Util.box(model.get_node("ArmR"), Vector3(0, -0.5, -0.3), Vector3(0.08, 0.1, 0.5), Color(0.1, 0.1, 0.1))
	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 72
	add_child(cam)
	cam.make_current()

func _nearest(group: String, r: float):
	var best = null
	var bd := r
	for n in get_tree().get_nodes_in_group(group):
		var d: float = n.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = n
	return best

func next_weapon() -> void:
	for i in range(1, weapons.size() + 1):
		var j := (wi + i) % weapons.size()
		if weapons[j]["owned"]:
			wi = j
			return

func _process(delta: float) -> void:
	cooldown -= delta
	if not ui.ui_blocked:
		yaw -= ui.look.x * 0.005
		pitch = clampf(pitch - ui.look.y * 0.004, -1.0, 0.5)
	if ui.consume("cam"):
		cam_mode = (cam_mode + 1) % 3
	if ui.consume("slow"):
		Engine.time_scale = 0.3 if Engine.time_scale > 0.9 else 1.0
	if ui.consume("phone"):
		ui.toggle_phone()
	if ui.consume("weapon"):
		if car:
			main.sfx.play("horn")
		else:
			next_weapon()
	ui.in_car = car != null
	if ui.consume("enter") and not ui.ui_blocked:
		_interact()
	if ui.is_held("fire") and not car and cooldown <= 0.0 and not ui.ui_blocked:
		_shoot()
	_prompt()
	_camera(delta)

func _prompt() -> void:
	if car:
		ui.prompt = Lang.t("p_exit")
	elif _nearest("giver", 3.2):
		ui.prompt = Lang.t("p_talk")
	elif _nearest("shop", 4.0):
		ui.prompt = Lang.t("p_shop")
	elif _nearest("doors", 3.5):
		ui.prompt = Lang.t("p_door")
	elif _nearest("cars", 4.5):
		ui.prompt = Lang.t("p_car")
	elif _nearest("npcs", 3.0):
		ui.prompt = Lang.t("p_chat")
	else:
		ui.prompt = ""

func _interact() -> void:
	if car:
		var pos: Vector3 = car.global_position + car.global_transform.basis.x * 2.8 + Vector3(0, 1, 0)
		car.occupied = false
		car = null
		model.visible = true
		collision_layer = 1
		collision_mask = 1
		global_position = pos
		return
	var g = _nearest("giver", 3.2)
	if g:
		main.talk_giver(g)
		return
	var sh = _nearest("shop", 4.0)
	if sh:
		main.open_shop(sh.shop)
		return
	var d = _nearest("doors", 3.5)
	if d:
		d.toggle()
		main.sfx.play("door")
		return
	var c = _nearest("cars", 4.5)
	if c:
		car = c
		c.occupied = true
		c.ai = false
		c.ui = ui
		model.visible = false
		collision_layer = 0
		collision_mask = 0
		return
	var n = _nearest("npcs", 3.0)
	if n:
		main.chat(n)

func _shoot() -> void:
	var w: Dictionary = weapons[wi]
	cooldown = w["rate"]
	main.sfx.play(["shot1", "shot1", "shot2", "shot3", "shot3"][wi], [1.0, 1.4, 1.0, 1.0, 0.7][wi])
	var space := get_world_3d().direct_space_state
	var o := cam.global_position
	model.rotation.y = yaw
	for i in int(w["pellets"]):
		var s: float = w["spread"]
		var d := -cam.global_transform.basis.z
		d += cam.global_transform.basis.x * randf_range(-1, 1) * s + cam.global_transform.basis.y * randf_range(-1, 1) * s
		d = d.normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 150.0)
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r:
			var c = r.collider
			if c and c.has_method("hit"):
				c.hit(w["dmg"], d * 25.0)
			var f := Util.box(main, r.position, Vector3(0.2, 0.2, 0.2), Color(1, 0.9, 0.2))
			get_tree().create_timer(0.12).timeout.connect(f.queue_free)

func _camera(delta: float) -> void:
	var target: Vector3 = (car.global_position if car else global_position) + Vector3(0, 1.4, 0)
	var dist := 8.0 if car else 5.0
	if car:
		var f: Vector3 = -car.global_transform.basis.z
		if car.linear_velocity.length() > 2.0 and car.linear_velocity.dot(f) > 0.0 and ui.look_id == -1:
			yaw = lerp_angle(yaw, atan2(-f.x, -f.z), 1.5 * delta)
	var y := yaw
	var p := pitch
	if cam_mode == 1:
		orbit_t += delta * 0.35
		y = yaw + orbit_t
		p = -0.12
		dist *= 1.4
	elif cam_mode == 2:
		p = 0.02
		dist *= 0.7
	var off := Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, p) * Vector3(0, 0, dist)
	var want := target + off
	var ex: Array[RID] = [get_rid()]
	if car:
		ex.append(car.get_rid())
	var q := PhysicsRayQueryParameters3D.create(target, want)
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		want = h.position + (target - want).normalized() * 0.3
	cam.global_position = cam.global_position.lerp(want, clampf(12.0 * delta, 0.0, 1.0))
	cam.look_at(target)

func _physics_process(delta: float) -> void:
	if car:
		global_position = car.global_position + Vector3(0, 1, 0)
		velocity = Vector3.ZERO
		return
	var m: Vector2 = ui.get_move() if not ui.ui_blocked else Vector2.ZERO
	var dir := Basis(Vector3.UP, yaw) * Vector3(m.x, 0, m.y)
	var k := minf(1.0, 12.0 * delta)
	velocity.x = lerpf(velocity.x, dir.x * 7.0, k)
	velocity.z = lerpf(velocity.z, dir.z * 7.0, k)
	if is_on_floor():
		velocity.y = 6.5 if (ui.is_held("jump") and not ui.ui_blocked) else -1.0
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 12.0 * delta)
		walk_t += delta * 9.0
		Util.animate(model, walk_t, 1.0)
	else:
		Util.animate(model, 0.0, 0.0)
