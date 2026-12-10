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
var in_car := false
var mm_pos := Vector2.ZERO
var mm_goal := Vector2.ZERO
var mm_has_goal := false
var mm_yaw := 0.0
var mm_lms: Array = []
var dlg_panel: PanelContainer
var dlg_label: Label
var dlg_btn: Button
var dlg_lines: Array = []
var dlg_cb := Callable()
var phone: Control
var phone_box: VBoxContainer
var phone_open := false
var phone_msg := ""
var cur_page := "home"
var map_ov: Control = null
var shop: PanelContainer = null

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
		"fire": [Vector2(s.x - 130, s.y - 150), 75.0, "b_fire"],
		"jump": [Vector2(s.x - 310, s.y - 100), 55.0, "b_jump"],
		"enter": [Vector2(s.x - 130, s.y - 330), 58.0, "b_enter"],
		"weapon": [Vector2(s.x - 310, s.y - 240), 48.0, "b_weap"],
		"phone": [Vector2(s.x - 70, 70), 42.0, "b_phone"],
		"cam": [Vector2(s.x - 170, 70), 42.0, "b_cam"],
		"slow": [Vector2(s.x - 270, 70), 42.0, "b_slow"],
	}

func _process(_d: float) -> void:
	tapped.clear()
	look = Vector2.ZERO
	hud.queue_redraw()
	if map_ov and is_instance_valid(map_ov):
		map_ov.queue_redraw()

func _draw_hud() -> void:
	if not hud_visible:
		return
	var f := ThemeDB.fallback_font
	var vs := get_viewport().get_visible_rect().size
	for n in btns:
		var b: Array = btns[n]
		var key: String = b[2]
		if n == "weapon" and in_car:
			key = "b_horn"
		if n == "jump" and in_car:
			key = "b_brake"
		hud.draw_circle(b[0], b[1], Color(1, 1, 1, 0.5 if held.has(n) else 0.25))
		hud.draw_arc(b[0], b[1], 0, TAU, 32, Color(1, 1, 1, 0.8), 3.0)
		hud.draw_string(f, b[0] + Vector2(-b[1], 7), Lang.t(key), HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2, 18, Color.WHITE)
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
		hud.draw_string(f, Vector2(0, vs.y - 40), Lang.t("tag") + prompt, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 24, Color(1, 1, 0.5))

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

func _sb(bg: Color, rad: int, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(rad)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _btn(text: String, cb: Callable, col := Color(0.2, 0.35, 0.7), size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _sb(col, 14))
	b.add_theme_stylebox_override("hover", _sb(col.lightened(0.15), 14))
	b.add_theme_stylebox_override("pressed", _sb(col.darkened(0.25), 14))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.25, 0.25, 0.28), 14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b

func _lbl(text: String, size := 20, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(280, 0)
	return l

func _build_dialog() -> void:
	dlg_panel = PanelContainer.new()
	dlg_panel.visible = false
	dlg_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.1, 0.92), 18, Color(1, 1, 1, 0.3), 2))
	add_child(dlg_panel)
	dlg_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	var vb := VBoxContainer.new()
	dlg_panel.add_child(vb)
	dlg_label = Label.new()
	dlg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_label.add_theme_font_size_override("font_size", 26)
	dlg_label.custom_minimum_size = Vector2(700, 90)
	vb.add_child(dlg_label)
	dlg_btn = _btn("Next >>", _dlg_next, Color(0.2, 0.45, 0.8), 24)
	dlg_btn.custom_minimum_size = Vector2(0, 64)
	vb.add_child(dlg_btn)

func show_dialog(lines: Array, cb := Callable()) -> void:
	dlg_lines = lines.duplicate()
	dlg_cb = cb
	dlg_panel.visible = true
	dlg_btn.text = Lang.t("next")
	ui_blocked = true
	_reset_touch()
	_dlg_next()

func _dlg_next() -> void:
	if dlg_lines.is_empty():
		dlg_panel.visible = false
		ui_blocked = phone_open or shop != null
		if dlg_cb.is_valid():
			dlg_cb.call()
		return
	dlg_label.text = dlg_lines.pop_front()

# ---------------- HP ----------------
func _build_phone() -> void:
	phone = Control.new()
	phone.size = Vector2(340, 620)
	phone.visible = false
	add_child(phone)
	var body := Panel.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.03, 0.04), 44, Color(0.5, 0.5, 0.55), 4))
	phone.add_child(body)
	var scr := Panel.new()
	scr.position = Vector2(12, 14)
	scr.size = Vector2(316, 592)
	scr.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.1, 0.2), 32))
	phone.add_child(scr)
	phone_box = VBoxContainer.new()
	phone_box.position = Vector2(12, 14)
	phone_box.size = Vector2(292, 566)
	phone_box.add_theme_constant_override("separation", 8)
	scr.add_child(phone_box)

func _clear_phone() -> void:
	for ch in phone_box.get_children():
		phone_box.remove_child(ch)
		ch.queue_free()
	map_ov = null

func _status() -> void:
	var hb := HBoxContainer.new()
	var l := _lbl(main.clock_text(), 16, Color(0.8, 0.85, 1))
	l.custom_minimum_size = Vector2(150, 0)
	hb.add_child(l)
	var r := _lbl("5G  100%", 16, Color(0.8, 0.85, 1))
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.custom_minimum_size = Vector2(130, 0)
	hb.add_child(r)
	phone_box.add_child(hb)

func _do(a: String) -> void:
	phone_msg = main.phone_do(a)
	phone_page(cur_page)

func phone_page(pg: String) -> void:
	cur_page = pg
	_clear_phone()
	_status()
	if pg == "home":
		var clock := _lbl(main.clock_text(), 56)
		clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		phone_box.add_child(clock)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		var apps := [["maps", "MAP", Color(0.2, 0.6, 0.35)], ["jobs", "JOB", Color(0.9, 0.55, 0.15)], ["taxi", "CAB", Color(0.85, 0.7, 0.05)], ["cam", "CAM", Color(0.7, 0.25, 0.6)], ["stats", "STAT", Color(0.25, 0.5, 0.9)], ["set", "SET", Color(0.5, 0.5, 0.56)]]
		for a in apps:
			var v := VBoxContainer.new()
			var pgid: String = a[0]
			var b := _btn(a[1], phone_page.bind(pgid), a[2], 22)
			b.custom_minimum_size = Vector2(86, 86)
			v.add_child(b)
			var nl := _lbl(Lang.t("ph_" + pgid), 15)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.custom_minimum_size = Vector2(86, 0)
			v.add_child(nl)
			grid.add_child(v)
		phone_box.add_child(grid)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		phone_box.add_child(sp)
		phone_box.add_child(_btn(Lang.t("close"), toggle_phone, Color(0.6, 0.2, 0.2)))
		return
	phone_box.add_child(_lbl(Lang.t("ph_" + pg), 26, Color(1, 0.9, 0.5)))
	match pg:
		"maps":
			var tr := TextureRect.new()
			tr.texture = main.world.map_tex
			tr.custom_minimum_size = Vector2(292, 204)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var ov := Control.new()
			ov.set_anchors_preset(Control.PRESET_FULL_RECT)
			ov.draw.connect(_draw_map.bind(ov))
			tr.add_child(ov)
			map_ov = ov
			phone_box.add_child(tr)
			phone_box.add_child(_lbl(Lang.t("m_legend"), 15, Color(0.8, 0.85, 1)))
		"jobs":
			phone_box.add_child(_lbl(main.jobs_text(), 19))
		"taxi":
			phone_box.add_child(_lbl(Lang.t("t_info"), 18))
			phone_box.add_child(_btn(Lang.t("t_call"), _do.bind("taxi"), Color(0.85, 0.7, 0.05)))
		"cam":
			phone_box.add_child(_btn(Lang.t("c_angle"), _do.bind("cam_cycle"), Color(0.7, 0.25, 0.6)))
			phone_box.add_child(_btn(Lang.t("c_slow"), _do.bind("cam_slow"), Color(0.7, 0.25, 0.6)))
			phone_box.add_child(_btn(Lang.t("c_hud"), _do.bind("cam_hud"), Color(0.7, 0.25, 0.6)))
			phone_box.add_child(_btn(Lang.t("c_time"), _do.bind("cam_time"), Color(0.7, 0.25, 0.6)))
			phone_box.add_child(_lbl(Lang.t("c_note"), 15, Color(0.8, 0.85, 1)))
		"stats":
			phone_box.add_child(_lbl(main.stats_text(), 20))
		"set":
			phone_box.add_child(_lbl(Lang.t("st_lang"), 18, Color(0.8, 0.85, 1)))
			phone_box.add_child(_btn("English", _do.bind("lang_en"), Color(0.2, 0.5, 0.3) if Lang.code == "en" else Color(0.3, 0.3, 0.36)))
			phone_box.add_child(_btn("Bahasa Indonesia", _do.bind("lang_id"), Color(0.2, 0.5, 0.3) if Lang.code == "id" else Color(0.3, 0.3, 0.36)))
			phone_box.add_child(_btn(Lang.t("st_gfx") % main.qual_name(), _do.bind("gfx"), Color(0.25, 0.4, 0.75)))
			phone_box.add_child(_btn(Lang.t("st_snd") % main.snd_name(), _do.bind("snd"), Color(0.25, 0.4, 0.75)))
	if phone_msg != "":
		phone_box.add_child(_lbl(phone_msg, 17, Color(1, 0.85, 0.4)))
		phone_msg = ""
	var sp2 := Control.new()
	sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	phone_box.add_child(sp2)
	phone_box.add_child(_btn(Lang.t("back"), phone_page.bind("home"), Color(0.3, 0.3, 0.38)))

func _map_px(wp: Vector2) -> Vector2:
	var w = main.world
	return Vector2((wp.x / w.P + w.W / 2.0 + 0.5) * 292.0 / w.W, (wp.y / w.P + w.H / 2.0 + 0.5) * 204.0 / w.H)

func _draw_map(ov: Control) -> void:
	for l in mm_lms:
		ov.draw_circle(_map_px(l), 3, Color(1, 0.9, 0.3))
	if mm_has_goal:
		ov.draw_circle(_map_px(mm_goal), 5, Color(1, 0.2, 0.2))
	ov.draw_circle(_map_px(mm_pos), 5, Color.WHITE)
	ov.draw_arc(_map_px(mm_pos), 7, 0, TAU, 16, Color(0, 0, 0), 2.0)

func toggle_phone() -> void:
	phone_open = not phone_open
	ui_blocked = phone_open or dlg_panel.visible or shop != null
	_reset_touch()
	var vs := get_viewport().get_visible_rect().size
	if phone_open:
		phone_msg = ""
		phone_page("home")
		phone.visible = true
		phone.position = Vector2(vs.x - 370, vs.y)
		create_tween().tween_property(phone, "position:y", maxf(10.0, vs.y - 640.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var tw := create_tween()
		tw.tween_property(phone, "position:y", vs.y, 0.25)
		tw.tween_callback(func(): phone.visible = false)

# ---------------- Toko ----------------
func show_shop(title: String, cash: int, rows: Array, msg: String) -> void:
	close_shop(false)
	shop = PanelContainer.new()
	shop.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.12, 0.96), 20, Color(1, 1, 1, 0.35), 2))
	add_child(shop)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	shop.add_child(vb)
	vb.add_child(_lbl(title, 28, Color(1, 0.9, 0.5)))
	vb.add_child(_lbl(Lang.t("cash") % cash, 22, Color(0.6, 1, 0.6)))
	for r in rows:
		var hb := HBoxContainer.new()
		var l := _lbl(r["t"], 20)
		l.custom_minimum_size = Vector2(300, 0)
		hb.add_child(l)
		var b := _btn(r["b"], r["cb"], Color(0.2, 0.5, 0.3), 19)
		b.custom_minimum_size = Vector2(150, 46)
		b.disabled = not r["on"]
		hb.add_child(b)
		vb.add_child(hb)
	if msg != "":
		vb.add_child(_lbl(msg, 20, Color(1, 0.85, 0.4)))
	vb.add_child(_btn(Lang.t("close"), close_shop.bind(true), Color(0.6, 0.2, 0.2)))
	shop.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	ui_blocked = true
	_reset_touch()

func close_shop(unblock: bool) -> void:
	if shop:
		shop.queue_free()
		shop = null
	if unblock:
		ui_blocked = phone_open or dlg_panel.visible
