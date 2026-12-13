extends CharacterBody3D

const WEAPON_FILES := [["res://assets/weapons/Pistol.glb", 0.26], ["res://assets/weapons/q/SubmachineGun_1.fbx", 0.5], ["res://assets/weapons/Shutgun.glb", 0.85], ["res://assets/weapons/Gun.glb", 0.9], ["res://assets/weapons/Sniper.glb", 1.1]]

var ui
var main
var cam: Camera3D
var rig: Node3D = null
var box_model: Node3D = null
var yaw := 0.0
var pitch := -0.2
var cam_mode := 0
var orbit_t := 0.0
var car = null
var wi := 0
var cooldown := 0.0
var hp := 100.0
var armed_t := 0.0
var aim := false
var act_anim := ""
var act_t := 0.0
var air_t := 0.0
var walk_t := 0.0
var grip := 0
var wnode: Node3D = null
var wnode_i := -1
var pnode: Node3D = null
var hands_amt := 0.0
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
	rig = Rig.make(true, main.qual == 2)
	if rig:
		add_child(rig)
	else:
		box_model = Util.human(Color(0.2, 0.45, 0.9), Color(0.15, 0.15, 0.2), Color(0.9, 0.7, 0.55))
		add_child(box_model)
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

func next_weapon(dir: int) -> void:
	for i in range(1, weapons.size() + 1):
		var j := posmod(wi + i * dir, weapons.size())
		if weapons[j]["owned"]:
			wi = j
			armed_t = 4.0
			return

func take_damage(d: float) -> void:
	hp -= d
	main.on_player_hit()
	if hp <= 0.0:
		hp = 0.0
		main.player_died()

func _equip_model() -> void:
	if rig == null or wnode_i == wi:
		return
	if wnode:
		wnode.get_parent().queue_free()
		wnode = null
	var f: Array = WEAPON_FILES[wi]
	wnode = Util.weapon_node(f[0], f[1])
	if wnode:
		Rig.hand_attach(rig, wnode, grip)
	wnode_i = wi

func set_grip(g: int) -> void:
	grip = g
	wnode_i = -1

func _process(delta: float) -> void:
	cooldown -= delta
	armed_t -= delta
	ui.hp = hp
	ui.in_car = car != null
	if not ui.ui_blocked:
		var lr: Vector2 = ui.get_look_rate()
		yaw -= lr.x * 2.6 * delta + ui.look.x * 0.005
		pitch = clampf(pitch - lr.y * 1.8 * delta - ui.look.y * 0.004, -1.0, 0.5)
	if ui.consume("right") and not ui.ui_blocked:
		cam_mode = (cam_mode + 1) % 3
	if ui.consume("left") and not ui.ui_blocked:
		cam_mode = (cam_mode + 2) % 3
	if ui.consume("down") and not ui.atm_on:
		ui.hud_visible = not ui.hud_visible
	if ui.consume("slow"):
		Engine.time_scale = 0.3 if Engine.time_scale > 0.9 else 1.0
	if ui.consume("up") and not main.atm_active():
		ui.toggle_phone()
	if ui.consume("start"):
		main.toggle_menu()
	if ui.consume("select"):
		ui.toggle_phone()
		if ui.phone_open:
			ui.phone_page("maps")
	if not ui.ui_blocked:
		if ui.consume("l1"):
			next_weapon(-1)
		if ui.consume("r1"):
			if car:
				main.sfx.play("horn")
			else:
				next_weapon(1)
		if ui.consume("circle"):
			_interact()
		if ui.consume("tri"):
			_vehicle_or_pickup()
	aim = ui.is_held("l2") and car == null and not ui.ui_blocked
	if aim:
		armed_t = 4.0
	if ui.is_held("r2") and car == null and not ui.ui_blocked and cooldown <= 0.0:
		armed_t = 4.0
		_shoot()
	_equip_model()
	if wnode:
		wnode.get_parent().visible = armed_t > 0.0 and car == null
	if pnode == null and rig and ui.phone_open:
		pnode = Node3D.new()
		Util.box(pnode, Vector3.ZERO, Vector3(0.14, 0.07, 0.012), Color(0.05, 0.05, 0.07))
		Util.box(pnode, Vector3(0, 0, 0.007), Vector3(0.125, 0.06, 0.002), Color(0.3, 0.7, 1.0))
		Rig.hand_attach(rig, pnode, 0)
	if pnode:
		pnode.get_parent().visible = ui.phone_open and car == null
	_prompt()
	_camera(delta)

func _prompt() -> void:
	var s := ""
	if car:
		s = Lang.t("p_exit")
	elif _nearest("pickups", 2.6):
		s = Lang.t("p_pick")
	elif _nearest("giver", 3.2):
		s = Lang.t("p_talk")
	elif _nearest("shop", 4.0):
		s = Lang.t("p_shop")
	elif _nearest("atms", 2.4):
		s = Lang.t("p_atm")
	elif aim and _nearest("clerk", 7.0):
		s = Lang.t("p_rob")
	elif _nearest("doors", 3.5):
		s = Lang.t("p_door")
	elif _nearest("cars", 4.5):
		s = Lang.t("p_car")
	elif _nearest("npcs", 3.0):
		s = Lang.t("p_chat")
	ui.prompt = s

func _interact() -> void:
	if car:
		return
	var g = _nearest("giver", 3.2)
	if g:
		main.talk_giver(g)
		return
	var sh = _nearest("shop", 4.0)
	if sh:
		main.open_shop(sh.shop)
		return
	var atm = _nearest("atms", 2.4)
	if atm:
		main.atm_start(atm)
		return
	var d = _nearest("doors", 3.5)
	if d:
		d.toggle()
		act_anim = "Interact"
		act_t = 0.8
		main.sfx.play("door")
		return
	var n = _nearest("npcs", 3.0)
	if n:
		main.chat(n)

func _vehicle_or_pickup() -> void:
	if car:
		_exit_car()
		return
	var p = _nearest("pickups", 2.6)
	if p:
		act_anim = "PickUp_Table"
		act_t = 0.9
		main.pickup(p)
		return
	var c = _nearest("cars", 4.5)
	if c:
		_enter_car(c)

func _enter_car(c) -> void:
	car = c
	c.occupied = true
	c.ai = false
	c.chase = false
	c.ui = ui
	collision_layer = 0
	collision_mask = 0
	var node: Node3D = rig if rig else box_model
	remove_child(node)
	c.add_child(node)
	node.position = c.seat_pos()
	node.rotation = Vector3(0, PI if rig else 0.0, 0)
	act_anim = "Sitting_Enter"
	act_t = 0.7

func _exit_car() -> void:
	var c = car
	var pos: Vector3 = c.global_position + c.global_transform.basis.x * 2.4 + Vector3(0, 1.0, 0)
	c.occupied = false
	var node: Node3D = rig if rig else box_model
	c.remove_child(node)
	add_child(node)
	node.position = Vector3.ZERO
	node.rotation = Vector3.ZERO
	car = null
	collision_layer = 1
	collision_mask = 1
	global_position = pos
	act_anim = "Sitting_Exit"
	act_t = 0.6

func _aim_target():
	var best = null
	var ba := 0.38
	var f := -cam.global_transform.basis.z
	for grp in ["npcs", "cops"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n.dead or n.giver or n.shop != "":
				continue
			var d: Vector3 = n.global_position + Vector3(0, 1.2, 0) - cam.global_position
			if d.length() > 45.0 or d.length() < 1.5:
				continue
			var a := f.angle_to(d.normalized())
			if a < ba:
				ba = a
				best = n
	return best

func _shoot() -> void:
	var w: Dictionary = weapons[wi]
	cooldown = w["rate"]
	act_anim = "Pistol_Shoot"
	act_t = 0.25
	main.sfx.play(["shot1", "shot1", "shot2", "shot3", "shot3"][wi], [1.0, 1.4, 1.0, 1.0, 0.7][wi])
	var space := get_world_3d().direct_space_state
	var o := cam.global_position
	var base := -cam.global_transform.basis.z
	if main.auto_aim and aim and wi != 4:
		var t = _aim_target()
		if t:
			base = (t.global_position + Vector3(0, 1.2, 0) - o).normalized()
	if rig and wnode:
		Fx.muzzle(main, wnode.global_position + base * 0.5)
	for i in int(w["pellets"]):
		var s: float = w["spread"] * (1.0 if aim else 2.5)
		var d := base + cam.global_transform.basis.x * randf_range(-1, 1) * s + cam.global_transform.basis.y * randf_range(-1, 1) * s
		d = d.normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 150.0)
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r:
			var c = r.collider
			if c and c.has_method("hit"):
				c.hit(w["dmg"], d * 25.0, r.position)
				main.on_player_shot(c)

func _camera(delta: float) -> void:
	var target: Vector3 = (car.global_position if car else global_position) + Vector3(0, 1.4, 0)
	var dist := 8.0 if car else 4.6
	if car:
		var f: Vector3 = -car.global_transform.basis.z
		if car.linear_velocity.length() > 2.0 and car.linear_velocity.dot(f) > 0.0 and ui.look_id == -1 and ui.get_look_rate().length() < 0.15:
			yaw = lerp_angle(yaw, atan2(-f.x, -f.z), 1.5 * delta)
	var y := yaw
	var p := pitch
	var fov := 72.0 + (clampf(car.linear_velocity.length() * 0.5, 0.0, 14.0) if car else 0.0)
	if cam_mode == 1:
		orbit_t += delta * 0.35
		y = yaw + orbit_t
		p = -0.12
		dist *= 1.4
	elif cam_mode == 2:
		p = 0.02
		dist *= 0.7
	if aim:
		dist = 2.6
		fov = 32.0 if wi == 4 else 56.0
		if main.auto_aim and wi != 4:
			var t = _aim_target()
			if t:
				var td: Vector3 = (t.global_position - global_position)
				yaw = lerp_angle(yaw, atan2(-td.x, -td.z), 3.0 * delta)
	cam.fov = lerpf(cam.fov, fov, clampf(6.0 * delta, 0.0, 1.0))
	var off := Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, p) * Vector3(0.5 if aim else 0.0, 0, dist)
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

func _play(a: String, blend := 0.15, spd := 1.0) -> void:
	if rig:
		Rig.play(rig, a, blend, spd)

func _physics_process(delta: float) -> void:
	if car:
		global_position = car.global_position + Vector3(0, 1, 0)
		velocity = Vector3.ZERO
		if act_t > 0.0:
			act_t -= delta
			_play(act_anim, 0.1)
		else:
			_play("Driving_Loop", 0.2)
		return
	var m: Vector2 = ui.get_move() if not ui.ui_blocked else Vector2.ZERO
	var dir := Basis(Vector3.UP, yaw) * Vector3(m.x, 0, m.y)
	var sprint := ui.is_held("cross") and not aim
	var top := 8.5 if sprint else (5.0 if m.length() > 0.55 else 2.2)
	if aim:
		top = 2.4
	var k := minf(1.0, 12.0 * delta)
	velocity.x = lerpf(velocity.x, dir.x * top, k)
	velocity.z = lerpf(velocity.z, dir.z * top, k)
	var floor_now := is_on_floor()
	if floor_now:
		if ui.is_held("square") and not ui.ui_blocked:
			velocity.y = 6.5
			act_anim = "Jump_Start"
			act_t = 0.3
			air_t = 0.0
		else:
			velocity.y = -1.0
			if air_t > 0.35:
				act_anim = "Jump_Land"
				act_t = 0.35
			air_t = 0.0
	else:
		velocity.y -= 20.0 * delta
		air_t += delta
	move_and_slide()
	var spd := Vector2(velocity.x, velocity.z).length()
	if rig:
		var face := rig.rotation.y
		if aim:
			face = yaw + PI
		elif spd > 0.5:
			face = atan2(velocity.x, velocity.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, face, minf(1.0, 14.0 * delta))
		if act_t > 0.0:
			act_t -= delta
			_play(act_anim, 0.08)
		elif ui.phone_open:
			_play("Idle_TalkingPhone_Loop", 0.2)
		elif not floor_now and air_t > 0.15:
			_play("Jump_Loop", 0.1)
		elif aim:
			_play("Pistol_Aim_Neutral", 0.1)
		elif spd < 0.4:
			_play("Pistol_Idle_Loop" if armed_t > 0.0 else "Idle_Loop", 0.2)
		elif spd < 3.6:
			_play("Walk_Loop", 0.2, clampf(spd / 2.0, 0.6, 1.6))
		elif spd < 7.0:
			_play("Jog_Fwd_Loop", 0.2, clampf(spd / 5.0, 0.8, 1.4))
		else:
			_play("Sprint_Loop", 0.2, clampf(spd / 8.5, 0.9, 1.3))
	elif box_model:
		if spd > 0.5:
			box_model.rotation.y = lerp_angle(box_model.rotation.y, atan2(-velocity.x, -velocity.z), 12.0 * delta)
			walk_t += delta * 9.0
			Util.animate(box_model, walk_t, 1.0)
		else:
			Util.animate(box_model, 0.0, 0.0)
