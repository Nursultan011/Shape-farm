class_name PieceArt
extends RefCounted
## Процедурная отрисовка фигурок, спец-фигурок, блокеров и иконок целей.
## Все функции статические и рисуют на любом CanvasItem (вызывать из _draw()).
## Геометрия строится в «дизайн-пространстве» радиуса 100 и кешируется.

const SP_NONE := 0
const SP_ROCKET_H := 1
const SP_ROCKET_V := 2
const SP_BOMB := 3
const SP_PROPELLER := 4
const SP_RAINBOW := 5
const CARROT_COLOR := 100

## Дизайн-радиус 100 -> size * UNIT_FILL / 2 пикселей.
const UNIT_FILL := 0.86
const OUTLINE_W := 9.0

static var _shape_cache: Dictionary = {}
static var _poly_cache: Dictionary = {}


# --------------------------------------------------------------------------------------------
# Геометрия
# --------------------------------------------------------------------------------------------

static func _circle(center: Vector2, radius: Vector2, n: int = 40, start: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a := start + TAU * float(i) / float(n)
		pts[i] = center + Vector2(cos(a) * radius.x, sin(a) * radius.y)
	return pts


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _rounded_rect(r: Rect2, radius: float, seg: int = 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var corners: Array[Vector2] = [
		Vector2(r.end.x - rad, r.position.y + rad),
		Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.position.y + rad),
	]
	var starts: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
	for k in 4:
		for i in seg + 1:
			var a := starts[k] + (PI * 0.5) * float(i) / float(seg)
			pts.append(corners[k] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func _largest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area := -1.0
	for p: PackedVector2Array in polys:
		var a := absf(_area(p))
		if a > best_area:
			best_area = a
			best = p
	return best


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	var n := p.size()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func offset(poly: PackedVector2Array, delta: float) -> PackedVector2Array:
	var res := Geometry2D.offset_polygon(poly, delta, Geometry2D.JOIN_ROUND)
	if res.is_empty():
		return PackedVector2Array()
	return _largest(res)


static func round_poly(poly: PackedVector2Array, r: float) -> PackedVector2Array:
	return offset(offset(poly, -r), r)


static func _intersect(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	if a.size() < 3 or b.size() < 3:
		return []
	return Geometry2D.intersect_polygons(a, b)


static func _star_pts(points: int, r_out: float, r_in: float, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := -PI * 0.5 + PI * float(i) / float(points)
		var r := r_out if i % 2 == 0 else r_in
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


## Контур фигурки цвета idx в дизайн-пространстве (радиус ~100).
static func shape_points(idx: int) -> PackedVector2Array:
	var key := posmod(idx, 6)
	if _shape_cache.has(key):
		return _shape_cache[key]
	var pts := PackedVector2Array()
	match key:
		0:  # сердечко
			var raw := PackedVector2Array()
			for i in 72:
				var t := TAU * float(i) / 72.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				raw.append(Vector2(x * 6.3, (y + 1.8) * 6.3))
			pts = round_poly(raw, 14.0)
		1:  # скруглённый квадрат
			pts = _rounded_rect(Rect2(-80, -80, 160, 160), 30.0, 8)
		2:  # листик (капля по диагонали)
			var c := Vector2(-16, 16)
			var r := 70.0
			var tip := Vector2(78, -78)
			var d := tip - c
			var a := acos(r / d.length())
			var base_ang := d.angle()
			var t1 := c + Vector2.from_angle(base_ang + a) * r
			var t2 := c + Vector2.from_angle(base_ang - a) * r
			var merged := Geometry2D.merge_polygons(_circle(c, Vector2(r, r), 48), PackedVector2Array([t1, tip, t2, c]))
			pts = round_poly(_largest(merged), 10.0)
		3:  # ромб
			pts = round_poly(PackedVector2Array([Vector2(0, -102), Vector2(88, 0), Vector2(0, 102), Vector2(-88, 0)]), 16.0)
		4:  # звезда
			pts = round_poly(_star_pts(5, 108.0, 54.0, Vector2(0, 8)), 13.0)
		5:  # шестиугольник
			var hex := PackedVector2Array()
			for i in 6:
				var ang := -PI * 0.5 + TAU * float(i) / 6.0
				hex.append(Vector2(cos(ang), sin(ang)) * 98.0)
			pts = round_poly(hex, 18.0)
	_shape_cache[key] = pts
	return pts


static func _cached(key: String, builder: Callable) -> Variant:
	if not _poly_cache.has(key):
		_poly_cache[key] = builder.call()
	return _poly_cache[key]


# --------------------------------------------------------------------------------------------
# Низкоуровневые кисти
# --------------------------------------------------------------------------------------------

static func _xf(center: Vector2, size: float, rot: float = 0.0) -> Transform2D:
	var s := size * 0.5 * UNIT_FILL / 100.0
	return Transform2D(rot, Vector2(s, s), 0.0, center)


## Полигон с вертикальным градиентом (y_top..y_bottom в координатах точек).
static func fill_gradient(ci: CanvasItem, pts: PackedVector2Array, top: Color, mid: Color, bottom: Color, y_top: float, y_bottom: float) -> void:
	if pts.size() < 3:
		return
	var cols := PackedColorArray()
	cols.resize(pts.size())
	var h := maxf(0.001, y_bottom - y_top)
	for i in pts.size():
		var t := clampf((pts[i].y - y_top) / h, 0.0, 1.0)
		cols[i] = top.lerp(mid, t / 0.5) if t < 0.5 else mid.lerp(bottom, (t - 0.5) / 0.5)
	ci.draw_polygon(pts, cols)


static func _fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, col)


static func _aa_edge(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = 1.2) -> void:
	if pts.size() < 3:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, col, width, true)


static func _y_range(pts: PackedVector2Array) -> Vector2:
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return Vector2(lo, hi)


static func outline_color(base_dark: Color) -> Color:
	return base_dark.darkened(0.38).lerp(Color("#2b1450"), 0.2)


## Глянцевое тело: тень, обводка, градиент, внутренний ободок, блики.
## pts — контур в дизайн-пространстве, xf — преобразование в пиксели.
static func glossy_body(ci: CanvasItem, pts: PackedVector2Array, xf: Transform2D, main: Color, light: Color, dark: Color, cache_key: String = "", shine: float = 1.0) -> void:
	var outl: PackedVector2Array
	var inner: PackedVector2Array
	var spec_polys: Array
	var rim_polys: Array
	if cache_key != "":
		cache_key = "gb_" + cache_key
	if cache_key != "" and _poly_cache.has(cache_key):
		var d: Dictionary = _poly_cache[cache_key]
		outl = d["o"]
		inner = d["i"]
		spec_polys = d["s"]
		rim_polys = d["r"]
	else:
		outl = offset(pts, OUTLINE_W)
		inner = offset(pts, -9.0)
		var yr := _y_range(pts)
		var h := yr.y - yr.x
		var spec_area := offset(pts, -17.0)
		var ell := _circle(Vector2(-6, yr.x + h * 0.27), Vector2(h * 0.40, h * 0.23), 40)
		spec_polys = _intersect(spec_area, ell)
		var rim_ell := _circle(Vector2(0, yr.y + h * 0.05), Vector2(h * 0.42, h * 0.26), 40)
		var rim_cut := _circle(Vector2(0, yr.y - h * 0.10), Vector2(h * 0.5, h * 0.25), 40)
		rim_polys = []
		for rp: PackedVector2Array in _intersect(inner, rim_ell):
			for q: PackedVector2Array in Geometry2D.clip_polygons(rp, rim_cut):
				rim_polys.append(q)
		if cache_key != "":
			_poly_cache[cache_key] = {"o": outl, "i": inner, "s": spec_polys, "r": rim_polys}
	var o_col := outline_color(dark)
	var px_scale := xf.get_scale().x
	# тень
	var sh_xf := Transform2D(0.0, xf.get_scale(), 0.0, xf.origin + Vector2(0, 7.0 * px_scale * 1.0))
	_fill(ci, sh_xf * offset_cached(outl, cache_key), Color(0.12, 0.02, 0.2, 0.22))
	_fill(ci, sh_xf * outl, Color(0.12, 0.02, 0.2, 0.28))
	# обводка
	var o_px := xf * outl
	_fill(ci, o_px, o_col)
	_aa_edge(ci, o_px, o_col, 1.5)
	# основное тело (тёмный ободок) и внутренний градиент
	var yr2 := _y_range(pts)
	var body_px := xf * pts
	var yr_px := Vector2((xf * Vector2(0, yr2.x)).y, (xf * Vector2(0, yr2.y)).y)
	fill_gradient(ci, body_px, main.lerp(light, 0.25), main, dark, yr_px.x, yr_px.y)
	var in_px := xf * inner
	fill_gradient(ci, in_px, light.lerp(main, 0.15), main, main.lerp(dark, 0.45), yr_px.x, yr_px.y)
	# отражённый свет снизу
	for rp: PackedVector2Array in rim_polys:
		var rpx := xf * rp
		var ry := _y_range(rpx)
		fill_gradient(ci, rpx, Color(light, 0.0), Color(light, 0.25 * shine), Color(light, 0.55 * shine), ry.x, ry.y)
	# верхний блик
	for sp: PackedVector2Array in spec_polys:
		var spx := xf * sp
		var sy := _y_range(spx)
		fill_gradient(ci, spx, Color(1, 1, 1, 0.85 * shine), Color(1, 1, 1, 0.45 * shine), Color(1, 1, 1, 0.08 * shine), sy.x, sy.y)


static func offset_cached(outl: PackedVector2Array, key: String) -> PackedVector2Array:
	if key == "":
		return offset(outl, 4.0)
	var k := key + "_sh"
	if not _poly_cache.has(k):
		_poly_cache[k] = offset(outl, 4.0)
	return _poly_cache[k]


## Блёстка-искорка (4 луча).
static func sparkle(ci: CanvasItem, pos: Vector2, r: float, col: Color = Color.WHITE) -> void:
	if r <= 0.3:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var a := -PI * 0.5 + PI * float(i) / 4.0
		var rr := r if i % 2 == 0 else r * 0.28
		pts.append(pos + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)
	ci.draw_circle(pos, r * 0.22, col)


# --------------------------------------------------------------------------------------------
# Фигурки
# --------------------------------------------------------------------------------------------

## Главная точка входа. color_idx: 0..5 или CARROT_COLOR (100); special: MatchLogic.Special.
static func draw_piece(ci: CanvasItem, color_idx: int, special: int, center: Vector2, size: float, t: float = 0.0) -> void:
	if color_idx == CARROT_COLOR:
		draw_carrot(ci, center, size, t)
		return
	match special:
		SP_ROCKET_H:
			draw_rocket(ci, color_idx, center, size, false, t)
		SP_ROCKET_V:
			draw_rocket(ci, color_idx, center, size, true, t)
		SP_BOMB:
			draw_bomb(ci, color_idx, center, size, t)
		SP_PROPELLER:
			draw_propeller(ci, color_idx, center, size, t)
		SP_RAINBOW:
			draw_rainbow(ci, center, size, t)
		_:
			if color_idx < 0:
				return
			draw_basic(ci, color_idx, center, size)


static func draw_basic(ci: CanvasItem, color_idx: int, center: Vector2, size: float, rot: float = 0.0) -> void:
	var idx := posmod(color_idx, 6)
	var pts := shape_points(idx)
	var xf := _xf(center, size, rot)
	var main: Color = Palette.piece(idx)
	var light: Color = Palette.piece_light(idx)
	var dark: Color = Palette.piece_dark(idx)
	glossy_body(ci, pts, xf, main, light, dark, "body%d" % idx)
	_shape_details(ci, idx, xf, main, light, dark)
	# маленькая искорка-блик
	var yr := _y_range(pts)
	sparkle(ci, xf * Vector2(-34, yr.x + (yr.y - yr.x) * 0.24), size * 0.075, Color(1, 1, 1, 0.95))


static func _shape_details(ci: CanvasItem, idx: int, xf: Transform2D, main: Color, light: Color, dark: Color) -> void:
	var s := xf.get_scale().x
	match idx:
		2:  # прожилка листика
			var vein := PackedVector2Array()
			for i in 9:
				var k := float(i) / 8.0
				var p := Vector2(-58, 58).lerp(Vector2(52, -52), k) + Vector2(1, 1).normalized() * sin(k * PI) * 9.0
				vein.append(xf * p)
			ci.draw_polyline(vein, Color(dark, 0.55), maxf(1.5, 6.0 * s), true)
			for side in [-1.0, 1.0]:
				for j in 2:
					var base := Vector2(-58, 58).lerp(Vector2(52, -52), 0.35 + 0.25 * j)
					var dir := Vector2(1, -1).normalized().rotated(side * 0.9)
					ci.draw_line(xf * base, xf * (base + dir * 26.0), Color(dark, 0.4), maxf(1.2, 4.5 * s), true)
		3:  # грани ромба
			var inner := PackedVector2Array([Vector2(0, -52), Vector2(44, 0), Vector2(0, 52), Vector2(-44, 0)])
			ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(0, -52), Vector2(44, 0), Vector2(0, 0)]), Color(1, 1, 1, 0.18))
			ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(0, 52), Vector2(-44, 0), Vector2(0, 0)]), Color(dark, 0.18))
			_aa_edge(ci, xf * inner, Color(1, 1, 1, 0.35), maxf(1.0, 3.5 * s))
		5:  # бороздки тыковки
			for x in [-34.0, 34.0]:
				var groove := PackedVector2Array()
				for i in 9:
					var k := float(i) / 8.0
					var y := lerpf(-70.0, 70.0, k)
					groove.append(xf * Vector2(x * (0.55 + 0.45 * sin(k * PI)), y))
				ci.draw_polyline(groove, Color(dark, 0.35), maxf(1.2, 5.0 * s), true)
		_:
			pass


# --------------------------------------------------------------------------------------------
# Спец-фигурки
# --------------------------------------------------------------------------------------------

static func _rocket_shapes() -> Dictionary:
	return _cached("rocket", func() -> Dictionary:
		var body := _rounded_rect(Rect2(-60, -40, 120, 80), 40.0, 10)
		var tip_r := round_poly(PackedVector2Array([Vector2(48, -66), Vector2(112, 0), Vector2(48, 66)]), 9.0)
		var tip_l := round_poly(PackedVector2Array([Vector2(-48, -66), Vector2(-112, 0), Vector2(-48, 66)]), 9.0)
		var stripes: Array = []
		for k in 3:
			var x := -30.0 + 30.0 * k
			var band := PackedVector2Array([Vector2(x - 4, -60), Vector2(x + 14, -60), Vector2(x + 4, 60), Vector2(x - 14, 60)])
			for p: PackedVector2Array in _intersect(offset(body, -9.0), band):
				stripes.append(p)
		return {"body": body, "tip_r": tip_r, "tip_l": tip_l, "stripes": stripes,
			"tip_r_o": offset(tip_r, OUTLINE_W), "tip_l_o": offset(tip_l, OUTLINE_W)}
	)


static func draw_rocket(ci: CanvasItem, color_idx: int, center: Vector2, size: float, vertical: bool, t: float = 0.0) -> void:
	var idx := posmod(color_idx, 6)
	_special_glow(ci, center, size, Palette.piece(idx), t)
	var push := sin(t * 7.0) * 3.0
	rocket_tip(ci, color_idx, center, size, vertical, 1.0, push)
	rocket_tip(ci, color_idx, center, size, vertical, -1.0, push)
	rocket_body(ci, color_idx, center, size, vertical)


## Наконечник ракеты (sgn 1 = «правый»/нижний, -1 = левый/верхний), push — смещение в дизайн-единицах.
static func rocket_tip(ci: CanvasItem, color_idx: int, center: Vector2, size: float, vertical: bool, sgn: float, push: float = 0.0) -> void:
	var idx := posmod(color_idx, 6)
	var dark: Color = Palette.piece_dark(idx)
	var rot := PI * 0.5 if vertical else 0.0
	var xf := _xf(center, size, rot)
	var sh: Dictionary = _rocket_shapes()
	var o_col := outline_color(dark)
	var side := "r" if sgn > 0.0 else "l"
	var txf := xf * Transform2D(0.0, Vector2(sgn * push, 0))
	var tip: PackedVector2Array = sh["tip_" + side]
	var tip_o: PackedVector2Array = sh["tip_%s_o" % side]
	var shadow_xf := Transform2D(0.0, Vector2(0, 7.0 * xf.get_scale().x)) * txf
	_fill(ci, shadow_xf * tip_o, Color(0.12, 0.02, 0.2, 0.28))
	_fill(ci, txf * tip_o, o_col)
	_aa_edge(ci, txf * tip_o, o_col, 1.5)
	var tpx := txf * tip
	var yr := _y_range(tpx)
	fill_gradient(ci, tpx, Color.WHITE, Color("#fff6cf"), Color("#ffc24a"), yr.x, yr.y)


## Корпус ракеты (тело, полоски, блик) — без наконечников и ореола.
static func rocket_body(ci: CanvasItem, color_idx: int, center: Vector2, size: float, vertical: bool) -> void:
	var idx := posmod(color_idx, 6)
	var main: Color = Palette.piece(idx)
	var light: Color = Palette.piece_light(idx)
	var dark: Color = Palette.piece_dark(idx)
	var rot := PI * 0.5 if vertical else 0.0
	var xf := _xf(center, size, rot)
	var sh: Dictionary = _rocket_shapes()
	# тело в цвете фигурки, градиент всегда сверху вниз на экране
	if vertical:
		# для вертикали строим тело уже повернутым, чтобы блик остался сверху
		var vb: PackedVector2Array = _cached("rocket_v_body", func() -> PackedVector2Array:
			return Transform2D(PI * 0.5, Vector2.ZERO) * (sh["body"] as PackedVector2Array))
		glossy_body(ci, vb, _xf(center, size), main, light, dark, "rocket_v")
	else:
		glossy_body(ci, sh["body"], xf, main, light, dark, "rocket_h")
	for st: PackedVector2Array in sh["stripes"]:
		var spx := xf * st
		_fill(ci, spx, Color(1, 1, 1, 0.82))
	# маленький блик
	sparkle(ci, center + (Vector2(-0.16, -0.30) if not vertical else Vector2(-0.18, -0.30)) * size, size * 0.07)


## Пиксельный сдвиг наконечника ракеты на push дизайн-единиц вдоль оси.
static func rocket_push_px(size: float, vertical: bool, push: float) -> Vector2:
	var s := size * 0.5 * UNIT_FILL / 100.0
	return (Vector2(0, push) if vertical else Vector2(push, 0)) * s


static func _special_glow(ci: CanvasItem, center: Vector2, size: float, col: Color, t: float) -> void:
	special_glow_pulse(ci, center, size, col, 0.5 + 0.5 * sin(t * 4.0))


static func special_glow_pulse(ci: CanvasItem, center: Vector2, size: float, col: Color, pulse: float) -> void:
	var r := size * (0.50 + 0.03 * pulse)
	for i in 4:
		var k := float(i) / 4.0
		ci.draw_circle(center, r * (1.0 - k * 0.22), Color(col.lightened(0.5), 0.07 + 0.03 * pulse))


## Цвет ореола спец-фигурки.
static func glow_color(color_idx: int, special: int) -> Color:
	if special == SP_BOMB:
		return Color("#ffb347")
	return Palette.piece(posmod(color_idx, 6))


static func draw_bomb(ci: CanvasItem, color_idx: int, center: Vector2, size: float, t: float = 0.0) -> void:
	_special_glow(ci, center, size, Color("#ffb347"), t)
	bomb_body(ci, color_idx, center, size)
	var flick := 0.75 + 0.25 * sin(t * 23.0) + 0.1 * sin(t * 37.0)
	bomb_spark(ci, center + bomb_spark_offset(size), size, flick)


static func _bomb_fuse(xf: Transform2D) -> PackedVector2Array:
	var fuse := PackedVector2Array()
	for i in 10:
		var k := float(i) / 9.0
		fuse.append(xf * Vector2(lerpf(52.0, 86.0, k) + sin(k * PI) * 10.0, lerpf(-62.0, -92.0, k) - sin(k * PI * 1.2) * 14.0))
	return fuse


## Смещение искры (конец фитиля) от центра фигурки, px.
static func bomb_spark_offset(size: float) -> Vector2:
	var f := _bomb_fuse(_xf(Vector2.ZERO, size))
	return f[f.size() - 1]


## Корпус бомбы: фитиль, шар, колпачок, лента, блик (без ореола и искры).
static func bomb_body(ci: CanvasItem, color_idx: int, center: Vector2, size: float) -> void:
	var xf := _xf(center, size)
	var s := xf.get_scale().x
	var ball: PackedVector2Array = _cached("bomb_ball", func() -> PackedVector2Array: return _circle(Vector2(0, 14), Vector2(80, 80), 56))
	var cap: PackedVector2Array = _cached("bomb_cap", func() -> PackedVector2Array:
		return Transform2D(0.75, Vector2(44, -52)) * _rounded_rect(Rect2(-24, -16, 48, 30), 8.0, 4))
	var o_col := Color("#1a0f33")
	# фитиль
	var fuse := _bomb_fuse(xf)
	ci.draw_polyline(fuse, o_col, 14.0 * s, true)
	ci.draw_polyline(fuse, Color("#e8c48a"), 7.0 * s, true)
	# корпус
	glossy_body(ci, ball, xf, Color("#4a4470"), Color("#8f86c8"), Color("#1f1a3d"), "bomb", 1.1)
	# колпачок в цвете фигурки
	var cidx := posmod(color_idx, 6)
	_fill(ci, xf * offset(cap, 7.0), o_col)
	var cap_px := xf * cap
	var cy := _y_range(cap_px)
	fill_gradient(ci, cap_px, Palette.piece_light(cidx), Palette.piece(cidx), Palette.piece_dark(cidx), cy.x, cy.y)
	# лента-полоса в цвете фигурки
	var band: Array = _cached("bomb_band", func() -> Array:
		return _intersect(offset(ball, -9.0), _rect_poly(Rect2(-100, 30, 200, 22))))
	for b: PackedVector2Array in band:
		_fill(ci, xf * b, Color(Palette.piece(cidx), 0.9))
	sparkle(ci, center + Vector2(-0.2, -0.16) * size, size * 0.07)


## Искра на конце фитиля (pos — центр искры), flick — мерцание (~0.55..1.1).
static func bomb_spark(ci: CanvasItem, spark_pos: Vector2, size: float, flick: float) -> void:
	ci.draw_circle(spark_pos, size * 0.12 * flick, Color(1.0, 0.6, 0.1, 0.35))
	sparkle(ci, spark_pos, size * 0.16 * flick, Color("#ffd23f"))
	sparkle(ci, spark_pos, size * 0.09 * flick, Color.WHITE)


static func draw_propeller(ci: CanvasItem, color_idx: int, center: Vector2, size: float, t: float = 0.0) -> void:
	var idx := posmod(color_idx, 6)
	_special_glow(ci, center, size, Palette.piece(idx), t)
	propeller_body(ci, color_idx, center, size)
	propeller_blades(ci, center, size, t * 9.0)


## База пропеллера: круглая «кабина» + эмблема (без ореола и лопастей).
static func propeller_body(ci: CanvasItem, color_idx: int, center: Vector2, size: float) -> void:
	var idx := posmod(color_idx, 6)
	var main: Color = Palette.piece(idx)
	var xf := _xf(center + Vector2(0, size * 0.08), size * 0.8)
	var body: PackedVector2Array = _cached("prop_body", func() -> PackedVector2Array: return _circle(Vector2.ZERO, Vector2(84, 76), 48))
	glossy_body(ci, body, xf, main, Palette.piece_light(idx), Palette.piece_dark(idx), "prop_body")
	# маленькая иконка формы фигурки на корпусе
	draw_mini_shape(ci, idx, center + Vector2(0, size * 0.12), size * 0.30)


## Лопасти (период по углу — PI) и втулка. center — центр фигурки.
static func propeller_blades(ci: CanvasItem, center: Vector2, size: float, ang: float) -> void:
	var hub := center + Vector2(0, -size * 0.12)
	var blade: PackedVector2Array = _cached("blade", func() -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			pts.append(Vector2(cos(a) * 56.0 + 58.0, sin(a) * 24.0 * (1.0 + 0.25 * cos(a))))
		return pts)
	var blade_o: PackedVector2Array = _cached("blade_o", func() -> PackedVector2Array: return offset(blade, 7.0))
	var bs := size * 0.5 * UNIT_FILL / 100.0
	for k in 2:
		var a := ang + PI * k
		# перспектива: лопасти сплющены по вертикали
		var bxf := Transform2D(0.0, Vector2(bs, bs * 0.62), 0.0, hub) * Transform2D(a, Vector2.ZERO)
		_fill(ci, Transform2D(0.0, Vector2(0, 5.0 * bs)) * bxf * blade_o, Color(0.1, 0.02, 0.2, 0.25))
		_fill(ci, bxf * blade_o, Color("#2b1450"))
		var bp := bxf * blade
		var yr := _y_range(bp)
		fill_gradient(ci, bp, Color.WHITE, Color("#fff3c4"), Color("#ffb52e"), yr.x, yr.y)
	ci.draw_circle(hub, size * 0.085, Color("#2b1450"))
	ci.draw_circle(hub, size * 0.062, Color("#ffd23f"))
	ci.draw_circle(hub + Vector2(-1, -1) * size * 0.02, size * 0.025, Color.WHITE)


## Плоская маленькая форма (для эмблем, без тени).
static func draw_mini_shape(ci: CanvasItem, idx: int, center: Vector2, size: float, col: Color = Color(1, 1, 1, 0.9)) -> void:
	var pts := shape_points(idx)
	var xf := _xf(center, size)
	ci.draw_colored_polygon(xf * pts, col)
	_aa_edge(ci, xf * pts, col, 1.0)


const RAINBOW_R := 86.0


static func draw_rainbow(ci: CanvasItem, center: Vector2, size: float, t: float = 0.0) -> void:
	rainbow_halo(ci, center, size, t)
	rainbow_base(ci, center, size)
	rainbow_wheel(ci, center, size, fposmod(t * 0.25, 1.0))
	for i in 7:
		var c := rainbow_confetto_xf(center, size, i, t)
		rainbow_confetto(ci, i, c.origin, c.x.normalized(), _xf(center, size).get_scale().x)
	rainbow_top(ci, center, size)
	for i in 3:
		var sp := rainbow_sparkle(center, size, i, t)
		sparkle(ci, Vector2(sp.x, sp.y), sp.z)


## Радужный ореол (3 круга с переливом).
static func rainbow_halo(ci: CanvasItem, center: Vector2, size: float, t: float) -> void:
	for i in 3:
		ci.draw_circle(center, size * (0.52 - i * 0.03), rainbow_halo_color(i, t))


static func rainbow_halo_color(i: int, t: float) -> Color:
	return Color.from_hsv(fposmod(t * 0.2 + i * 0.15, 1.0), 0.5, 1.0, 0.12)


## Тень и тёмная обводка шара.
static func rainbow_base(ci: CanvasItem, center: Vector2, size: float) -> void:
	var s := _xf(center, size).get_scale().x
	var r := RAINBOW_R
	ci.draw_circle(center + Vector2(0, 8.0 * s), (r + 13.0) * s, Color(0.12, 0.02, 0.2, 0.28))
	ci.draw_circle(center, (r + OUTLINE_W) * s, Color("#2b1450"))


## Цветовое колесо: центр белый, по краю — оттенки; phase 0..1 — сдвиг оттенков.
static func rainbow_wheel(ci: CanvasItem, center: Vector2, size: float, phase: float) -> void:
	var s := _xf(center, size).get_scale().x
	var r := RAINBOW_R
	var n := 48
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.append(center + Vector2(-14, -18) * s)
	cols.append(Color(1, 1, 1))
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a), sin(a)) * r * s)
		var hue := fposmod(float(i) / float(n) + phase, 1.0)
		cols.append(Color.from_hsv(hue, 0.78, 1.0))
	for i in n:
		ci.draw_polygon(PackedVector2Array([pts[0], pts[i + 1], pts[i + 2]]), PackedColorArray([cols[0], cols[i + 1], cols[i + 2]]))


## Положение/поворот конфетти i: origin — центр, x — направление.
static func rainbow_confetto_xf(center: Vector2, size: float, i: int, t: float) -> Transform2D:
	var s := _xf(center, size).get_scale().x
	var a := float(i) * 2.4 + t * 1.3
	var rr := RAINBOW_R * (0.35 + 0.45 * fposmod(float(i) * 0.37, 1.0))
	var p := center + Vector2(cos(a), sin(a)) * rr * s
	return Transform2D(a * 1.7, p)


## Крупинка конфетти: белая подложка + цветная полоска. s — масштаб дизайн-единицы.
static func rainbow_confetto(ci: CanvasItem, i: int, p: Vector2, dir: Vector2, s: float) -> void:
	var c := Color.from_hsv(fposmod(float(i) / 7.0 + 0.5, 1.0), 0.9, 0.95)
	ci.draw_line(p - dir * 7.0 * s, p + dir * 7.0 * s, Color.WHITE, 8.0 * s, true)
	ci.draw_line(p - dir * 6.0 * s, p + dir * 6.0 * s, c, 5.0 * s, true)


## Стеклянный блик и обводка поверх колеса.
static func rainbow_top(ci: CanvasItem, center: Vector2, size: float) -> void:
	var xf := _xf(center, size)
	var s := xf.get_scale().x
	var spec: PackedVector2Array = _cached("rb_spec", func() -> PackedVector2Array:
		var arr := _intersect(_circle(Vector2.ZERO, Vector2(70, 70), 40), _circle(Vector2(-8, -42), Vector2(58, 34), 40))
		return arr[0] if not arr.is_empty() else PackedVector2Array())
	var spx := xf * spec
	var sy := _y_range(spx)
	fill_gradient(ci, spx, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.05), sy.x, sy.y)
	_aa_edge(ci, _circle(center, Vector2(RAINBOW_R + OUTLINE_W, RAINBOW_R + OUTLINE_W) * s, 56), Color("#2b1450"), 1.5)


## Вращающаяся искра i: (x, y) — позиция, z — радиус.
static func rainbow_sparkle(center: Vector2, size: float, i: int, t: float) -> Vector3:
	var a := t * 2.0 + TAU * float(i) / 3.0
	var tw := 0.5 + 0.5 * sin(t * 5.0 + float(i) * 2.0)
	var p := center + Vector2(cos(a), sin(a)) * size * 0.40
	return Vector3(p.x, p.y, size * (0.05 + 0.06 * tw))


const CARROT_ROT := -0.38


static func draw_carrot(ci: CanvasItem, center: Vector2, size: float, t: float = 0.0) -> void:
	var sway := sin(t * 3.0) * 0.06
	carrot_leaves(ci, center, size, sway)
	carrot_body(ci, center, size, sway)


## Точка крепления ботвы (смещение от центра, px) при покачивании sway.
static func carrot_pivot(size: float, sway: float = 0.0) -> Vector2:
	return _xf(Vector2.ZERO, size, CARROT_ROT + sway) * Vector2(0, -44)


static func carrot_leaves(ci: CanvasItem, center: Vector2, size: float, sway: float) -> void:
	var xf := _xf(center, size, CARROT_ROT + sway)
	var leaf_col := Palette.CARROT_LEAF
	var leaves: Array[float] = [-0.5, 0.0, 0.5]
	for la: float in leaves:
		var lxf := xf * Transform2D(la + sway * 2.0, Vector2(0, -44))
		var leaf: PackedVector2Array = _cached("carrot_leaf", func() -> PackedVector2Array:
			return _circle(Vector2(0, -32), Vector2(15, 36), 24))
		var lo: PackedVector2Array = _cached("carrot_leaf_o", func() -> PackedVector2Array: return offset(leaf, 7.0))
		_fill(ci, lxf * lo, Color("#0f4a1e"))
		var lp := lxf * leaf
		var yr := _y_range(lp)
		fill_gradient(ci, lp, leaf_col.lightened(0.45), leaf_col, leaf_col.darkened(0.35), yr.x, yr.y)


static func carrot_body(ci: CanvasItem, center: Vector2, size: float, sway: float) -> void:
	var xf := _xf(center, size, CARROT_ROT + sway)
	var s := xf.get_scale().x
	var body: PackedVector2Array = _cached("carrot_body", func() -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 21:
			var k := float(i) / 20.0
			var y := lerpf(-46.0, 98.0, k)
			var w := 44.0 * pow(1.0 - k, 0.75) + 3.0
			pts.append(Vector2(w, y))
		for i in range(20, -1, -1):
			var k := float(i) / 20.0
			var y := lerpf(-46.0, 98.0, k)
			var w := 44.0 * pow(1.0 - k, 0.75) + 3.0
			pts.append(Vector2(-w, y))
		return round_poly(pts, 6.0))
	glossy_body(ci, body, xf, Palette.CARROT, Color("#ffc08a"), Color("#c24f00"), "carrot")
	# бороздки
	for k in 4:
		var y := -18.0 + 26.0 * k
		var w := 44.0 * pow(1.0 - (y + 46.0) / 144.0, 0.75)
		var side := 1.0 if k % 2 == 0 else -1.0
		ci.draw_line(xf * Vector2(side * w * 0.95, y), xf * Vector2(side * w * 0.25, y + 5.0), Color("#a83f00", 0.65), maxf(1.2, 5.0 * s), true)


# --------------------------------------------------------------------------------------------
# Блокеры и слои
# --------------------------------------------------------------------------------------------

static func _hash01(a: int, b: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(posmod(h, 10000)) / 10000.0


## Тюк сена, hp 1..3 (3 — самый крепкий: тёмный, две верёвки, «крыша»).
static func draw_hay(ci: CanvasItem, hp: int, rect: Rect2) -> void:
	var r := rect.grow(-rect.size.x * 0.035)
	var u := r.size.x / 100.0
	var base := Palette.HAY
	var darkc := Palette.HAY_DARK
	if hp >= 3:
		base = base.darkened(0.12)
		darkc = darkc.darkened(0.15)
	elif hp <= 1:
		base = base.lightened(0.12)
	var radius := 16.0 * u
	# тень
	ci.draw_colored_polygon(_rounded_rect(Rect2(r.position + Vector2(0, 5 * u), r.size), radius), Color(0.12, 0.02, 0.2, 0.3))
	var outer := _rounded_rect(r, radius)
	ci.draw_colored_polygon(outer, darkc.darkened(0.45))
	_aa_edge(ci, outer, darkc.darkened(0.45), 1.5)
	var face := r.grow(-4.5 * u)
	var top_h := face.size.y * 0.26
	# передняя грань
	var front := _rounded_rect(Rect2(face.position + Vector2(0, top_h * 0.7), Vector2(face.size.x, face.size.y - top_h * 0.7)), radius * 0.75)
	fill_gradient(ci, front, base.lightened(0.1), base, darkc, face.position.y + top_h, face.end.y)
	# верхняя грань (светлее)
	var top := _rounded_rect(Rect2(face.position, Vector2(face.size.x, top_h * 1.25)), radius * 0.75)
	fill_gradient(ci, top, base.lightened(0.55), base.lightened(0.35), base.lightened(0.15), face.position.y, face.position.y + top_h * 1.25)
	# соломинки
	var seed_x := int(rect.position.x * 7.0 + rect.position.y * 13.0)
	for i in 18:
		var hx := _hash01(seed_x + i, 1)
		var hy := _hash01(seed_x + i, 2)
		var p := Vector2(face.position.x + 8 * u + hx * (face.size.x - 16 * u), face.position.y + top_h * 1.3 + hy * (face.size.y - top_h * 1.5 - 6 * u))
		var len := (8.0 + 8.0 * _hash01(i, seed_x)) * u
		var dir := Vector2(1, 0).rotated((_hash01(i, 3 + seed_x) - 0.5) * 0.5)
		ci.draw_line(p, p + dir * len, Color(darkc, 0.55), 2.2 * u, true)
		ci.draw_line(p + Vector2(0, -1.5 * u), p + Vector2(0, -1.5 * u) + dir * len * 0.7, Color(base.lightened(0.5), 0.6), 1.5 * u, true)
	# верёвки
	var rope := Color("#c0392b") if hp >= 3 else Color("#8a4b1c")
	var ropes: Array[float] = []
	if hp >= 2:
		ropes = [0.3, 0.7]
	else:
		ropes = [0.5]
	for k: float in ropes:
		var x := face.position.x + face.size.x * k
		ci.draw_line(Vector2(x, face.position.y + 1 * u), Vector2(x, face.end.y - 1 * u), rope.darkened(0.4), 9.0 * u, true)
		ci.draw_line(Vector2(x, face.position.y + 1 * u), Vector2(x, face.end.y - 1 * u), rope, 6.0 * u, true)
		ci.draw_line(Vector2(x - 1.5 * u, face.position.y + 2 * u), Vector2(x - 1.5 * u, face.end.y - 2 * u), Color(rope.lightened(0.5), 0.6), 1.6 * u, true)
	if hp <= 1:
		# торчащие соломинки по краям
		for i in 5:
			var side := -1.0 if i % 2 == 0 else 1.0
			var y := face.position.y + face.size.y * (0.25 + 0.15 * i)
			var x0 := face.position.x if side < 0 else face.end.x
			ci.draw_line(Vector2(x0, y), Vector2(x0 + side * 9.0 * u, y - 4.0 * u), Color(base.lightened(0.2)), 2.4 * u, true)
	# блик сверху
	ci.draw_line(face.position + Vector2(radius, 3 * u), Vector2(face.end.x - radius * 1.6, face.position.y + 3 * u), Color(1, 1, 1, 0.55), 3.0 * u, true)


## Лёд поверх фигурки, hp 1..2.
static func draw_ice(ci: CanvasItem, hp: int, rect: Rect2) -> void:
	var r := rect.grow(-rect.size.x * 0.02)
	var u := r.size.x / 100.0
	var radius := 14.0 * u
	var poly := _rounded_rect(r, radius)
	var a := 0.36 if hp >= 2 else 0.22
	var yr := Vector2(r.position.y, r.end.y)
	fill_gradient(ci, poly, Color(0.80, 0.96, 1.0, a + 0.16), Color(0.45, 0.80, 1.0, a), Color(0.30, 0.62, 1.0, a + 0.12), yr.x, yr.y)
	# толща льда у краёв
	_aa_edge(ci, _rounded_rect(r.grow(-4.5 * u), radius * 0.8), Color(0.55, 0.85, 1.0, 0.55 if hp >= 2 else 0.35), 6.0 * u)
	_aa_edge(ci, poly, Color(1, 1, 1, 0.95), 3.2 * u)
	if hp >= 2:
		_aa_edge(ci, _rounded_rect(r.grow(-7 * u), radius * 0.7), Color(1, 1, 1, 0.55), 2.2 * u)
		# морозные уголки
		for c in 4:
			var corner := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][c] as Vector2
			var inward := (r.get_center() - corner).normalized()
			ci.draw_circle(corner + inward * 13 * u, 6 * u, Color(1, 1, 1, 0.45))
	# диагональные блики
	var p0 := r.position + Vector2(16, 30) * u
	ci.draw_line(p0, p0 + Vector2(22, -22) * u, Color(1, 1, 1, 0.85), 5.0 * u, true)
	var p1 := r.position + Vector2(18, 48) * u
	ci.draw_line(p1, p1 + Vector2(38, -38) * u, Color(1, 1, 1, 0.55), 3.0 * u, true)
	var p2 := r.position + Vector2(64, 88) * u
	ci.draw_line(p2, p2 + Vector2(22, -22) * u, Color(1, 1, 1, 0.5), 3.0 * u, true)
	if hp <= 1:
		# трещины
		var c0 := r.position + Vector2(62, 36) * u
		var crack := PackedVector2Array([c0 + Vector2(-26, -26) * u, c0, c0 + Vector2(10, 22) * u, c0 + Vector2(4, 44) * u])
		ci.draw_polyline(crack, Color(1, 1, 1, 0.9), 2.4 * u, true)
		ci.draw_line(c0, c0 + Vector2(26, -6) * u, Color(1, 1, 1, 0.85), 2.0 * u, true)
		ci.draw_line(c0 + Vector2(10, 22) * u, c0 + Vector2(-14, 30) * u, Color(1, 1, 1, 0.8), 1.8 * u, true)


## Слой грядки под фигуркой: level 1..2.
static func draw_grass(ci: CanvasItem, level: int, rect: Rect2) -> void:
	if level <= 0:
		return
	var r := rect.grow(-rect.size.x * 0.03)
	var u := r.size.x / 100.0
	var col := Palette.GRASS_1 if level == 1 else Palette.GRASS_2
	var poly := _rounded_rect(r, 14 * u)
	fill_gradient(ci, poly, col.lightened(0.25), col, col.darkened(0.18), r.position.y, r.end.y)
	_aa_edge(ci, poly, col.darkened(0.3), 2.0 * u)
	# травинки
	var seed_x := int(rect.position.x * 3.0 + rect.position.y * 5.0)
	var n := 7 if level == 1 else 12
	for i in n:
		var hx := _hash01(seed_x + i, 11)
		var hy := _hash01(seed_x + i, 17)
		var p := Vector2(r.position.x + 10 * u + hx * (r.size.x - 20 * u), r.position.y + 18 * u + hy * (r.size.y - 26 * u))
		var h := (8.0 + 6.0 * _hash01(i, seed_x)) * u
		var dark := col.darkened(0.3 if level == 1 else 0.4)
		ci.draw_line(p, p + Vector2(-3, -h / u) * u, dark, 2.2 * u, true)
		ci.draw_line(p, p + Vector2(3, -h / u * 0.8) * u, dark, 2.2 * u, true)
		ci.draw_line(p + Vector2(0.5, 0) * u, p + Vector2(-2.5, -h / u + 1) * u, col.lightened(0.45), 1.0 * u, true)
	if level >= 2:
		# цветочки
		for i in 2:
			var p := Vector2(r.position.x + (25 + 50 * i) * u, r.position.y + (28 + 44 * i) * u)
			for k in 5:
				ci.draw_circle(p + Vector2.from_angle(TAU * k / 5.0) * 3.2 * u, 2.6 * u, Color(1, 1, 1, 0.95))
			ci.draw_circle(p, 2.2 * u, Palette.GOLD)


## Иконка цели: "c0".."c5", "hay", "ice", "grass", "carrot", "score".
static func draw_goal_icon(ci: CanvasItem, goal_key: String, center: Vector2, size: float) -> void:
	if goal_key.begins_with("c") and goal_key.length() == 2 and goal_key.substr(1).is_valid_int():
		draw_basic(ci, int(goal_key.substr(1)), center, size * 1.08)
		return
	var rect := Rect2(center - Vector2(size, size) * 0.42, Vector2(size, size) * 0.84)
	match goal_key:
		"hay":
			draw_hay(ci, 2, rect)
		"ice":
			var u := rect.size.x / 100.0
			ci.draw_colored_polygon(_rounded_rect(Rect2(rect.position + Vector2(0, 5 * u), rect.size), 14 * u), Color(0.12, 0.02, 0.2, 0.25))
			ci.draw_colored_polygon(_rounded_rect(rect, 14 * u), Color("#2a6fb8"))
			draw_ice(ci, 2, rect.grow(-3 * u))
		"grass":
			var u2 := rect.size.x / 100.0
			ci.draw_colored_polygon(_rounded_rect(Rect2(rect.position + Vector2(0, 5 * u2), rect.size), 14 * u2), Color(0.12, 0.02, 0.2, 0.25))
			ci.draw_colored_polygon(_rounded_rect(rect.grow(1.5 * u2), 15 * u2), Color("#1d6b22"))
			draw_grass(ci, 2, rect)
		"carrot":
			draw_carrot(ci, center, size * 1.1)
		"score":
			draw_score_star(ci, center, size)
		_:
			draw_score_star(ci, center, size)


static func draw_score_star(ci: CanvasItem, center: Vector2, size: float) -> void:
	var pts: PackedVector2Array = _cached("score_star", func() -> PackedVector2Array: return round_poly(_star_pts(5, 112.0, 58.0, Vector2(0, 8)), 16.0))
	glossy_body(ci, pts, _xf(center, size * 1.05), Palette.GOLD, Color("#fff6b0"), Palette.GOLD_DARK, "score_star", 1.0)
	sparkle(ci, center + Vector2(-0.16, -0.12) * size, size * 0.09)
