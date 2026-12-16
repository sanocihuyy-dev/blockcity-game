extends Node

func _ready() -> void:
	var names := ["util", "rig", "lang", "dialog", "fx", "manifest", "mapdata", "door", "sfx", "car", "npc", "player", "wb_basic", "wb_land", "world", "ui", "main"]
	var bad: Array = []
	for n in names:
		var s = load("res://%s.gd" % n)
		if s == null or not s.can_instantiate():
			bad.append(n + ".gd")
	if bad.is_empty():
		var m = load("res://main.gd").new()
		add_child(m)
		return
	var cl := CanvasLayer.new()
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.0, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var lb := Label.new()
	lb.text = "SCRIPT ERROR in:\n" + "\n".join(PackedStringArray(bad)) + "\n\nSend a screenshot of this screen."
	lb.add_theme_font_size_override("font_size", 34)
	lb.position = Vector2(80, 80)
	cl.add_child(lb)
