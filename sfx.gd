extends Node

var pool: Array = []
var streams := {}
var engine: AudioStreamPlayer
var amb_day: AudioStreamPlayer
var amb_night: AudioStreamPlayer
var muted := false
var real_engine: AudioStreamPlayer
var gear := -1
var t_screech := 0.0
var t_crash := 0.0
var combat_hit: Array = []
var combat_death: Array = []
var car_loops := {}

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	engine = _loop("engine", -80.0)
	amb_day = _loop("amb_day", -80.0)
	amb_night = _loop("amb_night", -80.0)
	_loop("music", -17.0)
	for n in ["horn", "shot1", "shot2", "shot3", "door", "hit", "quest"]:
		streams[n] = load("res://audio/%s.wav" % n)
	for f in Manifest.COMBAT:
		var st = load("res://assets/voice/combat/" + f)
		if st == null:
			continue
		if f.contains("Death"):
			combat_death.append(st)
		elif f.contains("Hit_Grunt"):
			combat_hit.append(st)
	var crashes: Array = []
	var screeches: Array = []
	for f in Manifest.CAR_SFX:
		var st = load("res://assets/sfx/" + f)
		if st == null:
			continue
		if f.contains("Crash"):
			crashes.append(st)
		elif f.contains("Screech"):
			screeches.append(st)
		elif f.contains("Gear") and f.contains("_Loop") and not f.contains("Accelerate"):
			var g := int(f.get_slice("Gear", 1).substr(0, 1))
			var wv: AudioStreamWAV = st
			wv.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wv.loop_begin = 0
			wv.loop_end = wv.data.size() / (4 if wv.stereo else 2)
			car_loops[g] = wv
	streams["crash"] = crashes
	streams["screech"] = screeches
	real_engine = AudioStreamPlayer.new()
	real_engine.volume_db = -80.0
	add_child(real_engine)

func _loop(n: String, db: float) -> AudioStreamPlayer:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = s.data.size() / 2
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play()
	return p

func voice(kind: String) -> void:
	var l: Array = combat_death if kind == "death" else combat_hit
	if l.is_empty():
		return
	var pl: AudioStreamPlayer = pool[1]
	for p in pool:
		if not p.playing:
			pl = p
			break
	pl.stream = l.pick_random()
	pl.pitch_scale = 1.0
	pl.play()

func car_audio(on: bool, speed: float, thr: float, lateral: float, delta: float) -> void:
	t_screech -= delta
	if not on or car_loops.is_empty():
		real_engine.volume_db = -80.0
		gear = -1
		return
	var g := 0
	for th in [3.0, 8.0, 14.0, 20.0, 27.0, 34.0]:
		if speed > th:
			g += 1
	if g != gear and car_loops.has(g):
		gear = g
		real_engine.stream = car_loops[g]
		real_engine.play()
	real_engine.volume_db = lerpf(-14.0, -4.0, clampf(thr, 0.0, 1.0))
	if lateral > 6.0 and speed > 10.0 and t_screech <= 0.0:
		t_screech = 0.9
		play("screech")

func play(n: String, pitch := 1.0) -> void:
	if not streams.has(n):
		return
	var pl: AudioStreamPlayer = pool[0]
	for p in pool:
		if not p.playing:
			pl = p
			break
	var sv = streams[n]
	if sv is Array:
		if sv.is_empty():
			return
		sv = sv.pick_random()
		pitch = 1.0
	pl.stream = sv
	pl.pitch_scale = pitch
	pl.play()

func set_engine(on: bool, speed: float) -> void:
	engine.volume_db = -80.0 if (on and not car_loops.is_empty()) else (-9.0 if on else -80.0)
	engine.pitch_scale = clampf(0.7 + speed * 0.07, 0.7, 3.0)

func set_ambient(day_k: float) -> void:
	amb_day.volume_db = linear_to_db(maxf(day_k * 0.25, 0.0001))
	amb_night.volume_db = linear_to_db(maxf((1.0 - day_k) * 0.25, 0.0001))

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted
