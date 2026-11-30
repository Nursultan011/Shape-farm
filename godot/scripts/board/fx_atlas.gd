class_name FxAtlas
extends RefCounted
## Белые спрайты эффектов поля (точка, искорка, осколок, соломинка, листик, свечение, «брусок»
## для лучей/шлейфов) в одной запечённой текстуре с мипмапами. Цвет — через modulate,
## размер/поворот — через трансформ. Все draw_texture_rect_region из одной текстуры батчатся.

const R := 16.0          ## логический радиус мелких спрайтов
const GLOW_R := 64.0     ## радиус спрайта свечения (крупный, чтобы края не расплывались)
const CELL := 52.0       ## ячейка мелкого спрайта (лог.)
const BAR_PAD := 10.0    ## прозрачные поля сверху/снизу у «бруска»
const SHARD := [Vector2(-1, -0.6), Vector2(1, -0.3), Vector2(0.3, 0.8)]
const LEAF := [Vector2(0, -1), Vector2(0.8, 0), Vector2(0, 1), Vector2(-0.8, 0)]
const GLOW_A := 0.35     ## альфа каждого из 4 кругов запечённого свечения

static var _cache: Dictionary = {}   ## density -> FxAtlas

var baked: BakedTex
var regions: Dictionary = {}         ## name -> Rect2 (пиксели)
var halves: Dictionary = {}          ## name -> половина логического размера ячейки


static func get_atlas() -> FxAtlas:
	if not BakedTex.enabled():
		return null
	var k := "%.1f" % BakedTex.density()
	if _cache.has(k):
		return _cache[k]
	_cache.clear()
	var a := FxAtlas.new()
	a._build()
	if a.baked == null:
		return null
	_cache[k] = a
	return a


func is_ready() -> bool:
	return baked != null and baked.tex != null


func _build() -> void:
	var px := BakedTex.density()
	var gcell := GLOW_R * 2.0 + 8.0
	# свечение слева, мелкие спрайты сеткой 3×2 справа от него
	var gstride := ceilf(gcell * px) + 2.0
	var cstride := ceilf(CELL * px) + 2.0
	var origins: Dictionary = {"glow": Vector2(1, 1)}
	regions["glow"] = Rect2(Vector2(1, 1), Vector2(gcell, gcell) * px)
	halves["glow"] = gcell * 0.5
	var small := ["dot", "star", "shard", "straw", "leaf", "bar"]
	for i in small.size():
		var o := Vector2(gstride + 1.0 + float(i % 3) * cstride, 1.0 + float(i / 3) * cstride)
		origins[small[i]] = o
		regions[small[i]] = Rect2(o, Vector2(CELL, CELL) * px)
		halves[small[i]] = CELL * 0.5
	var width := gstride + cstride * 3.0 + 2.0
	var height := maxf(gstride, cstride * 2.0) + 2.0
	# «брусок»: берём только центральную по X часть, чтобы края не размывались соседями
	var br: Rect2 = regions["bar"]
	regions["bar"] = Rect2(br.position + Vector2(br.size.x * 0.25, 0), Vector2(br.size.x * 0.5, br.size.y))
	baked = BakedTex.make("fxatlas", Vector2(width, height) / px, func(ci: CanvasItem, dpx: float) -> void:
		for name: String in origins:
			var c: Vector2 = (origins[name] as Vector2) + Vector2.ONE * float(halves[name]) * dpx
			_bake(ci, name, c, dpx), true)


static func _bake(ci: CanvasItem, name: String, c: Vector2, px: float) -> void:
	var r := R * px
	match name:
		"glow":
			for n in 4:
				ci.draw_circle(c, GLOW_R * px * (1.0 - n * 0.2), Color(1, 1, 1, GLOW_A))
		"dot":
			ci.draw_circle(c, r, Color.WHITE)
		"star":
			PieceArt.sparkle(ci, c, r, Color.WHITE)
		"shard":
			var pts := PackedVector2Array()
			for p: Vector2 in SHARD:
				pts.append(c + p * r)
			ci.draw_colored_polygon(pts, Color.WHITE)
		"straw":
			ci.draw_line(c - Vector2(r * 1.4, 0), c + Vector2(r * 1.4, 0), Color.WHITE, r * 0.45, true)
		"leaf":
			var pts2 := PackedVector2Array()
			for p: Vector2 in LEAF:
				pts2.append(c + Vector2(p.x * 0.55, p.y) * r)
			ci.draw_colored_polygon(pts2, Color.WHITE)
		"bar":
			var h := CELL * 0.5 * px
			var pad := BAR_PAD * px
			ci.draw_rect(Rect2(c - Vector2(h, h - pad), Vector2(h * 2.0, (h - pad) * 2.0)), Color.WHITE)


## Спрайт name с центром pos, масштабом sc (1 = радиус R), поворотом rot и цветом col.
func sprite(ci: CanvasItem, name: String, pos: Vector2, sc: float, rot: float, col: Color) -> void:
	var h: float = halves[name]
	ci.draw_set_transform_matrix(Transform2D(rot, Vector2(sc, sc), 0.0, pos))
	ci.draw_texture_rect_region(baked.tex, Rect2(-h, -h, h * 2.0, h * 2.0), regions[name], col)


## Свечение из 4 концентрических кругов радиуса r, у каждого альфа circle_a (как в процедурной версии).
func glow(ci: CanvasItem, pos: Vector2, r: float, col: Color, circle_a: float) -> void:
	var full := 1.0 - pow(1.0 - clampf(circle_a, 0.0, 1.0), 4.0)
	var baked_full := 1.0 - pow(1.0 - GLOW_A, 4.0)
	sprite(ci, "glow", pos, r / GLOW_R, 0.0, Color(col, full / baked_full))


## Линия толщины w от a до b (без скруглённых концов, как draw_line).
func bar(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01 or w <= 0.0:
		return
	var h := CELL * 0.5
	var H := w * 0.5 * h / (h - BAR_PAD)
	ci.draw_set_transform_matrix(Transform2D(d.angle(), a))
	ci.draw_texture_rect_region(baked.tex, Rect2(0, -H, L, H * 2.0), regions["bar"], col)
