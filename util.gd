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

static func box(parent: Node, pos: Vector3, size: Vector3, c: Color, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c)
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
