extends Node
## Полный прогон игры через реальный UI (QA-интеграционный тест):
##   godot --headless --path godot tests/playthrough.tscn
## Переменные окружения:
##   PT_LEVELS=25          до какого уровня играть
##   PT_SPEED=5            Engine.time_scale
##   PT_SEED=1             сид для решений бота (бустеры/пре-бустеры/рестарты)
##   PT_SHOTS=/path        сохранять скриншоты (запускать без --headless через xvfb-run)
## Ввод идёт через Viewport.push_input (свайпы по полю, клики по кнопкам попапов), а не через
## прямые вызовы методов — так проверяется и маршрутизация ввода. Тест подменяет сохранения в
## user:// и восстанавливает их в конце.

class ErrLog extends Logger:
	var mutex := Mutex.new()
	var errors: Array[String] = []
	var warnings: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		var msg := "%s (%s:%d %s) %s" % [code, file, line, function, rationale]
		mutex.lock()
		if error_type == ERROR_TYPE_WARNING:
			warnings.append(msg)
		else:
			errors.append(msg)
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var elog := ErrLog.new()
var failures: Array[String] = []
var checks := 0
var main: Node
var rng := RandomNumberGenerator.new()
var shot_dir := ""
var target_levels := 25
var _backup: Dictionary = {}
var _err_seen := 0
var _warn_seen := 0

# статистика
var stats := {"moves": 0, "swipes": 0, "taps": 0, "boosters": 0, "pre_boosters": 0, "wins": 0, "losses": 0,
	"extra_moves": 0, "restarts": 0, "chests": 0, "unlock_popups": 0, "verify_calls": 0}
var attempts: Dictionary = {}       # level -> attempts
var _coins_before_move := 0
var _stars_before_level := 0
var _shots_taken: Dictionary = {}
var _did: Dictionary = {}           # одноразовые сценарии


func check(cond: bool, msg: String) -> bool:
	checks += 1
	if not cond:
		failures.append(msg)
		printerr("  FAIL ", msg)
	return cond


func _ready() -> void:
	Loc.force("ru")   # тесты ищут кнопки по русским подписям и не ждут окна выбора языка
	OS.add_logger(elog)
	shot_dir = OS.get_environment("PT_SHOTS")
	if shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
	target_levels = int(OS.get_environment("PT_LEVELS")) if OS.get_environment("PT_LEVELS") != "" else 25
	var spd := float(OS.get_environment("PT_SPEED")) if OS.get_environment("PT_SPEED") != "" else 5.0
	rng.seed = int(OS.get_environment("PT_SEED")) if OS.get_environment("PT_SEED") != "" else 1
	Engine.time_scale = spd
	print("Playthrough: levels 1..%d, time_scale %.1f, viewport %s" % [target_levels, spd, str(get_viewport().get_visible_rect().size)])
	_backup_saves()
	var t0 := Time.get_ticks_msec()
	await _run()
	Engine.time_scale = 1.0
	_restore_saves()
	_report_new_errors("end")
	print("\n==== PLAYTHROUGH SUMMARY ====")
	print("time: %.1f s real" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("stats: ", stats)
	print("attempts per level: ", attempts)
	print("profile: coins=%d stars=%d level=%d streak=%d boosters=%s" % [Game.coins, Game.total_stars(), Game.current_level(), Game.streak, str(Game.boosters)])
	print("errors logged: %d, warnings logged: %d" % [elog.errors.size(), elog.warnings.size()])
	for e in elog.errors.slice(0, 30):
		print("  ERR  ", e)
	for w in elog.warnings.slice(0, 30):
		print("  WARN ", w)
	print("checks: %d, failures: %d" % [checks, failures.size()])
	for f in failures:
		print("  FAILURE: ", f)
	print("PLAYTHROUGH OK" if failures.is_empty() and elog.errors.is_empty() else "PLAYTHROUGH FAILED")
	if main != null:
		main.queue_free()
	await _frames(5)
	get_tree().quit(0 if failures.is_empty() else 1)


# ---------------------------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Ждёт cond() в реальном времени (не зависит от time_scale).
func _wait_until(cond: Callable, timeout_s: float = 10.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > int(timeout_s * 1000.0):
			return false
		await get_tree().process_frame
	return true


func _sleep_game(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _report_new_errors(where: String) -> void:
	elog.mutex.lock()
	var ne := elog.errors.size()
	var nw := elog.warnings.size()
	var new_e := elog.errors.slice(_err_seen, ne)
	var new_w := elog.warnings.slice(_warn_seen, nw)
	elog.mutex.unlock()
	for e in new_e:
		printerr("  [%s] ENGINE ERROR: %s" % [where, e])
	for w in new_w:
		print("  [%s] engine warning: %s" % [where, w])
	_err_seen = ne
	_warn_seen = nw


func _shot(name_id: String, settle: int = 6) -> void:
	if shot_dir == "" or _shots_taken.has(name_id):
		return
	_shots_taken[name_id] = true
	var ts := Engine.time_scale
	await _frames(settle)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(shot_dir.path_join(name_id + ".png"))
		print("  shot ", name_id)
	Engine.time_scale = ts


func _backup_saves() -> void:
	for p in [Game.SAVE_PATH, Game.SAVE_PATH + ".bak", Game.SAVE_PATH + ".tmp", Game.OLD_SAVE_PATH]:
		if FileAccess.file_exists(p):
			_backup[p] = FileAccess.get_file_as_string(p)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_saves() -> void:
	for p in [Game.SAVE_PATH, Game.SAVE_PATH + ".bak", Game.SAVE_PATH + ".tmp", Game.OLD_SAVE_PATH]:
		if _backup.has(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_string(String(_backup[p]))
			f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ---------- ввод ----------

func _mouse(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(ev, true)


func _motion(pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)


func _click_at(pos: Vector2) -> void:
	_mouse(pos, true)
	await get_tree().process_frame
	_mouse(pos, false)
	await get_tree().process_frame


func _click(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		check(false, "click target missing/invisible: %s" % (str(c) if c != null else "null"))
		return false
	var r := c.get_global_rect()
	var vr := get_viewport().get_visible_rect()
	if not vr.has_point(r.get_center()):
		check(false, "button '%s' center %s is off-screen (viewport %s)" % [_btn_text(c), str(r.get_center()), str(vr.size)])
	await _click_at(r.get_center())
	return true


func _btn_text(c: Control) -> String:
	if c is ChunkyButton and (c as ChunkyButton).label_node != null:
		return (c as ChunkyButton).label_node.text
	return c.name


func _find_button(root: Node, text: String) -> ChunkyButton:
	for ch in root.find_children("*", "ChunkyButton", true, false):
		var b := ch as ChunkyButton
		if b.label_node != null and b.label_node.text.begins_with(text):
			return b
	return null


func _controls_at(pos: Vector2) -> Array:
	var out: Array = []
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.is_visible_in_tree() and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE and ctl.get_global_rect().has_point(pos):
			out.append(str(ctl.get_path()) + " filter=" + str(ctl.mouse_filter))
	return out


var last_swipe_dbg := ""

func _swipe(board: Node2D, a: Vector2i, b: Vector2i) -> void:
	var pa: Vector2 = board.cell_world_center(a)
	last_swipe_dbg = "controls at press: %s" % str(_controls_at(pa))
	var pb: Vector2 = board.cell_world_center(b)
	var dir := (pb - pa).normalized()
	var cs: float = board.cell_size * board.global_scale.x
	_mouse(pa, true)
	await get_tree().process_frame
	_motion(pa + dir * cs * 0.2, dir * cs * 0.2)
	await get_tree().process_frame
	_motion(pa + dir * cs * 0.55, dir * cs * 0.35)
	await get_tree().process_frame
	_mouse(pa + dir * cs * 0.55, false)
	await get_tree().process_frame


func _tap_cell(board: Node2D, cell: Vector2i) -> void:
	await _click_at(board.cell_world_center(cell))


# ---------- доступ к состоянию ----------

func _ls() -> LevelScreen:
	if main == null or main.level_screen == null or not is_instance_valid(main.level_screen):
		return null
	return main.level_screen


func _board() -> Board:
	var ls := _ls()
	if ls == null or ls.board == null:
		return null
	return ls.board as Board


func _open_popups() -> Array:
	var out: Array = []
	for ch in main.popup_root.get_children():
		if ch is GamePopup and not (ch as GamePopup).is_closing():
			out.append(ch)
	return out


func _check_popup_stack(where: String) -> void:
	var ps := _open_popups()
	var classes := {}
	for p in ps:
		var cn := (p.get_script() as Script).get_global_name()
		classes[cn] = int(classes.get(cn, 0)) + 1
	for cn in classes:
		check(int(classes[cn]) <= 1, "%s: duplicated popup %s x%d" % [where, cn, int(classes[cn])])
	check(ps.size() <= 2, "%s: too many popups open: %s" % [where, str(classes)])


func _fx_leaks() -> int:
	var n := 0
	for ch in main.fx_root.get_children():
		if ch == main._toast_box:
			continue
		n += 1
	return n


# ---------------------------------------------------------------------------------------------
# сценарий
# ---------------------------------------------------------------------------------------------

func _run() -> void:
	Game.reset()
	Game.migrated_old_save = true
	check(Game.is_fresh(), "fresh profile")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	check(main.current == "level" and main.current_level == 1, "fresh start opens level 1 directly")
	_stars_before_level = 0
	var idle_since := Time.get_ticks_msec()
	var last_sig := ""
	var global_deadline := Time.get_ticks_msec() + 25 * 60 * 1000
	while Game.max_completed() < target_levels:
		if Time.get_ticks_msec() > global_deadline:
			check(false, "global timeout; stuck around level %d" % Game.current_level())
			break
		_report_new_errors("L%d" % main.current_level)
		var sig := await _step()
		if sig != last_sig:
			last_sig = sig
			idle_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - idle_since > 25000:
			check(false, "STUCK for 25s in state: %s" % sig)
			_dump_state()
			# попытка восстановиться
			main.show_map(Game.current_level())
			await _sleep_game(1.0)
			idle_since = Time.get_ticks_msec()
	await _side_bridge()
	await _side_save_corruption()


## Один шаг автомата. Возвращает «подпись» состояния для детекции зависаний.
func _step() -> String:
	var ps := _open_popups()
	_check_popup_stack("step")
	if not ps.is_empty():
		var top: GamePopup = ps[ps.size() - 1]
		var sig := "popup:%s:%d" % [(top.get_script() as Script).get_global_name(), top.get_instance_id()]
		await _handle_popup(top)
		return sig
	match String(main.current):
		"map":
			return await _on_map()
		"level":
			return await _on_level()
	await _frames(2)
	return "screen:" + String(main.current)


func _on_map() -> String:
	# ждём автопоказ окна старта (0.9 с игрового времени), иначе жмём кнопку «Уровень N»
	await _sleep_game(1.2)
	if not _open_popups().is_empty() or main.current != "map":
		return "map->popup"
	check(_fx_leaks() == 0, "fx layer has %d leaked nodes on the map (flying goal icons?)" % _fx_leaks())
	var lvl := Game.current_level()
	await _side_map_once(lvl)
	if not _open_popups().is_empty() or main.current != "map":
		return "map->side"
	await _shot("map_L%02d" % lvl)
	var ms: MapScreen = main.map_screen
	check(ms.play_button.label_node.text == "Уровень %d" % lvl, "map play button shows current level")
	await _click(ms.play_button)
	await _frames(3)
	return "map:%d" % lvl


func _handle_popup(p: GamePopup) -> void:
	await _sleep_game(0.5)      # анимация появления
	if not is_instance_valid(p) or p.is_closing():
		return
	if p is LevelStartPopup:
		await _handle_start(p as LevelStartPopup)
	elif p is UnlockPopup:
		stats["unlock_popups"] += 1
		await _shot("unlock_" + (p as UnlockPopup).booster_id)
		await _click(_find_button(p, "Отлично"))
	elif p is WinPopup:
		await _handle_win(p as WinPopup)
	elif p is LosePopup:
		await _handle_lose(p as LosePopup)
	elif p is ChestOpenPopup:
		stats["chests"] += 1
		var cp := p as ChestOpenPopup
		var ok := await _wait_until(func() -> bool: return is_instance_valid(cp) and not cp.take_button.disabled, 10.0)
		check(ok, "chest take button never enabled")
		await _sleep_game(0.4)
		await _shot("chest_open")
		var c0 := Game.coins
		await _click(cp.take_button)
		await _sleep_game(0.4)
		check(Game.coins == c0, "chest rewards were already granted before 'take' (no double grant)")
	elif p is PausePopup:
		await _click(_find_button(p, "Продолжить"))
	elif p is GiftPopup or p is DailyPopup or p is AchievementsPopup or p is ChestsPopup or p is SettingsPopup:
		p.close(null)
	else:
		check(false, "unexpected popup " + str(p))
		p.close(null)
	await _frames(2)


func _handle_start(p: LevelStartPopup) -> void:
	var n := p.level_n
	await _shot("start_L%02d" % n)
	check(n == Game.current_level() or Game.is_completed(n), "start popup for unlocked level %d" % n)
	# иногда берём пре-бустеры
	var picked: Array[String] = []
	if Game.is_booster_unlocked("rocket"):
		for id in Game.PRE_BOOSTERS:
			if Game.booster_count(id) > 0 and rng.randf() < 0.35:
				await _click(p._pre_buttons[id])
				picked.append(id)
	check(p.selected.size() == picked.size(), "pre-booster selection registered by clicks (%d/%d)" % [p.selected.size(), picked.size()])
	var counts := {}
	for id in Game.PRE_BOOSTERS:
		counts[id] = Game.booster_count(id)
	var gifts := Game.streak_gifts(Game.streak)
	_stars_before_level = Game.stars_of(n)
	attempts[n] = int(attempts.get(n, 0)) + 1
	await _click(p.play_button)
	await _frames(3)
	check(main.current == "level" and main.current_level == n, "play -> level %d screen" % n)
	for id in picked:
		check(Game.booster_count(id) == int(counts[id]) - 1, "pre-booster %s consumed exactly once" % id)
	stats["pre_boosters"] += picked.size()
	var b := _board()
	if b != null:
		b.anim_speed = 2.0
		# пре-бустеры + подарки серии должны появиться на поле
		var ok := await _wait_until(func() -> bool: return not b.busy, 20.0)
		check(ok, "board never became idle after start (L%d)" % n)
		if ok and picked.size() + gifts.size() > 0:
			check(b.logic.count_specials() >= mini(1, picked.size() + gifts.size()), "pre-boosters placed on board (L%d)" % n)


func _on_level() -> String:
	var ls := _ls()
	var b := _board()
	if ls == null or b == null:
		await _frames(2)
		return "level:none"
	var n: int = main.current_level
	if b.anim_speed < 2.0:
		b.anim_speed = 2.0
	# модальный туториал — тапаем по нему
	if ls.tutorial != null and is_instance_valid(ls.tutorial) and ls.tutorial.mode != "swap" and not ls.tutorial._closing:
		await _sleep_game(0.4)
		await _shot("tutorial_" + ls.tutorial.mode)
		await _click_at(get_viewport().get_visible_rect().get_center())
		await _sleep_game(0.4)
		check(ls.tutorial == null or not is_instance_valid(ls.tutorial) or ls.tutorial._closing, "modal tutorial dismissed by tap")
		return "tutorial"
	if ls.finished or b._game_over:
		var ok := await _wait_until(func() -> bool: return not _open_popups().is_empty() or main.current != "level", 20.0)
		check(ok, "level %d ended (finished=%s game_over=%s) but no win/lose popup appeared within 20s" % [n, ls.finished, b._game_over])
		return "level:ended"
	if b.busy:
		var ok2 := await _wait_until(func() -> bool: return not b.busy or ls.finished or b._game_over or not _open_popups().is_empty(), 20.0)
		check(ok2, "board busy for >20s real (L%d)" % n)
		return "level:busy"
	# стабильное поле — проверки синхронности
	stats["verify_calls"] += 1
	var errs := b.verify_view()
	check(errs.is_empty(), "verify_view L%d: %s" % [n, str(errs.slice(0, 3))])
	check(ls.moves_label.text == str(b.logic.moves_left), "moves label %s vs logic %d" % [ls.moves_label.text, b.logic.moves_left])
	await _sleep_game(0.7)   # дать долететь иконкам целей
	if not is_instance_valid(ls) or b.busy:
		return "level:raced"
	if ls.tutorial != null and is_instance_valid(ls.tutorial) and ls.tutorial.mode != "swap":
		return "level:tutorial-appeared"
	for k in ls.goal_slots:
		var slot: GoalSlot = ls.goal_slots[k]
		if k == "score":
			continue
		check(slot.remaining == int(b.logic.goals_left.get(k, 0)), "goal slot %s shows %d, logic %d (L%d)" % [k, slot.remaining, int(b.logic.goals_left.get(k, 0)), n])
	# разовые сценарии на уровне
	await _side_level_once(n, ls, b)
	if not is_instance_valid(ls) or main.current != "level" or b.busy or ls.finished or not _open_popups().is_empty():
		return "level:side"
	_coins_before_move = Game.coins
	# бустер?
	var avail: Array[String] = []
	for id in Game.BOOSTERS:
		if Game.is_booster_unlocked(id) and Game.booster_count(id) > 0:
			avail.append(id)
	if not avail.is_empty() and rng.randf() < 0.10:
		await _use_booster(ls, b, avail[rng.randi_range(0, avail.size() - 1)])
		return "level:booster:%d" % stats["boosters"]
	var hint: Array[Vector2i] = b.logic.find_hint()
	if hint.is_empty():
		check(false, "no hint on a stable board (L%d) — shuffle should have happened" % n)
		await _frames(5)
		return "level:nohint"
	# туториал-карточка могла появиться, пока шли проверки выше — тогда сначала она
	if ls.tutorial != null and is_instance_valid(ls.tutorial) and ls.tutorial.mode != "swap" and not ls.tutorial._closing:
		return "level:tutorial-appeared"
	var m0: int = b.logic.moves_left
	if hint.size() >= 2:
		await _swipe(b, hint[0], hint[1])
		stats["swipes"] += 1
	else:
		await _tap_cell(b, hint[0])
		stats["taps"] += 1
	# ход регистрируется на отпускании; под нагрузкой даём несколько кадров, а не ровно 2
	for _i in 10:
		await _frames(1)
		if not is_instance_valid(b) or b.logic.moves_left != m0 or b.busy:
			break
	if not is_instance_valid(b):
		return "level:gone"
	if b.logic.moves_left == m0 and not b.busy:
		# ввод мог законно перехватить модальный туториал/попап, появившийся во время свайпа
		if (ls.tutorial != null and is_instance_valid(ls.tutorial) and ls.tutorial.mode != "swap") or not _open_popups().is_empty() or ls.finished:
			return "level:input-intercepted"
		var hov := get_viewport().gui_get_hovered_control()
		check(false, "input %s on L%d did not register (hint %s, moves_made=%d, hovered=%s, tutorial=%s, popups=%d) board: pressing=%s press_cell=%s selected=%s busy=%s game_over=%s" % ["swipe" if hint.size() >= 2 else "tap", n, str(hint), ls.moves_made, str(hov) + (" " + str(hov.get_path()) if hov != null else ""), str(ls.tutorial), _open_popups().size(), b._pressing, b._press_cell, b._selected, b.busy, b._game_over] + " " + last_swipe_dbg)
		if hint.size() >= 2:
			b.request_swap(hint[0], hint[1])
		else:
			b.request_tap(hint[0])
	stats["moves"] += 1
	if rng.randf() < 0.3:
		# тап во время анимации не должен ничего ломать
		await _frames(3)
		if is_instance_valid(b) and b.busy:
			var r := rng.randi_range(0, b.cols - 1)
			await _tap_cell(b, Vector2i(r, rng.randi_range(0, b.rows - 1)))
	if n == 3:
		await _shot("level_midplay_L03", 2)
	return "level:%d:m%d:%d" % [n, b.logic.moves_left, stats["moves"]]


func _use_booster(ls: LevelScreen, b: Board, id: String) -> void:
	var before := Game.booster_count(id)
	var btn: ChunkyButton = ls.booster_buttons[id]
	await _click(btn)
	await _frames(2)
	if id == "shuffle":
		check(Game.booster_count(id) == before - 1, "shuffle consumed (%d -> %d)" % [before, Game.booster_count(id)])
	else:
		check(b.is_booster_mode() and ls.active_booster == id, "booster mode %s entered by button click" % id)
		await _shot("booster_mode_" + id, 3)
		var cell: Vector2i = b.logic.find_hint()[0] if not b.logic.find_hint().is_empty() else Vector2i(b.cols / 2, b.rows / 2)
		if not b.logic.in_board(cell.x, cell.y):
			cell = Vector2i(b.cols / 2, b.rows / 2)
		await _tap_cell(b, cell)
		await _frames(2)
		if b.is_booster_mode():
			# клетка оказалась недопустимой (дырка/пусто) — отменяем тапом вне поля
			await _click_at(Vector2(4, get_viewport().get_visible_rect().size.y * 0.5))
			await _frames(2)
			check(not b.is_booster_mode() and ls.active_booster == "", "tap outside board cancels booster %s" % id)
			return
		check(Game.booster_count(id) == before - 1, "booster %s consumed once (%d -> %d)" % [id, before, Game.booster_count(id)])
	stats["boosters"] += 1
	var ok := await _wait_until(func() -> bool: return not b.busy or ls.finished or not _open_popups().is_empty(), 20.0)
	check(ok, "board stuck after booster %s" % id)


func _handle_win(p: WinPopup) -> void:
	var n: int = main.current_level
	var r := p.result
	stats["wins"] += 1
	var data := Game.level_data(n)
	var b := _board()
	check(int(r["level"]) == n, "win popup level %d == %d" % [int(r["level"]), n])
	if b != null:
		var exp_stars := b.logic.stars_for(b.logic.score, data.get("stars", [1, 2, 3]))
		check(int(r["stars"]) == clampi(exp_stars, 1, 3), "stars in result %d vs score-based %d (L%d)" % [int(r["stars"]), exp_stars, n])
		check(int(r["score"]) == b.logic.score, "score reported %d vs logic %d" % [int(r["score"]), b.logic.score])
		check(b.logic.is_won(), "win popup only when logic.is_won()")
	var first := _stars_before_level == 0
	var exp_coins := Game.coin_reward(String(data.get("difficulty", "normal")), int(r["stars"]), first, Game.is_bonus_level(data))
	check(int(r["coins"]) == exp_coins, "coin reward %d vs expected %d (L%d)" % [int(r["coins"]), exp_coins, n])
	check(Game.coins == _coins_before_move + exp_coins, "coins after win %d vs %d+%d" % [Game.coins, _coins_before_move, exp_coins])
	check(Game.stars_of(n) == maxi(_stars_before_level, int(r["stars"])), "stars saved for L%d" % n)
	var le: Array = Bridge.sent_log.filter(func(m: Dictionary) -> bool: return m["type"] == "level_end")
	check(not le.is_empty() and int(le[-1]["level"]) == n and bool(le[-1]["won"]) and int(le[-1]["stars"]) == int(r["stars"]), "Bridge level_end won for L%d" % n)
	# сохранение на диске совпадает
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	check(saved is Dictionary and int((saved["level_stars"] as Dictionary).get(str(n), 0)) == Game.stars_of(n) and int(saved["coins"]) == Game.coins,
		"save file reflects win of L%d (file: %s, game coins=%d stars=%d)" % [n, JSON.stringify(saved).substr(0, 300) if saved is Dictionary else str(saved), Game.coins, Game.stars_of(n)])
	await _sleep_game(2.5)
	await _shot("win_L%02d" % n)
	if not is_instance_valid(p):
		return
	await _click(p.next_button)
	await _frames(3)
	check(main.current == "map" or not _open_popups().is_empty(), "after win 'next' we go to map/chest")


func _handle_lose(p: LosePopup) -> void:
	var n: int = main.current_level
	var ls := _ls()
	stats["losses"] += 1
	await _sleep_game(0.6)
	await _shot("lose_L%02d" % n)
	var bought := ls.extra_bought if ls != null else 0
	var cost := Game.extra_moves_cost(bought)
	var at := int(attempts.get(n, 1))
	var streak0 := Game.streak
	var losses0 := Game.losses_on(n)
	var restart := false
	if bought == 0:
		restart = false
	elif at >= 2:
		if Game.coins < cost:
			Game.add_coins(cost - Game.coins + 10, "test_cheat")
	else:
		restart = rng.randf() < 0.6 or Game.coins < cost
	if not restart:
		var coins0 := Game.coins
		var m0: int = _board().logic.moves_left
		await _click(p.extra_button)
		await _sleep_game(0.5)
		stats["extra_moves"] += 1
		check(Game.coins == coins0 - cost, "+5 moves cost %d charged (coins %d -> %d)" % [cost, coins0, Game.coins])
		var b := _board()
		check(b != null and b.logic.moves_left == m0 + Game.EXTRA_MOVES and not b.busy, "+5 moves applied and board unlocked")
		check(ls.moves_label.text == str(b.logic.moves_left), "moves label after +5")
	else:
		stats["restarts"] += 1
		attempts[n] = at + 1
		await _click(_find_button(p, "Заново"))
		await _frames(3)
		check(Game.losses_on(n) == losses0 + 1, "restart records a loss (L%d)" % n)
		check(Game.streak == Game.streak_after_loss(streak0), "streak soft reset on loss")
		check(main.current == "level" and main.current_level == n, "restart -> same level")


# ---------------------------------------------------------------------------------------------
# разовые побочные сценарии
# ---------------------------------------------------------------------------------------------

func _side_map_once(lvl: int) -> void:
	if lvl >= 4 and not _did.has("daily"):
		_did["daily"] = true
		var ms: MapScreen = main.map_screen
		await _click(ms.bottom_buttons["daily"])
		await _sleep_game(0.6)
		var dp := main.top_popup() as DailyPopup
		if check(dp != null, "daily popup opens from map"):
			var c0 := Game.coins
			await _shot("daily")
			await _click(dp.claim_button)
			await _frames(3)
			check(Game.coins == c0 + 100 and not Game.can_claim_daily(), "daily day1 claimed: +100")
			await _click(dp.claim_button)   # повторный клик — ничего
			check(Game.coins == c0 + 100, "daily cannot be claimed twice")
			dp.close(null)
			await _sleep_game(0.4)
	if lvl >= 6 and not _did.has("ach"):
		_did["ach"] = true
		var ms2: MapScreen = main.map_screen
		await _click(ms2.bottom_buttons["achievements"])
		await _sleep_game(0.6)
		var ap := main.top_popup() as AchievementsPopup
		if check(ap != null, "achievements popup opens"):
			await _shot("achievements")
			var claimed := 0
			for i in 20:
				var b := ap.find_child("Claim_*", true, false) as ChunkyButton
				if b == null:
					break
				var c0 := Game.coins
				await _click(b)
				await _frames(3)
				check(Game.coins > c0, "achievement claim gives coins")
				claimed += 1
			check(Game.achievements_to_claim() == 0, "all achievements claimed via UI (%d)" % claimed)
			ap.close(null)
			await _sleep_game(0.4)
	if lvl >= 12 and not _did.has("relaunch"):
		_did["relaunch"] = true
		await _relaunch("map")


## «Перезапуск приложения»: сохранить, выгрузить main, перечитать профиль, создать main снова.
func _relaunch(where: String) -> void:
	print("  -- relaunch from ", where)
	var snap := Game.to_save_dict()
	main.get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	main.queue_free()
	main = null
	await _frames(3)
	Game._reset_state()
	Game.load_game()
	var snap2 := Game.to_save_dict()
	for k in ["coins", "level_stars", "boosters", "unlocked", "streak", "achievements", "daily", "chests_opened", "seen", "level_losses"]:
		check(JSON.stringify(snap[k]) == JSON.stringify(snap2[k]), "save/load roundtrip '%s': %s vs %s" % [k, JSON.stringify(snap[k]), JSON.stringify(snap2[k])])
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	check(main.current == "map", "relaunch with progress opens the map")


func _side_level_once(n: int, ls: LevelScreen, b: Board) -> void:
	# пауза → продолжить
	if n == 4 and not _did.has("pause_resume") and ls.moves_made >= 1:
		_did["pause_resume"] = true
		await _click(ls.pause_button)
		await _sleep_game(0.6)
		var pp := main.top_popup() as PausePopup
		if check(pp != null, "pause popup opens"):
			await _shot("pause")
			await _click(_find_button(pp, "Продолжить"))
			await _sleep_game(0.5)
			check(_open_popups().is_empty(), "pause closed by 'continue'")
	# бустер-режим + пауза
	if n >= 6 and not _did.has("booster_pause") and Game.booster_count("hammer") > 0 and Game.is_booster_unlocked("hammer"):
		_did["booster_pause"] = true
		await _click(ls.booster_buttons["hammer"])
		await _frames(2)
		check(b.is_booster_mode(), "hammer mode on")
		await _click(ls.pause_button)
		await _sleep_game(0.6)
		var pp2 := main.top_popup() as PausePopup
		if check(pp2 != null, "pause popup in booster mode"):
			# клик по затемнению (вне панели) — закрывает паузу, не должен ударить молотком
			var c := Game.booster_count("hammer")
			await _click_at(Vector2(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y - 30))
			await _sleep_game(0.5)
			check(Game.booster_count("hammer") == c, "tap on pause dim did not use the hammer")
		check(b.is_booster_mode() == (ls.active_booster == "hammer"), "board/screen booster state consistent after pause (board=%s screen=%s)" % [b.is_booster_mode(), ls.active_booster])
		if b.is_booster_mode():
			await _click(ls.booster_buttons["hammer"])   # повторное нажатие отменяет
			await _frames(2)
		check(not b.is_booster_mode() and ls.active_booster == "", "hammer cancelled by second press")
	# пауза → заново (после хода) = поражение
	if n == 8 and not _did.has("pause_restart") and ls.moves_made >= 2:
		_did["pause_restart"] = true
		var l0 := Game.losses_on(n)
		await _click(ls.pause_button)
		await _sleep_game(0.6)
		var pp3 := main.top_popup() as PausePopup
		if check(pp3 != null, "pause popup opens (restart)"):
			attempts[n] = int(attempts.get(n, 0)) + 1
			await _click(_find_button(pp3, "Заново"))
			await _frames(3)
			check(Game.losses_on(n) == l0 + 1, "pause→restart after moves records a loss")
			check(main.current == "level" and main.current_level == n, "pause→restart reopens level")
	# релонч посреди уровня
	if n == 14 and not _did.has("relaunch_mid") and ls.moves_made >= 2:
		_did["relaunch_mid"] = true
		await _relaunch("level")


# ---------------------------------------------------------------------------------------------
# Bridge и порча сохранения
# ---------------------------------------------------------------------------------------------

func _side_bridge() -> void:
	print("  -- bridge")
	Bridge.sent_log.clear()
	Bridge.handle_message({"type": "get_state"})
	var st: Array = Bridge.sent_log.filter(func(m: Dictionary) -> bool: return m["type"] == "state")
	if check(not st.is_empty(), "get_state -> state"):
		var s: Dictionary = st[-1]
		for k in ["coins", "level", "max_level", "total_stars", "streak", "boosters", "zone", "levels_count"]:
			check(s.has(k), "state has field " + k)
		for id in ["hammer", "rake", "pitchfork", "shuffle", "rocket", "bomb", "rainbow"]:
			check((s["boosters"] as Dictionary).has(id), "state.boosters has " + id)
		check((s["zone"] as Dictionary).has("index") and (s["zone"] as Dictionary).has("name"), "state.zone index/name")
	var lvl := Game.current_level()
	Bridge.handle_message({"type": "open_level", "level": lvl})
	await _frames(3)
	check(main.current == "level" and main.current_level == lvl, "open_level from RN starts level")
	Bridge.handle_message({"type": "open_level", "level": 999})
	Bridge.handle_message({"type": "toast", "text": "hello"})
	Bridge.handle_message("garbage")
	Bridge.handle_message({"type": "set_hud", "visible": false})
	await _frames(3)


func _side_save_corruption() -> void:
	print("  -- save corruption")
	var good := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var cases := {
		"truncated": good.substr(0, good.length() / 2),
		"garbage": "\u0000\u0001not json",
		"array": "[1,2,3]",
		"wrong_types": JSON.stringify({"coins": "lots", "level_stars": {"1": "3", "2": null}, "boosters": [1, 2],
			"settings": {"sound": "yes", "anim_speed": "fast"}, "daily": "x", "unlocked": {"hammer": 1}}),
	}
	for name in cases:
		var e0 := elog.errors.size()
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(String(cases[name]))
		f.close()
		Game._reset_state()
		Game.load_game()
		var e1 := elog.errors.size()
		var script_errs := elog.errors.slice(e0, e1).filter(func(e: String) -> bool: return e.contains(".gd:"))
		check(script_errs.is_empty(), "corrupted save '%s' loads without script errors: %s" % [name, str(script_errs.slice(0, 2))])
		print("    %s -> coins=%d stars=%d level=%d" % [name, Game.coins, Game.total_stars(), Game.current_level()])
		_err_seen = e1
	var f2 := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f2.store_string(good)
	f2.close()
	Game._reset_state()
	Game.load_game()


func _dump_state() -> void:
	var b := _board()
	var ls := _ls()
	print("  DUMP current=%s level=%d popups=%s" % [main.current, main.current_level, str(_open_popups())])
	if ls != null:
		print("  DUMP ls.finished=%s moves_made=%d active_booster=%s tutorial=%s" % [ls.finished, ls.moves_made, ls.active_booster, str(ls.tutorial)])
	if b != null:
		print("  DUMP board busy=%s game_over=%s finale=%s booster=%s moves=%d won=%s lost=%s goals=%s" % [b.busy, b._game_over, b._in_finale, b._booster, b.logic.moves_left, b.logic.is_won(), b.logic.is_lost(), str(b.logic.goals_left)])
