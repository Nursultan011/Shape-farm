extends Node
## Регрессии найденных QA багов (теперь — проверки с ассертами).
##   godot --headless --path godot tests/edge_cases.tscn
## EDGE_SHOTS=/dir — скриншоты карты/уровня/попапов (без --headless, xvfb-run, --resolution WxH).
## Тест подменяет сохранения в user:// и восстанавливает их в конце.

var main: Node
var _backup: Dictionary = {}
var checks := 0
var failures: Array[String] = []


func check(cond: bool, msg: String) -> bool:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures.append(msg)
		printerr("  FAIL ", msg)
	return cond


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(cond: Callable, t: float = 15.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > t * 1000:
			return false
		await get_tree().process_frame
	return true


func _new_main() -> void:
	if main != null:
		main.queue_free()
		await _frames(2)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)


func _board() -> Board:
	return main.level_screen.board as Board


## Играем подсказками, пока логика не выиграна (или ходы не кончились).
func _play_until_won_logic(b: Board) -> bool:
	for i in 120:
		await _until(func() -> bool: return not b.busy or b._in_finale or b._game_over)
		if b._in_finale or b.logic.is_won():
			return true
		if b._game_over:
			return false
		var h := b.logic.find_hint()
		if h.size() == 2:
			b.request_swap(h[0], h[1])
		elif h.size() == 1:
			b.request_tap(h[0])
		await _frames(2)
	return false


func _paths() -> Array[String]:
	var base := Game.SAVE_PATH
	return [base, base + ".bak", base + ".tmp", Game.OLD_SAVE_PATH]


func _profile() -> void:
	# пройдены 1..9 по 3 звезды, бустеры открыты, туториалы просмотрены
	Game.reset()
	Game.migrated_old_save = true
	for n in range(1, 10):
		Game.level_stars[str(n)] = 3
	for id in Game.ALL_BOOSTERS:
		Game.boosters[id] = 5
	Game.grant_unlocks_for(9)
	Game.seen = {"started": true, "tut_swap": true}
	for t in ["rocket", "bomb", "rainbow", "propeller", "hay", "booster", "grass", "ice", "carrot"]:
		Game.seen["tut_" + t] = true


func _ready() -> void:
	Loc.force("ru")   # тесты ищут кнопки по русским подписям и не ждут окна выбора языка
	process_mode = Node.PROCESS_MODE_ALWAYS
	for p in _paths():
		if FileAccess.file_exists(p):
			_backup[p] = FileAccess.get_file_as_string(p)
	Engine.time_scale = 3.0
	_profile()
	var shots := OS.get_environment("EDGE_SHOTS")
	if shots != "":
		await _screens(shots)
	else:
		await _run()
	_finish()


func _screens(shots: String) -> void:
	await _new_main()
	await get_tree().create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png(shots + "/map.png")
	main.start_level(10, [])
	await get_tree().create_timer(3.0).timeout
	get_viewport().get_texture().get_image().save_png(shots + "/level.png")
	main.open_level_start(10)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(shots + "/start_popup.png")
	main.close_all_popups()
	main._on_level_failed({})
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(shots + "/lose_popup.png")


func _run() -> void:
	# --- 1. Финал «Урожай!»: пауза недоступна, выход не считается поражением ---
	print("[1] finale")
	await _new_main()
	Game.streak = 3
	main.start_level(11, [])
	var b := _board()
	b.anim_speed = 3.0
	var ok := await _play_until_won_logic(b)
	check(ok, "уровень 11 выигран логикой ботом")
	await _until(func() -> bool: return b._in_finale or main.top_popup() != null)
	var losses0 := Game.losses_on(11)
	check(not main.level_screen.can_pause(), "во время финала пауза недоступна")
	main._on_pause()
	await _frames(5)
	check(not (main.top_popup() is PausePopup), "попап паузы не открывается в финале")
	await _frames(3)
	check(main.level_screen.pause_button.disabled, "кнопка паузы выключена в финале")
	await _until(func() -> bool: return main.top_popup() is WinPopup, 45.0)
	var names := []
	for p in main.popup_root.get_children():
		names.append((p.get_script() as Script).get_global_name())
	check(main.top_popup() is WinPopup and main.popup_count() == 1, "в итоге одно окно победы %s (finished=%s game_over=%s lost=%s)" % [str(names), main.level_screen.finished, b._game_over, b.logic.is_lost()])
	check(Game.stars_of(11) > 0 and Game.losses_on(11) == losses0 and Game.streak == 4, "победа засчитана: звёзды, серия 3→4, без поражения (stars=%d streak=%d losses=%d)" % [Game.stars_of(11), Game.streak, Game.losses_on(11)])

	print("[1b] leave during finale")
	await _new_main()
	Game.streak = 3
	main.start_level(12, [])
	b = _board()
	b.anim_speed = 1.0
	await _play_until_won_logic(b)
	await _until(func() -> bool: return b._in_finale)
	losses0 = Game.losses_on(12)
	main._give_up()       # то, что вызвали бы «Карта»/«Заново»
	check(Game.losses_on(12) == losses0 and Game.streak == 3, "выход в финале выигранного уровня — не поражение")
	var le: Array = Bridge.sent_log.filter(func(m: Dictionary) -> bool: return m["type"] == "level_end" and int(m["level"]) == 12)
	check(le.is_empty() or bool(le[-1]["won"]), "Bridge не шлёт level_end won=false для выигранного уровня")

	print("[1c] real pause")
	await _new_main()
	main.start_level(13, [])
	b = _board()
	await _until(func() -> bool: return not b.busy)
	main._on_pause()
	await _frames(3)
	check(main.top_popup() is PausePopup and get_tree().paused, "пауза ставит дерево на паузу")
	var pp := main.top_popup() as PausePopup
	check(pp != null and pp.can_process(), "попап паузы обрабатывается во время паузы")
	check(not b.can_process(), "поле заморожено во время паузы")
	pp.close("resume")
	await _until(func() -> bool: return not get_tree().paused, 3.0)
	check(not get_tree().paused, "«Продолжить» снимает паузу")
	main._on_pause()
	await _frames(3)
	(main.top_popup() as PausePopup).map_pressed.emit()
	await _frames(3)
	check(not get_tree().paused and main.current == "map", "«На карту» из паузы снимает паузу")

	# --- 2. Выход с уровня, пока иконки целей летят -> нет утечки в fx_root ---
	print("[2] flyers")
	await _new_main()
	main.start_level(13, [])
	b = _board()
	b.anim_speed = 1.0
	Engine.time_scale = 1.0
	await _until(func() -> bool: return not b.busy)
	var got_flyer := false
	for i in 6:
		var h := b.logic.find_hint()
		if h.size() == 2:
			b.request_swap(h[0], h[1])
		got_flyer = await _until(func() -> bool: return main.level_screen._flyers > 0, 3.0)
		if got_flyer:
			break
		await _until(func() -> bool: return not b.busy)
	check(got_flyer, "иконки целей летят")
	main.show_map(13)
	await get_tree().create_timer(1.0).timeout
	var leaked := 0
	for ch in main.fx_root.get_children():
		if ch != main._toast_box:
			leaked += 1
	check(leaked == 0, "fx-слой чист после выхода с уровня (%d)" % leaked)
	Engine.time_scale = 3.0

	# --- 3. «Заново» не списывает пре-бустеры повторно ---
	print("[3] restart")
	await _new_main()
	Game.boosters["bomb"] = 5
	main.start_level(14, ["bomb"])
	check(Game.booster_count("bomb") == 4, "старт с бомбой списал 1")
	main._give_up()
	main.restart_level()
	await _frames(3)
	check(Game.booster_count("bomb") == 4, "рестарт не списывает пре-бустер снова")
	check(main.current == "level" and main.current_level == 14, "рестарт мгновенный")

	# --- 4. Порча сохранения ---
	print("[4] save robustness")
	main.queue_free()
	main = null
	await _frames(2)
	_write(Game.SAVE_PATH, JSON.stringify({"coins": 500, "level_stars": {"1": 3, "2": "2", "x": 3, "3": null}, "settings": {"sound": "on", "anim_speed": "fast"},
		"boosters": [1, 2], "daily": "x", "unlocked": {"hammer": 1}, "achievements": {"first_win": 7}}))
	Game._reset_state()
	Game.load_game()
	check(Game.coins == 500 and Game.total_stars() == 5, "кривые типы: coins=%d stars=%d (500/5)" % [Game.coins, Game.total_stars()])
	check(Game.setting("sound") == true and is_equal_approx(Game.anim_speed(), 1.0) and Game.is_booster_unlocked("hammer"), "настройки и флаги приведены к типам")
	# атомарное сохранение + .bak
	Game.coins = 777
	Game.save_game()
	Game.coins = 778
	Game.save_game()
	check(FileAccess.file_exists(Game.SAVE_PATH + ".bak") and not FileAccess.file_exists(Game.SAVE_PATH + ".tmp"), "есть .bak, нет .tmp")
	_write(Game.SAVE_PATH, "{\"coins\": 12")   # обрезанный файл
	Game._reset_state()
	Game.load_game()
	check(Game.coins == 777, "битый сейв → загружена резервная копия (coins=%d)" % Game.coins)
	var corrupt := 0
	var dir := DirAccess.open("user://")
	for fn in dir.get_files():
		if fn.begins_with(Game.SAVE_PATH.get_file() + ".corrupt"):
			corrupt += 1
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + fn))
	check(corrupt >= 1, "битый сейв сохранён в .corrupt перед перезаписью")
	for bad in ["", "[1,2]", "\u0000garbage", "null"]:
		_write(Game.SAVE_PATH, bad)
		Game._reset_state()
		Game.load_game()
	check(true, "мусорные сейвы загружаются без падений")
	Game.reset()
	for fn in DirAccess.open("user://").get_files():
		if fn.contains(".corrupt"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + fn))

	# --- 6. Туториалы не «съедают» свайп ---
	print("[6] tutorial timing")
	check(LevelScreen.TUTORIAL_IDLE >= 1.0, "следующая карточка — только после 1.5 с покоя")
	await _new_main()
	main.start_level(13, [])
	main.level_screen.show_tutorial("ice")
	var tut: TutorialOverlay = main.level_screen.tutorial
	# Проверяем сразу после появления (до любого кадра): раньше здесь ждали кадр, и если этот
	# кадр (первый после start_level) длился > 300 мс, таймер успевал сработать — ложный FAIL.
	check(tut.mouse_filter == Control.MOUSE_FILTER_IGNORE, "первые 300 мс оверлей пропускает ввод")
	await _frames(1)
	await get_tree().create_timer(0.4).timeout
	check(tut.mouse_filter == Control.MOUSE_FILTER_STOP, "потом оверлей модальный")


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _finish() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if main != null:
		main.queue_free()
	for p in _paths():
		if _backup.has(p):
			_write(p, String(_backup[p]))
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	await _frames(3)
	for fn in DirAccess.open("user://").get_files():
		if fn.contains(".corrupt"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + fn))
	print("checks: %d, failures: %d" % [checks, failures.size()])
	for f in failures:
		print("  FAILURE: ", f)
	print("EDGE OK" if failures.is_empty() else "EDGE FAILED")
	get_tree().quit(0 if failures.is_empty() else 1)
