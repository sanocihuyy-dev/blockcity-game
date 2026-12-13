class_name Fx

static var _frames := {}

static func frames(kind: String, count: int) -> SpriteFrames:
	if _frames.has(kind):
		return _frames[kind]
	var sf := SpriteFrames.new()
	sf.add_animation("go")
	sf.set_animation_loop("go", false)
	sf.set_animation_speed("go", 30.0)
	for i in range(1, count + 1):
		var t = Util.load_scene("res://assets/fx/%s/f%02d.png" % [kind, i]) if false else load("res://assets/fx/%s/f%02d.png" % [kind, i])
		if t:
			sf.add_frame("go", t)
	_frames[kind] = sf
	return sf

static func sprite(par: Node, kind: String, count: int, pos: Vector3, size: float) -> void:
	var sf := frames(kind, count)
	if sf.get_frame_count("go") == 0:
		return
	var s := AnimatedSprite3D.new()
	s.sprite_frames = sf
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.pixel_size = size / 256.0
	s.transparent = true
	s.position = pos
	par.add_child(s)
	s.animation_finished.connect(s.queue_free)
	s.play("go")

static func muzzle(par: Node, pos: Vector3) -> void:
	sprite(par, "muzzle", 16, pos, 0.7)

static func blood(par: Node, pos: Vector3, blood_on: bool) -> void:
	if not blood_on:
		return
	sprite(par, "blood", 13, pos, 1.1)
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 14
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.spread = 70.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	m.material = Util.mat(Color(0.6, 0.02, 0.02))
	p.mesh = m
	par.add_child(p)
	p.emitting = true
	par.get_tree().create_timer(1.2).timeout.connect(p.queue_free)

static func splat(par: Node, pos: Vector3, blood_on: bool) -> void:
	if not blood_on:
		return
	var tex = load("res://assets/fx/splat%02d.png" % (randi() % 12))
	if tex == null:
		return
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * randf_range(1.2, 2.2)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.45, 0.02, 0.02, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = m
	q.position = Vector3(pos.x, 0.09, pos.z)
	q.rotation = Vector3(-PI / 2, randf() * TAU, 0)
	par.add_child(q)
	par.get_tree().create_timer(40.0).timeout.connect(q.queue_free)
