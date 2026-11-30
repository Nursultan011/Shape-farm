class_name IconView
extends Control
## Контрол, рисующий процедурную иконку Icons по центру своего прямоугольника.

@export var icon_id := "star":
	set(v):
		icon_id = v
		queue_redraw()
var icon_rotation := 0.0:
	set(v):
		icon_rotation = v
		queue_redraw()
var icon_scale := 1.0:
	set(v):
		icon_scale = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5


func _draw() -> void:
	var s := minf(size.x, size.y) * icon_scale
	Icons.draw(self, icon_id, size * 0.5, s, icon_rotation)
