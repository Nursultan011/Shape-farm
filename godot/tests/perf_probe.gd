extends Node
## Профилировщик производительности. Запуск (с рендером):
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path godot --rendering-driver opengl3 --resolution 720x1280 tests/perf_probe.tscn
## Печатает: блокировку главного потока звуком (play() сразу после старта), готовность фонового
## синтеза, стоимость синтеза/логики, кадры по сценам (среднее/p95/макс мс, draw calls последнего
## кадра + среднее/максимум за замер, узлы), время создания попапов/экранов, save_game, память ArtCache.
## Переменные окружения:
##   PERF_BREAKDOWN=map,level,farm,popup — вклад поддеревьев в draw calls;
##   PERF_SKYTEST=1 — карта со скрытым небом (стоимость заливки шейдера неба);
##   PERF_KEYS=1 — список ключей ArtCache в конце.
## Сохранение игрока не трогает (бэкап/восстановление).

const SAVE := "user://shape_farm_m3.json"

var main: Node
var _frames: Array[float] = []
var _proc: Array[float] = []
var _last_us := 0
var _recording := false
var _spikes: Array[String] = []
var _label := ""
var _dcs: Array[int] = []
var _backup := ""


func _ready() -> void:
	Loc.force("ru")   # тесты ищут кнопки по русским подписям и не ждут окна выбора языка
	if FileAccess.file_exists(SAVE):
		_backup = FileAccess.get_file_as_string(SAVE)
	await get_tree().process_frame
	await _bench_sfx()
	_bench_logic()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _wait(1.0)
	if main.has_method("close_all_popups"):
		main.close_all_popups()
	main.show_map()
	await _wait(1.0)
	await _measure("map idle", 3.0)
	if OS.get_environment("PERF_SKYTEST") != "":
		main.sky.visible = false
		await _measure("map idle (sky hidden)", 2.0)
		main.sky.visible = true
	await _maybe_breakdown("map", main.map_screen)
	# скролл карты
	var ms: Node = main.map_screen
	_start("map scroll")
	for i in 120:
		if ms and ms.get("_vel") != null:
			ms.set("_vel", 2500.0 if (i / 30) % 2 == 0 else -2500.0)
		await get_tree().process_frame
	_stop()
	var t_lv := Time.get_ticks_usec()
	main.start_level(16, [], false)
	print("TIME start_level(16) %.1f ms" % ((Time.get_ticks_usec() - t_lv) / 1000.0))
	await _wait(2.0)
	if main.has_method("close_all_popups"):
		main.close_all_popups()
	var ls: Node = main.level_screen
	if ls and ls.get("tutorial") != null and is_instance_valid(ls.tutorial):
		ls.tutorial.dismiss()
	await _wait(0.5)
	await _measure("level idle", 3.0)
	await _maybe_breakdown("level", main.level_screen)
	var board: Board = ls.board
	_start("level play (10 moves)")
	for m in 10:
		if board._game_over:
			break
		var h: Array[Vector2i] = board.logic.find_hint()
		if h.size() == 2:
			board.request_swap(h[0], h[1])
		elif h.size() == 1:
			board.request_tap(h[0])
		var t0 := Time.get_ticks_msec()
		while (board.busy) and Time.get_ticks_msec() - t0 < 15000:
			await get_tree().process_frame
		await get_tree().process_frame
	_stop()
	# специальный: бустер-ракеты/бомбы
	main.start_level(10, ["rainbow", "bomb", "rocket"], false)
	await _wait(2.5)
	main.close_all_popups()
	board = main.level_screen.board
	_start("bonus level play (8 moves)")
	for m in 8:
		if board._game_over:
			break
		var h2: Array[Vector2i] = board.logic.find_hint()
		if h2.size() == 2:
			board.request_swap(h2[0], h2[1])
		elif h2.size() == 1:
			board.request_tap(h2[0])
		var t1 := Time.get_ticks_msec()
		while board.busy and Time.get_ticks_msec() - t1 < 15000:
			await get_tree().process_frame
		await get_tree().process_frame
	_stop()
	# попапы поверх уровня
	await _popup("popup win", func() -> GamePopup: return main.show_popup(WinPopup.new({"stars": 3, "score": 5000, "coins": 120, "first": true, "streak": 2})))
	await _popup("popup lose", func() -> GamePopup: return main.show_popup(LosePopup.new({"c0": 5, "hay": 3}, 1)))
	await _popup("popup pause", func() -> GamePopup: return main.show_popup(PausePopup.new(10)))
	main.close_all_popups()
	var t_map := Time.get_ticks_usec()
	main.show_map()
	print("TIME show_map %.1f ms" % ((Time.get_ticks_usec() - t_map) / 1000.0))
	await _wait(0.5)
	await _popup("popup level start", func() -> GamePopup:
		main._show_start_popup(Game.current_level())
		return main.top_popup())
	await _popup("popup daily", func() -> GamePopup: return main.open_daily())
	await _popup("popup chests", func() -> GamePopup:
		main.open_chests()
		return main.top_popup())
	await _popup("popup achievements", func() -> GamePopup:
		main.open_achievements()
		return main.top_popup())
	await _popup("popup settings", func() -> GamePopup: return main.open_settings())
	var t_farm := Time.get_ticks_usec()
	main.open_farm()
	print("TIME open_farm %.1f ms" % ((Time.get_ticks_usec() - t_farm) / 1000.0))
	await _wait(0.5)
	await _measure("farm idle", 2.0)
	await _maybe_breakdown("farm", main.farm_screen)
	var ts := Time.get_ticks_usec()
	Game.save_game()
	print("TIME Game.save_game %.1f ms" % ((Time.get_ticks_usec() - ts) / 1000.0))
	var ac: Node = get_node_or_null("/root/ArtCache")
	if ac != null and ac.has_method("memory_bytes"):
		print("ARTCACHE live viewports %d, ~%.1f MB; UI ImageTexture copies %d, ~%.1f MB (density %.1f)" % [ac.call("count"), ac.call("memory_bytes") / 1048576.0, Baked.final_count(), Baked.final_bytes() / 1048576.0, float(ac.get("density"))])
		if OS.get_environment("PERF_KEYS") != "":
			print(ac.get("_cache").keys())
	_restore()
	print("PERF DONE")
	get_tree().quit(0)


## PERF_BREAKDOWN=map,level,farm — вклад поддеревьев в draw calls (скрываем узел, меряем разницу).
func _maybe_breakdown(tag: String, root: Node) -> void:
	if not OS.get_environment("PERF_BREAKDOWN").split(",").has(tag) or root == null:
		return
	print("BREAKDOWN ", tag)
	await _breakdown(root, 0)


func _dc() -> int:
	for i in 3:
		await get_tree().process_frame
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _breakdown(n: Node, depth: int) -> void:
	for ch in n.get_children():
		if not is_instance_valid(ch) or not (ch is CanvasItem) or not (ch as CanvasItem).visible:
			continue
		var base := await _dc()
		if not is_instance_valid(ch):
			continue
		(ch as CanvasItem).visible = false
		var without := await _dc()
		if not is_instance_valid(ch):
			continue
		(ch as CanvasItem).visible = true
		var d := base - without
		if d >= 8:
			print("  %s%s [%s] %d" % ["  ".repeat(depth), ch.name, ch.get_class() if ch.get_script() == null else str(ch.get_script().get_global_name()), d])
			if depth < 4 and ch.get_child_count() > 0 and d >= 25:
				await _breakdown(ch, depth + 1)


func _popup(label: String, make: Callable) -> void:
	main.close_all_popups()
	await _wait(0.3)
	var t := Time.get_ticks_usec()
	var p: Variant = make.call()
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	_start(label)
	await _wait(1.2)
	_stop()
	print("TIME %s create %.1f ms" % [label, ms])
	await _maybe_breakdown("popup", main.popup_root)
	main.close_all_popups()


func _restore() -> void:
	if _backup != "":
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(_backup)


func _bench_sfx() -> void:
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	var names := ["swap", "bad_swap", "pop", "special_create", "rocket", "bomb", "rainbow", "propeller", "land", "hay_hit", "ice_hit", "grass", "carrot", "goal", "finale_tick", "shuffle", "win", "lose", "click", "coin", "star"]
	# 1) главный поток: play() сразу после старта (раньше — синтез на месте, фризы)
	var worst := 0
	var total := 0
	for n in names:
		var t := Time.get_ticks_usec()
		sfx.play(n)
		var d := Time.get_ticks_usec() - t
		total += d
		worst = maxi(worst, d)
	print("SFX main-thread play() x%d right after start: total %.2f ms, worst %.2f ms, skipped (not ready yet) %s" % [names.size(), total / 1000.0, worst / 1000.0, str(sfx.get("skipped_not_ready"))])
	# 2) фоновая готовность
	var t0 := Time.get_ticks_msec()
	if sfx.has_method("all_ready"):
		while not sfx.call("all_ready") and Time.get_ticks_msec() - t0 < 20000:
			await get_tree().process_frame
		print("SFX background: all ready %.0f ms after start; stats %s" % [float(sfx.get("stats")["done_ms"]), str(sfx.get("stats"))])
	# 3) стоимость синтеза (теперь в фоне) — для сравнения с прежней
	var st := 0
	var wst := 0
	var wn := ""
	for n in names:
		var key: String = sfx.call("_resolve", n)
		var t := Time.get_ticks_usec()
		var s2: Object = load("res://scripts/audio/sfx.gd").Synth.new(1)
		s2.call("render", key)
		var d := Time.get_ticks_usec() - t
		st += d
		if d > wst:
			wst = d
			wn = key
	print("SFX synth cost (now off main thread) total %.1f ms, worst %s %.1f ms" % [st / 1000.0, wn, wst / 1000.0])
	var t2 := Time.get_ticks_usec()
	sfx.call("_make_music")
	print("SFX music synth cost (off main thread) %.1f ms" % ((Time.get_ticks_usec() - t2) / 1000.0))


func _bench_logic() -> void:
	for n in [5, 16, 30, 45]:
		var lv := Levels.get_level(n)
		var t := Time.get_ticks_usec()
		var lg := MatchLogic.new(lv, 1)
		var init_ms := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		var h := lg.find_hint()
		var hint_ms := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		var moves := 0
		for i in 10:
			var hh := lg.find_hint()
			if hh.size() == 2:
				lg.try_swap(hh[0], hh[1])
			elif hh.size() == 1:
				lg.activate(hh[0])
			moves += 1
		var ten := (Time.get_ticks_usec() - t) / 1000.0
		print("LOGIC L%d init %.1f ms, find_hint %.1f ms, 10x(hint+move) %.1f ms" % [n, init_ms, hint_ms, ten])
	var t3 := Time.get_ticks_usec()
	for n in range(1, Levels.count() + 1):
		Levels.get_level(n)
	print("LEVELS get_level x%d %.1f ms" % [Levels.count(), (Time.get_ticks_usec() - t3) / 1000.0])


func _start(label: String) -> void:
	_label = label
	_frames.clear()
	_proc.clear()
	_spikes.clear()
	_dcs.clear()
	_last_us = Time.get_ticks_usec()
	_recording = true


func _stop() -> void:
	_recording = false
	if _frames.is_empty():
		return
	var s := _frames.duplicate()
	s.sort()
	var avg := 0.0
	for f in s:
		avg += f
	avg /= s.size()
	var p95: float = s[int(s.size() * 0.95)]
	var pavg := 0.0
	for p in _proc:
		pavg += p
	pavg /= maxf(1, _proc.size())
	var dmax := 0
	var dsum := 0
	for d in _dcs:
		dmax = maxi(dmax, d)
		dsum += d
	var davg := float(dsum) / maxf(1, _dcs.size())
	print("FRAME %-26s n=%4d avg %6.2f ms  p95 %6.2f  max %7.2f  | process avg %5.2f ms | draw calls %d (avg %.0f, max %d) | nodes %d | objects %d | spikes>50ms: %s" % [
		_label, s.size(), avg, p95, s[-1], pavg,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), davg, dmax,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		str(_spikes.slice(0, 6))])


func _measure(label: String, sec: float) -> void:
	_start(label)
	await _wait(sec)
	_stop()


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame


func _process(_d: float) -> void:
	if not _recording:
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last_us) / 1000.0
	_last_us = now
	_frames.append(ms)
	_proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_dcs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if ms > 50.0:
		_spikes.append("%.0f" % ms)
