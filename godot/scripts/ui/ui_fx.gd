class_name UiFx
extends Control
## Лёгкие UI-частицы: искры-звёздочки, конфетти. Узел сам удаляется по окончании.

var _parts: Array[Dictionary] = []
var _gravity := 900.0
var _life_max := 1.2


static func burst(parent: Node, pos: Vector2, count: int = 14, colors: Array = [], power: float = 1.0) -> UiFx:
	var fx := UiFx.new()
	parent.add_child(fx)
	fx.position = Vector2.ZERO
	fx._gravity = 600.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if colors.is_empty():
		colors = [Color("#ffd23f"), Color.WHITE, Color("#fff09a")]
	for i in count:
		var a := rng.randf_range(0, TAU)
		var sp := rng.randf_range(220, 520) * power
		fx._parts.append({
			"p": pos, "v": Vector2(cos(a), sin(a)) * sp + Vector2(0, -120),
			"r": rng.randf_range(6, 13) * power, "c": colors[i % colors.size()], "life": rng.randf_range(0.5, 0.9),
			"rot": rng.randf_range(0, TAU), "spin": rng.randf_range(-8, 8), "kind": 0,
		})
	return fx


static func confetti(parent: Node, area: Rect2, count: int = 70) -> UiFx:
	var fx := UiFx.new()
	parent.add_child(fx)
	fx._gravity = 520.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), area.position.y + rng.randf_range(-80, 40))
		fx._parts.append({
			"p": p, "v": Vector2(rng.randf_range(-160, 160), rng.randf_range(-520, -120)),
			"r": rng.randf_range(7, 13), "c": Palette.piece(i), "life": rng.randf_range(1.4, 2.2),
			"rot": rng.randf_range(0, TAU), "spin": rng.randf_range(-10, 10), "kind": 1,
		})
	return fx


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full_rect(self)
	material = Baked.material()


## Белая 4-лучевая звёздочка радиуса 16 (тонируется цветом частицы) — одна текстура на все искры,
## прямоугольники текстур батчатся в один draw call вместо полигона на каждую искру.
static func _spark_tex(user: CanvasItem) -> Texture2D:
	return Baked.tex("uifx_spark", Vector2(34, 34), func(ci: CanvasItem) -> void:
		ci.draw_colored_polygon(Icons.star_pts(Vector2(17, 17), 16.0, 16.0 * 0.42, 4, 0.0), Color.WHITE), user)


func _process(delta: float) -> void:
	var alive := false
	for p in _parts:
		var life: float = p["life"]
		if life <= 0.0:
			continue
		alive = true
		p["life"] = life - delta
		var v: Vector2 = p["v"]
		v.y += _gravity * delta
		v *= 1.0 - delta * (1.2 if int(p["kind"]) == 1 else 0.6)
		p["v"] = v
		p["p"] = (p["p"] as Vector2) + v * delta
		p["rot"] = float(p["rot"]) + float(p["spin"]) * delta
	if not alive:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var life: float = p["life"]
		if life <= 0.0:
			continue
		var a := clampf(life * 2.5, 0.0, 1.0)
		var c: Color = p["c"]
		c.a = a
		var pos: Vector2 = p["p"]
		var r: float = p["r"]
		if int(p["kind"]) == 1:
			draw_set_transform(pos, float(p["rot"]), Vector2(1.0, absf(sin(float(p["rot"]) * 1.7)) + 0.25))
			draw_rect(Rect2(-r, -r * 0.6, r * 2.0, r * 1.2), c)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var t := _spark_tex(self)
			if t != null:
				var k := r / 16.0
				draw_set_transform(pos, float(p["rot"]), Vector2(k, k))
				draw_texture_rect(t, Rect2(-17, -17, 34, 34), false, c)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_colored_polygon(Icons.star_pts(pos, r, r * 0.42, 4, float(p["rot"])), c)
