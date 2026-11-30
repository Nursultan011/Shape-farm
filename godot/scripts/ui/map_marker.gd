class_name MapMarker
extends Control
## Маркер текущего уровня на карте: пульсирующие кольца и подпрыгивающий аватар фермера.

var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for k in 2:
		var ph := fposmod(_t * 0.8 + k * 0.5, 1.0)
		var r := 54.0 + ph * 40.0
		draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(1, 1, 1, (1.0 - ph) * 0.85), 7.0 * (1.0 - ph) + 1.0, true)
	var bob := -absf(sin(_t * 3.2)) * 14.0
	var pin := Vector2(0, -112 + bob)
	# тень
	var sh := 1.0 - absf(bob) / 30.0
	draw_colored_polygon(Icons.ellipse_pts(Vector2(0, -58), 20 * sh, 6 * sh, 16), Color(0, 0, 0, 0.18))
	# булавка
	draw_colored_polygon(PackedVector2Array([pin + Vector2(-20, 24), pin + Vector2(0, 54), pin + Vector2(20, 24)]), Icons.OL)
	draw_colored_polygon(PackedVector2Array([pin + Vector2(-14, 24), pin + Vector2(0, 46), pin + Vector2(14, 24)]), Color.WHITE)
	draw_circle(pin, 44, Icons.OL)
	draw_circle(pin, 39, Color.WHITE)
	draw_circle(pin, 34, Color("#7fd8ff"))
	Icons.draw(self, "avatar", pin + Vector2(0, 4), 66)
