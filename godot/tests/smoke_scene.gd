extends Node
## Smoke-тест всей игры (сцена, чтобы работали автозагрузки Game/Bridge/Sfx):
##   godot --headless --path godot tests/smoke_scene.tscn
## Проверяет: миграцию старого сохранения, первый запуск (уровень 1 сразу), ходы через Board,
## победу → звёзды/монеты/открытие следующего уровня, поражение → «+5 ходов» и мягкий сброс серии,
## ежедневную награду, сундук, настройки, ферму, достижения, Bridge, сохранение/загрузку.
## Режим скриншотов: SHAPE_FARM_SCREENSHOT_DIR=/path (без --headless, через xvfb-run) —
## сохраняет PNG карты, окна старта, уровня, победы, поражения, фермы и др.
## Тест временно подменяет сохранения в user:// и восстанавливает их в конце.

var failures := 0
var checks := 0
var main: Node
var shot_dir := ""
var _backup: Dictionary = {}


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		printerr("  FAIL ", msg)


func _ready() -> void:
	Loc.force("ru")   # тесты ищут кнопки по русским подписям и не ждут окна выбора языка
	shot_dir = OS.get_environment("SHAPE_FARM_SCREENSHOT_DIR")
	if shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
	print("Shape Farm smoke test", " (screenshots -> " + shot_dir + ")" if shot_dir != "" else "")
	_backup_saves()
	await _run()
	_restore_saves()
	if main != null:
		main.queue_free()
	await _frames(30)
	print("Итого: %d проверок, %d ошибок" % [checks, failures])
	if failures == 0:
		print("SMOKE OK")
	get_tree().quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_until(cond: Callable, timeout_s: float = 10.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > int(timeout_s * 1000.0):
			return false
		await get_tree().process_frame
	return true


func _shot(name_id: String, settle_frames: int = 12) -> void:
	if shot_dir == "":
		return
	await _frames(settle_frames)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := shot_dir.path_join(name_id + ".png")
		img.save_png(path)
		print("  shot ", path)


func _backup_saves() -> void:
	for p in [Game.SAVE_PATH, Game.SAVE_PATH + ".bak", Game.SAVE_PATH + ".tmp", Game.OLD_SAVE_PATH]:
		if FileAccess.file_exists(p):
			_backup[p] = FileAccess.get_file_as_string(p)


func _restore_saves() -> void:
	for p in [Game.SAVE_PATH, Game.SAVE_PATH + ".bak", Game.SAVE_PATH + ".tmp", Game.OLD_SAVE_PATH]:
		if _backup.has(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_string(String(_backup[p]))
			f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _board() -> Node:
	if main.level_screen == null:
		return null
	return main.level_screen.board


func _play_one_move(board: Node) -> bool:
	var ok := await _wait_until(func() -> bool: return not bool(board.get("busy")), 15.0)
	if not ok:
		return false
	var lg: Variant = board.get("logic")
	var hint: Array = lg.call("find_hint")
	if hint.size() >= 2:
		return bool(board.call("request_swap", hint[0], hint[1]))
	elif hint.size() == 1:
		board.call("request_tap", hint[0])
		return true
	return false


func _press(b: BaseButton) -> void:
	b.pressed.emit()


# ---------------------------------------------------------------------
# сценарий
# ---------------------------------------------------------------------

func _run() -> void:
	# --- экономика: чистые функции ---
	print("[economy]")
	check(Game.coin_reward("normal", 3, true) == 125, "награда normal 3★ = 125")
	check(Game.coin_reward("hard", 1, true) == 150, "hard ×2")
	check(Game.coin_reward("super_hard", 2, true) == 300, "super_hard ×3")
	check(Game.coin_reward("normal", 1, false) < Game.coin_reward("normal", 1, true), "повтор даёт меньше")
	check(Game.streak_after_loss(3) == 2 and Game.streak_after_loss(7) == 2 and Game.streak_after_loss(0) == 0, "мягкий сброс серии: минус ступень")
	check(Game.streak_gifts(2) == ["rocket", "bomb"], "серия 2 → ракета + бомба")
	check(Game.extra_moves_cost(0) == 0 and Game.extra_moves_cost(1) == 300 and Game.extra_moves_cost(2) == 600, "+5 ходов: бесплатно, 300, 600")
	check(Game.chest_rewards("level", 3) == Game.chest_rewards("level", 3), "сундук детерминирован")

	# --- синтезатор ---
	print("[sfx]")
	var t_play := Time.get_ticks_usec()
	for sname in ["win", "big_boom", "chest", "lose"]:
		Sfx.play(sname)
	check(Time.get_ticks_usec() - t_play < 20000, "play() не блокирует главный поток (синтез в фоне)")
	var bg_ok := await _wait_until(func() -> bool: return Sfx.all_ready(), 30.0)
	check(bg_ok and Sfx.is_ready("pop") and Sfx.is_ready("win"), "фоновый синтез/загрузка звуков завершены")
	check(FileAccess.file_exists("user://sfx_cache/pop.pcm"), "PCM-кэш звуков записан в user://")
	var synth_ok := true
	for sname in Sfx._KNOWN:
		var st: AudioStreamWAV = Sfx._stream(sname)
		if st == null or st.data.size() < 100:
			synth_ok = false
	check(synth_ok, "все %d звуков синтезируются" % Sfx._KNOWN.size())
	Sfx.on_board_sfx("special_create", 1.2)
	Sfx.play("unknown_sound_name")
	check(Sfx.played_log.has("special_create"), "Board.sfx маршрутизируется в Sfx")

	# --- миграция старого сохранения ---
	print("[migration]")
	Game.reset()
	Game.migrated_old_save = false
	_write(Game.OLD_SAVE_PATH, JSON.stringify({"coins": 777, "levels": {"value": 3}}))
	var gift := Game.migrate_old_save()
	check(gift == 777 and Game.welcome_gift == 777, "монеты старой фермы → подарок 777")
	check(Game.migrate_old_save() == 0, "миграция однократна")
	var before := Game.coins
	Game.claim_welcome_gift()
	check(Game.coins == before + 777 and Game.welcome_gift == 0, "подарок зачислен")
	Game.migrated_old_save = false
	_write(Game.OLD_SAVE_PATH, JSON.stringify({"coins": 123456}))
	check(Game.migrate_old_save() == Game.WELCOME_GIFT_CAP, "подарок ограничен %d" % Game.WELCOME_GIFT_CAP)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.OLD_SAVE_PATH))

	# --- первый запуск ---
	print("[first launch]")
	Game.reset()
	check(Game.is_fresh(), "профиль свежий после сброса")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	check(main.current == "level" and main.current_level == 1, "первый запуск: сразу уровень 1")
	var board := _board()
	check(board != null and board.get("logic") != null, "Board создан, логика есть")
	if board == null:
		return
	board.set("seed_value", 7)
	check(Bridge.sent_log.any(func(m: Dictionary) -> bool: return m["type"] == "level_start" and int(m["level"]) == 1), "Bridge: level_start")
	# туториал появляется по времени (0.9 с + 0.3 с покоя), а не по числу кадров: в headless
	# кадры бывают очень быстрыми — ждём по времени, с запасом
	await _wait_until(func() -> bool: return main.level_screen.tutorial != null and is_instance_valid(main.level_screen.tutorial), 8.0)
	var tut: Variant = main.level_screen.tutorial
	check(tut != null and is_instance_valid(tut), "туториал swap показан на уровне 1")
	await _shot("03_level_tutorial", 5)

	# --- несколько ходов ---
	print("[moves]")
	board.set("anim_speed", 6.0)
	var coins_before := Game.coins
	var lg: Variant = board.get("logic")
	var moves0 := int(lg.get("moves_left"))
	var made := 0
	for i in 3:
		if main.level_screen.finished:
			break
		if await _play_one_move(board):
			made += 1
	await _wait_until(func() -> bool: return not bool(board.get("busy")) or main.level_screen.finished, 15.0)
	check(made >= 1, "сыграно ходов: %d" % made)
	check(int(lg.get("moves_left")) < moves0, "ходы уменьшились (%d → %d)" % [moves0, int(lg.get("moves_left"))])
	check(main.level_screen.moves_made >= 1, "экран уровня считает ходы")
	check(main.level_screen.moves_label.text == str(int(lg.get("moves_left"))), "счётчик ходов на панели совпадает")
	await _frames(20)
	if main.level_screen.tutorial != null and is_instance_valid(main.level_screen.tutorial):
		main.level_screen.tutorial.dismiss()
	await _shot("04_level", 20)

	# --- победа ---
	print("[win]")
	if not (main.top_popup() is WinPopup) and not main.level_screen.finished:
		var gl: Dictionary = lg.get("goals_left")
		for k in gl.keys():
			gl[k] = 0
		await _play_one_move(board)
	var won := await _wait_until(func() -> bool: return main.top_popup() is WinPopup, 25.0)
	check(won, "окно победы показано")
	check(Game.stars_of(1) >= 1, "звёзды за уровень 1 сохранены (%d)" % Game.stars_of(1))
	check(Game.coins > coins_before, "монеты начислены (+%d)" % (Game.coins - coins_before))
	check(Game.streak == 1, "серия побед = 1")
	check(Bridge.sent_log.any(func(m: Dictionary) -> bool: return m["type"] == "level_end" and bool(m["won"])), "Bridge: level_end won")
	check(Game.is_unlocked(2) and Game.current_level() == 2, "уровень 2 открыт")
	check(Game.achievement_status("first_win") == "done", "достижение «Первый урожай»")
	await _shot("05_win", 70)
	var wp: WinPopup = main.top_popup()
	if wp != null:
		_press(wp.next_button)
	await _frames(30)
	check(main.current == "map" and main.map_screen != null, "после «Далее» — карта")
	check(main.map_screen != null and main.map_screen.marker.position == main.map_screen.content.level_pos(2), "маркер на уровне 2")
	var opened := await _wait_until(func() -> bool: return main.top_popup() is LevelStartPopup, 4.0)
	check(opened, "окно старта следующего уровня открылось само")
	await _shot("06_level_start", 30)
	main.close_all_popups()
	await _frames(3)

	# --- поражение и +5 ходов ---
	print("[lose]")
	Game.streak = 3
	main.start_level(2, [], true)
	await _frames(5)
	board = _board()
	board.set("anim_speed", 6.0)
	lg = board.get("logic")
	await _wait_until(func() -> bool: return not bool(board.get("busy")), 15.0)
	lg.set("moves_left", 1)
	var gl2: Dictionary = lg.get("goals_left")
	for k in gl2.keys():
		gl2[k] = 999
	await _play_one_move(board)
	var lost := await _wait_until(func() -> bool: return main.top_popup() is LosePopup, 20.0)
	check(lost, "окно поражения показано")
	await _shot("07_lose", 30)
	var lp: LosePopup = main.top_popup()
	if lp != null:
		_press(lp.extra_button)
	await _frames(20)
	check(int(lg.get("moves_left")) == Game.EXTRA_MOVES, "+5 ходов бесплатно (ходов: %d)" % int(lg.get("moves_left")))
	check(main.level_screen.extra_bought == 1, "докупка учтена (следующая — 300 монет)")
	main._give_up()
	check(Game.streak == 2, "серия после поражения 3 → 2 (мягкий сброс)")
	check(Game.losses_on(2) == 1, "поражение на уровне учтено")
	Game.level_losses["2"] = 3
	check(Game.farmer_help_available(2), "после 3 поражений доступна помощь фермера")
	var prep := Game.prepare_level(2, [], true)
	check(int(prep["extra_moves"]) == Game.FARMER_HELP_MOVES, "помощь фермера: +3 хода")
	check((prep["pre_boosters"] as Array) == ["rocket", "bomb"], "серия 2 → подарки на поле")

	# --- карта ---
	print("[map]")
	main.show_map(2)
	await _frames(10)
	check(main.current == "map", "карта")
	check(main.map_screen.content.level_at(main.map_screen.content.level_pos(2)) == 2, "попадание по кружку уровня")
	var ms: MapScreen = main.map_screen
	var covered := true
	for y in range(int(ms.scroll_y), int(ms.scroll_y + ms.size.y), 64):
		var ci := int(y / MapContent.CHUNK_H)
		var ch: Control = ms.content.get_node_or_null("Chunk%d" % ci)
		if ch == null or not ch.visible:
			covered = false
	check(covered, "видимая область карты покрыта кусками")
	var far := 0
	for c in ms.content.get_children():
		if c is MapContent.Chunk and c.visible and absf((c as Control).position.y - ms.scroll_y) > ms.size.y * 3.0:
			far += 1
	check(far == 0, "дальние куски карты скрыты (не рисуются)")
	main.map_screen.level_pressed.emit(5)
	await _frames(3)
	check(not (main.top_popup() is LevelStartPopup), "закрытый уровень не открывается")

	# --- ежедневная награда ---
	print("[daily]")
	var c0 := Game.coins
	var dp: DailyPopup = main.open_daily()
	dp.today_override = "2026-11-27"
	await _frames(25)
	dp._refresh()
	await _shot("08_daily", 10)
	_press(dp.claim_button)
	check(Game.coins == c0 + 100, "день 1: +100 монет")
	check(not Game.can_claim_daily("2026-11-27"), "второй раз в тот же день нельзя")
	var h0 := Game.booster_count("hammer")
	Game.claim_daily("2026-11-30")
	check(Game.booster_count("hammer") == h0 + 1, "пропуск дней без штрафа: день 2 — молоток")
	main.close_all_popups()

	# --- сундук ---
	print("[chest]")
	for n in range(1, 11):
		Game.level_stars[str(n)] = 3
	Game._changed()
	check(Game.chests_available_count("level") == 1, "сундук за 10 уровней готов")
	check(Game.chests_available_count("star") == 1, "звёздный сундук за 30 звёзд готов")
	var c1 := Game.coins
	main.open_chest("level")
	await _shot("09_chest", 110)
	check(Game.coins > c1, "сундук дал монеты (+%d)" % (Game.coins - c1))
	check(Game.chests_available_count("level") == 0, "сундук уровней открыт")
	main.close_all_popups()

	# --- настройки ---
	print("[settings]")
	var sp: SettingsPopup = main.open_settings()
	await _frames(5)
	var tb := sp.find_child("Toggle_sound", true, false) as ChunkyButton
	check(tb != null, "кнопка звука есть")
	if tb != null:
		_press(tb)
		check(Game.setting("sound") == false, "звук выключен")
		Sfx.play("pop")
		_press(tb)
		check(Game.setting("sound") == true, "звук включён")
	sp._set_speed(2.0)
	check(is_equal_approx(Game.anim_speed(), 2.0), "скорость анимаций x2")
	await _shot("10_settings", 20)
	_press(sp.find_child("PrivacyButton", true, false) as BaseButton)
	check(Bridge.sent_log.back() == {"url": SettingsPopup.PRIVACY_URL, "type": "open_url"}, "политика конфиденциальности открывается")
	sp._set_speed(1.0)
	main.close_all_popups()

	# --- ферма ---
	print("[farm]")
	var avail := Game.stars_available()
	check(Game.upgrade_building(0), "Амбар построен за звёзды")
	check(Game.building_stage(0) == 1 and Game.stars_available() == avail - Game.building_cost(0, 0), "звёзды списаны")
	Game.upgrade_building(0)
	Game.upgrade_building(1)
	main.open_farm()
	await _frames(5)
	check(main.current == "farm", "экран фермы")
	await _shot("11_farm", 20)
	var fs: FarmScreen = main.farm_screen
	main.open_building(1)
	await _frames(3)
	var bp := main.top_popup() as BuildingPopup
	check(bp != null and bp.upgrade_button != null, "окно постройки с кнопкой улучшения")
	Game.level_stars["900"] = 30
	var st1 := Game.building_stage(1)
	_press(bp.upgrade_button)
	check(Game.building_stage(1) == st1 + 1, "улучшение из окна постройки")
	main.close_all_popups()
	Game.level_stars.erase("900")
	check(Game.income_ready(1), "курятник готов отдать монеты")
	var farm_coins := Game.coins
	fs.world.refresh()
	fs._tap(fs.world._bubbles[1].position + Vector2(20, 20))
	check(Game.coins == farm_coins + Game.building_stage(1) * Game.COOP_COINS and not Game.income_ready(1), "пузырь собран тапом")
	check((fs.world._zones[1]["nodes"] as Dictionary).size() == Game.building_stage(1), "на участке появилось всё, что положено по ступени")
	var near := fs._zoom
	fs.fly_to(FarmWorld.SIZE * 0.5, fs.min_zoom(), false)
	check(fs.is_overview() and fs._zoom < near, "обзор всей фермы")
	fs.focus_on(fs.world.building_center(0), false)
	check(is_equal_approx(fs._zoom, near), "возврат к зоне")
	for idx in 2:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.pressed = true
		t.position = Vector2(200 + idx * 200, 600)
		fs._gui_input(t)
	var dr := InputEventScreenDrag.new()
	dr.index = 1
	dr.position = Vector2(500, 600)
	fs._gui_input(dr)
	check(fs._zoom > near, "щипок приближает")
	for idx in 2:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.position = Vector2(300, 600)
		fs._gui_input(t)
	check(fs._touches.is_empty() and not fs._dragging and main.popup_count() == 0, "после щипка нет случайного тапа")
	Game.coins = 2000
	var shop: ShopPopup = main.open_shop("decor")
	await _frames(3)
	_press(shop.find_child("Decor_flowers", true, false) as BaseButton)
	await _frames(20)
	check(Game.has_decor("flowers") and Game.coins == 1850, "украшение куплено")
	check(fs.world._decor_nodes.has("flowers"), "украшение появилось на ферме")
	main.close_all_popups()
	main.open_quests()
	await _frames(3)
	check(main.top_popup() is QuestsPopup, "окно заданий")
	main.close_all_popups()

	# --- достижения ---
	print("[achievements]")
	main.show_map()
	var cc := Game.coins
	var got := Game.claim_achievement("first_win")
	check(got > 0 and Game.coins == cc + got, "награда за достижение")
	main.open_achievements()
	await _shot("12_achievements", 25)
	main.close_all_popups()

	# --- Bridge ---
	print("[bridge]")
	Bridge.handle_message({"type": "get_state"})
	var last: Dictionary = Bridge.sent_log[Bridge.sent_log.size() - 1]
	check(last["type"] == "state" and last.has("boosters") and last.has("zone") and int(last["levels_count"]) >= 1, "Bridge: state с профилем")
	check(int(last["level"]) == Game.current_level() and int(last["coins"]) == Game.coins, "state совпадает с Game")
	Bridge.handle_message({"type": "toast", "text": "Привет из RN"})
	await _frames(2)
	Bridge.handle_message({"type": "open_level", "level": 3})
	await _frames(5)
	check(main.current == "level" and main.current_level == 3, "Bridge: open_level 3")
	main.show_map()
	await _frames(5)

	# --- сохранение / загрузка ---
	print("[save/load]")
	Game.coins = 4321
	Game.save_game()
	var snap := Game.to_save_dict()
	Game.coins = 1
	Game.level_stars = {}
	Game.load_game()
	check(Game.coins == 4321, "монеты пережили сохранение")
	check(Game.to_save_dict()["level_stars"] == snap["level_stars"], "звёзды пережили сохранение")
	check(Game.building_stage(0) == 2 and Game.booster_count("hammer") == int(snap["boosters"]["hammer"]), "ферма и бустеры пережили сохранение")
	check(int(Game.to_save_dict()["version"]) == Game.SAVE_VERSION, "версия сохранения")

	# --- красивая карта для скриншота ---
	if shot_dir != "":
		for n in range(1, 15):
			Game.level_stars[str(n)] = 1 + (n * 7) % 3
		Game.streak = 2
		Game._changed()
		main.show_map(15)
		await _shot("01_map", 60)
		main.map_screen.focus_level(10, false)
		await _shot("02_map_zone_building", 20)
		Game.mark_seen("tut_ice")
		main.start_level(13, ["rocket"], true)
		await _frames(100)
		await _shot("04b_level_ice", 2)
		main.level_screen._on_booster_pressed("hammer")
		await _shot("04c_level_booster", 20)
		main.show_map()
		await _frames(5)

	# --- сброс ---
	print("[reset]")
	Bridge.handle_message({"type": "reset"})
	await _frames(5)
	check(Game.total_stars() == 0 and Game.coins == 0, "Bridge: reset обнулил прогресс")
	check(main.current == "map", "после reset — карта")
