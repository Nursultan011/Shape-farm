class_name Piece
extends Node2D
## Одна фигурка на поле. Рисуется через PieceArt; все анимации — твины.
## Позиция узла = центр клетки. Все длительности делятся на speed.

signal finished

var color_idx: int = 0
var special: int = 0
var cell: Vector2i = Vector2i.ZERO
var size: float = 72.0
var speed: float = 1.0
## Атлас запечённых спрайтов (Board выставляет); null → процедурная отрисовка PieceArt.
var atlas: PieceAtlas

## Сплющивание (пивот — низ фигурки).
var squash: Vector2 = Vector2.ONE:
	set(v):
		if squash != v:
			squash = v
			queue_redraw()
## Дополнительный «выпуклый» масштаб рисунка (пульс выбора/подсказки).
var pulse: float = 1.0:
	set(v):
		if pulse != v:
			pulse = v
			queue_redraw()
var selected: bool = false:
	set(v):
		selected = v
		_update_process()
		queue_redraw()
		if not v:
			pulse = 1.0
var hinting: bool = false:
	set(v):
		hinting = v
		_hint_t = 0.0
		_update_process()
		if not v:
			rotation = 0.0
			pulse = 1.0

## Ждёт смены вида (transform/shuffle ещё не дошли до set_look).
var pending_look: bool = false
var _pending_color: int = 0
var _pending_special: int = 0
var _t: float = 0.0
var _hint_t: float = 0.0
var _move_tween: Tween
var _fx_tween: Tween


func setup(p_color: int, p_special: int, p_cell: Vector2i, p_size: float) -> void:
	color_idx = p_color
	special = p_special
	cell = p_cell
	size = p_size
	_t = randf() * 10.0
	_update_process()
	queue_redraw()


func set_look(p_color: int, p_special: int) -> void:
	pending_look = false
	color_idx = p_color
	special = p_special
	_update_process()
	queue_redraw()


func is_animated_look() -> bool:
	return special != 0 or color_idx == PieceArt.CARROT_COLOR


func _update_process() -> void:
	set_process(is_animated_look() or selected or hinting)


func _process(delta: float) -> void:
	_t += delta
	if selected:
		pulse = 1.0 + 0.07 * sin(_t * 10.0)
	if hinting:
		_hint_t += delta
		var cyc := fmod(_hint_t, 1.6)
		if cyc < 0.6:
			var k := cyc / 0.6
			rotation = sin(k * TAU * 2.0) * 0.16 * (1.0 - k)
			pulse = 1.0 + 0.08 * sin(k * PI)
		elif pulse != 1.0 or rotation != 0.0:
			rotation = 0.0
			pulse = 1.0
	if is_animated_look():
		queue_redraw()


func _draw() -> void:
	var sx := squash.x * pulse
	var sy := squash.y * pulse
	var half := size * 0.42
	if atlas != null and atlas.is_ready():
		var k := size / atlas.size
		var xf := Transform2D(0.0, Vector2(sx * k, sy * k), 0.0, Vector2(0, half * (1.0 - sy)))
		if selected:
			atlas.draw_selection(self, xf)
		atlas.draw_piece(self, color_idx, special, xf, _t)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	draw_set_transform(Vector2(0, half * (1.0 - sy)), 0.0, Vector2(sx, sy))
	if selected:
		draw_circle(Vector2.ZERO, size * 0.52, Color(1, 1, 1, 0.35))
		draw_arc(Vector2.ZERO, size * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.9), size * 0.05, true)
	PieceArt.draw_piece(self, color_idx, special, Vector2.ZERO, size, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _new_move_tween() -> Tween:
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = create_tween()
	return _move_tween


func _new_fx_tween() -> Tween:
	if _fx_tween and _fx_tween.is_valid():
		_fx_tween.kill()
	if pending_look:
		# прерванное превращение: применить вид сразу, чтобы не разойтись с логикой
		set_look(_pending_color, _pending_special)
		scale = Vector2.ONE
		rotation = 0.0
		modulate = Color.WHITE
	_fx_tween = create_tween()
	return _fx_tween


func _d(t: float) -> float:
	return t / maxf(0.01, speed)


## Появление на старте уровня (pop-in).
func appear(delay: float = 0.0) -> void:
	scale = Vector2.ZERO
	var tw := _new_fx_tween()
	tw.tween_interval(_d(delay))
	tw.tween_property(self, "scale", Vector2.ONE, _d(0.32)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Падение к to_pos с ускорением, потом сплющивание-отскок. Возвращает полную длительность.
func fall_to(to_pos: Vector2, delay: float, dur: float) -> float:
	var tw := _new_move_tween()
	if delay > 0.0:
		tw.tween_interval(_d(delay))
	tw.tween_property(self, "position", to_pos, _d(dur)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "squash", Vector2(1.14, 0.84), _d(0.06)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "squash", Vector2(0.95, 1.06), _d(0.07)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "squash", Vector2.ONE, _d(0.07)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return _d(delay + dur + 0.2)


func swap_to(to_pos: Vector2, dur: float = 0.15) -> void:
	var tw := _new_move_tween()
	tw.tween_property(self, "position", to_pos, _d(dur)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var ft := _new_fx_tween()
	ft.tween_property(self, "pulse", 1.12, _d(dur * 0.5))
	ft.tween_property(self, "pulse", 1.0, _d(dur * 0.5))


## Соскальзывание по диагонали: x — плавно, y — с ускорением (дуга), потом отскок.
func slide_to(to_pos: Vector2, delay: float, dur: float) -> float:
	var tw := _new_move_tween()
	if delay > 0.0:
		tw.tween_interval(_d(delay))
	tw.tween_property(self, "position:x", to_pos.x, _d(dur)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "position:y", to_pos.y, _d(dur)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation", signf(to_pos.x - position.x) * 0.25, _d(dur * 0.5))
	tw.tween_callback(func() -> void: position = to_pos)
	tw.tween_property(self, "rotation", 0.0, _d(0.08))
	tw.parallel().tween_property(self, "squash", Vector2(1.12, 0.86), _d(0.06))
	tw.tween_property(self, "squash", Vector2.ONE, _d(0.1)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return _d(delay + dur + 0.16)


func _expect_look(p_color: int, p_special: int) -> void:
	pending_look = true
	_pending_color = p_color
	_pending_special = p_special


## Неудачный свап: туда и обратно + покачивание.
func bad_swap(to_pos: Vector2) -> void:
	var home := position
	var tw := _new_move_tween()
	tw.tween_property(self, "position", home.lerp(to_pos, 0.55), _d(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home, _d(0.14)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "rotation", 0.14, _d(0.05))
	tw.tween_property(self, "rotation", -0.1, _d(0.07))
	tw.tween_property(self, "rotation", 0.0, _d(0.06))


## Исчезновение: удар-масштаб + сжатие + исчезание. Удаляет узел.
func pop(delay: float = 0.0) -> void:
	var tw := _new_fx_tween()
	if delay > 0.0:
		tw.tween_interval(_d(delay))
	tw.tween_property(self, "modulate", Color(2.2, 2.2, 2.2, 1.0), _d(0.04))
	tw.parallel().tween_property(self, "scale", Vector2(1.22, 1.22), _d(0.06)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ZERO, _d(0.13)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate", Color(1.6, 1.6, 1.6, 0.0), _d(0.13))
	tw.tween_callback(_finish_free)


## Втягивание в клетку, где рождается спец-фигурка.
func suck_to(to_pos: Vector2, dur: float = 0.15) -> void:
	z_index = 1
	var tw := _new_move_tween()
	tw.tween_property(self, "position", to_pos, _d(dur)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector2(0.55, 0.55), _d(dur))
	tw.parallel().tween_property(self, "modulate", Color(1.8, 1.8, 1.8, 0.6), _d(dur))
	tw.tween_callback(_finish_free)


## Улетает вверх и исчезает (морковка собрана).
func collect_up(dist: float) -> void:
	z_index = 2
	var tw := _new_move_tween()
	tw.tween_property(self, "scale", Vector2(1.3, 1.3), _d(0.12)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", position + Vector2(0, -dist), _d(0.35)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, _d(0.35))
	tw.tween_callback(_finish_free)


## Рождение спец-фигурки / превращение: вспышка + «пружинка».
func transform_to(p_color: int, p_special: int, delay: float = 0.0) -> void:
	var tw := _new_fx_tween()
	_expect_look(p_color, p_special)
	if delay > 0.0:
		tw.tween_interval(_d(delay))
	tw.tween_property(self, "scale", Vector2(0.6, 0.6), _d(0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate", Color(2.4, 2.4, 2.4, 1.0), _d(0.08))
	tw.tween_callback(set_look.bind(p_color, p_special))
	tw.tween_property(self, "scale", Vector2.ONE, _d(0.35)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate", Color.WHITE, _d(0.25))


## Новая спец-фигурка появляется в клетке (после втягивания).
func spawn_special(delay: float = 0.0) -> void:
	scale = Vector2.ZERO
	modulate = Color(2.5, 2.5, 2.5, 1.0)
	var tw := _new_fx_tween()
	if delay > 0.0:
		tw.tween_interval(_d(delay))
	tw.tween_property(self, "scale", Vector2(1.35, 1.35), _d(0.1)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, _d(0.35)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate", Color.WHITE, _d(0.3))


## Перемешивание: сжаться-повернуться, сменить цвет, вернуться.
func shuffle_to(p_color: int, delay: float) -> void:
	var tw := _new_fx_tween()
	_expect_look(p_color, special)
	tw.tween_interval(_d(delay))
	tw.tween_property(self, "scale", Vector2(0.15, 0.15), _d(0.18)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation", PI, _d(0.18))
	tw.tween_callback(set_look.bind(p_color, _pending_special))
	tw.tween_property(self, "scale", Vector2.ONE, _d(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", TAU, _d(0.3))
	tw.tween_callback(func() -> void: rotation = 0.0)


## Удар по фигурке подо льдом (лёд треснул, фигурка осталась).
func jolt() -> void:
	var tw := _new_fx_tween()
	tw.tween_property(self, "squash", Vector2(1.1, 0.9), _d(0.05))
	tw.tween_property(self, "squash", Vector2.ONE, _d(0.12)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_free() -> void:
	finished.emit()
	queue_free()
