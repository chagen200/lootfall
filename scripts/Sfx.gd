extends Node
const Boot := preload("res://scripts/Boot.gd")
## THE SOUND — every noise in this game is synthesised from math at boot.
## No sample packs, no licenses, nothing to ship: a dungeon is mostly noise and
## low tones anyway, which is exactly what an oscillator is good at.

const RATE := 22050
const VOICES := 14

# Runtime mute (host audio prefs). play() checks this, so no call sites change.
# Muting also silences music + the ambience bed; unmuting resumes what was wanted.
var _muted := false
var _last_bed_floor := 0
var muted: bool:
	set(v):
		_muted = v
		if _music_player != null:
			if v:
				_music_player.playing = false
				_sting_player.playing = false
			else:
				if _music_wanted != "":
					music(_music_wanted, _music_depth)
		if _amb_player != null:
			if v:
				_amb_player.playing = false
			elif _last_bed_floor > 0:
				ambience(_last_bed_floor)
	get:
		return _muted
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
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)
	_sting_player = AudioStreamPlayer.new()
	_sting_player.bus = "Master"
	add_child(_sting_player)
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

## Stagger a buffer by `gap` seconds inside a `total`-sample window — how
## fanfares and stings get their notes in sequence out of one mix.
static func _offset(a: PackedFloat32Array, gap: float, total: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(total)
	var d := int(gap * RATE)
	for i in a.size():
		if d + i < total:
			out[d + i] += a[i]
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
	_bank["dash"] = _wav(_gain(_echo(_mix([_noise(0.16, 0.01, 1.8, 0.45), _tone(240.0, 780.0, 0.16, 0.01, 1.5, "saw")]), 0.04, 0.14), 0.32))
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
	# Anything else sitting in the folder is a sound too: a new file is a new key,
	# and <name>_1..N become random variants that play("<name>") rotates through.
	var dir := DirAccess.open(SFX_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		var base := String(f)
		if base.ends_with(".import"):
			base = base.trim_suffix(".import")
		var ext := base.get_extension().to_lower()
		if ext != "wav" and ext != "ogg" and ext != "mp3":
			continue
		var stem := base.get_basename()
		if _bank.has(stem):
			continue
		var s = load(SFX_DIR + base)
		if s is AudioStream:
			_bank[stem] = s
			_dropped.append(stem)
	_build_variants()

var _variants: Dictionary = {}   # "swing" -> ["swing_1", "swing_2", ...]

func _build_variants() -> void:
	_variants.clear()
	for key in _bank.keys():
		var k := String(key)
		var us := k.rfind("_")
		if us <= 0:
			continue
		var tail := k.substr(us + 1)
		if not tail.is_valid_int():
			continue
		var stem := k.substr(0, us)
		if not _variants.has(stem):
			_variants[stem] = []
		_variants[stem].append(k)
	for stem in _variants.keys():
		_variants[stem].sort()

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
	## the stair down: a falling sweep with a stone rumble under it
	_bank["descend"] = _wav(_gain(_mix([_tone(320.0, 70.0, 0.55, 0.01, 2.4, "tri"), _noise(0.5, 0.05, 2.0, 0.92)]), 0.6))
	## the Gatekeeper wakes: a low detuned roar plus a sub drop
	_bank["boss_roar"] = _wav(_gain(_mix([_tone(90.0, 45.0, 0.9, 0.02, 1.6, "saw"), _tone(93.0, 46.5, 0.9, 0.02, 1.6, "saw"), _noise(0.35, 0.02, 2.5, 0.97)]), 0.65))
	## the waygate opens: a rising fifth with stone grinding under it
	_bank["gate"] = _wav(_gain(_mix([_tone(220.0, 330.0, 0.6, 0.02, 2.0, "sine"), _noise(0.45, 0.03, 2.2, 0.9)]), 0.55))
	## a purchase: a bright coin chime
	_bank["buy"] = _wav(_gain(_mix([_tone(1320.0, 1320.0, 0.16, 0.004, 3.0, "sine"), _tone(1760.0, 1760.0, 0.16, 0.004, 3.0, "sine")]), 0.4))
	## an achievement: a rising three-note fanfare
	var _fan := int(0.8 * RATE)
	_bank["achieve"] = _wav(_gain(_mix([
		_offset(_tone(660.0, 660.0, 0.35, 0.005, 2.2, "tri"), 0.0, _fan),
		_offset(_tone(880.0, 880.0, 0.35, 0.005, 2.2, "tri"), 0.12, _fan),
		_offset(_tone(1320.0, 1320.0, 0.5, 0.005, 2.0, "tri"), 0.24, _fan)]), 0.45))
	## menu navigation: a soft tick
	_bank["nav"] = _wav(_gain(_tone(880.0, 880.0, 0.045, 0.002, 4.0, "sine"), 0.3))
	## a portal opens: a rising shimmer
	_bank["portal"] = _wav(_gain(_mix([_tone(220.0, 880.0, 0.7, 0.02, 1.8, "sine"), _tone(330.0, 1320.0, 0.7, 0.02, 1.8, "sine")]), 0.4))
	## a pact sworn: a low oath drone with a fifth on top
	_bank["pact"] = _wav(_gain(_mix([_tone(110.0, 110.0, 0.9, 0.03, 1.5, "tri"), _tone(165.0, 165.0, 0.9, 0.03, 1.5, "tri"), _tone(220.0, 220.0, 0.9, 0.05, 1.5, "sine")]), 0.5))
	## the horde horn: a distant war horn before a wave
	_bank["horde"] = _wav(_gain(_mix([_tone(110.0, 147.0, 1.0, 0.08, 1.2, "saw"), _tone(220.0, 294.0, 1.0, 0.08, 1.2, "saw")]), 0.35))
	## the descent bell: the only thing on a floor that points at a stair you have not
	## found yet. Bronze, low, and it rings long enough to hear which way it came from.
	_bank["toll"] = _wav(_gain(_echo(_mix([
		_tone(174.0, 171.0, 1.5, 0.004, 1.15, "sin"),
		_tone(348.0, 342.0, 1.1, 0.004, 1.5, "sin"),
		_tone(521.0, 515.0, 0.7, 0.004, 1.9, "sin"),
		_noise(0.05, 0.002, 3.0, 0.7),
	]), 0.21, 0.34), 0.5))
	return _bank.keys()

## Fire a synth by name. Pitch wobble keeps repeated swings from machine-gunning
## into one flat tone.
func play(name: String, db := 0.0, pitch := 0.06, center := 1.0) -> void:
	if muted:
		return
	var key := name
	if _variants.has(name):
		var vs: Array = _variants[name]
		key = String(vs[randi() % vs.size()])
	elif not _bank.has(name):
		return
	if not _bank.has(key) or _pool.is_empty():
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _bank[key]
	p.volume_db = -6.0 + db
	p.pitch_scale = clampf(center + randf_range(-pitch, pitch), 0.5, 2.0)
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
	_last_bed_floor = maxi(floor_idx, 1)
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


# ---------------------------------------------------------------- music
## The music is synthesized the same way as the SFX - no tracks ship with the
## game. Every loop is built from oscillators and noise at first use, cached
## per tag, and crossfaded when the run changes rooms. The bed keeps the
## dungeon breathing; the tracks give the run a pulse: a title theme, a lobby
## hum, a floor groove that thickens as you descend, a boss hunt, and stings
## for victory and defeat.

const _BPM_TITLE := 96.0
const _BPM_LOBBY := 84.0
const _BPM_FLOOR := 112.0
const _BPM_BOSS := 138.0

var _music_player: AudioStreamPlayer
var _sting_player: AudioStreamPlayer
var _music_cache: Dictionary = {}
var _music_tag := ""
var _music_wanted := ""
var _music_depth := 1

## A sustained voice with a real ADSR - the difference between a note and a
## click. Every looping part ends on silence so the loop seam never ticks.
func _voice(freq: float, dur: float, kind: String, amp: float, att := 0.01, rel := 0.12) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var na := maxi(1, int(att * RATE))
	var nr := maxi(1, int(rel * RATE))
	var ph := 0.0
	for i in n:
		ph += freq / RATE
		var v := 0.0
		match kind:
			"square":
				v = 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
			"saw":
				v = 2.0 * fmod(ph, 1.0) - 1.0
			"tri":
				var t := fmod(ph, 1.0)
				v = 4.0 * absf(t - 0.5) - 1.0
			_:
				v = sin(TAU * ph)
		var e := 1.0
		if i < na:
			e = float(i) / float(na)
		elif i > n - nr:
			e = float(n - i) / float(nr)
		out[i] = v * e * amp
	return out

func _kick() -> PackedFloat32Array:
	var n := int(0.13 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += (130.0 * exp(-t * 14.0) + 42.0) / RATE
		out[i] = sin(TAU * ph) * exp(-t * 9.0)
	return out

func _snare() -> PackedFloat32Array:
	var n := int(0.12 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var nz := _noise(0.12, 0.02, 1.6, 0.35)
	for i in n:
		var t := float(i) / float(n)
		ph += (190.0 - 60.0 * t) / RATE
		out[i] = (sin(TAU * ph) * 0.4 + nz[i]) * exp(-t * 22.0)
	return out

func _hat() -> PackedFloat32Array:
	var n := int(0.05 * RATE)
	return _noise(0.05, 0.05, 6.0, 0.98)

## Sum a set of parts into one loopable track, normalized and seam-free.
func _track_wav(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var w := _wav(samples)
	if looping:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _trk_title() -> AudioStreamWAV:
	var step := 60.0 / _BPM_TITLE / 2.0
	var steps := 64
	var n := int(step * steps * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var chords: Array = [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
	var arp: Array = [0.0, 2.0, 1.0, 2.0, 0.0, 2.0, 1.0, 2.0, 0.0, 2.0, 1.0, 2.0, 0.0, 1.0, 2.0, 1.0]
	var kick := _kick()
	var snare := _snare()
	var hat := _hat()
	for s in steps:
		var chord: Array = chords[(s / 16) % 4]
		var t0 := int(s * step * RATE)
		if s % 2 == 0:
			var note := _voice(chord[0], step * 1.8, "tri", 0.5, 0.01, 0.1)
			for j in note.size():
				if t0 + j < n: out[t0 + j] += note[j]
		var mf: float = chord[int(arp[s % 16])] * (2.0 if s >= 32 else 1.0)
		var mnote := _voice(mf, step * 0.9, "sine", 0.22, 0.005, 0.06)
		for j in mnote.size():
			if t0 + j < n: out[t0 + j] += mnote[j]
		if s % 16 == 0:
			var pad := _mix([_voice(chord[0] * 0.5, step * 16.0, "sine", 0.16, 0.6, 0.8), _voice(chord[2] * 0.5, step * 16.0, "sine", 0.12, 0.6, 0.8)])
			for j in pad.size():
				if t0 + j < n: out[t0 + j] += pad[j]
		if s % 8 == 0:
			for j in kick.size():
				if t0 + j < n: out[t0 + j] += kick[j] * 0.8
		if s % 8 == 4:
			for j in snare.size():
				if t0 + j < n: out[t0 + j] += snare[j] * 0.5
		if s % 2 == 1:
			for j in hat.size():
				if t0 + j < n: out[t0 + j] += hat[j] * 0.18
	return _track_wav(out, true)

func _trk_lobby() -> AudioStreamWAV:
	var step := 60.0 / _BPM_LOBBY / 2.0
	var steps := 32
	var n := int(step * steps * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var chords: Array = [[146.83, 174.61, 220.0], [116.54, 146.83, 174.61], [174.61, 220.0, 261.63], [130.81, 164.81, 196.0]]
	for s in steps:
		var chord: Array = chords[(s / 8) % 4]
		var t0 := int(s * step * RATE)
		if s % 2 == 0:
			var note := _voice(chord[0] * 0.5, step * 1.9, "sine", 0.4, 0.02, 0.15)
			for j in note.size():
				if t0 + j < n: out[t0 + j] += note[j]
		if s % 8 in [0, 3, 6]:
			var mf: float = chord[s % 3]
			var mnote := _voice(mf, step * 2.2, "tri", 0.16, 0.02, 0.2)
			for j in mnote.size():
				if t0 + j < n: out[t0 + j] += mnote[j]
		if s % 8 == 0:
			var pad := _mix([_voice(chord[0], step * 8.0, "sine", 0.12, 1.2, 1.5), _voice(chord[2], step * 8.0, "sine", 0.09, 1.2, 1.5)])
			for j in pad.size():
				if t0 + j < n: out[t0 + j] += pad[j]
	return _track_wav(out, true)

func _trk_floor(depth: int) -> AudioStreamWAV:
	var step := 60.0 / _BPM_FLOOR / 2.0
	var steps := 32
	var n := int(step * steps * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var prog: Array
	match depth % 3:
		0: prog = [[220.0, 261.63, 329.63], [261.63, 329.63, 392.0], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
		1: prog = [[146.83, 174.61, 220.0], [116.54, 146.83, 174.61], [174.61, 220.0, 261.63], [146.83, 174.61, 220.0]]
		_: prog = [[164.81, 196.0, 246.94], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66], [164.81, 196.0, 246.94]]
	var kick := _kick()
	var snare := _snare()
	var hat := _hat()
	for s in steps:
		var chord: Array = prog[(s / 8) % 4]
		var t0 := int(s * step * RATE)
		if s % 2 == 0:
			var bf: float = chord[0] * 0.5 if s % 8 != 6 else chord[0] * 0.75
			var note := _voice(bf, step * 0.85, "square", 0.3 if depth >= 3 else 0.22, 0.006, 0.05)
			for j in note.size():
				if t0 + j < n: out[t0 + j] += note[j]
		if s % 4 == 0:
			for j in kick.size():
				if t0 + j < n: out[t0 + j] += kick[j] * 0.9
		if s % 8 == 4:
			for j in snare.size():
				if t0 + j < n: out[t0 + j] += snare[j] * 0.55
		if s % 2 == 1 or depth >= 7:
			for j in hat.size():
				if t0 + j < n: out[t0 + j] += hat[j] * (0.16 if depth >= 7 else 0.22)
		if depth >= 4:
			var af: float = [chord[0], chord[1], chord[2], chord[1]][s % 4] * (2.0 if depth >= 7 else 1.0)
			var anote := _voice(af, step * 0.5, "tri", 0.14, 0.004, 0.03)
			for j in anote.size():
				if t0 + j < n: out[t0 + j] += anote[j]
	return _track_wav(out, true)

func _trk_boss() -> AudioStreamWAV:
	var step := 60.0 / _BPM_BOSS / 2.0
	var steps := 64
	var n := int(step * steps * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var chords: Array = [[146.83, 174.61, 220.0], [155.56, 196.0, 233.08], [146.83, 174.61, 220.0], [130.81, 164.81, 196.0]]
	var kick := _kick()
	var snare := _snare()
	var hat := _hat()
	for s in steps:
		var chord: Array = chords[(s / 16) % 4]
		var t0 := int(s * step * RATE)
		var bnote := _voice(chord[0] * 0.5, step * 0.9, "square", 0.34, 0.005, 0.04)
		for j in bnote.size():
			if t0 + j < n: out[t0 + j] += bnote[j]
		if s % 2 == 0:
			for j in kick.size():
				if t0 + j < n: out[t0 + j] += kick[j] * 1.0
		for j in hat.size():
			if t0 + j < n: out[t0 + j] += hat[j] * 0.12
		if s % 8 == 4:
			for j in snare.size():
				if t0 + j < n: out[t0 + j] += snare[j] * 0.6
		var lf: float = [chord[0], chord[2], chord[1], chord[0] * 2.0][s % 4]
		var ln := _voice(lf, step * 0.8, "saw", 0.16, 0.008, 0.06)
		for j in ln.size():
			if t0 + j < n: out[t0 + j] += ln[j]
		if s % 16 == 0:
			var pad := _mix([_voice(chord[0] * 0.5, step * 16.0, "saw", 0.1, 0.4, 0.6), _voice(chord[2] * 0.5, step * 16.0, "saw", 0.08, 0.4, 0.6)])
			for j in pad.size():
				if t0 + j < n: out[t0 + j] += pad[j]
	return _track_wav(out, true)

func _trk_victory() -> AudioStreamWAV:
	var total := int(11.0 * RATE)
	var seq: Array = [261.63, 329.63, 392.0, 523.25, 349.23, 440.0, 523.25, 659.25, 392.0, 493.88, 587.33, 783.99]
	var parts: Array = []
	for i in seq.size():
		parts.append(_offset(_voice(seq[i], 0.42, "tri", 0.5, 0.006, 0.25), i * 0.32, total))
	var chord := _mix([_voice(523.25, 2.6, "sine", 0.34, 0.02, 1.4), _voice(659.25, 2.6, "sine", 0.28, 0.02, 1.4), _voice(783.99, 2.6, "sine", 0.24, 0.02, 1.4)])
	parts.append(_offset(chord, 4.1, total))
	parts.append(_offset(_voice(1046.5, 2.2, "sine", 0.3, 0.004, 1.8), 7.0, total))
	return _track_wav(_mix(parts), false)

func _trk_defeat() -> AudioStreamWAV:
	var total := int(7.5 * RATE)
	var seq: Array = [220.0, 174.61, 146.83, 110.0]
	var parts: Array = []
	for i in seq.size():
		parts.append(_offset(_voice(seq[i], 1.1, "tri", 0.45, 0.01, 0.6), i * 0.75, total))
	var drone := _mix([_voice(55.0, 3.4, "sine", 0.4, 0.3, 1.2), _voice(82.41, 3.4, "sine", 0.25, 0.3, 1.2)])
	parts.append(_offset(drone, 3.2, total))
	return _track_wav(_mix(parts), false)

func _music_track(key: String) -> AudioStream:
	if _music_cache.has(key):
		return _music_cache[key]
	var drop := _music_drop(key)
	if drop == null and key.begins_with("floor_"):
		# fewer real tracks than floors: cycle what's there instead of synth
		drop = _music_drop("floor")
	if drop != null:
		_music_cache[key] = drop
		return drop
	var stream: AudioStreamWAV
	if key == "title":
		stream = _trk_title()
	elif key == "lobby":
		stream = _trk_lobby()
	elif key == "boss":
		stream = _trk_boss()
	elif key == "victory":
		stream = _trk_victory()
	elif key == "defeat":
		stream = _trk_defeat()
	elif key.begins_with("floor_"):
		stream = _trk_floor(int(key.substr(6)))
	else:
		stream = _trk_floor(1)
	_music_cache[key] = stream
	return stream

## Start (or keep) a music track by tag. "floor" builds the groove for the
## given depth; "" fades everything out. Returns the built stream or null.
func music(tag: String, depth := 1) -> AudioStream:
	_music_wanted = tag
	_music_depth = depth
	if _music_player == null or _muted:
		return _music_cache.get(tag)
	if tag == "":
		_music_tag = ""
		if _music_player.playing:
			var tw := create_tween()
			tw.tween_property(_music_player, "volume_db", -40.0, 0.35)
			tw.tween_callback(func() -> void: _music_player.playing = false)
		return null
	var key := tag if tag != "floor" else "floor_%d" % clampi(depth, 1, 18)
	if _music_tag == key and _music_player.playing and _music_player.stream != null:
		return _music_cache.get(key)
	var stream := _music_track(key)
	_music_tag = key
	var tw := create_tween()
	tw.tween_property(_music_player, "volume_db", -14.0, 0.6)
	tw.tween_callback(func() -> void:
		_music_player.stream = stream
		_music_player.playing = true)
	return stream

## A one-shot fanfare over the music (victory / defeat stings).
func sting(which: String) -> AudioStream:
	if _sting_player == null or _muted:
		return null
	var stream := _music_track(which)
	_sting_player.stream = stream
	_sting_player.volume_db = -8.0
	_sting_player.playing = true
	return stream
