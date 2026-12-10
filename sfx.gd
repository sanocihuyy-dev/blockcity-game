extends Node

var pool: Array = []
var streams := {}
var engine: AudioStreamPlayer
var amb_day: AudioStreamPlayer
var amb_night: AudioStreamPlayer
var muted := false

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

func play(n: String, pitch := 1.0) -> void:
	if not streams.has(n):
		return
	var pl: AudioStreamPlayer = pool[0]
	for p in pool:
		if not p.playing:
			pl = p
			break
	pl.stream = streams[n]
	pl.pitch_scale = pitch
	pl.play()

func set_engine(on: bool, speed: float) -> void:
	engine.volume_db = -9.0 if on else -80.0
	engine.pitch_scale = clampf(0.7 + speed * 0.07, 0.7, 3.0)

func set_ambient(day_k: float) -> void:
	amb_day.volume_db = linear_to_db(maxf(day_k * 0.25, 0.0001))
	amb_night.volume_db = linear_to_db(maxf((1.0 - day_k) * 0.25, 0.0001))

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted
