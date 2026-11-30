extends Node2D
## Сценарный тест Board: уровень, ходы, спец., бустеры, сверка узлов с логикой, победа/поражение.
## xvfb-run -a -s "-screen 0 720x1280x24" godot --path godot --rendering-driver opengl3 --resolution 720x1280 tests/board_scene_test.tscn
## Скриншоты: каталог из env BOARD_SHOTS (по умолчанию user://).

var board: Board
var fails: Array[String] = []
var checks: int = 0
var shots_dir: String = "user://"
var won_result: Dictionary = {}
var failed_result: Dictionary = {}
var consumed: Array[String] = []
var goal_hits: int = 0
var praise_levels: Array[int] = []
var sfx_names: Dictionary = {}
var specials_seen: Array[String] = []


func _ready() -> void:
	var env := OS.get_environment("BOARD_SHOTS")
	if env != "":
		shots_dir = env.trim_suffix("/") + "/"
	var sky := ColorRect.new()
	sky.size = Vector2(720, 1280)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky.gdshader")
	mat.set_shader_parameter("top_color", Palette.zone(0)["sky_top"])
	mat.set_shader_parameter("bottom_color", Palette.zone(0)["sky_bottom"])
	sky.material = mat
	add_child(sky)
	board = Board.new()
	board.seed_value = 4242
	add_child(board)
	board.fit_to_rect(Rect2(16, 230, 688, 820))
	board.level_won.connect(func(r: Dictionary) -> void: won_result = r)
	board.level_failed.connect(func(r: Dictionary) -> void: failed_result = r)
	board.booster_consumed.connect(func(id: String) -> void: consumed.append(id))
	board.goal_hit.connect(func(_k: String, _p: Vector2) -> void: goal_hits += 1)
	board.cascade_praise.connect(func(l: int, _p: Vector2) -> void: praise_levels.append(l))
	board.sfx.connect(func(n: String, _p: float) -> void: sfx_names[n] = int(sfx_names.get(n, 0)) + 1)
	board.special_triggered.connect(func(k: String) -> void: specials_seen.append(k))
	_run.call_deferred()


func _level(n: int) -> Dictionary:
	if ResourceLoader.exists("res://scripts/core/levels.gd"):
		var L: GDScript = load("res://scripts/core/levels.gd")
		return L.call("get_level", n)
	return {}


func _fallback_level() -> Dictionary:
	return {"id": 7, "cols": 8, "rows": 9, "colors": 5, "moves": 40,
		"layout": PackedStringArray(["..----..", ".------.", "--------", "--gGgG--", "-h-ii-H-", "--------", "-G-KK-g-", "--------", "-i----i-"]),
		"carrots_spawn": 0, "goals": {"c0": 80, "hay": 6, "grass": 6}, "stars": [1000, 3000, 6000],
		"difficulty": "normal", "tutorial": ""}


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails.append(msg)
		print("  FAIL: ", msg)


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(shots_dir + name + ".png")
		print("  shot ", shots_dir + name + ".png")


func wait_resolved(timeout: float = 20.0) -> bool:
	var t := 0.0
	while board.busy and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
	return not board.busy


func wait_s(t: float) -> void:
	await get_tree().create_timer(t).timeout


func verify(tag: String) -> void:
	var errs := board.verify_view()
	check(errs.is_empty(), "%s: view/logic mismatch %s" % [tag, str(errs.slice(0, 3))])
	var inv: Array = board.logic.check_invariants() if board.logic.has_method("check_invariants") else []
	check(inv.is_empty(), "%s: logic invariants %s" % [tag, str(inv.slice(0, 3))])


func hint_move() -> bool:
	var h: Array[Vector2i] = board.logic.find_hint()
	if h.size() == 2:
		return board.request_swap(h[0], h[1])
	if h.size() == 1:
		board.request_tap(h[0])
		return true
	return false


func _mouse(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	pos = get_viewport().get_final_transform() * pos
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(ev)


func _motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	pos = get_viewport().get_final_transform() * pos
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev)


func find_special() -> Vector2i:
	for c in board.cols:
		for r in board.rows:
			if board.logic.in_board(c, r) and int(board.logic.special[c][r]) != 0 and board.logic.is_swappable(Vector2i(c, r)):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func _run() -> void:
	print("BOARD_TEST start")
	var lvl := _level(7)
	if not lvl.is_empty():
		lvl = lvl.duplicate(true)
		lvl["moves"] = 40
		var gl: Dictionary = lvl["goals"]
		for k: String in gl.keys():
			gl[k] = int(gl[k]) * 4
	if lvl.is_empty():
		print("  Levels not found, using fallback level")
		lvl = _fallback_level()
	# --- 1. старт с пре-бустерами
	board.start_level(lvl, ["rocket", "bomb", "rainbow"])
	await wait_s(0.25)
	await shot("board_appear")
	check(await wait_resolved(), "start resolve timeout")
	verify("start")
	check(board.logic.count_specials() >= 3, "pre-boosters placed")
	await wait_s(0.3)
	await shot("board_stable")
	# --- 2. обычный ход
	var moves0 := board.logic.moves_left
	check(hint_move(), "hint move accepted")
	await wait_s(0.2)
	await shot("board_mid_swap")
	check(await wait_resolved(), "move1 resolve")
	verify("move1")
	check(board.logic.moves_left == moves0 - 1, "move spent")
	# --- 2b. ввод мышью: свайп по подсказке
	var h: Array[Vector2i] = board.logic.find_hint()
	if h.size() == 2:
		var m1 := board.logic.moves_left
		var pa := board.cell_world_center(h[0])
		var pb := board.cell_world_center(h[1])
		_mouse(pa, true)
		await get_tree().process_frame
		_motion(pa.lerp(pb, 0.6))
		await get_tree().process_frame
		_mouse(pa.lerp(pb, 0.6), false)
		await get_tree().process_frame
		check(board.busy or board.logic.moves_left == m1 - 1, "swipe input started a move")
		check(await wait_resolved(), "swipe resolve")
		check(board.logic.moves_left == m1 - 1, "swipe spent a move")
		verify("swipe")
	# --- 2c. подсказка через 5 с
	await wait_s(5.6)
	var hinting := false
	for p in board.find_children("*", "", true, false):
		if p is Piece and (p as Piece).hinting:
			hinting = true
	check(hinting, "hint wiggle after 5s idle")
	await shot("board_hint")
	# --- 3. неверный свап
	var bad := false
	for c in board.cols - 1:
		for r in board.rows:
			var a := Vector2i(c, r)
			var b := Vector2i(c + 1, r)
			if board.logic.is_swappable(a) and board.logic.is_swappable(b) and int(board.logic.special[c][r]) == 0 \
					and int(board.logic.special[c + 1][r]) == 0 and int(board.logic.color[c][r]) == int(board.logic.color[c + 1][r]):
				var m := board.logic.moves_left
				check(not board.request_swap(a, b), "same-colour swap rejected")
				check(board.logic.moves_left == m, "bad swap keeps moves")
				bad = true
				break
		if bad:
			break
	await wait_s(0.35)
	# --- 4. тап по спец. (ракета/бомба/радуга)
	var sc := find_special()
	check(sc.x >= 0, "special on board")
	if sc.x >= 0:
		board.request_tap(sc)
		check(board.busy, "special activation started")
		await wait_s(0.18)
		await shot("board_mid_special")
		await wait_s(0.25)
		await shot("board_mid_special2")
		check(await wait_resolved(), "special resolve")
		verify("special")
	# --- 5. ещё специальная (если осталась)
	sc = find_special()
	if sc.x >= 0:
		board.request_tap(sc)
		await wait_s(0.3)
		await shot("board_mid_special3")
		check(await wait_resolved(), "special2 resolve")
		verify("special2")
	# --- 6. бустер-молот и грабли
	board.begin_booster("hammer")
	check(board.is_booster_mode(), "hammer mode")
	_motion(board.cell_world_center(Vector2i(3, 4)))
	await wait_s(0.2)
	await shot("board_booster_mode")
	var target := Vector2i(-1, -1)
	for c in board.cols:
		for r in board.rows:
			if board.logic.in_board(c, r) and int(board.logic.color[c][r]) >= 0 and target.x < 0:
				target = Vector2i(c, r)
	board.request_tap(target)
	await wait_s(0.25)
	await shot("board_mid_hammer")
	check(await wait_resolved(), "hammer resolve")
	verify("hammer")
	board.begin_booster("rake")
	board.request_tap(Vector2i(3, board.rows - 2))
	check(await wait_resolved(), "rake resolve")
	verify("rake")
	board.begin_booster("shuffle")
	check(await wait_resolved(), "shuffle resolve")
	verify("shuffle")
	check(consumed == ["hammer", "rake", "shuffle"], "boosters consumed: %s" % str(consumed))
	board.begin_booster("pitchfork")
	board.cancel_booster()
	check(not board.is_booster_mode(), "booster cancelled")
	# --- 7. серия ходов
	board.anim_speed = 2.0
	for i in 6:
		if board.logic.moves_left <= 1 or board.logic.is_won():
			break
		if not hint_move():
			break
		check(await wait_resolved(), "series move %d resolve" % i)
		verify("series %d" % i)
	await shot("board_after_series")
	check(goal_hits > 0, "goal_hit emitted")
	# --- 8. победа: простая цель
	board.anim_speed = 1.0
	var easy := lvl.duplicate(true)
	easy["goals"] = {"c1": 3}
	easy["moves"] = 12
	board.start_level(easy, [])
	check(await wait_resolved(), "easy start")
	var guard := 0
	while won_result.is_empty() and guard < 12:
		guard += 1
		if not hint_move():
			break
		var t := 0.0
		var shot_done := false
		while board.busy and t < 40.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			if board.logic.is_won() and not shot_done and t > 1.6:
				shot_done = true
				await shot("board_finale")
		if won_result.is_empty():
			verify("easy move %d" % guard)
	check(not won_result.is_empty(), "level_won emitted")
	check(int(won_result.get("stars", -1)) >= 0, "won result has stars")
	check(int(won_result.get("moves_left", -1)) > 0, "won result moves_left before finale")
	verify("after finale")
	await shot("board_won")
	# --- 9. поражение
	var hard := lvl.duplicate(true)
	hard["goals"] = {"c0": 999}
	hard["moves"] = 1
	board.anim_speed = 3.0
	board.start_level(hard, [])
	check(await wait_resolved(), "hard start")
	check(hint_move(), "hard move")
	var t2 := 0.0
	while failed_result.is_empty() and t2 < 20.0:
		await get_tree().process_frame
		t2 += get_process_delta_time()
	check(not failed_result.is_empty(), "level_failed emitted")
	board.continue_with_moves(5)
	check(not board.busy and board.logic.moves_left == 5, "continue_with_moves")
	check(hint_move(), "move after continue")
	check(await wait_resolved(), "continue resolve")
	verify("continue")
	# --- 10. витрина уровней (скриншоты стабильного поля)
	board.anim_speed = 2.0
	for n in [10, 16, 19, 18]:
		var lv := _level(n)
		if lv.is_empty():
			break
		board.start_level(lv, [])
		check(await wait_resolved(), "level %d start" % n)
		verify("level %d" % n)
		await wait_s(0.3)
		await shot("board_level_%d" % n)
	print("  sfx: ", sfx_names)
	print("  specials: ", specials_seen)
	print("  praise: ", praise_levels)
	print("BOARD_TEST checks=%d fails=%d" % [checks, fails.size()])
	print("BOARD_TEST " + ("PASS" if fails.is_empty() else "FAIL"))
	get_tree().quit(0 if fails.is_empty() else 1)
