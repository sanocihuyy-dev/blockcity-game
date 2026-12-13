class_name Rig

static var lib: AnimationLibrary = null

static func anim_lib() -> AnimationLibrary:
	if lib:
		return lib
	lib = AnimationLibrary.new()
	for p in ["res://assets/anim/UAL1_Standard.glb", "res://assets/anim/UAL2_Standard.glb"]:
		var ps = Util.load_scene(p)
		if ps == null:
			continue
		var inst: Node = ps.instantiate()
		var ap = inst.find_child("AnimationPlayer", true, false)
		if ap:
			for n in ap.get_animation_list():
				if n == "A_TPose" or lib.has_animation(n):
					continue
				var a: Animation = ap.get_animation(n).duplicate()
				if n.ends_with("_Loop"):
					a.loop_mode = Animation.LOOP_LINEAR
				else:
					a.loop_mode = Animation.LOOP_NONE
				lib.add_animation(n, a)
		inst.free()
	return lib

# Mengembalikan akar karakter (tinggi 1.8 m) dengan AnimationPlayer "AP", atau null kalau gagal
static func make(male: bool, hd := false):
	var ps = Util.load_scene("res://assets/char/Superhero_%s_FullBody.gltf" % ("Male" if male else "Female"))
	if ps == null:
		return null
	var holder := Node3D.new()
	var root: Node3D = ps.instantiate()
	holder.add_child(root)
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", anim_lib())
	var bb := Util.aabb_of(root)
	var s := 1.8 / maxf(bb.size.y, 0.01)
	if bb.size.y < 0.5 or bb.size.y > 4.0:
		root.scale = Vector3.ONE * s
	if hd:
		Util.hd_apply(root)
	holder.set_meta("ap", ap)
	holder.set_meta("skel", root.find_child("Skeleton3D", true, false))
	return holder

static func play(holder: Node3D, anim: String, blend := 0.15, speed := 1.0) -> void:
	var ap: AnimationPlayer = holder.get_meta("ap")
	if ap == null or not ap.has_animation(anim):
		return
	if ap.current_animation != anim or not ap.is_playing():
		ap.play(anim, blend, speed)
	ap.speed_scale = speed

static func is_done(holder: Node3D, anim: String) -> bool:
	var ap: AnimationPlayer = holder.get_meta("ap")
	return ap == null or ap.current_animation != anim or not ap.is_playing()

# pasang benda di tangan kanan; roll = putaran genggaman (0..3 x 90 derajat)
static func hand_attach(holder: Node3D, item: Node3D, roll: int, bone := "hand_r") -> BoneAttachment3D:
	var sk: Skeleton3D = holder.get_meta("skel")
	if sk == null:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	var f := Vector3(0, 1, 0)
	var fi := sk.find_bone("middle_01_r" if bone == "hand_r" else "middle_01_l")
	if fi >= 0:
		var o := sk.get_bone_rest(fi).origin
		if o.length() > 0.001:
			f = o.normalized()
	item.basis = Basis(Quaternion(Vector3.RIGHT, f)) * Basis(Vector3.RIGHT, roll * PI / 2.0)
	item.position = f * 0.05
	att.add_child(item)
	return att

# angkat kedua tangan (menyerah); dipanggil setiap frame setelah animasi diproses
static func hands_up(holder: Node3D, amount: float) -> void:
	var sk: Skeleton3D = holder.get_meta("skel")
	if sk == null:
		return
	for side in ["l", "r"]:
		var ua := sk.find_bone("upperarm_" + side)
		var hd := sk.find_bone("hand_" + side)
		var pel := sk.find_bone("pelvis")
		if ua < 0 or hd < 0 or pel < 0:
			continue
		var dx := sk.get_bone_global_pose(hd).origin.x - sk.get_bone_global_pose(pel).origin.x
		var sgn := 1.0 if dx > 0.0 else -1.0
		var par := sk.get_bone_parent(ua)
		var pg := sk.get_bone_global_pose(par).basis
		var g := sk.get_bone_global_pose(ua).basis
		var ng := Basis(Vector3(0, 0, 1), sgn * deg_to_rad(125.0) * amount) * g
		sk.set_bone_pose_rotation(ua, Quaternion((pg.inverse() * ng).orthonormalized()))

static func bone_box(holder: Node3D, bone: String, size: Vector3, color: Color, off: Vector3) -> void:
	var sk: Skeleton3D = holder.get_meta("skel")
	if sk == null:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	Util.box(att, off, size, color)
