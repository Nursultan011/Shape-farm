class_name TutorialOverlay
extends Control
## Обучающий оверлей: затемнение с «окном» на важной области, рука-указатель и короткий текст.
## Режим "swap" пропускает ввод к полю (рука показывает ход из logic.find_hint()) и исчезает
## после первого хода. Остальные режимы — модальные карточки с иллюстрацией, закрываются тапом.

const TEXTS := {
	"swap": "Поменяй местами две соседние фигурки, чтобы собрать 3 в ряд!",
	"rocket": "Собери 4 в ряд — получится ракета! Тапни по ней или сдвинь, и она расчистит линию.",
	"bomb": "Собери фигурки уголком или буквой Т — получится бомба!",
	"propeller": "Собери квадрат 2×2 — получится пропеллер. Он сам летит к цели!",
	"rainbow": "Собери 5 в ряд — радужный шар! Поменяй его с фигуркой, и исчезнут все такого цвета.",
	"hay": "Тюки сена ломаются от матчей рядом с ними.",
	"ice": "Лёд трескается от матчей прямо в нём. Замёрзшие фигурки двигать нельзя.",
	"grass": "Делай матчи на грядках, чтобы вырастить траву везде, где нужно!",
	"carrot": "Опусти морковки на самый низ поля — убирай фигурки под ними!",
	"booster": "Бустеры внизу экрана помогают в трудную минуту и не тратят ходы!",
	"score": "Набери нужное количество очков. Чем больше комбо — тем быстрее!",
}

signal finished

var screen: LevelScreen
var mode := "swap"
var _hole := Rect2()
var _has_hole := false
var _hand: IconView
var _card: PanelContainer
var _t := 0.0
var _hint: Array = []
var _closing := false
var _frame: Control        ## пульсирующая рамка «окна» — рисуется один раз, пульс через scale


class _Frame extends Control:
	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.TRANSPARENT
		sb.set_border_width_all(6)
		sb.border_color = Color("#ffd23f")
		sb.set_corner_radius_all(18)
		sb.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _ready() -> void:
	UiKit.full_rect(self)
	# Первые 300 мс оверлей прозрачен для ввода: начатый свайп игрока не «съедается».
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode != "swap":
		get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _closing:
				mouse_filter = Control.MOUSE_FILTER_STOP)
	_frame = _Frame.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.visible = false
	add_child(_frame)
	_hand = UiKit.icon("hand", 96)
	_hand.size = Vector2(96, 96)
	add_child(_hand)
	_build_card()
	if mode == "swap" and screen != null and screen.board != null:
		var lg: Variant = screen.board.get("logic")
		if lg != null:
			_hint = lg.call("find_hint")
	relayout()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	UiKit.pop_in(_card, 0.1, 0.6)


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.panel_style())
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var v := UiKit.vbox(12)
	_card.add_child(v)
	if mode != "swap":
		var ill := Control.new()
		ill.custom_minimum_size = Vector2(440, 110)
		ill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ill.draw.connect(_draw_illustration.bind(ill))
		v.add_child(ill)
	var l := UiKit.ink_label(Loc.t(String(TEXTS.get(mode, "Собери все цели уровня, пока не кончились ходы!"))), 28, Palette.INK, true)
	l.custom_minimum_size = Vector2(460, 0)
	v.add_child(l)
	if mode != "swap":
		var tap := UiKit.label(Loc.t("Нажми, чтобы продолжить"), 20, Color("#ffd23f"))
		v.add_child(tap)
		UiKit.pulse_forever(tap, 1.06, 1.0)


func relayout() -> void:
	if screen == null:
		return
	var origin := global_position
	_has_hole = false
	match mode:
		"swap":
			if _hint.size() >= 1 and screen.board != null:
				var a: Vector2 = screen.board.call("cell_world_center", _hint[0]) - origin
				var b: Vector2 = a
				if _hint.size() >= 2:
					b = screen.board.call("cell_world_center", _hint[1]) - origin
				var cs := float(screen.board.get("cell_size")) * screen.board.scale.x
				_hole = Rect2(a, Vector2.ZERO).expand(b).grow(cs * 0.6)
				_has_hole = true
		"booster":
			if screen._booster_box != null:
				_hole = Rect2(screen._booster_box.global_position - origin, screen._booster_box.size).grow(14)
				_has_hole = true
		"hay", "ice", "grass", "carrot", "score":
			_hole = Rect2(screen._goals_box.global_position - origin, screen._goals_box.size).grow(12)
			_has_hole = true
	_card.reset_size()
	var cw := minf(size.x - 40.0, 560.0)
	_card.custom_minimum_size.x = cw
	_card.reset_size()
	var y := size.y - LevelScreen.BOOSTER_H - _card.size.y - 20.0
	if mode == "booster":
		y = _hole.position.y - _card.size.y - 130.0
	elif mode == "swap" and _has_hole:
		# карточку — подальше от подсказки
		y = _hole.end.y + 70.0 if _hole.get_center().y < size.y * 0.5 else _hole.position.y - _card.size.y - 70.0
		y = clampf(y, 200.0, size.y - _card.size.y - 20.0)
	_card.position = Vector2((size.x - _card.size.x) * 0.5, y)
	_card.pivot_offset = _card.size * 0.5
	_frame.visible = _has_hole
	if _has_hole:
		var fr := _hole.grow(4.0)
		_frame.position = fr.position
		_frame.size = fr.size
		_frame.pivot_offset = fr.size * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _has_hole:
		var p := Vector2.ZERO
		if mode == "swap" and _hint.size() >= 2 and screen != null and screen.board != null:
			var a: Vector2 = screen.board.call("cell_world_center", _hint[0]) - global_position
			var b: Vector2 = screen.board.call("cell_world_center", _hint[1]) - global_position
			var k := clampf(fposmod(_t, 1.6) / 1.0, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			p = a.lerp(b, k)
		elif mode == "booster":
			p = _hole.get_center() + Vector2(0, -10) + Vector2(0, -absf(sin(_t * 4.0)) * 16)
		else:
			p = _hole.get_center() + Vector2(30, _hole.size.y * 0.3) + Vector2(0, -absf(sin(_t * 4.0)) * 12)
		_hand.visible = true
		_hand.position = p - Vector2(48, -10)
		# пульс рамки: как прежний grow(4 + sin*2), но через scale (без перерисовки)
		var pulse := 4.0 + sin(_t * 5.0) * 2.0
		var fs := _hole.size + Vector2(8, 8)
		_frame.scale = (_hole.size + Vector2(pulse, pulse) * 2.0) / Vector2(maxf(fs.x, 1.0), maxf(fs.y, 1.0))
	else:
		_hand.visible = false


func _draw() -> void:
	var dim := Color(0.1, 0.02, 0.22, 0.6 if mode != "swap" else 0.45)
	if not _has_hole:
		draw_rect(Rect2(Vector2.ZERO, size), dim)
		return
	var h := _hole
	draw_rect(Rect2(0, 0, size.x, h.position.y), dim)
	draw_rect(Rect2(0, h.end.y, size.x, size.y - h.end.y), dim)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dim)
	draw_rect(Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y), dim)


func _draw_illustration(ci: Control) -> void:
	var c := ci.size * 0.5
	var s := 62.0
	var pa := Icons.piece_art()
	var piece := func(idx: int, sp: int, p: Vector2, sz: float) -> void:
		if pa != null:
			pa.call("draw_piece", ci, idx, sp, p, sz, _t)
		else:
			Icons.draw_goal(ci, "c%d" % idx, p, sz)
	var arrow := func(p: Vector2) -> void:
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -14), p + Vector2(12, 0), p + Vector2(-16, 14)]), Color("#ff9f1c"))
	match mode:
		"rocket":
			for i in 4:
				piece.call(0, 0, c + Vector2(-190 + i * 56, 0), s * 0.85)
			arrow.call(c + Vector2(60, 0))
			piece.call(0, 1, c + Vector2(140, 0), s * 1.15)
		"bomb":
			var cells := [Vector2(0, -1), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(2, 1)]
			for q in cells:
				piece.call(1, 0, c + Vector2(-170, -20) + (q as Vector2) * 38.0, s * 0.6)
			arrow.call(c + Vector2(40, 0))
			piece.call(1, 3, c + Vector2(140, 0), s * 1.15)
		"propeller":
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				piece.call(2, 0, c + Vector2(-150, -22) + (q as Vector2) * 46.0, s * 0.72)
			arrow.call(c + Vector2(30, 0))
			piece.call(2, 4, c + Vector2(140, 0), s * 1.15)
		"rainbow":
			for i in 5:
				piece.call(3, 0, c + Vector2(-200 + i * 46, 0), s * 0.7)
			arrow.call(c + Vector2(60, 0))
			piece.call(3, 5, c + Vector2(150, 0), s * 1.15)
		"hay", "ice", "grass", "carrot":
			Icons.draw_goal(ci, mode, c, 100)
		"booster":
			for i in 4:
				Icons.draw(ci, Game.BOOSTERS[i], c + Vector2(-150 + i * 100, 0), 84)
		_:
			Icons.draw(ci, "star", c, 90)


func _gui_input(ev: InputEvent) -> void:
	if mode == "swap":
		return
	if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
		accept_event()
		dismiss()


func dismiss() -> void:
	if _closing:
		return
	_closing = true
	finished.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
