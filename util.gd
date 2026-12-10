class_name Util

static var cache := {}

static func mat(c: Color, rough := 0.85, unique := false) -> StandardMaterial3D:
	var k := c.to_html() + str(rough)
	if not unique and cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if not unique:
		cache[k] = m
	return m

static func tmat(tex: String, tint: Color, sc: float) -> StandardMaterial3D:
	var k := "%s%s%s" % [tex, tint.to_html(), sc]
	if cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.png" % tex)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(sc, sc, sc)
	m.roughness = 0.9
	cache[k] = m
	return m

static func box(parent: Node, pos: Vector3, size: Vector3, c: Color, solid := false, tex := "", ts := 0.12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = tmat(tex, c, ts) if tex != "" else mat(c)
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

static func human(shirt: Color, pants: Color, skin: Color) -> Node3D:
	var root := Node3D.new()
	for s in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if s < 0 else "LegR"
		leg.position = Vector3(0.15 * s, 0.7, 0)
		root.add_child(leg)
		box(leg, Vector3(0, -0.35, 0), Vector3(0.25, 0.7, 0.25), pants)
		var arm := Node3D.new()
		arm.name = "ArmL" if s < 0 else "ArmR"
		arm.position = Vector3(0.42 * s, 1.38, 0)
		root.add_child(arm)
		box(arm, Vector3(0, -0.3, 0), Vector3(0.2, 0.65, 0.2), shirt)
	box(root, Vector3(0, 1.05, 0), Vector3(0.6, 0.7, 0.3), shirt)
	box(root, Vector3(0, 1.6, 0), Vector3(0.4, 0.4, 0.4), skin)
	return root

static func animate(m: Node3D, t: float, amt: float) -> void:
	var a := sin(t) * 0.8 * amt
	m.get_node("LegL").rotation.x = a
	m.get_node("LegR").rotation.x = -a
	m.get_node("ArmL").rotation.x = -a
	m.get_node("ArmR").rotation.x = a

static func ragdoll(world: Node, xf: Transform3D, shirt: Color, pants: Color, skin: Color, impulse: Vector3) -> void:
	var holder := Node3D.new()
	world.add_child(holder)
	var defs := {
		"torso": [Vector3(0, 1.05, 0), Vector3(0.6, 0.7, 0.3), shirt, 12.0],
		"head": [Vector3(0, 1.6, 0), Vector3(0.4, 0.4, 0.4), skin, 4.0],
		"armL": [Vector3(-0.42, 1.08, 0), Vector3(0.2, 0.65, 0.2), shirt, 3.0],
		"armR": [Vector3(0.42, 1.08, 0), Vector3(0.2, 0.65, 0.2), shirt, 3.0],
		"legL": [Vector3(-0.15, 0.35, 0), Vector3(0.25, 0.7, 0.25), pants, 6.0],
		"legR": [Vector3(0.15, 0.35, 0), Vector3(0.25, 0.7, 0.25), pants, 6.0],
	}
	var b := xf.basis.orthonormalized()
	var bodies := {}
	for k in defs:
		var d: Array = defs[k]
		var rb := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = d[1]
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = d[1]
		mi.mesh = bm
		mi.material_override = mat(d[2])
		rb.add_child(mi)
		rb.mass = d[3]
		rb.angular_damp = 1.0
		holder.add_child(rb)
		rb.global_transform = Transform3D(b, xf.origin + b * d[0])
		bodies[k] = rb
	var joints := {"head": Vector3(0, 1.4, 0), "armL": Vector3(-0.42, 1.38, 0), "armR": Vector3(0.42, 1.38, 0), "legL": Vector3(-0.15, 0.7, 0), "legR": Vector3(0.15, 0.7, 0)}
	for k in joints:
		var j := PinJoint3D.new()
		holder.add_child(j)
		j.global_position = xf.origin + b * joints[k]
		j.node_a = bodies["torso"].get_path()
		j.node_b = bodies[k].get_path()
	bodies["torso"].apply_central_impulse(impulse)
	world.get_tree().create_timer(12.0).timeout.connect(holder.queue_free)

static func model(n: String):
	var p := "res://assets/models/%s.glb" % n
	if ResourceLoader.exists(p):
		var r = load(p)
		if r:
			return r.instantiate()
	return null

const KIT := {
	"Building_Large_2": {"c": Vector3(1.0, 0, -8.0), "s": Vector3(20.6, 28.0, 16.6)},
	"Building_Medium_2_001": {"c": Vector3(0.0, 0, -6.0), "s": Vector3(15.1, 25.0, 13.1)},
	"Building_Small_1": {"c": Vector3(-1.0, 0, -5.0), "s": Vector3(12.5, 17.0, 14.5)},
}

static func kit(par: Node3D, nm: String, pos: Vector3, yaw: float) -> bool:
	var p := "res://assets/kit/%s.gltf" % nm
	if not ResourceLoader.exists(p):
		return false
	var ps = load(p)
	if not ps:
		return false
	var info: Dictionary = KIT[nm]
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	par.add_child(root)
	var inst: Node3D = ps.instantiate()
	inst.position = -info["c"]
	root.add_child(inst)
	_vis(inst)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sz: Vector3 = info["s"]
	bs.size = sz
	cs.shape = bs
	cs.position = Vector3(0, sz.y / 2.0, 0)
	sb.add_child(cs)
	root.add_child(sb)
	return true

static func _vis(n: Node) -> void:
	if n is MeshInstance3D:
		n.visibility_range_end = 230.0
		n.visibility_range_end_margin = 20.0
	for c in n.get_children():
		_vis(c)
