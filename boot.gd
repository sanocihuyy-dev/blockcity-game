extends Node

var bad: Array = []
var lbl: Label
var detail: Label

func _ready() -> void:
	var names := ["util", "rig", "lang", "dialog", "fx", "manifest", "mapdata", "door", "sfx", "car", "npc", "player", "wb_basic", "wb_land", "world", "ui", "main"]
	for n in names:
		var s = load("res://%s.gd" % n)
		if s == null or not s.can_instantiate():
			bad.append(n + ".gd")
	if bad.is_empty():
		var m = load("res://main.gd").new()
		add_child(m)
		return
	_show()

func _show() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.0, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	lbl = Label.new()
	lbl.text = "SCRIPT ERROR in:\n" + "\n".join(PackedStringArray(bad))
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.position = Vector2(100, 30)
	cl.add_child(lbl)
	var b := Button.new()
	b.text = "More info"
	b.add_theme_font_size_override("font_size", 30)
	b.position = Vector2(100, 400)
	b.size = Vector2(380, 80)
	b.pressed.connect(_details)
	cl.add_child(b)
	var sc := ScrollContainer.new()
	sc.name = "SC"
	sc.position = Vector2(100, 30)
	sc.size = Vector2(1100, 600)
	sc.visible = false
	cl.add_child(sc)
	detail = Label.new()
	detail.add_theme_font_size_override("font_size", 22)
	detail.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	detail.custom_minimum_size = Vector2(1080, 0)
	sc.add_child(detail)

func _details() -> void:
	var txt := ""
	var n := 0
	for b in bad:
		if n >= 4:
			break
		txt += _analyze("res://" + b) + "\n"
		n += 1
	detail.text = txt
	var f := FileAccess.open("user://error_report.txt", FileAccess.WRITE)
	if f:
		f.store_string(txt)
	lbl.visible = false
	for c in get_children():
		for d in c.get_children():
			if d is Button:
				d.visible = false
			if d.name == "SC":
				d.visible = true

func _ok(src: String) -> bool:
	var g := GDScript.new()
	g.source_code = src
	return g.reload() == OK

func _strip(sig: String) -> String:
	var i := sig.rfind("->")
	if i >= 0:
		return sig.substr(0, i).strip_edges() + ":"
	return sig

func _fname(sig: String) -> String:
	return sig.get_slice("(", 0).replace("static ", "").replace("func ", "").strip_edges()

func _join(a: Array) -> String:
	return "\n".join(PackedStringArray(a))

func _analyze(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return path + ": source not readable\n"
	var lines: PackedStringArray = f.get_as_text().split("\n")
	var starts: Array = []
	for i in lines.size():
		if lines[i].begins_with("func ") or lines[i].begins_with("static func "):
			starts.append(i)
	var head_end: int = lines.size() if starts.is_empty() else starts[0]
	var head: String = "\n".join(lines.slice(0, head_end))
	var stubs: Array = []
	for s in starts:
		stubs.append(_strip(lines[s]) + "\n\tpass")
	var out := path + "\n"
	if not _ok(head + "\n" + _join(stubs)):
		out += "  TOP PART (vars/consts) has an error.\n"
		out += _bisect_head(lines, head_end, stubs)
		return out
	var full_ok := _ok("\n".join(lines))
	out += "  Full file test in game: " + ("OK" if full_ok else "FAILS") + "\n"
	var found := false
	for k in starts.size():
		var s: int = starts[k]
		var e: int = starts[k + 1] if k + 1 < starts.size() else lines.size()
		var others := stubs.duplicate()
		others[k] = _strip(lines[s]) + "\n" + "\n".join(lines.slice(s + 1, e))
		if not _ok(head + "\n" + _join(others)):
			found = true
			out += "  FUNCTION: %s (line %d)\n" % [_fname(lines[s]), s + 1]
			out += _bisect_fn(head, stubs, k, lines, s, e)
	# putaran 2: tipe kembalian dipertahankan (bool/int/float/String/void)
	for k in starts.size():
		var s2: int = starts[k]
		var e2: int = starts[k + 1] if k + 1 < starts.size() else lines.size()
		var typed: Array = []
		for s in starts:
			typed.append(_typed_stub(lines[s]))
		typed[k] = lines[s2] + "\n" + "\n".join(lines.slice(s2 + 1, e2))
		if not _ok(head + "\n" + _join(typed)):
			found = true
			out += "  TYPE/RETURN problem in function: %s (line %d)\n" % [_fname(lines[s2]), s2 + 1]
	if not found:
		out += "  Every function is OK alone; problem is in the combination.\n"
	return out

func _typed_stub(sig: String) -> String:
	var i := sig.rfind("->")
	if i < 0:
		return sig + "\n\tpass"
	var t := sig.substr(i + 2).replace(":", "").strip_edges()
	var body := {"void": "pass", "bool": "return false", "int": "return 0", "float": "return 0.0", "String": "return \"\""}
	if body.has(t):
		return sig + "\n\t" + body[t]
	return _strip(sig) + "\n\tpass"

func _cont(l: String) -> bool:
	var t := l.strip_edges()
	return t == "" or t.begins_with("#") or l.begins_with("\telif") or l.begins_with("\telse") or l.begins_with("\t}") or l.begins_with("\t]") or l.begins_with("\t)")

func _bisect_fn(head: String, stubs: Array, k: int, lines: PackedStringArray, s: int, e: int) -> String:
	var cuts: Array = []
	for i in range(s + 1, e):
		var l: String = lines[i]
		if l.begins_with("\t") and not l.begins_with("\t\t") and not _cont(l):
			cuts.append(i)
	var sig := _strip(lines[s])
	for n in cuts.size():
		var last: int = cuts[n + 1] if n + 1 < cuts.size() else e
		var others := stubs.duplicate()
		others[k] = sig + "\n" + "\n".join(lines.slice(s + 1, last))
		if not _ok(head + "\n" + _join(others)):
			return "    First bad statement at line %d:\n    %s\n" % [cuts[n] + 1, lines[cuts[n]].strip_edges().left(120)]
	return "    (could not narrow down)\n"

func _bisect_head(lines: PackedStringArray, head_end: int, stubs: Array) -> String:
	var cuts: Array = []
	for i in head_end:
		var l: String = lines[i]
		if l != "" and not l.begins_with("\t") and not l.begins_with("#") and not l.begins_with("}") and not l.begins_with("]") and not l.begins_with(")"):
			cuts.append(i)
	for n in cuts.size():
		var last: int = cuts[n + 1] if n + 1 < cuts.size() else head_end
		var part: String = "\n".join(lines.slice(0, last))
		if not _ok(part + "\n" + _join(stubs)):
			return "    First bad line: %d\n    %s\n" % [cuts[n] + 1, lines[cuts[n]].strip_edges().left(120)]
	return "    (could not narrow down)\n"
