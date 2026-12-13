extends CharacterBody3D

static var rig_count := 0

var main
var hp := 40.0
var dir := Vector3.ZERO
var t := 0.0
var rig: Node3D = null
var box: Node3D = null
var walk_t := 0.0
var shirt := Color.RED
var pants := Color.BLUE
var skin := Color(0.9, 0.7, 0.55)
var dead := false
var still := false
var giver := false
var nm := ""
var role := "citizen"
var gid := ""
var shop := ""
var store := ""
var cop := false
var hands := false
var flee_t := 0.0
var shoot_t := 0.0
var act_anim := ""
var act_t := 0.0
var arrest_t := 0.0
var corpse_t := 0.0
var has_rig := false

func _ready() -> void:
	add_to_group("cops" if cop else "npcs")
	if store != "":
		add_to_group("clerk")
		still = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	if rig_count < 9 or giver or shop != "" or store != "" or cop:
		rig = Rig.make(randf() < 0.5)
	if rig:
		add_child(rig)
		rig_count += 1
		has_rig = true
		if cop:
			Rig.bone_box(rig, "spine_02", Vector3(0.36, 0.3, 0.2), Color(0.1, 0.2, 0.6), Vector3(0, 0.05, 0))
			Rig.bone_box(rig, "head", Vector3(0.3, 0.08, 0.3), Color(0.05, 0.08, 0.3), Vector3(0, 0.2, 0))
	else:
		box = Util.human(shirt, pants, skin)
		add_child(box)
	if giver:
		still = true
		add_to_group("giver")
		Util.box(self, Vector3(0, 2.3, 0), Vector3(0.3, 0.3, 0.3), Color(1, 0.85, 0.1))
	if shop != "":
		still = true
		add_to_group("shop")
		Util.box(self, Vector3(0, 2.3, 0), Vector3(0.3, 0.3, 0.3), Color(0.2, 0.9, 0.3))
	if store != "":
		Util.box(self, Vector3(0, 2.3, 0), Vector3(0.3, 0.3, 0.3), Color(0.9, 0.3, 0.9))
	_pick()

func _exit_tree() -> void:
	if has_rig:
		rig_count -= 1
		has_rig = false

func _pick() -> void:
	t = randf_range(2.0, 5.0)
	if still or randf() < 0.25:
		dir = Vector3.ZERO
	else:
		var a := randf() * TAU
		dir = Vector3(cos(a), 0, sin(a))

func fear(from: Vector3) -> void:
	if cop or giver or shop != "" or store != "" or dead:
		return
	flee_t = 6.0

func set_hands(v: bool) -> void:
	hands = v
	if rig:
		var ap: AnimationPlayer = rig.get_meta("ap")
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if v else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

func play_once(a: String, secs: float) -> void:
	act_anim = a
	act_t = secs

func hit(dmg: float, impulse: Vector3, pos := Vector3.ZERO) -> void:
	if dead or giver or shop != "":
		return
	hp -= dmg
	Fx.blood(main, pos if pos != Vector3.ZERO else global_position + Vector3(0, 1.3, 0), main.blood)
	main.sfx.voice("hit")
	if cop:
		main.add_wanted(2)
	main.alarm(global_position)
	if hp <= 0.0:
		die()
	else:
		act_anim = "Hit_Chest"
		act_t = 0.4
		flee_t = 5.0

func die() -> void:
	dead = true
	hands = false
	main.on_npc_killed(self)
	main.sfx.voice("death")
	Fx.splat(main, global_position, main.blood)
	for g in ["npcs", "cops", "clerk", "giver", "shop"]:
		if is_in_group(g):
			remove_from_group(g)
	collision_layer = 0
	collision_mask = 1
	corpse_t = 14.0
	if rig:
		var ap: AnimationPlayer = rig.get_meta("ap")
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		Rig.play(rig, "Death01", 0.05)
	elif box:
		box.rotation.x = -PI / 2.0
		box.position.y = 0.2

func _physics_process(delta: float) -> void:
	if dead:
		corpse_t -= delta
		if corpse_t <= 0.0:
			queue_free()
		velocity.y -= 20.0 * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if global_position.y < -20.0:
		queue_free()
		return
	t -= delta
	act_t -= delta
	shoot_t -= delta
	var pp: Vector3 = main.player_pos()
	var dp := pp - global_position
	dp.y = 0.0
	var dist := dp.length()
	var mv := Vector3.ZERO
	var spd := 0.0
	if hands:
		mv = Vector3.ZERO
	elif cop:
		var hostile: bool = main.cops_hostile
		var stop_at := 7.0 if hostile else 12.0
		if dist > stop_at and main.wanted > 0:
			mv = dp.normalized()
			spd = 5.2 if hostile else 3.0
		elif dist > 2.2 and hostile:
			mv = dp.normalized()
			spd = 3.0
		if hostile and dist < 24.0 and shoot_t <= 0.0 and main.wanted > 0:
			shoot_t = 1.0
			if main.can_see(self, pp):
				Fx.muzzle(main, global_position + Vector3(0, 1.3, 0) + dp.normalized() * 0.6)
				main.sfx.play("shot1", 0.9)
				if randf() < 0.5:
					main.player.take_damage(6.0)
		if hostile and dist < 2.4 and main.player_speed() < 3.0:
			arrest_t += delta
			if arrest_t > 2.0:
				arrest_t = 0.0
				main.busted()
		else:
			arrest_t = maxf(0.0, arrest_t - delta)
	elif flee_t > 0.0:
		flee_t -= delta
		mv = -dp.normalized()
		spd = 5.5
	else:
		if t <= 0.0:
			_pick()
		mv = dir
		spd = 1.4
	velocity.x = mv.x * spd
	velocity.z = mv.z * spd
	velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	if is_on_wall():
		_pick()
	var face := rig.rotation.y if rig else 0.0
	if mv.length() > 0.1:
		face = atan2(mv.x, mv.z)
	elif cop or store != "":
		face = atan2(dp.x, dp.z)
	if rig:
		rig.rotation.y = lerp_angle(rig.rotation.y, face, minf(1.0, 10.0 * delta))
		if hands:
			var ap: AnimationPlayer = rig.get_meta("ap")
			Rig.play(rig, "Idle_Loop", 0.0)
			ap.advance(delta)
			Rig.hands_up(rig, 1.0)
		elif act_t > 0.0:
			Rig.play(rig, act_anim, 0.1)
		elif cop and shoot_t > 0.5 and main.cops_hostile:
			Rig.play(rig, "Pistol_Shoot", 0.1)
		elif spd > 4.5:
			Rig.play(rig, "Jog_Fwd_Loop", 0.2, 1.2)
		elif spd > 0.3:
			Rig.play(rig, "Walk_Loop", 0.2, clampf(spd / 1.6, 0.7, 1.3))
		else:
			Rig.play(rig, "Idle_Loop", 0.2)
	elif box:
		if mv.length() > 0.1:
			box.rotation.y = lerp_angle(box.rotation.y, atan2(-mv.x, -mv.z), 8.0 * delta)
			walk_t += delta * 6.0
			Util.animate(box, walk_t, 1.0)
		else:
			Util.animate(box, 0.0, 0.0)
	if not cop and not giver and shop == "" and store == "":
		for c in get_tree().get_nodes_in_group("cars"):
			if c.occupied and c.linear_velocity.length() > 6.0 and c.global_position.distance_to(global_position) < 2.8:
				hit(999.0, c.linear_velocity * 2.5)
				break
