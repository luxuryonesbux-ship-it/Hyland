extends Node
## Small audio manager: pooled 2D + 3D voices, looping ambience and engine note.

var _s := {}
var _p: Array[AudioStreamPlayer] = []
var _p3: Array[AudioStreamPlayer3D] = []
var _i := 0
var _j := 0
var amb: AudioStreamPlayer
var amb2: AudioStreamPlayer
var rain: AudioStreamPlayer
var eng: AudioStreamPlayer
var mus: AudioStreamPlayer3D
var song := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_p.append(a)
	for i in 14:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 90.0
		a.unit_size = 7.0
		add_child(a)
		_p3.append(a)
	mus = AudioStreamPlayer3D.new()
	mus.max_distance = 45.0
	mus.unit_size = 9.0
	add_child(mus)
	amb = _loop("amb_day"); amb2 = _loop("amb_night"); rain = _loop("rain"); eng = _loop("engine")
	volume()

func _get_s(n: String) -> AudioStream:
	if not _s.has(n):
		var p := "res://assets/audio/%s.wav" % n
		_s[n] = load(p) if ResourceLoader.exists(p) else null
	return _s[n]

func _loop(n: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	var st = _get_s(n)
	if st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * st.mix_rate) - 1
	a.stream = st
	a.volume_db = -60
	add_child(a)
	return a

func music(n: int, pos: Vector3) -> void:
	## Jukebox: 0 is off
	song = n
	mus.stop()
	if n == 0: return
	var st = _get_s("tune%d" % n)
	if st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * st.mix_rate) - 1
	mus.stream = st
	mus.global_position = pos
	mus.play()

func volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, Game.settings.vol)) if Game.settings else 0.0)

func play(n: String, db := 0.0) -> void:
	var st := _get_s(n)
	if st == null: return
	var a := _p[_i]
	_i = (_i + 1) % _p.size()
	a.stream = st
	a.volume_db = db
	a.pitch_scale = randf_range(0.94, 1.06) if not n in ["ping", "rank", "wanted", "cash", "siren"] else 1.0
	a.play()

func at(n: String, pos: Vector3, vol := 1.0) -> void:
	var st := _get_s(n)
	if st == null: return
	var a := _p3[_j]
	_j = (_j + 1) % _p3.size()
	a.stream = st
	a.global_position = pos
	a.volume_db = linear_to_db(vol) + 4.0
	a.pitch_scale = randf_range(0.92, 1.08)
	a.play()

func _process(delta: float) -> void:
	var on: bool = Game.running and not get_tree().paused
	_fade(amb, -14.0 if on and not Game.is_night() else -60.0, delta)
	_fade(amb2, -13.0 if on and Game.is_night() else -60.0, delta)
	var under: bool = Game.player != null and Game.player.global_position.y < -10.0
	_fade(rain, {"drizzle": -18.0, "rain": -10.0, "storm": -6.0}.get(Game.weather, -60.0) - (14.0 if under else 0.0) if on else -60.0, delta)
	var v = Game.player.vehicle if on and Game.player else null
	_fade(eng, -10.0 if v else -60.0, delta * 3.0)
	if v: eng.pitch_scale = 0.7 + absf(v.spd) / v.def.spd * 1.5

func _fade(a: AudioStreamPlayer, db: float, delta: float) -> void:
	a.volume_db = move_toward(a.volume_db, db, delta * 30.0)
	if a.volume_db > -55.0 and not a.playing: a.play()
	elif a.volume_db <= -55.0 and a.playing: a.stop()
