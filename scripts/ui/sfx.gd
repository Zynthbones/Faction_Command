class_name Sfx
extends RefCounted
## Short synthesized sounds (no sample files yet). Static, like Settings: the first call adds
## a few players to the scene tree's root. Kept light on bass on purpose (see visual-design.md, Sound).
##
## play_note(step): a soft pluck, one pentatonic step higher per step of a chain.
## play_thump(): a short, soft thump for kills.
## play_win(): the winning kill's own rising chord with a bright shimmer.
## play_tick(): buttons, a very short quiet tick.

const RATE := 22050
const BASE_HZ := 392.0                                   # G4: the first note of a chain
const STEPS := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]   # major pentatonic, two octaves
const VOICES := 8

static var _players: Array[AudioStreamPlayer] = []
static var _next := 0
static var _notes := {}            # step -> AudioStreamWAV
static var _thump: AudioStreamWAV
static var _win: AudioStreamWAV
static var _tick: AudioStreamWAV


static func play_note(step: int, delay := 0.0) -> void:
	step = clampi(step, 0, STEPS.size() - 1)
	if not _notes.has(step):
		_notes[step] = _make_note(BASE_HZ * pow(2.0, STEPS[step] / 12.0))
	_play(_notes[step], delay, -6.0)


static func play_thump(delay := 0.0) -> void:
	if _thump == null:
		_thump = _make_thump()
	_play(_thump, delay, -4.0)


static func play_win(delay := 0.0) -> void:
	if _win == null:
		_win = _make_win()
	_play(_win, delay, -3.0)


## Button press: a very short, quiet tick, its pitch nudged a little each time.
static func play_tick() -> void:
	if _tick == null:
		_tick = _make_tick()
	_play(_tick, 0.0, -14.0, randf_range(0.94, 1.06))


static func _play(stream: AudioStream, delay: float, db: float, pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or DisplayServer.get_name() == "headless":
		return
	if delay > 0.0:
		tree.create_timer(delay).timeout.connect(_play.bind(stream, 0.0, db, pitch))
		return
	if _players.is_empty() or not is_instance_valid(_players[0]):
		_players.clear()
		for i in VOICES:
			var p := AudioStreamPlayer.new()
			tree.root.add_child.call_deferred(p)
			_players.append(p)
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	if p.is_inside_tree():
		p.play()
	else:
		p.ready.connect(p.play, CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- synthesis

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## A soft pluck: a sine with a little second harmonic, quick attack, short decay.
static func _make_note(hz: float) -> AudioStreamWAV:
	var n := int(RATE * 0.32)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.004, 1.0) * exp(-t / 0.09)
		var x := sin(TAU * hz * t) + 0.25 * sin(TAU * hz * 2.0 * t) + 0.08 * sin(TAU * hz * 3.0 * t)
		s[i] = x * env * 0.45
	return _wav(s)


## A tick: a high sine blip with a hint of its octave, gone in about 30 ms.
static func _make_tick() -> AudioStreamWAV:
	var n := int(RATE * 0.04)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.001, 1.0) * exp(-t / 0.008)
		s[i] = (sin(TAU * 1400.0 * t) + 0.3 * sin(TAU * 2800.0 * t)) * env * 0.5
	return _wav(s)


## A short, soft thump: a falling sine kept above the deep bass, plus a tiny click.
static func _make_thump() -> AudioStreamWAV:
	var n := int(RATE * 0.16)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / RATE
		var hz := lerpf(190.0, 95.0, minf(t / 0.1, 1.0))
		phase += TAU * hz / RATE
		var body := sin(phase) * exp(-t / 0.045)
		var click := rng.randf_range(-1.0, 1.0) * exp(-t / 0.004) * 0.25
		s[i] = (body + click) * 0.55 * minf(t / 0.002, 1.0)
	return _wav(s)


## The winning kill: a quick rising arpeggio into a held chord with a bright flickering shimmer.
static func _make_win() -> AudioStreamWAV:
	var n := int(RATE * 1.5)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := [BASE_HZ, BASE_HZ * pow(2.0, 4 / 12.0), BASE_HZ * pow(2.0, 7 / 12.0), BASE_HZ * 2.0, BASE_HZ * pow(2.0, 16 / 12.0)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sparkle := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		for k in notes.size():
			var start := k * 0.07
			if t < start:
				continue
			var u := t - start
			var env := minf(u / 0.006, 1.0) * exp(-u / 0.55)
			x += (sin(TAU * notes[k] * u) + 0.2 * sin(TAU * notes[k] * 2.0 * u)) * env * 0.22
		# Shimmer: high partials that flicker on and off in short steps.
		if i % 600 == 0:
			sparkle = rng.randf_range(0.0, 1.0)
		var sh := (sin(TAU * notes[3] * 4.0 * t) + sin(TAU * notes[4] * 3.0 * t)) * 0.05 * sparkle
		x += sh * minf(t / 0.3, 1.0) * exp(-t / 0.6)
		s[i] = x
	return _wav(s)
