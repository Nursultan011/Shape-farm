class_name FarmProp
extends Node2D
## Предмет на ферме: спрайт атласа с опорной точкой на земле. Порядок перекрытия даёт y-сортировка
## родителя. Животные гуляют внутри своего прямоугольника клеток — меняется только transform.

var art := ""
var decor_id := ""            ## украшение из магазина, которому принадлежит предмет
var lift := 0.0               ## приподнять рисунок, не меняя порядок (шар, радуга)
var area := Rect2()           ## прогулка: прямоугольник в клетках от origin
var origin := Vector2.ZERO
var speed := 0.7              ## клеток в секунду
var jump := 0.0
var _at := Vector2.ZERO
var _goal := Vector2.ZERO
var _wait := 0.0
var _t := 0.0
var _hop := 0.0
var _flip := 1.0


func _init(id: String) -> void:
	art = id


func walk(center: Vector2, box: Rect2) -> void:
	origin = center
	area = box
	_at = box.position + box.size * Vector2(randf(), randf())
	_goal = _at
	_wait = randf() * 3.0
	_t = randf() * 10.0
	position = origin + FarmArt.grid(_at.x, _at.y)


func _draw() -> void:
	FarmArt.draw(self, art, Vector2(0, -lift - _hop))


func animate(delta: float) -> void:
	_t += delta
	var hop := 0.0
	if art == "balloon":
		position.x = origin.x + sin(_t * 0.3) * 60.0
		hop = sin(_t * 0.8) * 14.0
	elif area.has_area() or area.size != Vector2.ZERO:
		if _wait > 0.0:
			_wait -= delta
			if art == "duck":
				hop = sin(_t * 2.0) * 1.5
		elif _at.distance_to(_goal) < 0.05:
			_goal = area.position + area.size * Vector2(randf(), randf())
			_wait = randf_range(1.0, 4.5)
		else:
			_at = _at.move_toward(_goal, speed * delta)
			var p := origin + FarmArt.grid(_at.x, _at.y)
			if absf(p.x - position.x) > 0.01:
				_flip = 1.0 if p.x > position.x else -1.0
			position = p
			hop = 0.0 if art == "duck" else absf(sin(_t * 9.0)) * 4.0
	if jump > 0.0:
		jump = maxf(0.0, jump - delta)
		hop += absf(sin(jump * TAU * 1.25)) * 24.0
	if scale.x != _flip and absf(scale.x) == 1.0:
		scale.x = _flip
	if absf(hop - _hop) > 0.4:
		_hop = hop
		queue_redraw()


func hit(pt: Vector2) -> bool:
	var r := FarmArt.rect_of(art)
	r.position.y -= lift
	return Rect2(position + r.position, r.size).grow(-10).has_point(pt)
