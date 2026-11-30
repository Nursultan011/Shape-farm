class_name Fx
extends Node2D
## Лёгкая система эффектов поля: частицы, ударные волны, лучи, летящие ракеты/пропеллеры,
## вспышки, плавающие очки и хвалебные надписи. Всё рисуется в одном _draw().
## Частицы, вспышки, лучи и шлейфы — спрайты из одной запечённой текстуры (FxAtlas), поэтому
## Godot батчит их в единицы draw call; летящие ракеты/пропеллеры — из атласа фигурок.
## Без запекания (headless) — процедурный fallback. Тексты — в дочернем узле (обычное смешивание).

const K_DOT := 0
const K_STAR := 1
const K_SHARD := 2
const K_STRAW := 3
const K_LEAF := 4

## Множитель скорости (Board выставляет anim_speed).
var speed: float = 1.0
## Базовый размер клетки — от него масштабируются частицы и тексты.
var unit: float = 72.0

var _parts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _flyers: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _time: float = 0.0
var _font: Font
var _bold: FontVariation
var _text_layer: Node2D
var _atlas: FxAtlas

const MAX_PARTS := 320

static var _shared_font: FontVariation


static func bold_font() -> Font:
	if _shared_font == null:
		_shared_font = FontVariation.new()
		_shared_font.base_font = ThemeDB.fallback_font
		_shared_font.variation_embolden = 0.9
	return _shared_font


func _init() -> void:
	material = BakedTex.material()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_text_layer = Node2D.new()
	_text_layer.name = "Texts"
	_text_layer.use_parent_material = false
	_text_layer.material = CanvasItemMaterial.new()
	_text_layer.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	add_child(_text_layer)
	_text_layer.draw.connect(_draw_texts)


func _ready() -> void:
	_bold = bold_font() as FontVariation
	_font = _bold
	set_process(false)


func _wake() -> void:
	set_process(true)


func is_idle() -> bool:
	return _parts.is_empty() and _rings.is_empty() and _beams.is_empty() and _flyers.is_empty() \
		and _texts.is_empty() and _flashes.is_empty()


func clear_all() -> void:
	_parts.clear()
	_rings.clear()
	_beams.clear()
	_flyers.clear()
	_texts.clear()
	_flashes.clear()
	queue_redraw()
	_text_layer.queue_redraw()


func _add_part(d: Dictionary) -> void:
	if _parts.size() >= MAX_PARTS:
		_parts.remove_at(0)
	_parts.append(d)
	_wake()


# ---------------------------------------------------------------------------------------------
# Генераторы
# ---------------------------------------------------------------------------------------------

func burst(pos: Vector2, col: Color, count: int = 9, power: float = 1.0) -> void:
	for i in count:
		var a := randf() * TAU
		var v := Vector2.from_angle(a) * unit * randf_range(2.0, 5.5) * power
		_add_part({"p": pos + Vector2.from_angle(a) * unit * 0.15, "v": v + Vector2(0, -unit * 1.5),
			"g": unit * 14.0, "life": 0.0, "max": randf_range(0.35, 0.6), "s": unit * randf_range(0.07, 0.13),
			"c": col.lightened(randf_range(0.0, 0.35)), "k": K_SHARD if i % 3 != 0 else K_DOT,
			"rot": randf() * TAU, "rv": randf_range(-12.0, 12.0), "drag": 2.2})
	for i in maxi(2, count / 3):
		var a2 := randf() * TAU
		_add_part({"p": pos, "v": Vector2.from_angle(a2) * unit * randf_range(1.5, 3.5) * power, "g": 0.0,
			"life": 0.0, "max": randf_range(0.3, 0.5), "s": unit * randf_range(0.10, 0.17), "c": Color.WHITE,
			"k": K_STAR, "rot": 0.0, "rv": 0.0, "drag": 4.0})


func sparkles(pos: Vector2, count: int = 6, col: Color = Color.WHITE, spread: float = 0.5) -> void:
	for i in count:
		var a := randf() * TAU
		_add_part({"p": pos + Vector2.from_angle(a) * unit * randf_range(0.0, spread), "v": Vector2(0, -unit * randf_range(0.3, 1.2)),
			"g": 0.0, "life": 0.0, "max": randf_range(0.4, 0.8), "s": unit * randf_range(0.08, 0.16), "c": col,
			"k": K_STAR, "rot": 0.0, "rv": 0.0, "drag": 1.0})


func debris(pos: Vector2, kind: int, col: Color, count: int = 8) -> void:
	for i in count:
		var a := -PI * 0.5 + randf_range(-1.3, 1.3)
		_add_part({"p": pos + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)) * unit,
			"v": Vector2.from_angle(a) * unit * randf_range(2.0, 5.0), "g": unit * 16.0, "life": 0.0,
			"max": randf_range(0.45, 0.75), "s": unit * randf_range(0.08, 0.16), "c": col.lightened(randf_range(-0.1, 0.3)),
			"k": kind, "rot": randf() * TAU, "rv": randf_range(-10.0, 10.0), "drag": 1.5})


func ring(pos: Vector2, radius: float, col: Color, dur: float = 0.4, width: float = 0.0) -> void:
	_rings.append({"p": pos, "r": radius, "c": col, "life": 0.0, "max": dur, "w": width if width > 0.0 else unit * 0.22})
	_wake()


func flash(rect: Rect2, col: Color = Color(1, 1, 1, 0.6), dur: float = 0.25) -> void:
	_flashes.append({"rect": rect, "c": col, "life": 0.0, "max": dur, "circle": false})
	_wake()


func glow(pos: Vector2, radius: float, col: Color = Color(1, 1, 1, 0.8), dur: float = 0.25) -> void:
	_flashes.append({"p": pos, "r": radius, "c": col, "life": 0.0, "max": dur, "circle": true})
	_wake()


func beam(from: Vector2, to: Vector2, col: Color, dur: float = 0.35, delay: float = 0.0) -> void:
	_beams.append({"a": from, "b": to, "c": col, "life": -delay, "max": dur})
	_wake()


## Ракета летит из from в to за dur секунд, оставляя искрящийся след.
func rocket(from: Vector2, to: Vector2, col_idx: int, dur: float, delay: float = 0.0) -> void:
	_flyers.append({"kind": "rocket", "a": from, "b": to, "ci": col_idx, "life": -delay, "max": dur, "trail": 0.0})
	_wake()


## Пропеллер летит дугой из from в to.
func propeller(from: Vector2, to: Vector2, col_idx: int, dur: float, delay: float = 0.0) -> void:
	_flyers.append({"kind": "propeller", "a": from, "b": to, "ci": col_idx, "life": -delay, "max": dur, "trail": 0.0})
	_wake()


## Молот/грабли/вилы: инструмент бустера над клеткой.
func tool_hit(kind: String, pos: Vector2, dur: float = 0.3) -> void:
	_flyers.append({"kind": kind, "a": pos + Vector2(unit * 0.8, -unit * 1.4), "b": pos, "ci": 0, "life": 0.0, "max": dur, "trail": 0.0})
	_wake()


func score_text(pos: Vector2, text: String, col: Color, big: bool = false) -> void:
	_texts.append({"p": pos, "t": text, "c": col, "life": 0.0, "max": 0.95, "kind": "score", "size": unit * (0.62 if big else 0.46)})
	_wake()


## Крупная надпись по центру (похвала / «Урожай!»).
func praise(pos: Vector2, text: String, col: Color, dur: float = 1.15, size_mul: float = 1.0) -> void:
	# одновременно — только одна надпись
	for i in range(_texts.size() - 1, -1, -1):
		if _texts[i]["kind"] == "praise":
			_texts.remove_at(i)
	_texts.append({"p": pos, "t": text, "c": col, "life": 0.0, "max": dur, "kind": "praise", "size": unit * 0.95 * size_mul})
	_wake()
	sparkles(pos, 14, Color("#fff6b0"), 2.6)


# ---------------------------------------------------------------------------------------------
# Обновление
# ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_idle():
		set_process(false)
		return
	var dt := delta * speed
	_time += dt
	var i := _parts.size() - 1
	while i >= 0:
		var p: Dictionary = _parts[i]
		p["life"] = float(p["life"]) + dt
		if float(p["life"]) >= float(p["max"]):
			_parts.remove_at(i)
		else:
			var v: Vector2 = p["v"]
			v.y += float(p["g"]) * dt
			v *= maxf(0.0, 1.0 - float(p["drag"]) * dt)
			p["v"] = v
			p["p"] = (p["p"] as Vector2) + v * dt
			p["rot"] = float(p["rot"]) + float(p["rv"]) * dt
		i -= 1
	for arr: Array[Dictionary] in [_rings, _beams, _texts, _flashes]:
		var j := arr.size() - 1
		while j >= 0:
			var d: Dictionary = arr[j]
			d["life"] = float(d["life"]) + dt
			if float(d["life"]) >= float(d["max"]):
				arr.remove_at(j)
			j -= 1
	var k := _flyers.size() - 1
	while k >= 0:
		var f: Dictionary = _flyers[k]
		f["life"] = float(f["life"]) + dt
		var life: float = f["life"]
		if life >= float(f["max"]):
			var end_pos: Vector2 = f["b"]
			if f["kind"] == "propeller":
				burst(end_pos, Palette.piece(int(f["ci"])), 10, 1.2)
			_flyers.remove_at(k)
		elif life >= 0.0:
			f["trail"] = float(f["trail"]) + dt
			var pos := _flyer_pos(f)
			while float(f["trail"]) > 0.012:
				f["trail"] = float(f["trail"]) - 0.012
				var col: Color = Color("#ffd23f") if f["kind"] == "rocket" else Palette.piece_light(int(f["ci"]))
				_add_part({"p": pos + Vector2(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08)) * unit,
					"v": Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * unit, "g": 0.0, "life": 0.0,
					"max": 0.35, "s": unit * randf_range(0.08, 0.15), "c": col if randf() < 0.6 else Color.WHITE,
					"k": K_DOT if randf() < 0.7 else K_STAR, "rot": 0.0, "rv": 0.0, "drag": 3.0})
		k -= 1
	queue_redraw()
	_text_layer.queue_redraw()


func _flyer_pos(f: Dictionary) -> Vector2:
	var t := clampf(float(f["life"]) / float(f["max"]), 0.0, 1.0)
	var a: Vector2 = f["a"]
	var b: Vector2 = f["b"]
	match String(f["kind"]):
		"propeller":
			var e := t * t * (3.0 - 2.0 * t)
			var mid := (a + b) * 0.5 + Vector2(0, -maxf(unit * 1.5, a.distance_to(b) * 0.45))
			return a.lerp(mid, e).lerp(mid.lerp(b, e), e)
		"rocket":
			return a.lerp(b, t)
		_:
			return a.lerp(b, ease(t, 2.4))


# ---------------------------------------------------------------------------------------------
# Отрисовка
# ---------------------------------------------------------------------------------------------

func _draw() -> void:
	if _atlas == null or not _atlas.is_ready():
		_atlas = FxAtlas.get_atlas()
	var A := _atlas if _atlas != null and _atlas.is_ready() else null
	for fl: Dictionary in _flashes:
		var k := 1.0 - float(fl["life"]) / float(fl["max"])
		var c: Color = fl["c"]
		if fl["circle"]:
			var r: float = float(fl["r"]) * (0.6 + 0.4 * (1.0 - k))
			if A != null:
				A.glow(self, fl["p"], r, c, c.a * k * 0.35)
			else:
				for n in 4:
					draw_circle(fl["p"], r * (1.0 - n * 0.2), Color(c, c.a * k * 0.35))
		else:
			if A != null:
				draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_rect(fl["rect"], Color(c, c.a * k * k))
	if A != null:
		draw_set_transform_matrix(Transform2D.IDENTITY)
	for rg: Dictionary in _rings:
		var k2 := float(rg["life"]) / float(rg["max"])
		var e := 1.0 - pow(1.0 - k2, 3.0)
		var rad: float = float(rg["r"]) * e
		var c2: Color = rg["c"]
		var w: float = float(rg["w"]) * (1.0 - k2 * 0.7)
		draw_arc(rg["p"], rad, 0, TAU, 64, Color(c2, (1.0 - k2) * 0.45), w * 2.2, true)
		draw_arc(rg["p"], rad, 0, TAU, 64, Color(c2, 1.0 - k2), w, true)
		draw_arc(rg["p"], rad, 0, TAU, 64, Color(1, 1, 1, (1.0 - k2) * 0.9), w * 0.35, true)
	for bm: Dictionary in _beams:
		var life: float = bm["life"]
		if life < 0.0:
			continue
		var k3 := life / float(bm["max"])
		var grow := clampf(k3 / 0.3, 0.0, 1.0)
		var a: Vector2 = bm["a"]
		var b: Vector2 = a.lerp(bm["b"], grow)
		var fade := 1.0 - clampf((k3 - 0.5) / 0.5, 0.0, 1.0)
		var c3: Color = bm["c"]
		_line(A, a, b, Color(c3, 0.35 * fade), unit * 0.30)
		_line(A, a, b, Color(c3, 0.9 * fade), unit * 0.13)
		_line(A, a, b, Color(1, 1, 1, fade), unit * 0.05)
		if grow >= 1.0:
			if A != null:
				A.sprite(self, "dot", b, unit * 0.2 * fade / FxAtlas.R, 0.0, Color(1, 1, 1, 0.8 * fade))
			else:
				draw_circle(b, unit * 0.2 * fade, Color(1, 1, 1, 0.8 * fade))
	for p: Dictionary in _parts:
		_draw_particle(p, A)
	for f: Dictionary in _flyers:
		if float(f["life"]) < 0.0:
			continue
		_draw_flyer(f, A)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Линия: растянутый спрайт-«брусок» (батчится) или процедурно.
func _line(A: FxAtlas, a: Vector2, b: Vector2, c: Color, w: float) -> void:
	if A != null:
		A.bar(self, a, b, w, c)
	else:
		draw_line(a, b, c, w, true)


func _draw_particle(p: Dictionary, A: FxAtlas) -> void:
	var k := float(p["life"]) / float(p["max"])
	var a := 1.0 - k * k
	var c: Color = p["c"]
	c.a *= a
	var s: float = float(p["s"]) * (1.0 - k * 0.5)
	var pos: Vector2 = p["p"]
	if A != null:
		var R := FxAtlas.R
		match int(p["k"]):
			K_DOT:
				A.sprite(self, "dot", pos, s / R, 0.0, c)
			K_STAR:
				A.sprite(self, "star", pos, s * 1.4 / R, 0.0, c)
			K_SHARD:
				A.sprite(self, "shard", pos, s * 1.3 / R, float(p["rot"]), c)
			K_STRAW:
				A.sprite(self, "straw", pos, s / R, float(p["rot"]), c)
			K_LEAF:
				A.sprite(self, "leaf", pos, s / R, float(p["rot"]), c)
		return
	match int(p["k"]):
		K_DOT:
			draw_circle(pos, s, c)
		K_STAR:
			PieceArt.sparkle(self, pos, s * 1.4, c)
		K_SHARD:
			var rot: float = p["rot"]
			var xf := Transform2D(rot, Vector2(s, s) * 1.3, 0.0, pos)
			draw_colored_polygon(xf * PackedVector2Array(FxAtlas.SHARD), c)
		K_STRAW:
			var dir := Vector2.from_angle(float(p["rot"]))
			draw_line(pos - dir * s * 1.4, pos + dir * s * 1.4, c, s * 0.45, true)
		K_LEAF:
			var xf2 := Transform2D(float(p["rot"]), Vector2(s * 0.55, s), 0.0, pos)
			draw_colored_polygon(xf2 * PackedVector2Array(FxAtlas.LEAF), c)


func _draw_flyer(f: Dictionary, A: FxAtlas) -> void:
	var pos := _flyer_pos(f)
	var kind := String(f["kind"])
	var dir: Vector2 = ((f["b"] as Vector2) - (f["a"] as Vector2)).normalized()
	var pa := PieceAtlas.last
	if pa != null and not pa.is_ready():
		pa = null
	match kind:
		"rocket":
			# огненный шлейф + сама ракета
			var tail := pos - dir * unit * 0.6
			_line(A, tail, pos, Color(1.0, 0.55, 0.1, 0.55), unit * 0.32)
			_line(A, tail.lerp(pos, 0.4), pos, Color(1.0, 0.95, 0.5, 0.9), unit * 0.14)
			var vert := absf(dir.y) > absf(dir.x)
			if pa != null:
				var k := unit * 0.82 / pa.size
				pa.draw_piece(self, int(f["ci"]), PieceArt.SP_ROCKET_V if vert else PieceArt.SP_ROCKET_H, Transform2D(0.0, Vector2(k, k), 0.0, pos), _time * 3.0)
			else:
				draw_set_transform_matrix(Transform2D.IDENTITY)
				PieceArt.draw_rocket(self, int(f["ci"]), pos, unit * 0.82, vert, _time * 3.0)
		"propeller":
			var k := clampf(float(f["life"]) / float(f["max"]), 0.0, 1.0)
			var sc := 1.0 + 0.35 * sin(k * PI)
			if pa != null:
				var k2 := unit * 0.85 * sc / pa.size
				pa.draw_piece(self, int(f["ci"]), PieceArt.SP_PROPELLER, Transform2D(0.0, Vector2(k2, k2), 0.0, pos), _time * 3.0)
			else:
				draw_set_transform_matrix(Transform2D.IDENTITY)
				PieceArt.draw_propeller(self, int(f["ci"]), pos, unit * 0.85 * sc, _time * 3.0)
		"hammer", "rake", "pitchfork":
			var k2 := clampf(float(f["life"]) / float(f["max"]), 0.0, 1.0)
			_draw_tool(kind, pos, lerpf(-0.9, 0.25, ease(k2, 2.4)))


func _draw_tool(kind: String, pos: Vector2, rot: float) -> void:
	var u := unit
	draw_set_transform(pos, rot, Vector2.ONE)
	var wood := Color("#c9822b")
	var wood_d := Color("#7a4310")
	var metal := Color("#cfd8e8")
	var metal_d := Color("#56607a")
	# рукоять
	draw_line(Vector2(0, -u * 0.05), Vector2(u * 0.0, u * 1.0), wood_d, u * 0.2, true)
	draw_line(Vector2(0, -u * 0.05), Vector2(u * 0.0, u * 1.0), wood, u * 0.12, true)
	match kind:
		"hammer":
			var head := Rect2(-u * 0.42, -u * 0.30, u * 0.84, u * 0.38)
			draw_rect(head.grow(u * 0.05), metal_d)
			draw_rect(head, metal)
			draw_rect(Rect2(head.position, Vector2(head.size.x, head.size.y * 0.35)), Color(1, 1, 1, 0.6))
		"rake":
			draw_line(Vector2(-u * 0.45, -u * 0.05), Vector2(u * 0.45, -u * 0.05), metal_d, u * 0.16, true)
			for i in 6:
				var x := -u * 0.42 + u * 0.168 * i
				draw_line(Vector2(x, -u * 0.05), Vector2(x, -u * 0.38), metal_d, u * 0.09, true)
				draw_line(Vector2(x, -u * 0.05), Vector2(x, -u * 0.36), metal, u * 0.05, true)
		"pitchfork":
			draw_line(Vector2(-u * 0.3, 0), Vector2(u * 0.3, 0), metal_d, u * 0.14, true)
			for i in 3:
				var x2 := -u * 0.28 + u * 0.28 * i
				draw_line(Vector2(x2, 0), Vector2(x2, -u * 0.55), metal_d, u * 0.11, true)
				draw_line(Vector2(x2, 0), Vector2(x2, -u * 0.53), metal, u * 0.06, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_texts() -> void:
	for tx: Dictionary in _texts:
		_draw_text(tx)


func _draw_text(tx: Dictionary) -> void:
	var ci := _text_layer
	var life: float = tx["life"]
	var mx: float = tx["max"]
	var k := life / mx
	var text: String = tx["t"]
	var col: Color = tx["c"]
	var fsize := int(float(tx["size"]))
	var pos: Vector2 = tx["p"]
	var scale := 1.0
	var alpha := 1.0
	var rot := 0.0
	if tx["kind"] == "score":
		pos += Vector2(0, -unit * 0.9 * ease(k, 0.5))
		scale = 0.6 + 0.4 * minf(1.0, life / 0.12) + 0.15 * sin(minf(1.0, life / 0.25) * PI)
		alpha = 1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0)
	else:
		var t_in := clampf(life / 0.35, 0.0, 1.0)
		# «резиновое» появление
		scale = 1.0 + sin(t_in * PI * 2.5) * (1.0 - t_in) * 0.6 if t_in < 1.0 else 1.0
		scale *= minf(1.0, life / 0.08)
		scale += 0.04 * sin(life * 9.0)
		rot = -0.06 + 0.03 * sin(life * 5.0)
		var out := clampf((k - 0.78) / 0.22, 0.0, 1.0)
		alpha = 1.0 - out
		scale *= 1.0 + out * 0.4
		pos += Vector2(0, -unit * 0.4 * out)
	if scale <= 0.01 or alpha <= 0.01:
		return
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var asc := _font.get_ascent(fsize)
	ci.draw_set_transform(pos, rot, Vector2(scale, scale))
	var origin := Vector2(-w * 0.5, asc * 0.35)
	var outer := Color("#2b1450", alpha)
	if tx["kind"] == "praise":
		var o := maxi(4, fsize / 5)
		ci.draw_string_outline(_font, origin + Vector2(0, fsize * 0.08), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, o * 2 + 4, Color(0.1, 0.0, 0.2, 0.35 * alpha))
		ci.draw_string_outline(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, o * 2, outer)
		ci.draw_string_outline(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, o, Color(col.darkened(0.15), alpha))
		ci.draw_string(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#fffbe6", alpha))
		# блик верхней половины
		ci.draw_string(_font, origin + Vector2(0, -fsize * 0.04), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, 0.35 * alpha))
	else:
		var o2 := maxi(3, fsize / 6)
		ci.draw_string_outline(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, o2 * 2, outer)
		ci.draw_string(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(col.lightened(0.2), alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
