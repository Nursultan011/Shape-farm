class_name BuildingView
extends Control
## Анимированная иллюстрация постройки (для экрана фермы).

var index := 0
var stage_override := -1
var _t := 0.0


func _init(i: int = 0) -> void:
	index = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree() and get_global_rect().intersects(get_viewport_rect()):
		queue_redraw()


func _draw() -> void:
	var st := stage_override if stage_override >= 0 else Game.building_stage(index)
	BuildingArt.draw(self, index, st, size * 0.5 + Vector2(0, -4), minf(size.x, size.y) * 0.9, _t)
