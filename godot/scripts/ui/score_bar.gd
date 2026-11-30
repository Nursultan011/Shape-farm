class_name ScoreBar
extends Control
## Полоса очков с тремя отметками-звёздами (пороги level.stars).

var thresholds: Array = [1000, 2000, 3000]
var score := 0
var _shown := 0.0
var _reached := 0
var _star_pop: Array[float] = [0.0, 0.0, 0.0]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(200, 40)
	material = Baked.material()


func _ready() -> void:
	Baked.watch(self)


func max_value() -> float:
	return maxf(1.0, float(thresholds[thresholds.size() - 1]) * 1.06)


func set_score(v: int) -> void:
	score = v


## Перерисовка только пока полоса «доезжает» до счёта или прыгает звезда.
func _process(delta: float) -> void:
	var target := float(score)
	var animating := absf(_shown - target) > 0.0
	for i in 3:
		if _star_pop[i] > 0.0:
			animating = true
	if not animating:
		return
	if absf(_shown - target) > 0.5:
		_shown = lerpf(_shown, target, minf(1.0, delta * 6.0))
		if absf(_shown - target) < 2.0:
			_shown = target
	var reached := 0
	for i in thresholds.size():
		if _shown >= float(thresholds[i]):
			reached = i + 1
	if absf(_shown - target) <= 0.5:
		_shown = target
	if reached > _reached:
		for i in range(_reached, reached):
			_star_pop[i] = 1.0
			Sfx.play("star", 1.0 + i * 0.12, -4.0)
		_reached = reached
	for i in 3:
		_star_pop[i] = maxf(0.0, _star_pop[i] - delta * 2.5)
	queue_redraw()


func stars_reached() -> int:
	return _reached


func _draw() -> void:
	var h := 22.0
	var y := size.y * 0.5 - h * 0.5
	var r := Rect2(4, y, size.x - 8, h)
	UiKit.draw_round_rect(self, r.grow(4), 15, Color(Icons.OL, 0.85))
	UiKit.draw_round_rect(self, r, 11, Color(1, 1, 1, 0.55))
	var k := clampf(_shown / max_value(), 0.0, 1.0)
	if k > 0.01:
		var fr := Rect2(r.position, Vector2(maxf(h, r.size.x * k), h))
		UiKit.draw_round_rect(self, fr, 11, Color("#ffc21f"))
		UiKit.draw_round_rect(self, Rect2(fr.position + Vector2(6, 3), Vector2(fr.size.x - 12, 6)), 3, Color(1, 1, 1, 0.55))
	for i in thresholds.size():
		var x := r.position.x + r.size.x * clampf(float(thresholds[i]) / max_value(), 0.0, 1.0)
		var s := 40.0 * (1.0 + _star_pop[i] * 0.6)
		_draw_pop_star(i, Vector2(x - 4, size.y * 0.5 - 2), s)


## Звезда во время «прыжка»: та же запечённая иконка 40px, увеличенная через transform.
func _draw_pop_star(i: int, c: Vector2, s: float) -> void:
	var k := s / 40.0
	draw_set_transform(c, 0.0, Vector2(k, k))
	Baked.draw_icon(self, "star" if i < _reached else "star_empty", Vector2.ZERO, 40.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
