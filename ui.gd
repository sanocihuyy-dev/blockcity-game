extends CanvasLayer

var main
var move := Vector2.ZERO
var look := Vector2.ZERO
var held := {}
var tapped := {}
var joy_id := -1
var look_id := -1
var joy_origin := Vector2.ZERO
var btns := {}
var hud: Control
var ui_blocked := false
var hud_visible := true
var info := ""
var quest_text := ""
var prompt := ""
var dlg_panel: PanelContainer
var dlg_label: Label
var dlg_lines: Array = []
var dlg_cb := Callable()
var phone: PanelContainer
var phone_label: Label
var phone_open := false
var mm_pos := Vector2.ZERO
var mm_goal := Vector2.ZERO
var mm_has_goal := false
var mm_yaw := 0.0
var mm_lms: Array = []

func _ready() -> void:
	process_priority = 100
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_build_dialog()
	_build_phone()

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	btns = {
		"fire": [Vector2(s.x - 130, s.y - 150), 75.0, "TEMBAK"],
		"jump": [Vector2(s.x - 310, s.y - 100), 55.0, "LOMPAT"],
		"enter": [Vector2(s.x - 130, s.y - 330), 58.0, "MASUK"],
		"weapon": [Vector2(s.x - 310, s.y - 240), 48.0, "GANTI"],
		"phone": [Vector2(s.x - 70, 70), 42.0, "HP"],
		"cam": [Vector2(s.x - 170, 70), 42.0, "KAM"],
		"slow": [Vector2(s.x - 270, 70), 42.0, "SLOW"],
	}

func _process(_d: float) -> void:
	tapped.clear()
	look = Vector2.ZERO
	hud.queue_redraw()

func _draw_hud() -> void:
	if not hud_visible:
		return
	var f := ThemeDB.fallback_font
	var vs := get_viewport().get_visible_rect().size
	for n in btns:
		var b: Array = btns[n]
		hud.draw_circle(b[0], b[1], Color(1, 1, 1, 0.5 if held.has(n) else 0.25))
		hud.draw_arc(b[0], b[1], 0, TAU, 32, Color(1, 1, 1, 0.8), 3.0)
		hud.draw_string(f, b[0] + Vector2(-b[1], 7), b[2], HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2, 18, Color.WHITE)
	if joy_id != -1:
		hud.draw_circle(joy_origin, 80, Color(1, 1, 1, 0.2))
		hud.draw_circle(joy_origin + move * 80, 35, Color(1, 1, 1, 0.5))
	hud.draw_string(f, Vector2(24, 40), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	hud.draw_string(f, Vector2(24, 76), quest_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.9, 0.4))
	var mc := Vector2(130, 215)
	var sc := 0.12
	hud.draw_circle(mc, 100.0, Color(0, 0, 0, 0.45))
	hud.draw_arc(mc, 100.0, 0, TAU, 40, Color(1, 1, 1, 0.7), 2.0)
	for l in mm_lms:
		var lo: Vector2 = (l - mm_pos) * sc
		if lo.length() < 96.0:
			hud.draw_circle(mc + lo, 4, Color(1, 0.9, 0.3))
	if mm_has_goal:
		var go := ((mm_goal - mm_pos) * sc).limit_length(94.0)
		hud.draw_circle(mc + go, 6, Color(1, 0.2, 0.2))
	var fw := Vector2(-sin(mm_yaw), -cos(mm_yaw))
	hud.draw_colored_polygon(PackedVector2Array([mc + fw * 11.0, mc + fw.rotated(2.5) * 8.0, mc + fw.rotated(-2.5) * 8.0]), Color.WHITE)
	hud.draw_circle(vs / 2.0, 3, Color(1, 1, 1, 0.8))
	if prompt != "":
		hud.draw_string(f, Vector2(0, vs.y - 40), "[MASUK] " + prompt, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 24, Color(1, 1, 0.5))

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			move = ((e.position - joy_origin) / 90.0).limit_length(1.0)
		elif e.index == look_id:
			look += e.relative
	elif e is InputEventKey and e.pressed and not e.echo:
		var km := {KEY_E: "enter", KEY_Q: "weapon", KEY_P: "phone", KEY_C: "cam", KEY_T: "slow"}
		if km.has(e.keycode):
			tapped[km[e.keycode]] = true

func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		if ui_blocked:
			return
		for n in btns:
			if pos.distance_to(btns[n][0]) <= btns[n][1]:
				held[n] = idx
				tapped[n] = true
				return
		if pos.x < get_viewport().get_visible_rect().size.x * 0.4:
			if joy_id == -1:
				joy_id = idx
				joy_origin = pos
				move = Vector2.ZERO
		elif look_id == -1:
			look_id = idx
	else:
		for n in held.keys():
			if held[n] == idx:
				held.erase(n)
		if idx == joy_id:
			joy_id = -1
			move = Vector2.ZERO
		if idx == look_id:
			look_id = -1

func consume(n: String) -> bool:
	return tapped.has(n)

func is_held(n: String) -> bool:
	return held.has(n) or (n == "fire" and Input.is_key_pressed(KEY_F)) or (n == "jump" and Input.is_key_pressed(KEY_SPACE))

func get_move() -> Vector2:
	var kb := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	return (move + kb).limit_length(1.0)

func _reset_touch() -> void:
	joy_id = -1
	look_id = -1
	move = Vector2.ZERO
	held.clear()

func _build_dialog() -> void:
	dlg_panel = PanelContainer.new()
	dlg_panel.visible = false
	add_child(dlg_panel)
	dlg_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	var vb := VBoxContainer.new()
	dlg_panel.add_child(vb)
	dlg_label = Label.new()
	dlg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_label.add_theme_font_size_override("font_size", 26)
	dlg_label.custom_minimum_size = Vector2(700, 90)
	vb.add_child(dlg_label)
	var b := Button.new()
	b.text = "Lanjut >>"
	b.custom_minimum_size = Vector2(0, 70)
	b.pressed.connect(_dlg_next)
	vb.add_child(b)

func show_dialog(lines: Array, cb := Callable()) -> void:
	dlg_lines = lines.duplicate()
	dlg_cb = cb
	dlg_panel.visible = true
	ui_blocked = true
	_reset_touch()
	_dlg_next()

func _dlg_next() -> void:
	if dlg_lines.is_empty():
		dlg_panel.visible = false
		ui_blocked = phone_open
		if dlg_cb.is_valid():
			dlg_cb.call()
		return
	dlg_label.text = dlg_lines.pop_front()

func _build_phone() -> void:
	phone = PanelContainer.new()
	phone.visible = false
	add_child(phone)
	var vb := VBoxContainer.new()
	phone.add_child(vb)
	phone_label = Label.new()
	phone_label.add_theme_font_size_override("font_size", 22)
	phone_label.custom_minimum_size = Vector2(360, 120)
	phone_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(phone_label)
	var items := {"map": "Misi & info", "color": "Garage: ganti warna", "power": "Garage: tenaga +20% ($500)", "gun": "Beli senjata ($400)", "qual": "Kualitas grafik (ganti)", "tp": "Taksi ke tujuan ($100)", "hud": "Sembunyi/tampil HUD", "close": "Tutup HP"}
	for k in items:
		var b := Button.new()
		b.text = items[k]
		b.custom_minimum_size = Vector2(0, 52)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func(): main.phone_action(k))
		vb.add_child(b)

func toggle_phone() -> void:
	phone_open = not phone_open
	ui_blocked = phone_open or dlg_panel.visible
	_reset_touch()
	var vs := get_viewport().get_visible_rect().size
	if phone_open:
		main.refresh_phone("")
		phone.visible = true
		phone.position = Vector2(vs.x - 420, vs.y)
		create_tween().tween_property(phone, "position:y", 30.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var tw := create_tween()
		tw.tween_property(phone, "position:y", vs.y, 0.25)
		tw.tween_callback(func(): phone.visible = false)
