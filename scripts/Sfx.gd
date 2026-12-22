extends Node
const Boot := preload("res://scripts/Boot.gd")
## THE SOUND — every noise in this game is synthesised from math at boot.
## No sample packs, no licenses, nothing to ship: a dungeon is mostly noise and
## low tones anyway, which is exactly what an oscillator is good at.

const RATE := 22050
const VOICES := 14

var muted := false
var _bank: Dictionary = {}
var _dropped: Array[String] = []
var _pool: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	if Boot.skipped("Sfx"): return
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The Android emulator's AudioTrack/OpenSL path dies with SIGSEGV the moment a
	# stream is fed (fault inside the Java audio thread, not in GDScript). Real
	# phones are fine, so silence the emulator instead of shipping a crash: every
	# audio call below no-ops through `muted`. `--silent` forces it anywhere.
	if "--silent" in OS.get_cmdline_args() or _on_emulator():
		muted = true
		return
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -6.0
		add_child(p)
		_pool.append(p)
	_build()

func _on_emulator() -> bool:
	var m := OS.get_model_name().to_lower()
	return m.contains("sdk_gphone") or m.contains("emulator") or m.contains("android sdk built for")

# ---------------------------------------------------------------- synthesis
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w

static func _env(i: int, n: int, attack: float, curve: float) -> float:
	var t := float(i) / float(maxi(n, 1))
	var a := clampf(t / maxf(attack, 0.001), 0.0, 1.0)
	return a * pow(1.0 - t, curve)

## Band-limited-ish noise: sample-to-sample smoothing stands in for a low-pass,
## which keeps the hiss from turning into a shriek at 22 kHz.
func _noise(dur: float, attack: float, curve: float, smooth: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var last := 0.0
	for i in n:
		var r := randf_range(-1.0, 1.0)
		last = lerpf(last, r, clampf(smooth, 0.01, 1.0))
		out[i] = last * _env(i, n, attack, curve)
	return out

func _tone(f0: float, f1: float, dur: float, attack: float, curve: float, kind: String, vibrato := 0.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f: float = lerpf(f0, f1, t)
		if vibrato > 0.0:
			f *= 1.0 + sin(float(i) / float(RATE) * TAU * 11.0) * vibrato
		phase += TAU * f / float(RATE)
		var s := 0.0
		match kind:
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				s = fmod(phase / TAU, 1.0) * 2.0 - 1.0
			"tri":
				s = asin(sin(phase)) * 0.6366
			_:
				s = sin(phase)
		out[i] = s * _env(i, n, attack, curve)
	return out

func _mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, (p as PackedFloat32Array).size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		var a: PackedFloat32Array = p
		for i in a.size():
			out[i] += a[i]
	var peak := 0.0
	for i in n:
		peak = maxf(peak, absf(out[i]))
	if peak > 0.95:
		var k := 0.95 / peak
		for i in n:
			out[i] *= k
	return out

func _gain(a: PackedFloat32Array, g: float) -> PackedFloat32Array:
	for i in a.size():
		a[i] *= g
	return a

## Delayed copy for cheap dungeon echo — the sound of a big stone room.
func _echo(a: PackedFloat32Array, delay: float, fb: float) -> PackedFloat32Array:
	var d := int(delay * RATE)
	var out := a.duplicate()
	out.resize(a.size() + d)
	for i in a.size():
		out[i + d] += a[i] * fb
	return out

func _build() -> void:
	seed(1337)   # a dungeon should sound the same every boot
	_bank["swing"] = _wav(_gain(_echo(_mix([_noise(0.10, 0.02, 2.2, 0.55), _tone(520.0, 180.0, 0.10, 0.01, 2.0, "saw")]), 0.03, 0.15), 0.42))
	_bank["hit"] = _wav(_gain(_mix([_tone(150.0, 60.0, 0.09, 0.005, 2.6, "square"), _noise(0.06, 0.005, 3.0, 0.9)]), 0.55))
	_bank["crit"] = _wav(_gain(_mix([_tone(320.0, 120.0, 0.16, 0.004, 2.0, "square"), _tone(880.0, 440.0, 0.12, 0.004, 2.4, "sin"), _noise(0.10, 0.005, 2.4, 0.8)]), 0.5))
	_bank["hurt"] = _wav(_gain(_mix([_tone(180.0, 70.0, 0.22, 0.01, 1.6, "saw", 0.04), _noise(0.12, 0.01, 2.0, 0.7)]), 0.5))
	_bank["kill"] = _wav(_gain(_echo(_mix([_tone(240.0, 45.0, 0.30, 0.005, 1.8, "tri"), _noise(0.16, 0.005, 2.2, 0.75)]), 0.05, 0.2), 0.5))
	_bank["coin"] = _wav(_gain(_mix([_tone(1180.0, 1180.0, 0.05, 0.002, 2.0, "tri"), _tone(1760.0, 1760.0, 0.07, 0.002, 2.4, "tri")]), 0.34))
	_bank["pickup"] = _wav(_gain(_mix([_tone(520.0, 520.0, 0.05, 0.003, 2.0, "tri"), _tone(780.0, 780.0, 0.06, 0.003, 2.0, "tri"), _tone(1040.0, 1040.0, 0.07, 0.003, 2.2, "tri")]), 0.32))
	_bank["level"] = _wav(_gain(_echo(_mix([
		_tone(392.0, 392.0, 0.10, 0.005, 1.2, "tri"),
		_tone(523.25, 523.25, 0.12, 0.005, 1.2, "tri"),
		_tone(659.25, 659.25, 0.14, 0.005, 1.2, "tri"),
		_tone(783.99, 783.99, 0.30, 0.005, 1.6, "tri")]), 0.06, 0.25), 0.34))
	_bank["slam"] = _wav(_gain(_echo(_mix([_tone(90.0, 34.0, 0.40, 0.004, 1.5, "sin"), _noise(0.30, 0.004, 1.9, 0.93)]), 0.07, 0.28), 0.62))
	_bank["windup"] = _wav(_gain(_tone(120.0, 320.0, 0.35, 0.35, 0.4, "saw", 0.03), 0.30))
	_bank["extract"] = _wav(_gain(_echo(_mix([
		_tone(523.25, 523.25, 0.55, 0.10, 1.4, "sin"),
		_tone(659.25, 659.25, 0.55, 0.10, 1.4, "sin"),
		_tone(783.99, 783.99, 0.55, 0.10, 1.4, "sin"),
		_tone(1046.5, 1046.5, 0.55, 0.12, 1.4, "sin")]), 0.09, 0.3), 0.26))
	_bank["death"] = _wav(_gain(_echo(_mix([_tone(220.0, 40.0, 0.85, 0.01, 1.2, "saw", 0.05), _noise(0.5, 0.01, 1.6, 0.9)]), 0.11, 0.3), 0.42))
	_bank["tick"] = _wav(_gain(_tone(1400.0, 1400.0, 0.018, 0.001, 2.5, "tri"), 0.22))
	_bank["confirm"] = _wav(_gain(_mix([_tone(660.0, 660.0, 0.04, 0.002, 2.0, "tri"), _tone(990.0, 990.0, 0.06, 0.002, 2.2, "tri")]), 0.3))
	_apply_drops()   # real samples beat synthesis wherever someone dropped files

# ------------------------------------------------------- real audio drops
## A file named after a bank key wins over the synth: drop
## assets/audio/sfx/<name>.wav (or .ogg) and it plays instead, zero code changes.
const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"

func _apply_drops() -> void:
	for key in _bank.keys():
		for ext in [".wav", ".ogg"]:
			var path: String = SFX_DIR + String(key) + ext
			if not ResourceLoader.exists(path):
				continue
			var s = load(path)
			if s is AudioStream:
				_bank[key] = s
				_dropped.append(String(key))
			break

func _music_drop(tag: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var path: String = MUSIC_DIR + tag + ext
		if not ResourceLoader.exists(path):
			continue
		var track = load(path)
		if track is AudioStreamOggVorbis:
			track.loop = true
			return track
		if track is AudioStreamWAV:
			track.loop_mode = AudioStreamWAV.LOOP_FORWARD
			return track
		if track is AudioStream:
			return track
	return null


# ---------------------------------------------------------------- playing
func has_sound(name: String) -> bool:
	return _bank.has(name)

func sound_names() -> Array:
	return _bank.keys()

## Fire a synth by name. Pitch wobble keeps repeated swings from machine-gunning
## into one flat tone.
func play(name: String, db := 0.0, pitch := 0.06) -> void:
	if muted or not _bank.has(name):
		return
	if _pool.is_empty():
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _bank[name]
	p.volume_db = -6.0 + db
	p.pitch_scale = clampf(1.0 + randf_range(-pitch, pitch), 0.5, 2.0)
	p.play()

func peak_time(name: String) -> float:
	if not _bank.has(name):
		return 0.0
	var w: AudioStreamWAV = _bank[name]
	return float(w.data.size() / 2) / float(w.mix_rate)

# ---------------------------------------------------------------- ambience
## One seamless bed per depth. Slow detuned sines plus a whisper of noise — the
## sound of a very large room that does not want you in it.
var _amb_cache: Dictionary = {}
var _amb_player: AudioStreamPlayer = null

func _seamless(raw: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n := raw.size() - fade
	var out := raw.duplicate()
	out.resize(n)
	for i in fade:
		var t := float(i) / float(maxi(fade, 1))
		out[i] = raw[i] * t + raw[n + i] * (1.0 - t)
	return out

func _bed(floor_idx: int) -> AudioStream:
	if _amb_cache.has(floor_idx):
		return _amb_cache[floor_idx]
	# A real track named floor_XX wins over the synth bed (looped on load).
	var drop := _music_drop("floor_%02d" % floor_idx)
	if drop != null:
		_amb_cache[floor_idx] = drop
		return drop
	var dur := 8.0
	var fade := int(0.6 * RATE)
	var n := int(dur * RATE) + fade
	var out := PackedFloat32Array()
	out.resize(n)
	var depth: float = clampf(float(floor_idx - 1) / 9.0, 0.0, 1.0)
	var base: float = 55.0 * (1.0 - 0.35 * depth)     # sinks as you go down
	var fifth: float = base * 1.4983
	var last := 0.0
	var smooth: float = 0.02 + 0.05 * depth
	for i in n:
		var t := float(i) / float(RATE)
		var lfo := 0.82 + 0.18 * sin(TAU * 0.11 * t)          # slow breath
		var lfo2 := 0.75 + 0.25 * sin(TAU * 0.067 * t + 1.7)
		var s := sin(TAU * base * t) * 0.34 * lfo
		s += sin(TAU * fifth * t + 0.3) * 0.13 * lfo2
		s += sin(TAU * (base * 0.5) * t) * 0.16
		if depth > 0.25:
			# a second, flatter layer that only shows up deep: the room getting closer
			s += sin(TAU * base * 2.02 * t) * 0.05 * depth * lfo
		var r := randf_range(-1.0, 1.0)
		last = lerpf(last, r, smooth)
		s += last * (0.10 + 0.10 * depth)
		out[i] = s * 0.55
	var loop := _seamless(out, fade)
	var peak := 0.0
	for i in loop.size():
		peak = maxf(peak, absf(loop[i]))
	if peak > 0.9:
		var k := 0.9 / peak
		for i in loop.size():
			loop[i] *= k
	var w := _wav(loop)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = loop.size()
	_amb_cache[floor_idx] = w
	return w

func ambience(floor_idx: int) -> void:
	if muted:
		return
	if _amb_player == null:
		_amb_player = AudioStreamPlayer.new()
		_amb_player.bus = "Master"
		_amb_player.volume_db = -18.0
		add_child(_amb_player)
	var w: AudioStream = _bed(maxi(floor_idx, 1))
	if _amb_player.stream == w and _amb_player.playing:
		return
	# Mastered music tracks sit hotter than the synth bed; keep the mix sane.
	_amb_player.volume_db = -12.0 if w is AudioStreamOggVorbis or _dropped.size() > 0 and not (w is AudioStreamWAV) else -18.0
	_amb_player.stream = w
	_amb_player.play()
