extends Node
## Autoload «Sfx»: процедурный синтезатор звуков (без аудиофайлов).
## Каждый звук генерируется в AudioStreamWAV при первом использовании и кэшируется.
## play(name, pitch) — для UI и сигнала Board.sfx(name, pitch). Учитывает настройки Game.
## В headless (dummy-аудио) всё работает так же, просто без вывода.

const RATE := 22050
const POOL_SIZE := 12

var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _last_play: Dictionary = {}
var played_log: Array[String] = []   # для тестов


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 4242
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
	Game.settings_changed.connect(_apply_settings)
	# Музыку синтезируем после первого кадра, чтобы не тормозить старт.
	if DisplayServer.get_name() != "headless":
		get_tree().create_timer(0.6).timeout.connect(_apply_settings)


func _apply_settings() -> void:
	var want := bool(Game.setting("music")) and DisplayServer.get_name() != "headless"
	if want and not _music.playing:
		_music.stream = _stream("music_loop")
		_music.play()
	elif not want and _music.playing:
		_music.stop()


## Проиграть звук. pitch — множитель высоты (каскады повышают тон).
func play(sound_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	played_log.append(sound_name)
	if played_log.size() > 64:
		played_log.pop_front()
	if not bool(Game.setting("sound")):
		return
	var key := _resolve(sound_name)
	# Не даём одному звуку звучать чаще, чем раз в 25 мс (каскады дают десятки событий).
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -1000)) < 25:
		return
	_last_play[key] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _stream(key)
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db + float(_VOLUME.get(key, 0.0))
	p.play()


## Для сигнала Board.sfx(name, pitch).
func on_board_sfx(sound_name: String, pitch: float) -> void:
	play(sound_name, pitch)


const _VOLUME := {"click": -4.0, "pop": -3.0, "swap": -6.0, "land": -10.0, "boom": 0.0, "big_boom": 1.0, "music_loop": 0.0}

const _ALIASES := {
	"match": "pop", "clear": "pop", "piece": "pop", "collect": "pop",
	"invalid": "bad", "bad_swap": "bad", "fail_swap": "bad", "no": "bad",
	"fall": "land", "bounce": "land",
	"rocket_h": "rocket", "rocket_v": "rocket", "line": "rocket", "cross": "rocket",
	"bomb": "boom", "explosion": "boom", "explode": "boom", "big_bomb": "big_boom", "mega": "big_boom",
	"light": "rainbow", "rainbow_ball": "rainbow",
	"seeker": "propeller", "fly": "whoosh",
	"special_created": "create", "created": "create", "special": "create",
	"cascade": "praise", "combo": "praise",
	"booster": "hammer", "rake": "whoosh", "pitchfork": "whoosh", "shuffle": "whoosh",
	"button": "click", "tap": "click",
	"coins": "coin", "reward": "coin",
	"victory": "win", "level_won": "win", "fail": "lose", "level_failed": "lose",
	"finale": "rocket", "hint": "click", "goal": "sparkle",
	"appear": "popup", "select": "click", "finale_tick": "coin", "special_create": "create",
	"hay_hit": "hay", "ice_hit": "ice",
}

const _KNOWN := ["pop", "swap", "bad", "land", "whoosh", "rocket", "boom", "big_boom", "rainbow",
	"propeller", "hay", "ice", "grass", "carrot", "create", "praise", "hammer", "click", "coin",
	"star", "sparkle", "win", "lose", "chest", "unlock", "popup", "music_loop"]


func _resolve(sound_name: String) -> String:
	if _KNOWN.has(sound_name):
		return sound_name
	if _ALIASES.has(sound_name):
		return String(_ALIASES[sound_name])
	if sound_name.contains("bomb") or sound_name.contains("boom"):
		return "boom"
	if sound_name.contains("rocket"):
		return "rocket"
	if sound_name.contains("rainbow"):
		return "rainbow"
	if sound_name.contains("hay"):
		return "hay"
	if sound_name.contains("ice"):
		return "ice"
	return "pop"


func _stream(key: String) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	var s := _synth(key)
	_cache[key] = s
	return s


# ---------------------------------------------------------------------
# Синтез
# ---------------------------------------------------------------------

func _synth(key: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	match key:
		"pop":
			buf = _tone_sweep(620.0, 340.0, 0.09, 0.9, "sine", 0.004)
			_mix(buf, _noise(0.02, 0.25, 0.0), 0)
		"swap":
			buf = _noise_sweep(0.13, 0.35, 1500.0, 4000.0)
		"bad":
			buf = _tone_sweep(220.0, 180.0, 0.09, 0.7, "triangle", 0.005)
			_mix(buf, _tone_sweep(200.0, 150.0, 0.11, 0.7, "triangle", 0.005), int(0.11 * RATE))
		"land":
			buf = _tone_sweep(180.0, 120.0, 0.05, 0.5, "sine", 0.002)
		"whoosh":
			buf = _noise_sweep(0.28, 0.5, 600.0, 5000.0)
		"rocket":
			buf = _noise_sweep(0.32, 0.45, 800.0, 6000.0)
			_mix(buf, _tone_sweep(300.0, 1200.0, 0.3, 0.35, "square", 0.01), 0)
		"boom":
			buf = _tone_sweep(110.0, 38.0, 0.45, 1.0, "sine", 0.003)
			_mix(buf, _noise_lp(0.4, 0.8, 0.12), 0)
		"big_boom":
			buf = _tone_sweep(90.0, 28.0, 0.8, 1.0, "sine", 0.004)
			_mix(buf, _noise_lp(0.75, 0.9, 0.08), 0)
			_mix(buf, _tone_sweep(160.0, 60.0, 0.4, 0.4, "triangle", 0.004), int(0.05 * RATE))
		"rainbow":
			var notes := [1046.5, 1318.5, 1568.0, 2093.0, 2637.0, 3136.0]
			buf = PackedFloat32Array()
			buf.resize(int(0.75 * RATE))
			for i in notes.size():
				_mix(buf, _tone(notes[i], 0.35, 0.35, "sine", 0.003, 6.0), int(i * 0.06 * RATE))
		"propeller":
			buf = _tone(140.0, 0.35, 0.35, "square", 0.01, 3.0)
			_tremolo(buf, 28.0)
			_mix(buf, _noise_sweep(0.35, 0.2, 2000.0, 3000.0), 0)
		"hay":
			buf = _noise_lp(0.14, 0.7, 0.25)
			_mix(buf, _tone_sweep(260.0, 200.0, 0.08, 0.3, "triangle", 0.002), 0)
		"ice":
			buf = _tone(2400.0, 0.12, 0.35, "sine", 0.001, 18.0)
			_mix(buf, _tone(3100.0, 0.1, 0.25, "sine", 0.001, 20.0), int(0.03 * RATE))
			_mix(buf, _noise(0.06, 0.35, 0.0), 0)
		"grass":
			buf = _tone_sweep(500.0, 700.0, 0.1, 0.45, "triangle", 0.003)
		"carrot":
			buf = _tone_sweep(400.0, 900.0, 0.12, 0.55, "triangle", 0.003)
			_mix(buf, _tone(1200.0, 0.15, 0.4, "sine", 0.002, 10.0), int(0.1 * RATE))
		"create":
			buf = _tone_sweep(500.0, 1500.0, 0.18, 0.5, "triangle", 0.004)
			_mix(buf, _tone(1760.0, 0.2, 0.3, "sine", 0.002, 9.0), int(0.15 * RATE))
		"praise":
			buf = PackedFloat32Array()
			buf.resize(int(0.5 * RATE))
			for f in [523.25, 659.25, 783.99, 1046.5]:
				_mix(buf, _tone(f, 0.45, 0.22, "triangle", 0.005, 5.0), 0)
		"hammer":
			buf = _noise_lp(0.1, 0.8, 0.35)
			_mix(buf, _tone_sweep(900.0, 500.0, 0.08, 0.5, "square", 0.001), 0)
		"click":
			buf = _tone_sweep(1300.0, 900.0, 0.035, 0.5, "sine", 0.001)
		"coin":
			buf = _tone(987.77, 0.08, 0.5, "square", 0.002, 4.0)
			_mix(buf, _tone(1318.5, 0.3, 0.45, "square", 0.002, 7.0), int(0.07 * RATE))
			_lowpass(buf, 0.35)
		"star":
			buf = _tone(1568.0, 0.45, 0.45, "sine", 0.002, 6.0)
			_mix(buf, _tone(2349.3, 0.4, 0.25, "sine", 0.002, 7.0), int(0.04 * RATE))
			_mix(buf, _tone(3136.0, 0.3, 0.15, "sine", 0.002, 8.0), int(0.08 * RATE))
		"sparkle":
			buf = PackedFloat32Array()
			buf.resize(int(0.5 * RATE))
			var arp := [2093.0, 2637.0, 3136.0, 4186.0]
			for i in arp.size():
				_mix(buf, _tone(arp[i], 0.18, 0.3, "sine", 0.001, 14.0), int(i * 0.05 * RATE))
		"win":
			buf = PackedFloat32Array()
			buf.resize(int(1.6 * RATE))
			var mel := [523.25, 659.25, 783.99, 1046.5, 1318.5]
			for i in mel.size():
				_mix(buf, _tone(mel[i], 0.3, 0.38, "triangle", 0.004, 5.0), int(i * 0.1 * RATE))
			for f in [523.25, 659.25, 783.99, 1046.5]:
				_mix(buf, _tone(f, 0.9, 0.2, "triangle", 0.01, 2.5), int(0.55 * RATE))
			_mix(buf, _tone(2093.0, 0.6, 0.12, "sine", 0.002, 4.0), int(0.6 * RATE))
		"lose":
			buf = PackedFloat32Array()
			buf.resize(int(1.3 * RATE))
			var sad := [392.0, 349.23, 311.13, 261.63]
			for i in sad.size():
				var dur := 0.5 if i == sad.size() - 1 else 0.26
				_mix(buf, _tone(sad[i], dur, 0.4, "triangle", 0.01, 3.0, 5.0), int(i * 0.24 * RATE))
		"chest":
			buf = _tone_sweep(160.0, 320.0, 0.25, 0.4, "square", 0.02)
			_lowpass(buf, 0.2)
			var sp := _stream("sparkle").data
			_mix(buf, _from_bytes(sp), int(0.22 * RATE))
		"unlock":
			buf = PackedFloat32Array()
			buf.resize(int(0.7 * RATE))
			var up := [659.25, 880.0, 1318.5]
			for i in up.size():
				_mix(buf, _tone(up[i], 0.3, 0.4, "triangle", 0.003, 5.0), int(i * 0.09 * RATE))
		"popup":
			buf = _tone_sweep(400.0, 800.0, 0.12, 0.35, "sine", 0.004)
		"music_loop":
			return _make_music()
		_:
			buf = _tone(440.0, 0.1, 0.4, "sine", 0.002, 8.0)
	return _to_wav(buf)


func _env(i: int, n: int, attack: float, decay_rate: float) -> float:
	var t := float(i) / RATE
	var a := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
	var tail := clampf(float(n - i) / (0.01 * RATE), 0.0, 1.0)
	return a * exp(-t * decay_rate) * tail


func _osc(kind: String, phase: float) -> float:
	var p := fposmod(phase, 1.0)
	match kind:
		"square":
			return 0.6 if p < 0.5 else -0.6
		"triangle":
			return 4.0 * absf(p - 0.5) - 1.0
		"saw":
			return 2.0 * p - 1.0
	return sin(TAU * p)


func _tone(freq: float, dur: float, amp: float, kind: String, attack: float, decay_rate: float, vibrato: float = 0.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var f := freq
		if vibrato > 0.0:
			f *= 1.0 + 0.012 * sin(TAU * vibrato * float(i) / RATE)
		phase += f / RATE
		out[i] = _osc(kind, phase) * amp * _env(i, n, attack, decay_rate)
	return out


func _tone_sweep(f0: float, f1: float, dur: float, amp: float, kind: String, attack: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += lerpf(f0, f1, k) / RATE
		out[i] = _osc(kind, phase) * amp * _env(i, n, attack, 3.0 / dur)
	return out


func _noise(dur: float, amp: float, _unused: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = _rng.randf_range(-1.0, 1.0) * amp * _env(i, n, 0.001, 4.0 / dur)
	return out


## Шум через однополюсный ФНЧ (alpha 0..1, меньше — глуше).
func _noise_lp(dur: float, amp: float, alpha: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		y += alpha * (_rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * amp * 2.5 * _env(i, n, 0.002, 4.0 / dur)
	return out


## «Вжух»: шум с движущимся полосовым фильтром и колоколообразной огибающей.
func _noise_sweep(dur: float, amp: float, f0: float, f1: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	for i in n:
		var k := float(i) / n
		var fc := lerpf(f0, f1, k)
		var f := 2.0 * sin(PI * fc / RATE)
		var x := _rng.randf_range(-1.0, 1.0)
		low += f * band
		var high := x - low - 0.5 * band
		band += f * high
		out[i] = band * amp * sin(PI * k)
	return out


func _tremolo(buf: PackedFloat32Array, hz: float) -> void:
	for i in buf.size():
		buf[i] *= 0.6 + 0.4 * sin(TAU * hz * float(i) / RATE)


func _lowpass(buf: PackedFloat32Array, alpha: float) -> void:
	var y := 0.0
	for i in buf.size():
		y += alpha * (buf[i] - y)
		buf[i] = y


func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int) -> void:
	var need := offset + src.size()
	if need > dst.size():
		dst.resize(need)
	for i in src.size():
		dst[offset + i] += src[i]


func _to_wav(buf: PackedFloat32Array, rate: int = RATE) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


func _from_bytes(bytes: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bytes.size() / 2)
	for i in out.size():
		out[i] = bytes.decode_s16(i * 2) / 32000.0
	return out


## Лёгкая «фермерская» фоновая мелодия: пентатоника щипками поверх мягкого пэда, зациклена.
func _make_music() -> AudioStreamWAV:
	var rate := 16000
	var bpm := 96.0
	var beat := 60.0 / bpm
	var bars := 8
	var total := int(bars * 4 * beat * rate)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var chords := [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
	var melody := [0, 2, 4, 2, 5, 4, 2, 0, 1, 2, 4, 5, 4, 2, 1, -1,
		0, 2, 4, 7, 5, 4, 2, 4, 2, 1, 0, 1, 2, -1, 0, -1]
	var scale := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5]
	var r := rate
	# Пэд
	for bar in bars:
		var ch: Array = chords[bar % chords.size()]
		var start := int(bar * 4 * beat * r)
		var ln := int(4 * beat * r)
		for f in ch:
			var ph := 0.0
			for i in ln:
				ph += float(f) * 0.5 / r
				var e := minf(1.0, float(i) / (0.3 * r)) * minf(1.0, float(ln - i) / (0.3 * r))
				var idx := start + i
				if idx < total:
					buf[idx] += sin(TAU * ph) * 0.05 * e + sin(TAU * ph * 2.0) * 0.015 * e
	# Мелодия щипками (восьмые)
	var step := beat
	for k in melody.size():
		var note: int = melody[k]
		if note < 0:
			continue
		var f: float = scale[note]
		var start := int(k * step * r)
		var ln := int(0.5 * r)
		var ph := 0.0
		for i in ln:
			var idx := start + i
			if idx >= total:
				break
			ph += f / r
			var t := float(i) / r
			buf[idx] += (sin(TAU * ph) + 0.3 * sin(TAU * ph * 2.0)) * 0.09 * exp(-t * 6.0) * minf(1.0, t / 0.004)
	var w := _to_wav(buf, rate)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	return w
