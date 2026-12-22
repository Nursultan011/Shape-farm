class_name Icons
extends RefCounted
## Процедурные иконки (эмодзи-шрифта нет): всё рисуется примитивами.
## Icons.draw(ci, id, center, size) — рисует иконку в квадрате size×size.
## Иконки целей уровня ("goal:c0", "goal:hay"…) берутся из PieceArt.draw_goal_icon, если он есть.

const PIECE_ART := "res://scripts/board/piece_art.gd"
const OL := Color("#2b1450")          # общая обводка
const OLW := 5.0

static var _piece_art: Script = null
static var _piece_art_checked := false


static func piece_art() -> Script:
	if not _piece_art_checked:
		_piece_art_checked = true
		if ResourceLoader.exists(PIECE_ART):
			_piece_art = load(PIECE_ART) as Script
	return _piece_art


static func draw(ci: CanvasItem, id: String, center: Vector2, size: float, rot: float = 0.0) -> void:
	if id.begins_with("goal:"):
		draw_goal(ci, id.substr(5), center, size)
		return
	var u := size / 100.0
	_current_xform = Transform2D(rot, Vector2(u, u), 0.0, center)
	ci.draw_set_transform_matrix(_current_xform)
	match id:
		"coin": _coin(ci)
		"star": _star(ci, true)
		"star_empty": _star(ci, false)
		"heart": _heart(ci)
		"gift": _gift(ci)
		"chest": _chest(ci, false)
		"chest_open": _chest(ci, true)
		"trophy": _trophy(ci)
		"lock": _lock(ci)
		"gear": _gear(ci)
		"play": _play(ci)
		"pause": _pause(ci)
		"check": _check(ci)
		"close": _close(ci)
		"plus": _plus(ci)
		"hammer": _hammer(ci)
		"rake": _rake(ci)
		"pitchfork": _pitchfork(ci)
		"shuffle": _wind(ci)
		"rocket": _rocket(ci)
		"bomb": _bomb(ci)
		"rainbow": _rainbow(ci)
		"flame": _flame(ci)
		"barn", "farm": _barn(ci)
		"calendar": _calendar(ci)
		"sound_on": _speaker(ci, true)
		"sound_off": _speaker(ci, false)
		"music": _music(ci)
		"restart": _restart(ci)
		"map": _map(ci)
		"hand": _hand(ci)
		"avatar": _avatar(ci)
		"moves": _moves(ci)
		"speed": _speed(ci)
		"shake": _shake(ci)
		"help": _help(ci)
		"shop": _shop(ci)
		"zoom": _magnifier(ci)
		"quest": _quest(ci)
		"propeller": _propeller(ci)
		_:
			ci.draw_circle(Vector2.ZERO, 40, Color("#ff5c9a"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Иконка цели уровня: PieceArt, если есть, иначе собственный вариант.
static func draw_goal(ci: CanvasItem, key: String, center: Vector2, size: float) -> void:
	var pa := piece_art()
	if pa != null:
		pa.call("draw_goal_icon", ci, key, center, size)
		return
	var u := size / 100.0
	ci.draw_set_transform(center, 0.0, Vector2(u, u))
	if key.begins_with("c") and key.length() == 2:
		_piece(ci, int(key.substr(1)))
	else:
		match key:
			"hay": _hay(ci)
			"ice": _ice(ci)
			"grass": _grass(ci)
			"carrot": _carrot(ci)
			_: ci.draw_circle(Vector2.ZERO, 40, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------------
# Геометрия
# ---------------------------------------------------------------------

static func star_pts(c: Vector2, r_out: float, r_in: float, n: int = 5, rot: float = -PI / 2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		var a := rot + PI * i / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func ellipse_pts(c: Vector2, rx: float, ry: float, n: int = 28, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var full := is_equal_approx(a1 - a0, TAU)
	var cnt := n if full else n + 1
	for i in cnt:
		var a := a0 + (a1 - a0) * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var p := pts.duplicate()
	p.append(pts[0])
	return p


## Залитый полигон с обводкой.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, outline: Color = OL, w: float = OLW) -> void:
	if w > 0.0:
		ci.draw_polyline(closed(pts), outline, w * 2.0, true)
	ci.draw_colored_polygon(pts, fill)


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, outline: Color = OL, w: float = OLW) -> void:
	shape(ci, ellipse_pts(c, rx, ry), fill, outline, w)


static func circle(ci: CanvasItem, c: Vector2, r: float, fill: Color, outline: Color = OL, w: float = OLW) -> void:
	if w > 0.0:
		ci.draw_circle(c, r + w, outline)
	ci.draw_circle(c, r, fill)


static func rrect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, outline: Color = OL, w: float = OLW) -> void:
	if w > 0.0:
		UiKit.draw_round_rect(ci, r.grow(w), radius + w, outline)
	UiKit.draw_round_rect(ci, r, radius, fill)


static func gloss(ci: CanvasItem, c: Vector2, rx: float, ry: float, a: float = 0.55) -> void:
	ci.draw_colored_polygon(ellipse_pts(c, rx, ry, 20), Color(1, 1, 1, a))


static func thick_line(ci: CanvasItem, a: Vector2, b: Vector2, w: float, color: Color, outline: Color = OL, ow: float = OLW) -> void:
	if ow > 0.0:
		ci.draw_line(a, b, outline, w + ow * 2.0, true)
		ci.draw_circle(a, (w + ow * 2.0) * 0.5, outline)
		ci.draw_circle(b, (w + ow * 2.0) * 0.5, outline)
	ci.draw_line(a, b, color, w, true)
	ci.draw_circle(a, w * 0.5, color)
	ci.draw_circle(b, w * 0.5, color)


# ---------------------------------------------------------------------
# Иконки (координаты -50..50)
# ---------------------------------------------------------------------

static func _coin(ci: CanvasItem) -> void:
	circle(ci, Vector2(0, 3), 42, Color("#e08a00"))
	ci.draw_circle(Vector2(0, -1), 40, Color("#ffd23f"))
	ci.draw_arc(Vector2(0, -1), 29, 0, TAU, 32, Color("#ffeb85"), 5, true)
	ci.draw_colored_polygon(star_pts(Vector2(0, 0), 19, 8.5), Color("#f0a000"))
	ci.draw_colored_polygon(star_pts(Vector2(0, -2), 17, 7.5), Color("#ffe066"))
	gloss(ci, Vector2(-15, -19), 12, 7, 0.65)


static func _star(ci: CanvasItem, filled: bool) -> void:
	var pts := star_pts(Vector2(0, 4), 50, 23)
	if filled:
		shape(ci, pts, Color("#ffd23f"), Color("#b86200"), 5)
		ci.draw_colored_polygon(star_pts(Vector2(0, 9), 40, 18), Color("#ffb21f"))
		ci.draw_colored_polygon(star_pts(Vector2(-1, 1), 36, 16.5), Color("#ffe14d"))
		gloss(ci, Vector2(-10, -10), 9, 6, 0.7)
	else:
		shape(ci, pts, Color(0.24, 0.12, 0.42, 0.45), Color(1, 1, 1, 0.75), 3.5)


static func _heart(ci: CanvasItem) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(Vector2(x, y + 2) * 2.7)
	shape(ci, pts, Color("#ff4d6d"))
	gloss(ci, Vector2(-17, -16), 10, 7, 0.6)


static func _gift(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-38, -8, 76, 52), 6, Color("#ff4d8a"))
	rrect(ci, Rect2(-44, -26, 88, 22), 6, Color("#ff2f6e"))
	ci.draw_rect(Rect2(-8, -26, 16, 70), Color("#ffd23f"))
	ellipse(ci, Vector2(-17, -36), 16, 11, Color("#ffd23f"))
	ellipse(ci, Vector2(17, -36), 16, 11, Color("#ffd23f"))
	circle(ci, Vector2(0, -32), 8, Color("#ffb21f"))
	gloss(ci, Vector2(-26, -19), 9, 3, 0.5)


static func _chest(ci: CanvasItem, open: bool) -> void:
	if open:
		# Откинутая крышка позади, сияние из сундука
		shape(ci, PackedVector2Array([Vector2(-40, -10), Vector2(40, -10), Vector2(34, -50), Vector2(-34, -50)]), Color("#d4823a"))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-34, -14), Vector2(34, -14), Vector2(29, -44), Vector2(-29, -44)]), Color("#8a4a1c"))
		ci.draw_rect(Rect2(-30, -48, 7, 36), Color("#ffd23f"))
		ci.draw_rect(Rect2(23, -48, 7, 36), Color("#ffd23f"))
		for i in 9:
			var a := -PI + 0.3 + i * (PI - 0.6) / 8.0
			var tip := Vector2(cos(a), sin(a)) * 66 + Vector2(0, -8)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-7, -8), tip, Vector2(7, -8)]), Color(1, 0.95, 0.55, 0.8))
	rrect(ci, Rect2(-44, -6, 88, 46), 6, Color("#b8692e"))
	ci.draw_line(Vector2(-42, 12), Vector2(42, 12), Color("#8a4a1c"), 3)
	ci.draw_line(Vector2(-42, 26), Vector2(42, 26), Color("#8a4a1c"), 3)
	if open:
		ci.draw_colored_polygon(ellipse_pts(Vector2(0, -6), 40, 9), Color("#5a2a0c"))
		ci.draw_circle(Vector2(-12, -10), 9, Color("#ffd23f"))
		ci.draw_circle(Vector2(8, -12), 9, Color("#ffe066"))
		ci.draw_circle(Vector2(22, -8), 7, Color("#ffd23f"))
		ci.draw_colored_polygon(star_pts(Vector2(-2, -22), 9, 4), Color("#fff6c2"))
	else:
		shape(ci, PackedVector2Array([Vector2(-44, -6), Vector2(-44, -22), Vector2(-30, -36), Vector2(30, -36), Vector2(44, -22), Vector2(44, -6)]), Color("#d4823a"))
		ci.draw_rect(Rect2(-31, -35, 8, 29), Color("#ffd23f"))
		ci.draw_rect(Rect2(23, -35, 8, 29), Color("#ffd23f"))
		gloss(ci, Vector2(-12, -27), 16, 4, 0.35)
	ci.draw_rect(Rect2(-31, -6, 8, 46), Color("#ffd23f"))
	ci.draw_rect(Rect2(23, -6, 8, 46), Color("#ffd23f"))
	rrect(ci, Rect2(-10, -2 if open else -14, 20, 24), 4, Color("#ffd23f"), OL, 3)
	var ky := 8.0 if open else -4.0
	ci.draw_circle(Vector2(0, ky), 3.5, OL)
	ci.draw_rect(Rect2(-1.5, ky, 3, 8), OL)


static func _trophy(ci: CanvasItem) -> void:
	ci.draw_arc(Vector2(-30, -16), 16, PI * 0.5, PI * 1.5, 16, OL, 15, true)
	ci.draw_arc(Vector2(30, -16), 16, -PI * 0.5, PI * 0.5, 16, OL, 15, true)
	ci.draw_arc(Vector2(-30, -16), 16, PI * 0.5, PI * 1.5, 16, Color("#ffb21f"), 7, true)
	ci.draw_arc(Vector2(30, -16), 16, -PI * 0.5, PI * 0.5, 16, Color("#ffb21f"), 7, true)
	var cup := PackedVector2Array([Vector2(-34, -40), Vector2(34, -40)])
	for i in 13:
		var a := float(i) / 12.0 * PI
		cup.append(Vector2(cos(a) * 34, -32 + sin(a) * 40))
	shape(ci, cup, Color("#ffd23f"))
	rrect(ci, Rect2(-7, 6, 14, 18), 2, Color("#ffb21f"))
	rrect(ci, Rect2(-26, 24, 52, 18), 6, Color("#a65bff"))
	ci.draw_colored_polygon(star_pts(Vector2(0, -18), 14, 6), Color("#fff3a0"))
	gloss(ci, Vector2(-18, -28), 7, 10, 0.5)


static func _lock(ci: CanvasItem) -> void:
	ci.draw_arc(Vector2(0, -12), 22, PI, TAU, 20, OL, 22, true)
	ci.draw_arc(Vector2(0, -12), 22, PI, TAU, 20, Color("#c9cfe0"), 11, true)
	ci.draw_rect(Rect2(-33, -14, 11, 6), OL)
	ci.draw_rect(Rect2(22, -14, 11, 6), OL)
	rrect(ci, Rect2(-34, -12, 68, 52), 12, Color("#ffb627"))
	ci.draw_circle(Vector2(0, 8), 8, OL)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-5, 10), Vector2(5, 10), Vector2(3, 26), Vector2(-3, 26)]), OL)
	gloss(ci, Vector2(-18, -2), 8, 4, 0.5)


static func _gear(ci: CanvasItem) -> void:
	var pts := PackedVector2Array()
	var teeth := 8
	for i in teeth * 4:
		var a := TAU * i / (teeth * 4.0) + PI / (teeth * 4.0)
		var r := 46.0 if (i % 4 == 1 or i % 4 == 2) else 34.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	shape(ci, pts, Color("#eef1ff"))
	ci.draw_circle(Vector2.ZERO, 26, Color("#c8cdea"))
	circle(ci, Vector2.ZERO, 12, Color("#7a7fb0"), OL, 4)


static func _play(ci: CanvasItem) -> void:
	shape(ci, PackedVector2Array([Vector2(-24, -36), Vector2(38, 0), Vector2(-24, 36)]), Color.WHITE, OL, 4)


static func _pause(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-30, -36, 22, 72), 7, Color.WHITE, OL, 4)
	rrect(ci, Rect2(8, -36, 22, 72), 7, Color.WHITE, OL, 4)


static func _check(ci: CanvasItem) -> void:
	circle(ci, Vector2.ZERO, 44, Color("#35d05c"), Color("#1e7a35"), 4)
	gloss(ci, Vector2(-14, -20), 14, 7, 0.4)
	var pts := PackedVector2Array([Vector2(-22, 2), Vector2(-6, 18), Vector2(24, -16)])
	ci.draw_polyline(pts, Color("#1e7a35"), 18, true)
	ci.draw_polyline(pts, Color.WHITE, 11, true)


static func _close(ci: CanvasItem) -> void:
	thick_line(ci, Vector2(-24, -24), Vector2(24, 24), 15, Color.WHITE)
	thick_line(ci, Vector2(24, -24), Vector2(-24, 24), 15, Color.WHITE, OL, 0)


static func _plus(ci: CanvasItem) -> void:
	thick_line(ci, Vector2(0, -28), Vector2(0, 28), 16, Color.WHITE)
	thick_line(ci, Vector2(-28, 0), Vector2(28, 0), 16, Color.WHITE)
	ci.draw_line(Vector2(0, -28), Vector2(0, 28), Color.WHITE, 16)


static func _handle(ci: CanvasItem, a: Vector2, b: Vector2) -> void:
	thick_line(ci, a, b, 12, Color("#d08a45"))
	ci.draw_line(a + Vector2(-2, 0), b + Vector2(-2, 0), Color("#f0b070"), 3)


static func _hammer(ci: CanvasItem) -> void:
	_rot_draw(ci, -0.55, func() -> void:
		_handle(ci, Vector2(0, -8), Vector2(0, 46))
		rrect(ci, Rect2(-36, -34, 72, 28), 7, Color("#a9b3d6"))
		ci.draw_rect(Rect2(-36, -34, 12, 28), Color("#7d88b8"))
		ci.draw_rect(Rect2(24, -34, 12, 28), Color("#7d88b8"))
		gloss(ci, Vector2(-2, -27), 18, 4, 0.6))


static func _rake(ci: CanvasItem) -> void:
	_rot_draw(ci, -0.5, func() -> void:
		_handle(ci, Vector2(0, -26), Vector2(0, 48))
		for i in 6:
			var x := -33.0 + i * 13.2
			rrect(ci, Rect2(x - 3, -34, 6, 18), 3, Color("#a9b3d6"), OL, 3)
		rrect(ci, Rect2(-40, -44, 80, 12), 5, Color("#ff8a1f")))


static func _pitchfork(ci: CanvasItem) -> void:
	_rot_draw(ci, 0.5, func() -> void:
		_handle(ci, Vector2(0, -10), Vector2(0, 48))
		for x in [-18.0, 0.0, 18.0]:
			shape(ci, PackedVector2Array([Vector2(x - 4, -12), Vector2(x - 4, -40), Vector2(x, -50), Vector2(x + 4, -40), Vector2(x + 4, -12)]), Color("#c3cbe8"), OL, 3)
		rrect(ci, Rect2(-24, -16, 48, 10), 5, Color("#a9b3d6"), OL, 3))


static func _rot_draw(ci: CanvasItem, rot: float, fn: Callable) -> void:
	# Текущая трансформация — масштаб u с центром; добавляем поворот вокруг центра иконки.
	var t := _current_xform
	ci.draw_set_transform_matrix(t * Transform2D(rot, Vector2.ZERO))
	fn.call()
	ci.draw_set_transform_matrix(t)


static var _current_xform := Transform2D.IDENTITY


static func _shop(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-36, -14, 72, 54), 5, Color("#ffe8c2"))
	rrect(ci, Rect2(-28, 0, 24, 40), 3, Color("#b8692e"), OL, 3)
	rrect(ci, Rect2(4, 0, 26, 20), 3, Color("#9fe0ff"), OL, 3)
	shape(ci, PackedVector2Array([Vector2(-36, -42), Vector2(36, -42), Vector2(46, -10), Vector2(-46, -10)]), Color.WHITE)
	for i in 5:
		var x0 := -36.0 + i * 14.4
		var b0 := -46.0 + i * 18.4
		var c := Color("#ff4d6d") if i % 2 == 0 else Color.WHITE
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, -42), Vector2(x0 + 14.4, -42), Vector2(b0 + 18.4, -10), Vector2(b0, -10)]), c)
		ci.draw_circle(Vector2(b0 + 9.2, -10), 9.2, c)


static func _magnifier(ci: CanvasItem) -> void:
	thick_line(ci, Vector2(16, 16), Vector2(36, 36), 14, Color("#ffb347"))
	circle(ci, Vector2(-8, -8), 32, Color("#eef1ff"))
	circle(ci, Vector2(-8, -8), 22, Color("#8fd8ff"), OL, 3)
	gloss(ci, Vector2(-16, -16), 8, 6, 0.8)


static func _quest(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-34, -38, 68, 80), 9, Color("#ffb347"))
	rrect(ci, Rect2(-26, -28, 52, 62), 4, Color("#fff7e8"), OL, 2.5)
	rrect(ci, Rect2(-16, -47, 32, 17), 6, Color("#a9b3d6"), OL, 4)
	for i in 3:
		var y := -16.0 + i * 17.0
		ci.draw_line(Vector2(-3, y), Vector2(19, y), Color("#b8a6d6"), 6)
		if i < 2:
			ci.draw_polyline(PackedVector2Array([Vector2(-20, y - 1), Vector2(-15, y + 5), Vector2(-8, y - 6)]), Color("#1e9a3f"), 5, true)
		else:
			ci.draw_arc(Vector2(-14, y), 5, 0, TAU, 12, Color("#b8a6d6"), 3)


static func _propeller(ci: CanvasItem) -> void:
	for i in 4:
		var a := TAU * i / 4.0 + 0.5
		var d := Vector2(cos(a), sin(a))
		var n := Vector2(-d.y, d.x)
		var pts := PackedVector2Array()
		for k in 17:
			var t := TAU * k / 16.0
			if k < 16:
				pts.append(d * (25 + cos(t) * 21) + n * (sin(t) * 12 + 4))
		shape(ci, pts, Color("#4cb8ff") if i % 2 == 0 else Color("#ffd23f"), OL, 4)
	circle(ci, Vector2.ZERO, 12, Color("#ff5c9a"), OL, 4)
	gloss(ci, Vector2(-3, -4), 4, 3, 0.7)


static func _wind(ci: CanvasItem) -> void:
	var lines := [
		[Vector2(-40, -18), Vector2(10, -18), 14.0, -1.0],
		[Vector2(-44, 4), Vector2(26, 4), 12.0, 1.0],
		[Vector2(-34, 26), Vector2(4, 26), 10.0, 1.0],
	]
	for pass_i in 2:
		for l in lines:
			var a: Vector2 = l[0]
			var b: Vector2 = l[1]
			var r: float = l[2]
			var dir: float = l[3]
			var col := OL if pass_i == 0 else Color("#7fd8ff")
			var w := 17.0 if pass_i == 0 else 8.0
			ci.draw_line(a, b, col, w, true)
			var cc := b + Vector2(0, r * dir)
			var arc_start := -PI / 2 * dir
			ci.draw_arc(cc, r, arc_start, arc_start + PI * 1.4 * dir, 16, col, w, true)
			if pass_i == 0:
				ci.draw_circle(a, w * 0.5, col)
			else:
				ci.draw_circle(a, w * 0.5, col)
	ci.draw_line(Vector2(-36, -20), Vector2(4, -20), Color(1, 1, 1, 0.7), 3)


static func _rocket(ci: CanvasItem) -> void:
	_rot_draw(ci, PI / 4, func() -> void:
		shape(ci, PackedVector2Array([Vector2(-9, 26), Vector2(0, 50), Vector2(9, 26)]), Color("#ffc928"), OL, 3)
		shape(ci, PackedVector2Array([Vector2(-15, 10), Vector2(-28, 32), Vector2(-15, 28)]), Color("#ff4d6d"), OL, 3)
		shape(ci, PackedVector2Array([Vector2(15, 10), Vector2(28, 32), Vector2(15, 28)]), Color("#ff4d6d"), OL, 3)
		var body := PackedVector2Array([Vector2(-15, 28), Vector2(-15, -16), Vector2(0, -48), Vector2(15, -16), Vector2(15, 28)])
		shape(ci, body, Color("#f6f3ff"))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-15, -16), Vector2(0, -48), Vector2(15, -16)]), Color("#ff4d6d"))
		circle(ci, Vector2(0, 0), 7, Color("#3fa9ff"), OL, 3)
		ci.draw_rect(Rect2(-9, -12, 4, 34), Color(1, 1, 1, 0.8)))


static func _bomb(ci: CanvasItem) -> void:
	ci.draw_arc(Vector2(16, -34), 14, PI, PI * 1.6, 10, Color("#8a5a2c"), 5, true)
	rrect(ci, Rect2(-6, -38, 18, 12), 3, Color("#8f95b8"), OL, 3)
	circle(ci, Vector2(0, 8), 38, Color("#3b3f73"))
	ci.draw_circle(Vector2(6, 14), 30, Color("#2c2f5a"))
	gloss(ci, Vector2(-14, -8), 12, 9, 0.55)
	ci.draw_colored_polygon(star_pts(Vector2(24, -42), 13, 5, 6), Color("#ff8a1f"))
	ci.draw_colored_polygon(star_pts(Vector2(24, -42), 7, 3, 6), Color("#fff09a"))


static func _rainbow(ci: CanvasItem) -> void:
	ci.draw_circle(Vector2.ZERO, 46, OL)
	var n := 6
	for i in n:
		var a0 := TAU * i / n - PI / 2
		var pts := PackedVector2Array([Vector2.ZERO])
		for k in 9:
			var a := a0 + TAU / n * k / 8.0
			pts.append(Vector2(cos(a), sin(a)) * 41)
		ci.draw_colored_polygon(pts, Palette.piece(i))
	ci.draw_circle(Vector2.ZERO, 16, Color.WHITE)
	ci.draw_colored_polygon(star_pts(Vector2.ZERO, 13, 6), Color("#ffd23f"))
	gloss(ci, Vector2(-16, -20), 12, 7, 0.6)


static func _flame(ci: CanvasItem) -> void:
	var outer := PackedVector2Array([Vector2(0, 46), Vector2(-26, 36), Vector2(-36, 12), Vector2(-28, -14), Vector2(-14, -28),
		Vector2(-12, -10), Vector2(-2, -48), Vector2(16, -26), Vector2(30, -10), Vector2(36, 14), Vector2(26, 36)])
	shape(ci, outer, Color("#ff6a1f"), Color("#a3260a"), 4)
	var inner := PackedVector2Array([Vector2(0, 42), Vector2(-16, 32), Vector2(-20, 12), Vector2(-8, -6), Vector2(2, -22), Vector2(14, 0), Vector2(20, 18), Vector2(14, 34)])
	ci.draw_colored_polygon(inner, Color("#ffc928"))
	ci.draw_colored_polygon(ellipse_pts(Vector2(0, 26), 8, 13), Color("#fff6c2"))


static func _barn(ci: CanvasItem) -> void:
	shape(ci, PackedVector2Array([Vector2(-40, -4), Vector2(0, -42), Vector2(40, -4), Vector2(40, 42), Vector2(-40, 42)]), Color("#ff4d4d"))
	ci.draw_polyline(PackedVector2Array([Vector2(-46, 0), Vector2(0, -46), Vector2(46, 0)]), OL, 14, true)
	ci.draw_polyline(PackedVector2Array([Vector2(-44, 0), Vector2(0, -44), Vector2(44, 0)]), Color("#fff7e8"), 7, true)
	rrect(ci, Rect2(-17, 8, 34, 34), 2, Color("#fff7e8"), OL, 3)
	ci.draw_line(Vector2(-15, 10), Vector2(15, 40), Color("#ff4d4d"), 4)
	ci.draw_line(Vector2(15, 10), Vector2(-15, 40), Color("#ff4d4d"), 4)
	rrect(ci, Rect2(-8, -24, 16, 14), 2, Color("#ffd23f"), OL, 3)


static func _calendar(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-40, -32, 80, 76), 10, Color.WHITE)
	UiKit.draw_round_rect(ci, Rect2(-40, -32, 80, 24), 10, Color("#ff4d6d"))
	ci.draw_rect(Rect2(-40, -18, 80, 10), Color("#ff4d6d"))
	rrect(ci, Rect2(-24, -44, 9, 20), 4, Color("#c9cfe0"), OL, 3)
	rrect(ci, Rect2(15, -44, 9, 20), 4, Color("#c9cfe0"), OL, 3)
	var f := UiKit.font(900)
	ci.draw_string(f, Vector2(-14, 36), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("#ff4d6d"))


static func _speaker(ci: CanvasItem, on: bool) -> void:
	shape(ci, PackedVector2Array([Vector2(-38, -12), Vector2(-20, -12), Vector2(2, -32), Vector2(2, 32), Vector2(-20, 12), Vector2(-38, 12)]), Color.WHITE, OL, 4)
	if on:
		for r in [16.0, 30.0]:
			ci.draw_arc(Vector2(4, 0), r, -0.8, 0.8, 12, OL, 11, true)
			ci.draw_arc(Vector2(4, 0), r, -0.8, 0.8, 12, Color.WHITE, 5, true)
	else:
		thick_line(ci, Vector2(14, -14), Vector2(38, 14), 7, Color("#ff4d5e"), OL, 3)
		thick_line(ci, Vector2(38, -14), Vector2(14, 14), 7, Color("#ff4d5e"), OL, 3)


static func _music(ci: CanvasItem) -> void:
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-16, -30), Vector2(34, -42), Vector2(34, -26), Vector2(-16, -14)]), OL)
	thick_line(ci, Vector2(-14, -22), Vector2(-14, 26), 6, Color.WHITE, OL, 3)
	thick_line(ci, Vector2(32, -34), Vector2(32, 16), 6, Color.WHITE, OL, 3)
	ellipse(ci, Vector2(-22, 28), 13, 10, Color.WHITE, OL, 4)
	ellipse(ci, Vector2(24, 18), 13, 10, Color.WHITE, OL, 4)


static func _restart(ci: CanvasItem) -> void:
	ci.draw_arc(Vector2.ZERO, 30, -PI * 0.35, PI * 1.45, 28, OL, 20, true)
	ci.draw_arc(Vector2.ZERO, 30, -PI * 0.35, PI * 1.45, 28, Color.WHITE, 10, true)
	var tip := Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * 30
	shape(ci, PackedVector2Array([tip + Vector2(-16, -12), tip + Vector2(14, -14), tip + Vector2(4, 14)]), Color.WHITE, OL, 3)


static func _map(ci: CanvasItem) -> void:
	var cols := [Color("#7fe06a"), Color("#bff0a8"), Color("#7fe06a")]
	var xs := [-42.0, -14.0, 14.0, 42.0]
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-48, -34), Vector2(-14, -40), Vector2(14, -34), Vector2(48, -40), Vector2(48, 40), Vector2(14, 46), Vector2(-14, 40), Vector2(-48, 46)]), OL)
	for i in 3:
		var y0 := -34.0 if i % 2 == 0 else -40.0
		var y1 := -40.0 if i % 2 == 0 else -34.0
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + 80), Vector2(x0, y0 + 80)]), cols[i])
	for k in 5:
		ci.draw_circle(Vector2(-30 + k * 13, 20 - k * 9 + (k % 2) * 6), 3.2, Color("#ff8a1f"))
	thick_line(ci, Vector2(22, -24), Vector2(34, -12), 5, Color("#ff3b5c"), OL, 0)
	thick_line(ci, Vector2(34, -24), Vector2(22, -12), 5, Color("#ff3b5c"), OL, 0)


static func _hand(ci: CanvasItem) -> void:
	var skin := Color.WHITE
	rrect(ci, Rect2(-10, -50, 20, 54), 10, skin)
	rrect(ci, Rect2(-26, -10, 54, 46), 16, skin)
	rrect(ci, Rect2(10, -18, 16, 30), 8, skin)
	rrect(ci, Rect2(-28, -6, 16, 28), 8, skin)
	ci.draw_rect(Rect2(-8, -8, 16, 16), skin)
	rrect(ci, Rect2(-24, 36, 50, 14), 5, Color("#3fa9ff"), OL, 4)


static func _avatar(ci: CanvasItem) -> void:
	circle(ci, Vector2(0, 8), 32, Color("#ffd0a8"))
	ci.draw_circle(Vector2(-18, 16), 7, Color("#ff9eb0"))
	ci.draw_circle(Vector2(18, 16), 7, Color("#ff9eb0"))
	ci.draw_circle(Vector2(-11, 6), 4.5, OL)
	ci.draw_circle(Vector2(11, 6), 4.5, OL)
	ci.draw_circle(Vector2(-10, 4.5), 1.6, Color.WHITE)
	ci.draw_circle(Vector2(12, 4.5), 1.6, Color.WHITE)
	ci.draw_arc(Vector2(0, 16), 10, 0.3, PI - 0.3, 10, OL, 4, true)
	ellipse(ci, Vector2(0, -16), 48, 12, Color("#f2c14e"))
	shape(ci, PackedVector2Array([Vector2(-26, -16), Vector2(-22, -40), Vector2(0, -46), Vector2(22, -40), Vector2(26, -16)]), Color("#f7cf63"))
	ci.draw_rect(Rect2(-25, -26, 50, 8), Color("#ff4d6d"))
	gloss(ci, Vector2(-10, -38), 9, 4, 0.5)


static func _moves(ci: CanvasItem) -> void:
	circle(ci, Vector2.ZERO, 40, Color("#3fa9ff"))
	ci.draw_polyline(PackedVector2Array([Vector2(-18, 8), Vector2(0, -12), Vector2(18, 8)]), Color.WHITE, 10, true)


static func _speed(ci: CanvasItem) -> void:
	for i in 2:
		var x := -26.0 + i * 30.0
		shape(ci, PackedVector2Array([Vector2(x, -30), Vector2(x + 30, 0), Vector2(x, 30)]), Color("#ffd23f"), OL, 4)


static func _shake(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-18, -34, 36, 68), 8, Color("#3fa9ff"))
	rrect(ci, Rect2(-12, -26, 24, 46), 4, Color("#bfefff"), OL, 0)
	for s in [-1.0, 1.0]:
		ci.draw_arc(Vector2(0, 0), 32, -0.5 if s > 0 else PI - 0.5, 0.5 if s > 0 else PI + 0.5, 8, OL, 7, true)
		ci.draw_arc(Vector2(0, 0), 32, -0.5 if s > 0 else PI - 0.5, 0.5 if s > 0 else PI + 0.5, 8, Color.WHITE, 3, true)


static func _help(ci: CanvasItem) -> void:
	_avatar(ci)


# ----- запасные иконки целей -----

static func _piece(ci: CanvasItem, idx: int) -> void:
	var main := Palette.piece(idx)
	var dark := Palette.piece_dark(idx)
	match idx % 6:
		0:
			circle(ci, Vector2.ZERO, 40, main, dark, 4)
		1:
			rrect(ci, Rect2(-38, -38, 76, 76), 14, main, dark, 4)
		2:
			shape(ci, PackedVector2Array([Vector2(0, -44), Vector2(42, 36), Vector2(-42, 36)]), main, dark, 4)
		3:
			shape(ci, PackedVector2Array([Vector2(0, -46), Vector2(40, 0), Vector2(0, 46), Vector2(-40, 0)]), main, dark, 4)
		4:
			shape(ci, star_pts(Vector2(0, 4), 46, 22), main, dark, 4)
		5:
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * 42)
			shape(ci, pts, main, dark, 4)
	gloss(ci, Vector2(-12, -16), 12, 7, 0.55)


static func _hay(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-42, -32, 84, 64), 14, Palette.HAY, Palette.HAY_DARK, 4)
	for y in [-14.0, 2.0, 18.0]:
		ci.draw_line(Vector2(-36, y), Vector2(36, y + 3), Palette.HAY_DARK, 3)
	ci.draw_rect(Rect2(-18, -32, 7, 64), Color("#c0392b"))
	ci.draw_rect(Rect2(12, -32, 7, 64), Color("#c0392b"))


static func _ice(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-40, -40, 80, 80), 14, Color("#bfefff"), Color("#4fa8d8"), 4)
	ci.draw_line(Vector2(-24, 20), Vector2(10, -24), Color.WHITE, 6)
	ci.draw_line(Vector2(-6, 28), Vector2(22, -6), Color(1, 1, 1, 0.7), 4)


static func _grass(ci: CanvasItem) -> void:
	rrect(ci, Rect2(-40, -10, 80, 46), 12, Palette.GRASS_2, Color("#1e7a35"), 4)
	for i in 5:
		var x := -30.0 + i * 15.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 7, -4), Vector2(x + 2, -38 + (i % 2) * 10), Vector2(x + 7, -4)]), Palette.GRASS_1)


static func _carrot(ci: CanvasItem) -> void:
	for a in [-0.5, 0.0, 0.5]:
		var tip := Vector2(sin(a) * 26, -46)
		shape(ci, PackedVector2Array([Vector2(-5, -22), tip, Vector2(5, -22)]), Palette.CARROT_LEAF, OL, 3)
	shape(ci, PackedVector2Array([Vector2(-20, -24), Vector2(20, -24), Vector2(4, 46), Vector2(-4, 46)]), Palette.CARROT)
	ci.draw_line(Vector2(-12, -6), Vector2(-2, -6), Color("#c24f00"), 3)
	ci.draw_line(Vector2(4, 12), Vector2(12, 12), Color("#c24f00"), 3)
