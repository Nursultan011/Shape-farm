class_name IconView
extends Control
## Контрол, рисующий процедурную иконку Icons по центру своего прямоугольника.
## Иконка запекается в текстуру (Baked/ArtCache) — один draw call; перерисовка только при смене
## id/размера, поворот/масштаб анимаций — через transform узла.

@export var icon_id := "star":
	set(v):
		if v == icon_id:
			return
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
	material = Baked.material()


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	Baked.watch(self)


func _draw() -> void:
	var s := minf(size.x, size.y) * icon_scale
	if s <= 0.5:
		return
	Baked.draw_icon(self, icon_id, size * 0.5, s, icon_rotation)
