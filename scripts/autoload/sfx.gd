extends Node
## Procedurally synthesised sound effects and music (autoload "Sfx").
## Everything is generated at startup on a worker thread; no audio files.

const RATE := 22050

var sounds := {}          # name -> AudioStreamWAV
var is_ready := false
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_name := ""
var _rng := RandomNumberGenerator.new()
var _task := -1
var _stops := {}          # pooled player playing a looping stream -> stop time (msec)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["SFX", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 12.0
		p.max_distance = 400.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool2d.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	if DisplayServer.get_name() == "headless":
		return   # no audio in headless tools/tests
	_task = WorkerThreadPool.add_task(_generate_all)

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _process(_dt: float) -> void:
	if not is_ready and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		is_ready = true
		if _music_name != "":
			var n := _music_name
			_music_name = ""
			music(n)
	if not _stops.is_empty():
		var now := Time.get_ticks_msec()
		for p in _stops.keys():
			if now >= _stops[p]:
				p.stop()
				_stops.erase(p)

# ---------------------------------------------------------------- playback

## One-shot from the pool. Looping streams (laser, blackhole...) stop after `hold`
## seconds, or after one pass when `hold` is 0, so they never ring forever.
func play(name: String, pos: Variant = null, vol_db := 0.0, pitch := 1.0, rand_pitch := 0.08, hold := 0.0) -> void:
	if not is_ready or not sounds.has(name):
		return
	var pr := pitch * (1.0 + _rng.randf_range(-rand_pitch, rand_pitch))
	var s: AudioStreamWAV = sounds[name]
	var used: Node
	if pos is Vector3:
		var best: AudioStreamPlayer3D = null
		for p in _pool3d:
			if not p.playing:
				best = p
				break
		if best == null:
			best = _pool3d[_rng.randi() % _pool3d.size()]
		best.stream = s
		best.global_position = pos
		best.volume_db = vol_db
		best.pitch_scale = pr
		best.play()
		used = best
	else:
		var best: AudioStreamPlayer = null
		for p in _pool2d:
			if not p.playing:
				best = p
				break
		if best == null:
			best = _pool2d[0]
		best.stream = s
		best.volume_db = vol_db
		best.pitch_scale = pr
		best.play()
		used = best
	if s.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		_stops[used] = Time.get_ticks_msec() + int(1000.0 * (hold if hold > 0.0 else s.get_length() / pr))
	else:
		_stops.erase(used)

## Silences every pooled one-shot (leaving a game, restarting).
func stop_all() -> void:
	for p in _pool3d:
		p.stop()
	for p in _pool2d:
		p.stop()
	_stops.clear()

func loop_player(name: String, parent: Node, vol_db := 0.0) -> AudioStreamPlayer3D:
	## A looping positional player owned by `parent` (engines, lasers). Starts once sounds exist.
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.unit_size = 10.0
	p.volume_db = vol_db
	parent.add_child(p)
	_start_loop.call_deferred(p, name)
	return p

func _start_loop(p: AudioStreamPlayer3D, name: String) -> void:
	if not is_instance_valid(p):
		return
	if not is_ready:
		get_tree().create_timer(0.5).timeout.connect(_start_loop.bind(p, name))
		return
	p.stream = sounds.get(name)
	p.play()

func music(name: String) -> void:
	if not is_ready:
		_music_name = name
		return
	if _music_name == name and _music.playing:
		return
	_music_name = name
	_music.stream = sounds.get("music_" + name)
	_music.volume_db = -4.0
	_music.play()

func stop_music() -> void:
	_music.stop()
	_music_name = ""

# ---------------------------------------------------------------- synthesis

func _generate_all() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var s := {}
	s["boom"] = _wav(_explosion(r, 1.6, 0.9, 55.0))
	s["boom_big"] = _wav(_explosion(r, 3.0, 1.0, 38.0))
	s["pop"] = _wav(_explosion(r, 0.5, 0.7, 90.0))
	s["nuke"] = _wav(_explosion(r, 5.5, 1.0, 28.0))
	s["crumble"] = _wav(_crumble(r, 2.8))
	s["glass"] = _wav(_glass(r, 0.9))
	s["blaster"] = _wav(_sweep(900.0, 180.0, 0.2, 1, 0.55))
	s["shotgun"] = _wav(_noise_hit(r, 0.35, 0.25, 0.9))
	s["minigun"] = _wav(_noise_hit(r, 0.07, 0.4, 0.6))
	s["rocket"] = _wav(_whoosh(r, 0.9, 0.15, 0.55))
	s["throw"] = _wav(_whoosh(r, 0.25, 0.3, 0.4))
	s["dash"] = _wav(_whoosh(r, 0.35, 0.5, 0.6))
	s["hammer"] = _wav(_thud(r, 0.35, 95.0))
	s["land"] = _wav(_thud(r, 0.2, 70.0))
	s["jump"] = _wav(_sweep(260.0, 620.0, 0.14, 0, 0.35))
	s["beep"] = _wav(_tone(1250.0, 0.08, 0, 0.35))
	s["laser"] = _wav(_laser(), true)
	s["blackhole"] = _wav(_drone(r), true)
	s["coin"] = _wav(_blips([988.0, 1319.0], 0.07, 0.35))
	s["click"] = _wav(_tone(1800.0, 0.025, 1, 0.25))
	s["hover"] = _wav(_tone(1300.0, 0.02, 0, 0.12))
	s["unlock"] = _wav(_blips([523.0, 659.0, 784.0, 1047.0], 0.09, 0.4))
	s["challenge"] = _wav(_blips([784.0, 988.0, 1175.0, 1568.0, 1568.0], 0.08, 0.4))
	s["rebirth"] = _wav(_rebirth(r))
	s["scream"] = _wav(_scream())
	s["engine"] = _wav(_engine(r), true)
	s["prop"] = _wav(_prop(r), true)
	s["heli"] = _wav(_heli(r), true)
	s["wind"] = _wav(_wind(r), true)
	s["horn"] = _wav(_horn())
	s["error"] = _wav(_blips([220.0, 180.0], 0.09, 0.35))
	s["music_menu"] = _wav(_music_track(r, 96.0, 0), true)
	s["music_game"] = _wav(_music_track(r, 118.0, 1), true)
	sounds = s

func _wav(f: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(f.size() * 2)
	for i in f.size():
		b.encode_s16(i * 2, int(clampf(f[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = f.size()
	return w

func _buf(sec: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(sec * RATE))
	return a

func _explosion(r: RandomNumberGenerator, dur: float, amp: float, base: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var env := exp(-t * 3.2 / dur) * minf(t * 400.0, 1.0)
		var cut := lerpf(0.5, 0.03, minf(t / dur * 1.5, 1.0))
		lp += (r.randf_range(-1, 1) - lp) * cut
		lp2 += (lp - lp2) * cut
		ph += TAU * base * (1.0 - t / dur * 0.5) / RATE
		a[i] = (lp2 * 2.4 + sin(ph) * 0.7 * exp(-t * 2.0)) * env * amp
	return a

func _crumble(r: RandomNumberGenerator, dur: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var lp := 0.0
	var crack := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var env := minf(t * 6.0, 1.0) * exp(-t * 1.1)
		lp += (r.randf_range(-1, 1) - lp) * 0.04
		if r.randf() < 0.0015:
			crack = 1.0
		crack *= 0.993
		a[i] = (lp * 3.0 + r.randf_range(-1, 1) * crack * 0.5) * env * 0.8
	return a

func _glass(r: RandomNumberGenerator, dur: float) -> PackedFloat32Array:
	var a := _buf(dur)
	for k in 14:
		var f := r.randf_range(2400.0, 6200.0)
		var start := int(r.randf_range(0.0, 0.35) * RATE)
		var dec := r.randf_range(14.0, 30.0)
		for i in range(start, a.size()):
			var t := float(i - start) / RATE
			a[i] += sin(TAU * f * t) * exp(-t * dec) * 0.14
	for i in mini(a.size(), 1500):
		a[i] += r.randf_range(-1, 1) * (1.0 - i / 1500.0) * 0.5
	return a

func _osc(ph: float, kind: int) -> float:
	match kind:
		1: return 1.0 if fmod(ph, TAU) < PI else -1.0
		2: return fmod(ph, TAU) / PI - 1.0
		_: return sin(ph)

func _sweep(f0: float, f1: float, dur: float, kind: int, amp: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		ph += TAU * lerpf(f0, f1, t) / RATE
		a[i] = _osc(ph, kind) * (1.0 - t) * minf(i / 100.0, 1.0) * amp
	return a

func _tone(f: float, dur: float, kind: int, amp: float) -> PackedFloat32Array:
	return _sweep(f, f, dur, kind, amp)

func _blips(fs: Array, each: float, amp: float) -> PackedFloat32Array:
	var a := _buf(each * fs.size() + 0.15)
	var n := int(each * RATE)
	for k in fs.size():
		for i in int(n * 2.2):
			var j := k * n + i
			if j >= a.size():
				break
			var t := float(i) / RATE
			a[j] += (sin(TAU * fs[k] * t) * 0.7 + _osc(TAU * fs[k] * t, 1) * 0.15) * exp(-t * 9.0) * amp
	return a

func _noise_hit(r: RandomNumberGenerator, dur: float, cut: float, amp: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		lp += (r.randf_range(-1, 1) - lp) * cut
		a[i] = (lp * 1.8 + sin(i * 0.05) * 0.4 * (1.0 - t)) * pow(1.0 - t, 3.0) * amp
	return a

func _whoosh(r: RandomNumberGenerator, dur: float, cut: float, amp: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		var c := cut * (0.3 + sin(t * PI))
		lp += (r.randf_range(-1, 1) - lp) * c
		a[i] = lp * sin(t * PI) * amp * 2.0
	return a

func _thud(r: RandomNumberGenerator, dur: float, f: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		ph += TAU * f * exp(-t * 6.0) / RATE
		a[i] = (sin(ph) * exp(-t * 12.0) + r.randf_range(-1, 1) * exp(-t * 60.0) * 0.5) * 0.9
	return a

func _laser() -> PackedFloat32Array:
	var a := _buf(0.5)
	for i in a.size():
		var t := float(i) / RATE
		var vib := sin(TAU * 12.0 * t) * 0.02
		a[i] = (_osc(TAU * 220.0 * t * (1.0 + vib), 2) * 0.25 + sin(TAU * 880.0 * t) * 0.15 + sin(TAU * 1760.0 * t * (1.0 + vib)) * 0.06)
	return a

func _drone(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * 0.02
		a[i] = sin(TAU * 55.0 * t + sin(TAU * 4.0 * t) * 3.0) * 0.4 + lp * 1.5
	return a

func _rebirth(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(2.4)
	for i in a.size():
		var t := float(i) / RATE
		var f := 200.0 * pow(8.0, t / 2.4)
		var env := minf(t * 3.0, 1.0) * (1.0 - t / 2.4)
		a[i] = (sin(TAU * f * t) * 0.3 + sin(TAU * f * 1.5 * t) * 0.2 + sin(TAU * f * 2.0 * t) * 0.1 + r.randf_range(-1, 1) * 0.05) * env
	return a

func _scream() -> PackedFloat32Array:
	var a := _buf(0.7)
	var ph := 0.0
	var lp := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		var f := lerpf(520.0, 380.0, t) * (1.0 + sin(TAU * 7.0 * t * 0.7) * 0.04)
		ph += TAU * f / RATE
		var saw := _osc(ph, 2)
		lp += (saw - lp) * 0.25
		a[i] = (lp * 0.6 + sin(ph * 2.0) * 0.15) * minf(t * 20.0, 1.0) * (1.0 - t) * 0.8
	return a

func _engine(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (_osc(TAU * 60.0 * t, 2) - lp) * 0.12
		a[i] = (lp * 0.6 + sin(TAU * 30.0 * t) * 0.3 + r.randf_range(-1, 1) * 0.03) * (0.85 + 0.15 * sin(TAU * 15.0 * t))
	return a

func _prop(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(1.0)
	for i in a.size():
		var t := float(i) / RATE
		var pulse := pow(absf(sin(TAU * 40.0 * t)), 6.0)
		a[i] = (_osc(TAU * 120.0 * t, 2) * 0.25 + r.randf_range(-1, 1) * 0.1) * (0.4 + pulse * 0.6)
	return a

func _heli(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * 0.08
		var chop := pow(absf(sin(TAU * 6.0 * t)), 12.0)
		a[i] = lp * 2.5 * (0.2 + chop) + sin(TAU * 70.0 * t) * 0.15
	return a

func _wind(r: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _buf(2.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * (0.03 + 0.02 * sin(TAU * 0.5 * t))
		a[i] = lp * 2.0 * sin(t / 2.0 * PI)
	return a

func _horn() -> PackedFloat32Array:
	var a := _buf(0.6)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (_osc(TAU * 392.0 * t, 1) + _osc(TAU * 494.0 * t, 1)) * 0.15 * minf(t * 50.0, 1.0) * minf((0.6 - t) * 20.0, 1.0)
	return a

func _music_track(r: RandomNumberGenerator, bpm: float, style: int) -> PackedFloat32Array:
	## 8 bars: chords Am F C G, bass, arpeggio, drums.
	var beat := 60.0 / bpm
	var bars := 8
	var a := _buf(beat * 4.0 * bars)
	var roots := [57, 53, 48, 55, 57, 53, 48, 55] if style == 0 else [45, 45, 41, 43, 45, 45, 41, 48]
	var minor := [true, false, false, false, true, false, false, false]
	var step := beat / 4.0
	var n := a.size()
	for s in bars * 16:
		var bar := s / 16
		var t0 := int(s * step * RATE)
		var root: int = roots[bar]
		var third := 3 if minor[bar] else 4
		var chord := [root, root + third, root + 7, root + 12]
		# arpeggio
		var arp_note: int = chord[(s * (3 if style == 1 else 1)) % 4] + 12
		var f := 440.0 * pow(2.0, (arp_note - 69) / 12.0)
		var len := int(step * RATE * (1.6 if style == 0 else 0.9))
		for i in len:
			var j := t0 + i
			if j >= n:
				break
			var t := float(i) / RATE
			a[j] += (sin(TAU * f * t) * 0.6 + _osc(TAU * f * t, 1) * (0.08 if style == 1 else 0.03)) * exp(-t * (5.0 if style == 0 else 9.0)) * 0.16
		# bass on 8ths
		if s % 2 == 0:
			var bf := 440.0 * pow(2.0, (root - 12 - 69) / 12.0)
			for i in int(step * 2.0 * RATE):
				var j := t0 + i
				if j >= n:
					break
				var t := float(i) / RATE
				a[j] += _osc(TAU * bf * t, 2) * 0.12 * exp(-t * 4.0)
		# pad on bar start
		if s % 16 == 0:
			for note in chord:
				var pf := 440.0 * pow(2.0, (note - 69) / 12.0)
				for i in int(beat * 4.0 * RATE):
					var j := t0 + i
					if j >= n:
						break
					var t := float(i) / RATE
					a[j] += sin(TAU * pf * t) * 0.035 * minf(t * 2.0, 1.0) * minf((beat * 4.0 - t) * 4.0, 1.0)
		# drums
		var kick := s % 4 == 0 if style == 1 else s % 8 == 0
		if kick:
			var ph := 0.0
			for i in int(0.25 * RATE):
				var j := t0 + i
				if j >= n:
					break
				var t := float(i) / RATE
				ph += TAU * (50.0 + 120.0 * exp(-t * 30.0)) / RATE
				a[j] += sin(ph) * exp(-t * 14.0) * 0.45
		if s % 8 == 4:
			for i in int(0.18 * RATE):
				var j := t0 + i
				if j >= n:
					break
				a[j] += r.randf_range(-1, 1) * exp(-float(i) / RATE * 22.0) * (0.22 if style == 1 else 0.1)
		if s % 2 == 1 or style == 1:
			for i in int(0.04 * RATE):
				var j := t0 + i
				if j >= n:
					break
				a[j] += r.randf_range(-1, 1) * exp(-float(i) / RATE * 90.0) * 0.06
	return a
