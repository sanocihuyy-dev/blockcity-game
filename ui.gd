extends CanvasLayer

var main
var held := {}
var tapped := {}
var sticks := {"l": {"c": Vector2.ZERO, "r": 100.0, "id": -1, "v": Vector2.ZERO}, "r": {"c": Vector2.ZERO, "r": 100.0, "id": -1, "v": Vector2.ZERO}}
var look_id := -1
var look := Vector2.ZERO
var slow_latch := false
var btns := {}
var hud: Control
var ui_blocked := false
var hud_visible := true
var info := ""
var quest_text := ""
var prompt := ""
var in_car := false
var boot_text := ""
var hp := 100.0
var wanted := 0
var banner := ""
var banner_t := 0.0
var timer_text := ""
var atm_on := false
var atm_dir := 0
var atm_prog := 0
var atm_total := 5
var atm_frac := 1.0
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
var menu: PanelContainer = null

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
	var mid := s.y * 0.44
	var low := s.y - 125.0
	sticks["l"]["c"] = Vector2(265, low)
	sticks["r"]["c"] = Vector2(s.x - 265, low)
	var dc := Vector2(150, mid)
	var fc := Vector2(s.x - 150, mid)
	btns = {
		"up": [dc + Vector2(0, -50), 30.0, "up"], "down": [dc + Vector2(0, 50), 30.0, "down"],
		"left": [dc + Vector2(-50, 0), 30.0, "left"], "right": [dc + Vector2(50, 0), 30.0, "right"],
		"tri": [fc + Vector2(0, -56), 38.0, "tri"], "cross": [fc + Vector2(0, 56), 38.0, "cross"],
		"square": [fc + Vector2(-56, 0), 38.0, "square"], "circle": [fc + Vector2(56, 0), 38.0, "circle"],
		"l1": [Vector2(75, 60), 42.0, "L1"], "l2": [Vector2(75, 150), 42.0, "L2"],
		"r1": [Vector2(s.x - 75, 60), 42.0, "R1"], "r2": [Vector2(s.x - 75, 150), 42.0, "R2"],
		"select": [Vector2(s.x / 2 - 80, 36), 26.0, "SEL"], "start": [Vector2(s.x / 2 + 80, 36), 26.0, "START"],
		"l3": [sticks["l"]["c"] + Vector2(-125, -50), 28.0, "L3"], "r3": [sticks["r"]["c"] + Vector2(125, -50), 28.0, "R3"],
	}

func _process(_d: float) -> void:
	tapped.clear()
	look = Vector2.ZERO
	banner_t -= _d
	if held.has("l3") and held.has("r3"):
		if not slow_latch:
			slow_latch = true
			tapped["slow"] = true
	else:
		slow_latch = false
	hud.queue_redraw()
	if map_ov and is_instance_valid(map_ov):
		map_ov.queue_redraw()

func _sym(n: String, c: Vector2, r: float, down: bool) -> void:
	var col: Color = {"tri": Color(0.3, 0.9, 0.55), "circle": Color(0.95, 0.35, 0.35), "cross": Color(0.4, 0.6, 1.0), "square": Color(0.95, 0.55, 0.85)}.get(n, Color.WHITE)
	hud.draw_circle(c, r, Color(0.08, 0.08, 0.12, 0.62 if down else 0.38))
	hud.draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.75), 2.5)
	var k := r * 0.45
	match n:
		"tri":
			hud.draw_polyline(PackedVector2Array([c + Vector2(0, -k), c + Vector2(k, k * 0.8), c + Vector2(-k, k * 0.8), c + Vector2(0, -k)]), col, 3.5)
		"circle":
			hud.draw_arc(c, k, 0, TAU, 24, col, 3.5)
		"cross":
			hud.draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, 3.5)
			hud.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, 3.5)
		"square":
			hud.draw_rect(Rect2(c - Vector2(k, k), Vector2(k * 2, k * 2)), col, false, 3.5)
		"up":
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k), c + Vector2(k, k * 0.7), c + Vector2(-k, k * 0.7)]), Color.WHITE)
		"down":
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, k), c + Vector2(k, -k * 0.7), c + Vector2(-k, -k * 0.7)]), Color.WHITE)
		"left":
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-k, 0), c + Vector2(k * 0.7, k), c + Vector2(k * 0.7, -k)]), Color.WHITE)
		"right":
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(k, 0), c + Vector2(-k * 0.7, k), c + Vector2(-k * 0.7, -k)]), Color.WHITE)

func _draw_hud() -> void:
	var f := ThemeDB.fallback_font
	var vs := get_viewport().get_visible_rect().size
	if boot_text != "":
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.85))
		hud.draw_string(f, Vector2(0, vs.y / 2), boot_text, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 30, Color.WHITE)
		return
	if atm_on:
		_draw_atm(f, vs)
	if banner_t > 0.0:
		hud.draw_string(f, Vector2(0, vs.y * 0.4), banner, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 64, Color(1, 0.25, 0.25))
	if not hud_visible:
		return
	for n in btns:
		var b: Array = btns[n]
		var key: String = b[2]
		if n in ["tri", "circle", "cross", "square", "up", "down", "left", "right"]:
			_sym(key, b[0], b[1], held.has(n))
		else:
			if n == "r1" and in_car:
				key = "HORN"
			hud.draw_circle(b[0], b[1], Color(0.08, 0.08, 0.12, 0.62 if held.has(n) else 0.38))
			hud.draw_arc(b[0], b[1], 0, TAU, 28, Color(1, 1, 1, 0.7), 2.0)
			hud.draw_string(f, b[0] + Vector2(-b[1], 7), key, HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2, 16, Color.WHITE)
	for k in ["l", "r"]:
		var st: Dictionary = sticks[k]
		hud.draw_circle(st["c"], st["r"], Color(0.08, 0.08, 0.12, 0.38))
		hud.draw_arc(st["c"], st["r"], 0, TAU, 40, Color(1, 1, 1, 0.7), 2.5)
		hud.draw_circle(st["c"] + st["v"] * st["r"] * 0.6, 40.0, Color(1, 1, 1, 0.5))
	hud.draw_string(f, Vector2(150, 36), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	hud.draw_string(f, Vector2(150, 68), quest_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.9, 0.4))
	hud.draw_rect(Rect2(150, 82, 220, 14), Color(0, 0, 0, 0.5))
	hud.draw_rect(Rect2(150, 82, 220.0 * clampf(hp / 100.0, 0.0, 1.0), 14), Color(0.9, 0.2, 0.2))
	for i in wanted:
		hud.draw_circle(Vector2(vs.x - 160 - i * 30, 40), 11, Color(1, 0.85, 0.1))
	var mc := Vector2(vs.x / 2.0 - 330, 210)
	mc = Vector2(150, 200)
	var sc := 0.12
	hud.draw_circle(mc, 80.0, Color(0, 0, 0, 0.45))
	hud.draw_arc(mc, 80.0, 0, TAU, 40, Color(1, 1, 1, 0.7), 2.0)
	for l in mm_lms:
		var lo: Vector2 = (l - mm_pos) * sc * 0.8
		if lo.length() < 76.0:
			hud.draw_circle(mc + lo, 3, Color(1, 0.9, 0.3))
	if mm_has_goal:
		var go := ((mm_goal - mm_pos) * sc * 0.8).limit_length(74.0)
		hud.draw_circle(mc + go, 5, Color(1, 0.2, 0.2))
	var fw := Vector2(-sin(mm_yaw), -cos(mm_yaw))
	hud.draw_colored_polygon(PackedVector2Array([mc + fw * 10.0, mc + fw.rotated(2.5) * 7.0, mc + fw.rotated(-2.5) * 7.0]), Color.WHITE)
	if timer_text != "":
		hud.draw_string(f, Vector2(0, 150), timer_text, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 40, Color(1, 0.9, 0.3))
	hud.draw_circle(vs / 2.0, 3, Color(1, 1, 1, 0.8))
	if prompt != "":
		hud.draw_string(f, Vector2(0, vs.y - 30), prompt, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 24, Color(1, 1, 0.5))

func _draw_atm(f: Font, vs: Vector2) -> void:
	var c := vs / 2.0
	hud.draw_rect(Rect2(c - Vector2(230, 190), Vector2(460, 380)), Color(0.05, 0.08, 0.12, 0.9))
	hud.draw_string(f, Vector2(c.x - 230, c.y - 150), Lang.t("atm_hack"), HORIZONTAL_ALIGNMENT_CENTER, 460, 30, Color(0.4, 1, 0.6))
	var v := [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)][atm_dir]
	var tip := c + v * 70.0
	var base := c - v * 50.0
	var side := Vector2(-v.y, v.x) * 45.0
	hud.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(1, 0.9, 0.2))
	hud.draw_rect(Rect2(c.x - 180, c.y + 100, 360.0 * atm_frac, 16), Color(1, 0.4, 0.3))
	for i in atm_total:
		hud.draw_circle(Vector2(c.x - 80 + i * 40, c.y + 150), 12, Color(0.3, 1, 0.5) if i < atm_prog else Color(0.3, 0.3, 0.35))

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		for k in ["l", "r"]:
			if e.index == sticks[k]["id"]:
				sticks[k]["v"] = ((e.position - sticks[k]["c"]) / sticks[k]["r"]).limit_length(1.0)
		if e.index == look_id:
			look += e.relative
	elif e is InputEventKey and not e.echo:
		var km := {KEY_E: "circle", KEY_F: "tri", KEY_Q: "l1", KEY_R: "r1", KEY_TAB: "select", KEY_ESCAPE: "start", KEY_T: "slow", KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "left", KEY_RIGHT: "right"}
		if e.pressed and km.has(e.keycode):
			tapped[km[e.keycode]] = true

func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		for n in btns:
			var ok := (n == "start" and menu != null) or (atm_on and n in ["up", "down", "left", "right"])
			if ui_blocked and not ok:
				continue
			if pos.distance_to(btns[n][0]) <= btns[n][1] + 6.0:
				held[n] = idx
				tapped[n] = true
				return
		if ui_blocked:
			return
		for k in ["l", "r"]:
			if sticks[k]["id"] == -1 and pos.distance_to(sticks[k]["c"]) <= sticks[k]["r"] * 1.5:
				sticks[k]["id"] = idx
				sticks[k]["v"] = ((pos - sticks[k]["c"]) / sticks[k]["r"]).limit_length(1.0)
				return
		if look_id == -1 and pos.x > get_viewport().get_visible_rect().size.x * 0.4:
			look_id = idx
	else:
		for n in held.keys():
			if held[n] == idx:
				held.erase(n)
		for k in ["l", "r"]:
			if sticks[k]["id"] == idx:
				sticks[k]["id"] = -1
				sticks[k]["v"] = Vector2.ZERO
		if idx == look_id:
			look_id = -1

func consume(n: String) -> bool:
	return tapped.has(n)

func is_held(n: String) -> bool:
	if held.has(n):
		return true
	return (n == "cross" and Input.is_key_pressed(KEY_SHIFT)) or (n == "square" and Input.is_key_pressed(KEY_SPACE)) or (n == "r2" and Input.is_key_pressed(KEY_G)) or (n == "l2" and Input.is_key_pressed(KEY_H))

func get_move() -> Vector2:
	var kb := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	return (sticks["l"]["v"] + kb).limit_length(1.0)

func get_look_rate() -> Vector2:
	return sticks["r"]["v"]

func _reset_touch() -> void:
	for k in ["l", "r"]:
		sticks[k]["id"] = -1
		sticks[k]["v"] = Vector2.ZERO
	look_id = -1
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
		_recalc()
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
	_recalc()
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
		_recalc()

func _recalc() -> void:
	ui_blocked = phone_open or (dlg_panel != null and dlg_panel.visible) or shop != null or menu != null or atm_on

func show_menu(title: String, rows: Array, extra: String) -> void:
	close_menu(false)
	menu = PanelContainer.new()
	menu.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.12, 0.97), 22, Color(1, 1, 1, 0.35), 2))
	add_child(menu)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu.add_child(vb)
	vb.add_child(_lbl(title, 30, Color(1, 0.9, 0.5)))
	for r in rows:
		var b := _btn(r["t"], r["cb"], Color(0.22, 0.38, 0.7), 20)
		b.custom_minimum_size = Vector2(440, 48)
		vb.add_child(b)
	if extra != "":
		vb.add_child(_lbl(extra, 15, Color(0.8, 0.85, 1)))
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_reset_touch()
	_recalc()

func close_menu(unblock: bool) -> void:
	if menu:
		menu.queue_free()
		menu = null
	if unblock:
		_recalc()
