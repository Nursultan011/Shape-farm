class_name DecorView
extends Control
## Спрайт украшения, вписанный в прямоугольник (карточка магазина).

var decor_id := ""


func _init(id: String = "") -> void:
	decor_id = id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var id := String(FarmArt.DECOR_ICON.get(decor_id, decor_id))
	if size.x < 2.0 or not FarmArt.has(id):
		return
	var r := FarmArt.rect_of(id)
	var k := minf(minf(size.x / r.size.x, size.y / r.size.y), 1.3)
	FarmArt.draw(self, id, size * 0.5 - r.get_center() * k, k)
