class_name GradientBand
extends Control
## Вертикальная градиентная полоса (затемнение под панелями).

var colors: Array = [Color(0, 0, 0, 0.4), Color(0, 0, 0, 0)]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var a: Color = colors[0]
	var b: Color = colors[1]
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([a, a, b, b]))
