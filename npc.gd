extends CharacterBody3D

var main
var hp := 40.0
var dir := Vector3.ZERO
var t := 0.0
var walk_t := 0.0
var model: Node3D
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

func _ready() -> void:
	add_to_group("npcs")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	model = Util.human(shirt, pants, skin)
	add_child(model)
	if giver:
		still = true
		add_to_group("giver")
		Util.box(self, Vector3(0, 2.3, 0), Vector3(0.3, 0.3, 0.3), Color(1, 0.85, 0.1))
	if shop != "":
		still = true
		add_to_group("shop")
		Util.box(self, Vector3(0, 2.3, 0), Vector3(0.3, 0.3, 0.3), Color(0.2, 0.9, 0.3))
	_pick()

func _pick() -> void:
	t = randf_range(2.0, 5.0)
	if still or randf() < 0.25:
		dir = Vector3.ZERO
	else:
		var a := randf() * TAU
		dir = Vector3(cos(a), 0, sin(a))

func hit(dmg: float, impulse: Vector3) -> void:
	if dead or giver or shop != "":
		return
	hp -= dmg
	if hp <= 0.0:
		dead = true
		main.on_npc_killed()
		Util.ragdoll(get_parent(), global_transform, shirt, pants, skin, impulse)
		queue_free()

func _physics_process(delta: float) -> void:
	if dead:
		return
	if global_position.y < -20.0:
		queue_free()
		return
	t -= delta
	if t <= 0.0:
		_pick()
	velocity.x = dir.x * 1.6
	velocity.z = dir.z * 1.6
	velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	if is_on_wall():
		_pick()
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
		walk_t += delta * 6.0
		Util.animate(model, walk_t, 1.0)
	else:
		Util.animate(model, 0.0, 0.0)
	for c in get_tree().get_nodes_in_group("cars"):
		if c.occupied and c.linear_velocity.length() > 6.0 and c.global_position.distance_to(global_position) < 2.8:
			hit(999.0, c.linear_velocity * 2.5)
			break
