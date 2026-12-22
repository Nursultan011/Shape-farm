class_name LevelScreen
extends Control
## Экран уровня: верхняя панель (цели, ходы, пауза, очки), поле Board по центру, нижняя
## панель бустеров. Полёт иконок целей к панели, туториалы, звук, сигналы для Bridge.

signal won(result: Dictionary)
signal failed(result: Dictionary)
signal pause_requested

const BOARD_SCRIPT := "res://scripts/board/board.gd"
const HUD_H := 176.0
const BOOSTER_H := 168.0
const TUTORIAL_IDLE := 1.5

var level_n := 1
var data: Dictionary = {}
var prep: Dictionary = {}
var board: Node2D = null
var fx_root: Control = null
var extra_bought := 0          # сколько раз докупали «+5 ходов» в этой попытке
var moves_made := 0
var finished := false
var active_booster := ""

var _hud_bg: Control
var _goals_box: HBoxContainer
var goal_slots: Dictionary = {}
var _moves_badge: Control
var moves_label: Label
var _moves_title: Label
var _level_label: Label
var pause_button: ChunkyButton
var score_bar: ScoreBar
var _booster_box: HBoxContainer
var booster_buttons: Dictionary = {}
var _hint_pill: PanelContainer
var _hint_label: Label
var _moves_left := 0
var _moves_tween: Tween
var _flyers := 0
var _fly_nodes: Array[Control] = []
var _shift := 0.0          # сдвиг HUD/бустеров к полю на высоких экранах
var tutorial: TutorialOverlay = null


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Запуск уровня. prep — результат Game.prepare_level().
func setup(n: int, level_data: Dictionary, p: Dictionary) -> void:
	level_n = n
	data = level_data.duplicate(true)
	prep = p
	var extra := int(prep.get("extra_moves", 0))
	if extra > 0:
		data["moves"] = int(data.get("moves", 20)) + extra
	_build_hud()
	_build_boosters()
	_build_board()
	resized.connect(_layout)
	_layout()
	if board != null:
		board.call("start_level", data, prep.get("pre_boosters", []))
		_layout()
	call_deferred("_layout")
	_maybe_tutorial()


func get_board() -> Node2D:
	return board


# ---------------------------------------------------------------------
# Построение
# ---------------------------------------------------------------------

func _build_hud() -> void:
	_hud_bg = Control.new()
	_hud_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_bg.material = Baked.material()
	_hud_bg.draw.connect(_draw_hud_bg)
	Baked.watch(_hud_bg)
	add_child(_hud_bg)
	_goals_box = UiKit.hbox(4)
	add_child(_goals_box)
	var goals: Dictionary = data.get("goals", {})
	for k in goals.keys():
		var slot := GoalSlot.new(String(k), int(goals[k]))
		_goals_box.add_child(slot)
		goal_slots[String(k)] = slot
	_moves_badge = Control.new()
	_moves_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moves_badge.material = Baked.material()
	_moves_badge.draw.connect(_draw_moves_badge)
	Baked.watch(_moves_badge)
	add_child(_moves_badge)
	_moves_title = UiKit.label(Loc.t("ХОДЫ"), 18)
	_moves_badge.add_child(_moves_title)
	moves_label = UiKit.label(str(int(data.get("moves", 0))), 62)
	_moves_badge.add_child(moves_label)
	_level_label = UiKit.label(Loc.t("Уровень %d") % level_n, 24)
	add_child(_level_label)
	pause_button = ChunkyButton.new()
	pause_button.setup("", "blue", 24, "pause", Vector2(82, 82))
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	add_child(pause_button)
	score_bar = ScoreBar.new()
	var st: Array = data.get("stars", [1000, 2000, 3000])
	score_bar.thresholds = st
	add_child(score_bar)
	_hint_pill = PanelContainer.new()
	_hint_pill.add_theme_stylebox_override("panel", UiKit.pill_style(Color(0.17, 0.08, 0.35, 0.85)))
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label = UiKit.label("", 26)
	_hint_pill.add_child(_hint_label)
	_hint_pill.visible = false
	add_child(_hint_pill)


func _build_boosters() -> void:
	_booster_box = UiKit.hbox(16)
	add_child(_booster_box)
	for id in Game.BOOSTERS:
		var b := ChunkyButton.new()
		b.setup("", "white", 30, id, Vector2(124, 124))
		b.click_sound = "click"
		b.pressed.connect(_on_booster_pressed.bind(id))
		_booster_box.add_child(b)
		booster_buttons[id] = b
	_refresh_boosters()


func _build_board() -> void:
	if not ResourceLoader.exists(BOARD_SCRIPT):
		push_warning("LevelScreen: Board не найден")
		return
	var script := load(BOARD_SCRIPT) as Script
	board = script.new() as Node2D
	add_child(board)
	move_child(board, 0)
	board.set("anim_speed", Game.anim_speed())
	board.set("shake_enabled", bool(Game.setting("shake")))
	_connect(board, "moves_changed", _on_moves_changed)
	_connect(board, "goals_changed", _on_goals_changed)
	_connect(board, "score_changed", _on_score_changed)
	_connect(board, "goal_hit", _on_goal_hit)
	_connect(board, "cascade_praise", _on_cascade)
	_connect(board, "special_triggered", _on_special)
	_connect(board, "pieces_cleared", Game.note_pieces)
	if not Game.boosters_changed.is_connected(_refresh_boosters):
		Game.boosters_changed.connect(_refresh_boosters)
	_connect(board, "booster_consumed", _on_booster_consumed)
	_connect(board, "booster_cancelled", _on_booster_cancelled)
	_connect(board, "level_won", _on_level_won)
	_connect(board, "level_failed", _on_level_failed)
	_connect(board, "sfx", Sfx.on_board_sfx)
	Game.settings_changed.connect(_apply_settings)


func _connect(obj: Object, sig: String, cb: Callable) -> void:
	if obj.has_signal(sig):
		obj.connect(sig, cb)


func _apply_settings() -> void:
	if board != null:
		board.set("anim_speed", Game.anim_speed())
		board.set("shake_enabled", bool(Game.setting("shake")))


# ---------------------------------------------------------------------
# Раскладка
# ---------------------------------------------------------------------

func panel_rect() -> Rect2:
	var w := minf(size.x - 20.0, 700.0)
	return Rect2((size.x - w) * 0.5, 12.0 + _shift, w, HUD_H)


func board_rect() -> Rect2:
	var top := HUD_H + 78.0
	var bottom := size.y - BOOSTER_H - 8.0
	return _rect_between(top, bottom)


func _rect_between(top: float, bottom: float) -> Rect2:
	var w := minf(size.x - 16.0, 820.0)
	return Rect2((size.x - w) * 0.5, top, w, maxf(100.0, bottom - top))


func _layout() -> void:
	if size.x <= 0 or _hud_bg == null:
		return
	_shift = 0.0
	var br := board_rect()
	# На высоких экранах поле упирается в ширину: подтягиваем панели к нему, чтобы не было дыр.
	if board != null and int(board.get("rows")) > 0:
		board.call("fit_to_rect", br)
		var bh := float(board.get("cell_size")) * (float(board.get("rows")) + 0.36)
		var extra := br.size.y - bh
		if extra > 24.0:
			_shift = extra * 0.42
			br = _rect_between(br.position.y + _shift, br.end.y - _shift)
	var pr := panel_rect()
	_hud_bg.position = pr.position
	_hud_bg.size = pr.size
	_hud_bg.queue_redraw()
	# цели — слева
	var goals_w := pr.size.x * 0.40
	_goals_box.position = Vector2(pr.position.x + 10, pr.position.y + 34)
	_goals_box.size = Vector2(goals_w, 100)
	# ходы — по центру
	var bsize := Vector2(160, 160)
	_moves_badge.size = bsize
	_moves_badge.position = Vector2(pr.get_center().x - bsize.x * 0.5, pr.position.y + 6)
	_moves_badge.pivot_offset = bsize * 0.5
	_moves_title.position = Vector2(0, 34)
	_moves_title.size = Vector2(bsize.x, 24)
	moves_label.position = Vector2(0, 54)
	moves_label.size = Vector2(bsize.x, 74)
	# справа — уровень и пауза
	var right_x := pr.end.x - pr.size.x * 0.30
	_level_label.position = Vector2(right_x, pr.position.y + 26)
	_level_label.size = Vector2(pr.size.x * 0.30 - 12, 34)
	pause_button.position = Vector2(pr.end.x - pr.size.x * 0.15 - 41, pr.position.y + 66)
	# очки
	score_bar.position = Vector2(pr.position.x + 40, pr.end.y + 6)
	score_bar.size = Vector2(pr.size.x - 80, 50)
	# поле
	if board != null:
		board.call("fit_to_rect", br)
	# бустеры
	var bw := 4.0 * 124.0 + 3.0 * 16.0
	_booster_box.size = Vector2(bw, 140)
	_booster_box.position = Vector2((size.x - bw) * 0.5, size.y - BOOSTER_H + 8 - _shift)
	_hint_pill.reset_size()
	_hint_pill.position = Vector2((size.x - _hint_pill.size.x) * 0.5, size.y - BOOSTER_H - 66 - _shift)
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.relayout()


## Фон панели целиком запекается (5 скруглённых прямоугольников + «ЦЕЛИ» → 1 текстура).
func _draw_hud_bg() -> void:
	var sz := _hud_bg.size
	if sz.x <= 0.0:
		return
	var pad := 10.0
	Baked.draw_baked(_hud_bg, "hud_bg:%.1f:%.1f" % [sz.x, sz.y], Rect2(-Vector2(pad, pad), sz + Vector2(pad, pad * 2.0)), func(ci: CanvasItem) -> void:
		ci.draw_set_transform(Vector2(pad, pad), 0.0, Vector2.ONE)
		_hud_bg_art(ci, sz))


static func _hud_bg_art(ci: CanvasItem, sz: Vector2) -> void:
	var r := Rect2(Vector2.ZERO, sz)
	UiKit.draw_round_rect(ci, Rect2(r.position + Vector2(0, 8), r.size), 34, Color(0.17, 0.05, 0.35, 0.3))
	UiKit.draw_round_rect(ci, r.grow(5), 38, Icons.OL)
	UiKit.draw_round_rect(ci, r, 34, Color("#7a4cff"))
	UiKit.draw_round_rect(ci, Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 20)), 28, Color("#fff7e8"))
	UiKit.draw_round_rect(ci, Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, 30)), 22, Color(1, 1, 1, 0.6))
	var f := UiKit.font(800)
	ci.draw_string(f, Vector2(24, 34), Loc.t("ЦЕЛИ"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK_SOFT)


## Значок ходов: две запечённые версии (синяя / красная при ≤5 ходах).
func _draw_moves_badge() -> void:
	var sz := _moves_badge.size
	var low := _moves_left <= 5
	Baked.draw_baked(_moves_badge, "moves_badge:%s:%.1f:%.1f" % [low, sz.x, sz.y], Rect2(Vector2.ZERO, sz + Vector2(0, 8)), func(ci: CanvasItem) -> void:
		_moves_badge_art(ci, sz * 0.5, low))


static func _moves_badge_art(ci: CanvasItem, c: Vector2, low: bool) -> void:
	var col := Color("#ff4d5e") if low else Color("#3fa9ff")
	ci.draw_circle(c + Vector2(0, 6), 74, Color(0.17, 0.05, 0.35, 0.35))
	ci.draw_circle(c, 74, Icons.OL)
	ci.draw_circle(c, 68, Color.WHITE)
	ci.draw_circle(c, 61, col.darkened(0.25))
	ci.draw_circle(c + Vector2(0, -4), 58, col)
	ci.draw_colored_polygon(Icons.ellipse_pts(c + Vector2(-14, -34), 30, 14, 20), Color(1, 1, 1, 0.35))


# ---------------------------------------------------------------------
# Сигналы Board
# ---------------------------------------------------------------------

func _on_moves_changed(m: int) -> void:
	if m < _moves_left and _moves_left > 0:
		moves_made += 1
		if tutorial != null and is_instance_valid(tutorial) and tutorial.mode == "swap":
			tutorial.dismiss()
	var was_low := _moves_left <= 5
	_moves_left = m
	moves_label.text = str(m)
	if (m <= 5) != was_low:
		_moves_badge.queue_redraw()
	var low := m <= 5
	if low:
		_start_moves_pulse()
	elif _moves_tween != null:
		_moves_tween.kill()
		_moves_tween = null
		_moves_badge.scale = Vector2.ONE
	if m > 0:
		UiKit.bounce(moves_label, 1.15, 0.2)


func _start_moves_pulse() -> void:
	if _moves_tween != null and _moves_tween.is_valid():
		return
	_moves_tween = UiKit.pulse_forever(_moves_badge, 1.09, 0.7)


func _on_goals_changed(goals_left: Dictionary) -> void:
	for k in goals_left.keys():
		var slot: GoalSlot = goal_slots.get(String(k))
		if slot != null and slot.remaining != int(goals_left[k]):
			# если иконка летит — счётчик обновится по прилёту, но не позже чем через 0.6 с
			slot.set_remaining(int(goals_left[k]), true)


func _on_score_changed(s: int) -> void:
	score_bar.set_score(s)


func _on_goal_hit(goal_key: String, from_world: Vector2) -> void:
	var slot: GoalSlot = goal_slots.get(goal_key)
	if slot == null or _flyers > 14:
		return
	var layer: Control = fx_root if fx_root != null else self
	var fly := UiKit.icon(GoalSlot.goal_icon_id(goal_key), 58)
	fly.size = Vector2(58, 58)
	layer.add_child(fly)
	var from := from_world - layer.global_position - fly.size * 0.5
	var to := slot.target_global() - layer.global_position - fly.size * 0.5
	fly.position = from
	_flyers += 1
	_fly_nodes.append(fly)
	var ctrl := from.lerp(to, 0.5) + Vector2(randf_range(-120, 120), -140)
	var tw := fly.create_tween()
	tw.tween_property(fly, "scale", Vector2.ONE * 1.3, 0.12)
	tw.parallel().tween_method(func(t: float) -> void:
		fly.position = from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t), 0.0, 1.0, 0.55 / maxf(0.5, Game.anim_speed())).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(fly, "scale", Vector2.ONE * 0.7, 0.08)
	tw.tween_callback(func() -> void:
		_flyers -= 1
		_fly_nodes.erase(fly)
		if is_instance_valid(slot) and slot.is_inside_tree():
			slot.hit()
		fly.queue_free())


## Летящие иконки живут в fx-слое main — убираем их при уходе с уровня.
func _exit_tree() -> void:
	for f in _fly_nodes:
		if is_instance_valid(f):
			f.queue_free()
	_fly_nodes.clear()
	_flyers = 0


## Уровень уже выигран логикой (идёт «Урожай!») или показан итог.
func is_game_won() -> bool:
	if board == null:
		return false
	var lg: Variant = board.get("logic")
	return finished or (lg != null and bool(lg.call("is_won")))


## Паузу можно открыть только во время обычной игры (не в финале и не после конца).
func can_pause() -> bool:
	if finished or board == null:
		return false
	if bool(board.get("_game_over")) or bool(board.get("_in_finale")):
		return false
	return not is_game_won()


func _process(_delta: float) -> void:
	if pause_button != null:
		var ok := can_pause()
		if pause_button.disabled == ok:
			pause_button.disabled = not ok
			pause_button.modulate.a = 1.0 if ok else 0.5


func _on_cascade(lvl: int, _pos: Vector2) -> void:
	Game.note_cascade(lvl)
	Bridge.send("cascade", {"level": lvl})


func _on_special(kind: String) -> void:
	Game.note_special(kind)
	Bridge.send("special", {"kind": kind})


func _on_level_won(result: Dictionary) -> void:
	if finished:
		return
	finished = true
	_set_booster_mode("")
	_close_tutorial()
	won.emit(result)


func _on_level_failed(result: Dictionary) -> void:
	if finished:
		return
	_set_booster_mode("")
	_close_tutorial()
	failed.emit(result)


func _close_tutorial() -> void:
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.dismiss()


## После «+5 ходов».
func continue_with_moves(n: int) -> void:
	extra_bought += 1
	if board != null:
		board.call("continue_with_moves", n)
	UiKit.bounce(_moves_badge, 1.3, 0.4)
	Sfx.play("unlock")


# ---------------------------------------------------------------------
# Бустеры
# ---------------------------------------------------------------------

func _refresh_boosters() -> void:
	for id in Game.BOOSTERS:
		var b: ChunkyButton = booster_buttons[id]
		var unlocked := Game.is_booster_unlocked(id)
		var cnt := Game.booster_count(id)
		if not unlocked:
			b.icon_node.icon_id = "lock"
			b.set_color("grey")
			b.set_badge(str(Game.booster_unlock_level(id)), Color("#857d99"))
			b.modulate = Color(1, 1, 1, 0.85)
		else:
			b.icon_node.icon_id = id
			b.set_color("gold" if active_booster == id else "white")
			b.set_badge(str(cnt) if cnt > 0 else "+", Color("#35d05c") if cnt > 0 else Color("#ff9f1c"))
			b.modulate = Color.WHITE


func _on_booster_pressed(id: String) -> void:
	if board == null or finished:
		return
	if not Game.is_booster_unlocked(id):
		toast(Loc.t("Откроется на уровне %d") % Game.booster_unlock_level(id))
		return
	if active_booster == id:
		board.call("cancel_booster")
		_set_booster_mode("")
		return
	if Game.booster_count(id) <= 0:
		_offer_booster(id)
		return
	if active_booster != "":
		board.call("cancel_booster")
	if bool(board.get("busy")):
		toast(Loc.t("Подожди, пока фигурки упадут"))
		return
	_set_booster_mode(id)
	board.call("begin_booster", id)


## Бустеров не осталось: окно покупки за монеты (пока фигурки падают или уровень решён — не мешаем).
func _offer_booster(id: String) -> void:
	if bool(board.get("busy")):
		toast(Loc.t("Подожди, пока фигурки упадут"))
		return
	var main := get_parent()
	while main != null and not main.has_method("offer_booster"):
		main = main.get_parent()
	if main != null:
		main.call("offer_booster", id)
	else:
		toast(Loc.t("Бустеры есть в сундуках и ежедневных наградах"))


func _set_booster_mode(id: String) -> void:
	active_booster = id
	_refresh_boosters()
	if id == "" or id == "shuffle":
		_hint_pill.visible = false
		return
	var hints := {"hammer": Loc.t("Молоток: выбери фигурку"), "rake": Loc.t("Грабли: выбери ряд"), "pitchfork": Loc.t("Вилы: выбери колонку")}
	_hint_label.text = String(hints.get(id, ""))
	_hint_pill.visible = true
	_layout()
	UiKit.pop_in(_hint_pill, 0.0, 0.7)
	var b: ChunkyButton = booster_buttons[id]
	UiKit.bounce(b, 1.15, 0.3)


func _on_booster_consumed(id: String) -> void:
	Game.consume_booster(id)
	Bridge.send("booster", {"id": id})
	Sfx.play("hammer" if id == "hammer" else "whoosh")
	_set_booster_mode("")


func _on_booster_cancelled(_id: String) -> void:
	_set_booster_mode("")


func toast(t: String) -> void:
	var main := get_parent()
	while main != null and not main.has_method("toast"):
		main = main.get_parent()
	if main != null:
		main.call("toast", t)


# ---------------------------------------------------------------------
# Туториалы
# ---------------------------------------------------------------------

func _maybe_tutorial() -> void:
	var queue: Array[String] = []
	if level_n <= 3 and not Game.was_seen("tut_swap"):
		queue.append("swap")
	var tut := String(data.get("tutorial", ""))
	if tut != "" and tut != "swap" and not Game.was_seen("tut_" + tut):
		queue.append(tut)
	if queue.is_empty():
		return
	await get_tree().create_timer(0.9, false).timeout
	_run_tutorials(queue, 0.3)


## Показывает туториалы по очереди. Следующая карточка появляется только после min_idle секунд
## спокойного поля без ходов игрока — чтобы не «съесть» его следующий свайп.
func _run_tutorials(queue: Array[String], min_idle: float = TUTORIAL_IDLE) -> void:
	if queue.is_empty() or not is_inside_tree() or finished:
		return
	var idle := 0.0
	var moves_seen := moves_made
	while idle < min_idle:
		await get_tree().process_frame
		if not is_inside_tree() or finished:
			return
		var busy_now := board != null and bool(board.get("busy"))
		if busy_now or moves_made != moves_seen or get_tree().paused or _has_popup():
			idle = 0.0
			moves_seen = moves_made
		else:
			idle += get_process_delta_time()
	var t: String = queue.pop_front()
	show_tutorial(t)
	tutorial.finished.connect(func() -> void: _run_tutorials(queue))


func _has_popup() -> bool:
	var m := get_parent()
	while m != null and not m.has_method("popup_count"):
		m = m.get_parent()
	return m != null and int(m.call("popup_count")) > 0


func show_tutorial(tut: String) -> void:
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.queue_free()
	tutorial = TutorialOverlay.new()
	tutorial.screen = self
	tutorial.mode = tut
	add_child(tutorial)
	Game.mark_seen("tut_" + tut)
