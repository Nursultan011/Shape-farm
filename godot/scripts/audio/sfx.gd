extends Node
## Autoload «Sfx»: процедурный синтезатор звуков (без аудиофайлов).
## play(name, pitch) — для UI и сигнала Board.sfx(name, pitch). Учитывает настройки Game.
##
## Производительность (раньше каждый первый play() синтезировал звук в главном потоке → фризы
## до 110 мс, музыка ~370 мс):
##  * Все звуки синтезируются в фоне (WorkerThreadPool) сразу после старта, по приоритету:
##    частые игровые звуки → UI → редкие → музыка последней.
##  * play() никогда не блокирует: если звук ещё не готов — тихо пропускаем.
##  * Готовые PCM-данные кэшируются в user://sfx_cache/ (с версией) — следующие запуски
##    загружают их с диска за миллисекунды (тоже в фоне).
##  * Синтез ускорен: без вызовов функций на каждый сэмпл, огибающая — умножением,
##    упаковка в 16 бит — парами сэмплов через PackedInt32Array.
## В headless (dummy-аудио) всё работает так же, просто без вывода (музыка не синтезируется).

const RATE := 22050
const MUSIC_RATE := 16000
const POOL_SIZE := 12
## Поднять при любом изменении синтеза — кэш на диске станет недействительным.
const SYNTH_VERSION := 2
const CACHE_DIR := "user://sfx_cache"
const CACHE_MAGIC := 0x31584653   # "SFX1"

## Порядок фонового синтеза: сначала то, что звучит в первые секунды игры.
const PRIORITY := ["click", "popup", "pop", "swap", "land", "bad", "create", "rocket", "boom",
	"sparkle", "star", "coin", "whoosh", "rainbow", "propeller", "big_boom", "hay", "ice", "grass",
	"carrot", "praise", "hammer", "win", "lose", "unlock", "chest", "music_loop"]

var _cache: Dictionary = {}          ## key -> AudioStreamWAV (только главный поток)
var _ready_pcm: Dictionary = {}      ## key -> PackedByteArray (пишет фоновый поток, под _mutex)
var _mutex := Mutex.new()
var _task_id := -1
var _quit := false
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _last_play: Dictionary = {}
var played_log: Array[String] = []   # для тестов
var skipped_not_ready := 0           # сколько play() пропущено, т.к. звук ещё не готов
var stats := {"synth_ms": 0.0, "disk_ms": 0.0, "from_disk": 0, "synthesized": 0, "done_ms": -1.0}
var _start_ms := 0
var _headless := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
	Game.settings_changed.connect(_apply_settings)
	set_process(false)
	_start_ms = Time.get_ticks_msec()
	_task_id = WorkerThreadPool.add_task(_worker, false, "Sfx synth")
	if not _headless:
		_apply_settings()


func _exit_tree() -> void:
	_quit = true
	if _task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1


## Все звуки готовы (фоновая работа завершена).
func all_ready() -> bool:
	return float(stats["done_ms"]) >= 0.0


func is_ready(key: String) -> bool:
	if _cache.has(key):
		return true
	_mutex.lock()
	var r := _ready_pcm.has(key)
	_mutex.unlock()
	return r


func _apply_settings() -> void:
	var want := bool(Game.setting("music")) and not _headless
	if want and not _music.playing:
		var s := _get_ready("music_loop")
		if s == null:
			set_process(true)   # дождёмся фонового синтеза
			return
		_music.stream = s
		_music.play()
	elif not want and _music.playing:
		_music.stop()


func _process(_d: float) -> void:
	if not bool(Game.setting("music")) or _headless:
		set_process(false)
		return
	if is_ready("music_loop"):
		set_process(false)
		_apply_settings()


## Проиграть звук. pitch — множитель высоты (каскады повышают тон). Никогда не блокирует.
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
	var stream := _get_ready(key)
	if stream == null:
		skipped_not_ready += 1
		return
	_last_play[key] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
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


## Готовый поток или null (без блокировки).
func _get_ready(key: String) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	_mutex.lock()
	var pcm: Variant = _ready_pcm.get(key)
	_mutex.unlock()
	if pcm == null:
		return null
	var w := _wrap(key, pcm)
	_cache[key] = w
	return w


## Синхронный доступ (тесты/профилировщик): готовый поток или синтез прямо сейчас.
func _stream(key: String) -> AudioStreamWAV:
	var w := _get_ready(key)
	if w != null:
		return w
	var pcm := Synth.new(key.hash()).render(key)
	_mutex.lock()
	_ready_pcm[key] = pcm
	_mutex.unlock()
	return _get_ready(key)


## Профилировщик: синтез без кэшей (мс работы, которая теперь идёт в фоне).
func _make_music() -> AudioStreamWAV:
	return _wrap("music_loop", Synth.new(1).render("music_loop"))


func _wrap(key: String, pcm: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = false
	w.mix_rate = MUSIC_RATE if key == "music_loop" else RATE
	w.data = pcm
	if key == "music_loop":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = pcm.size() / 2
	return w


# ---------------------------------------------------------------------
# Фоновый поток: диск-кэш → синтез → запись в кэш
# ---------------------------------------------------------------------

func _worker() -> void:
	var dir_ok := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR)) == OK
	for key in PRIORITY:
		if _quit:
			return
		if key == "music_loop" and _headless:
			continue
		_mutex.lock()
		var have := _ready_pcm.has(key)
		_mutex.unlock()
		if have:
			continue
		var t := Time.get_ticks_usec()
		var pcm := _load_cached(key)
		if pcm.is_empty():
			pcm = Synth.new(key.hash()).render(key)
			stats["synth_ms"] = float(stats["synth_ms"]) + (Time.get_ticks_usec() - t) / 1000.0
			stats["synthesized"] = int(stats["synthesized"]) + 1
			if dir_ok and not _quit:
				_save_cached(key, pcm)
		else:
			stats["disk_ms"] = float(stats["disk_ms"]) + (Time.get_ticks_usec() - t) / 1000.0
			stats["from_disk"] = int(stats["from_disk"]) + 1
		_mutex.lock()
		if not _ready_pcm.has(key):
			_ready_pcm[key] = pcm
		_mutex.unlock()
	stats["done_ms"] = float(Time.get_ticks_msec() - _start_ms)


func _cache_path(key: String) -> String:
	return "%s/%s.pcm" % [CACHE_DIR, key]


func _load_cached(key: String) -> PackedByteArray:
	var path := _cache_path(key)
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 16:
		return PackedByteArray()
	var magic := f.get_32()
	var ver := f.get_32()
	var rate := f.get_32()
	var n := f.get_32()
	var want_rate := MUSIC_RATE if key == "music_loop" else RATE
	if magic != CACHE_MAGIC or ver != SYNTH_VERSION or rate != want_rate or n <= 0 or f.get_length() != 16 + n:
		return PackedByteArray()
	var data := f.get_buffer(n)
	return data if data.size() == n else PackedByteArray()


func _save_cached(key: String, pcm: PackedByteArray) -> void:
	var path := _cache_path(key)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_32(CACHE_MAGIC)
	f.store_32(SYNTH_VERSION)
	f.store_32(MUSIC_RATE if key == "music_loop" else RATE)
	f.store_32(pcm.size())
	f.store_buffer(pcm)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


# ---------------------------------------------------------------------
# Синтез (потокобезопасный: своё состояние у каждого экземпляра, сцену не трогает)
# ---------------------------------------------------------------------

class Synth extends RefCounted:
	const R := 22050
	var rng := RandomNumberGenerator.new()

	func _init(seed_value: int) -> void:
		rng.seed = seed_value

	## 16-битные PCM-данные звука key.
	func render(key: String) -> PackedByteArray:
		if key == "music_loop":
			return to_pcm(music())
		return to_pcm(synth(key))

	func synth(key: String) -> PackedFloat32Array:
		var buf := PackedFloat32Array()
		match key:
			"pop":
				buf = tone_sweep(620.0, 340.0, 0.09, 0.9, "sine", 0.004)
				mix(buf, noise(0.02, 0.25), 0)
			"swap":
				buf = noise_sweep(0.13, 0.35, 1500.0, 4000.0)
			"bad":
				buf = tone_sweep(220.0, 180.0, 0.09, 0.7, "triangle", 0.005)
				mix(buf, tone_sweep(200.0, 150.0, 0.11, 0.7, "triangle", 0.005), int(0.11 * R))
			"land":
				buf = tone_sweep(180.0, 120.0, 0.05, 0.5, "sine", 0.002)
			"whoosh":
				buf = noise_sweep(0.28, 0.5, 600.0, 5000.0)
			"rocket":
				buf = noise_sweep(0.32, 0.45, 800.0, 6000.0)
				mix(buf, tone_sweep(300.0, 1200.0, 0.3, 0.35, "square", 0.01), 0)
			"boom":
				buf = tone_sweep(110.0, 38.0, 0.45, 1.0, "sine", 0.003)
				mix(buf, noise_lp(0.4, 0.8, 0.12), 0)
			"big_boom":
				buf = tone_sweep(90.0, 28.0, 0.8, 1.0, "sine", 0.004)
				mix(buf, noise_lp(0.75, 0.9, 0.08), 0)
				mix(buf, tone_sweep(160.0, 60.0, 0.4, 0.4, "triangle", 0.004), int(0.05 * R))
			"rainbow":
				var notes := [1046.5, 1318.5, 1568.0, 2093.0, 2637.0, 3136.0]
				buf.resize(int(0.75 * R))
				for i in notes.size():
					mix(buf, tone(notes[i], 0.35, 0.35, "sine", 0.003, 6.0), int(i * 0.06 * R))
			"propeller":
				buf = tone(140.0, 0.35, 0.35, "square", 0.01, 3.0)
				tremolo(buf, 28.0)
				mix(buf, noise_sweep(0.35, 0.2, 2000.0, 3000.0), 0)
			"hay":
				buf = noise_lp(0.14, 0.7, 0.25)
				mix(buf, tone_sweep(260.0, 200.0, 0.08, 0.3, "triangle", 0.002), 0)
			"ice":
				buf = tone(2400.0, 0.12, 0.35, "sine", 0.001, 18.0)
				mix(buf, tone(3100.0, 0.1, 0.25, "sine", 0.001, 20.0), int(0.03 * R))
				mix(buf, noise(0.06, 0.35), 0)
			"grass":
				buf = tone_sweep(500.0, 700.0, 0.1, 0.45, "triangle", 0.003)
			"carrot":
				buf = tone_sweep(400.0, 900.0, 0.12, 0.55, "triangle", 0.003)
				mix(buf, tone(1200.0, 0.15, 0.4, "sine", 0.002, 10.0), int(0.1 * R))
			"create":
				buf = tone_sweep(500.0, 1500.0, 0.18, 0.5, "triangle", 0.004)
				mix(buf, tone(1760.0, 0.2, 0.3, "sine", 0.002, 9.0), int(0.15 * R))
			"praise":
				buf.resize(int(0.5 * R))
				for f in [523.25, 659.25, 783.99, 1046.5]:
					mix(buf, tone(f, 0.45, 0.22, "triangle", 0.005, 5.0), 0)
			"hammer":
				buf = noise_lp(0.1, 0.8, 0.35)
				mix(buf, tone_sweep(900.0, 500.0, 0.08, 0.5, "square", 0.001), 0)
			"click":
				buf = tone_sweep(1300.0, 900.0, 0.035, 0.5, "sine", 0.001)
			"coin":
				buf = tone(987.77, 0.08, 0.5, "square", 0.002, 4.0)
				mix(buf, tone(1318.5, 0.3, 0.45, "square", 0.002, 7.0), int(0.07 * R))
				lowpass(buf, 0.35)
			"star":
				buf = tone(1568.0, 0.45, 0.45, "sine", 0.002, 6.0)
				mix(buf, tone(2349.3, 0.4, 0.25, "sine", 0.002, 7.0), int(0.04 * R))
				mix(buf, tone(3136.0, 0.3, 0.15, "sine", 0.002, 8.0), int(0.08 * R))
			"sparkle":
				buf.resize(int(0.5 * R))
				var arp := [2093.0, 2637.0, 3136.0, 4186.0]
				for i in arp.size():
					mix(buf, tone(arp[i], 0.18, 0.3, "sine", 0.001, 14.0), int(i * 0.05 * R))
			"win":
				buf.resize(int(1.6 * R))
				var mel := [523.25, 659.25, 783.99, 1046.5, 1318.5]
				for i in mel.size():
					mix(buf, tone(mel[i], 0.3, 0.38, "triangle", 0.004, 5.0), int(i * 0.1 * R))
				for f in [523.25, 659.25, 783.99, 1046.5]:
					mix(buf, tone(f, 0.9, 0.2, "triangle", 0.01, 2.5), int(0.55 * R))
				mix(buf, tone(2093.0, 0.6, 0.12, "sine", 0.002, 4.0), int(0.6 * R))
			"lose":
				buf.resize(int(1.3 * R))
				var sad := [392.0, 349.23, 311.13, 261.63]
				for i in sad.size():
					var dur := 0.5 if i == sad.size() - 1 else 0.26
					mix(buf, tone(sad[i], dur, 0.4, "triangle", 0.01, 3.0, 5.0), int(i * 0.24 * R))
			"chest":
				buf = tone_sweep(160.0, 320.0, 0.25, 0.4, "square", 0.02)
				lowpass(buf, 0.2)
				# прежняя версия подмешивала уже квантованный в 16 бит «sparkle» — повторяем
				var sp := quantize(synth("sparkle"))
				mix(buf, sp, int(0.22 * R))
			"unlock":
				buf.resize(int(0.7 * R))
				var up := [659.25, 880.0, 1318.5]
				for i in up.size():
					mix(buf, tone(up[i], 0.3, 0.4, "triangle", 0.003, 5.0), int(i * 0.09 * R))
			"popup":
				buf = tone_sweep(400.0, 800.0, 0.12, 0.35, "sine", 0.004)
			_:
				buf = tone(440.0, 0.1, 0.4, "sine", 0.002, 8.0)
		return buf

	# --- генераторы (огибающая как раньше: атака × exp(-t·decay) × хвост 10 мс) ---

	## Огибающая для n сэмплов, умноженная на amp (одна на звук, без вызовов на сэмпл).
	static func envelope(n: int, attack: float, decay_rate: float, amp: float) -> PackedFloat32Array:
		var e := PackedFloat32Array()
		e.resize(n)
		var att_n := maxf(attack, 0.0001) * R
		var tail_n := 0.01 * R
		var dec := exp(-decay_rate / R)
		var d := amp
		for i in n:
			var a := minf(float(i) / att_n, 1.0)
			var tail := minf(float(n - i) / tail_n, 1.0)
			e[i] = a * d * tail
			d *= dec
		return e

	## Осциллятор по накопленной фазе (в оборотах) — заполняет out[i] *= osc(phase[i]).
	static func apply_osc(out: PackedFloat32Array, phase: PackedFloat32Array, kind: String) -> void:
		var n := out.size()
		match kind:
			"square":
				for i in n:
					out[i] *= 0.6 if fposmod(phase[i], 1.0) < 0.5 else -0.6
			"triangle":
				for i in n:
					out[i] *= 4.0 * absf(fposmod(phase[i], 1.0) - 0.5) - 1.0
			"saw":
				for i in n:
					out[i] *= 2.0 * fposmod(phase[i], 1.0) - 1.0
			_:
				for i in n:
					out[i] *= sin(TAU * phase[i])

	func tone(freq: float, dur: float, amp: float, kind: String, attack: float, decay_rate: float, vibrato: float = 0.0) -> PackedFloat32Array:
		var n := int(dur * R)
		var out := envelope(n, attack, decay_rate, amp)
		var phase := PackedFloat32Array()
		phase.resize(n)
		var ph := 0.0
		var step := freq / R
		if vibrato > 0.0:
			var w := TAU * vibrato / R
			for i in n:
				ph += step * (1.0 + 0.012 * sin(w * i))
				phase[i] = ph
		else:
			for i in n:
				ph += step
				phase[i] = ph
		apply_osc(out, phase, kind)
		return out

	func tone_sweep(f0: float, f1: float, dur: float, amp: float, kind: String, attack: float) -> PackedFloat32Array:
		var n := int(dur * R)
		var out := envelope(n, attack, 3.0 / dur, amp)
		var phase := PackedFloat32Array()
		phase.resize(n)
		var ph := 0.0
		var k_step := 1.0 / n
		var df := (f1 - f0) / R
		var f_r := f0 / R
		for i in n:
			ph += f_r + df * (i * k_step)
			phase[i] = ph
		apply_osc(out, phase, kind)
		return out

	func noise(dur: float, amp: float) -> PackedFloat32Array:
		var n := int(dur * R)
		var out := envelope(n, 0.001, 4.0 / dur, amp)
		for i in n:
			out[i] *= rng.randf_range(-1.0, 1.0)
		return out

	## Шум через однополюсный ФНЧ (alpha 0..1, меньше — глуше).
	func noise_lp(dur: float, amp: float, alpha: float) -> PackedFloat32Array:
		var n := int(dur * R)
		var out := envelope(n, 0.002, 4.0 / dur, amp * 2.5)
		var y := 0.0
		for i in n:
			y += alpha * (rng.randf_range(-1.0, 1.0) - y)
			out[i] *= y
		return out

	## «Вжух»: шум с движущимся полосовым фильтром и колоколообразной огибающей.
	func noise_sweep(dur: float, amp: float, f0: float, f1: float) -> PackedFloat32Array:
		var n := int(dur * R)
		var out := PackedFloat32Array()
		out.resize(n)
		var low := 0.0
		var band := 0.0
		var inv_n := 1.0 / n
		for i in n:
			var k := i * inv_n
			var f := 2.0 * sin(PI * (f0 + (f1 - f0) * k) / R)
			low += f * band
			var high := rng.randf_range(-1.0, 1.0) - low - 0.5 * band
			band += f * high
			out[i] = band * amp * sin(PI * k)
		return out

	static func tremolo(buf: PackedFloat32Array, hz: float) -> void:
		var w := TAU * hz / R
		for i in buf.size():
			buf[i] *= 0.6 + 0.4 * sin(w * i)

	static func lowpass(buf: PackedFloat32Array, alpha: float) -> void:
		var y := 0.0
		for i in buf.size():
			y += alpha * (buf[i] - y)
			buf[i] = y

	static func mix(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int) -> void:
		var need := offset + src.size()
		if need > dst.size():
			dst.resize(need)
		for i in src.size():
			dst[offset + i] += src[i]

	static func quantize(buf: PackedFloat32Array) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize(buf.size())
		for i in buf.size():
			out[i] = int(clampf(buf[i], -1.0, 1.0) * 32000.0) / 32000.0
		return out

	## Float → 16-бит PCM (little-endian): по два сэмпла на int32.
	static func to_pcm(buf: PackedFloat32Array) -> PackedByteArray:
		var n := buf.size()
		var pairs := PackedInt32Array()
		pairs.resize((n + 1) / 2)
		var j := 0
		var i := 0
		while i + 1 < n:
			var a := int(clampf(buf[i], -1.0, 1.0) * 32000.0)
			var b := int(clampf(buf[i + 1], -1.0, 1.0) * 32000.0)
			pairs[j] = (a & 0xFFFF) | (b << 16)
			j += 1
			i += 2
		if i < n:
			pairs[j] = int(clampf(buf[i], -1.0, 1.0) * 32000.0) & 0xFFFF
		var bytes := pairs.to_byte_array()
		bytes.resize(n * 2)
		return bytes

	## Лёгкая «фермерская» фоновая мелодия: пентатоника щипками поверх мягкого пэда, зациклена.
	func music() -> PackedFloat32Array:
		var r := 16000
		var bpm := 96.0
		var beat := 60.0 / bpm
		var bars := 8
		var total := int(bars * 4 * beat * r)
		var buf := PackedFloat32Array()
		buf.resize(total)
		var chords := [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
		var melody := [0, 2, 4, 2, 5, 4, 2, 0, 1, 2, 4, 5, 4, 2, 1, -1,
			0, 2, 4, 7, 5, 4, 2, 4, 2, 1, 0, 1, 2, -1, 0, -1]
		var scale := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5]
		# Пэд
		var fade := 0.3 * r
		for bar in bars:
			var ch: Array = chords[bar % chords.size()]
			var start := int(bar * 4 * beat * r)
			var ln := int(4 * beat * r)
			var cnt := mini(ln, total - start)
			for f in ch:
				var w := TAU * float(f) * 0.5 / r
				for i in cnt:
					var e := minf(1.0, i / fade) * minf(1.0, (ln - i) / fade)
					var ph := w * (i + 1)
					buf[start + i] += (sin(ph) * 0.05 + sin(ph * 2.0) * 0.015) * e
		# Мелодия щипками (восьмые)
		var step := beat
		var dec := exp(-6.0 / r)
		var att := 0.004 * r
		for k in melody.size():
			var note: int = melody[k]
			if note < 0:
				continue
			var f: float = scale[note]
			var start := int(k * step * r)
			var ln := mini(int(0.5 * r), total - start)
			var w := TAU * f / r
			var d := 0.09
			for i in ln:
				var ph := w * (i + 1)
				buf[start + i] += (sin(ph) + 0.3 * sin(ph * 2.0)) * d * minf(1.0, i / att)
				d *= dec
		return buf
