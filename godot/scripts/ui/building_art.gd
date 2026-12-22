class_name BuildingArt
extends RefCounted
## Процедурные иллюстрации построек фермы. 8 построек × стадии 0..3.
## Стадии 4–5 (за монеты): гирлянда с огоньками, затем золотая звезда и второй флажок.
## Стадия 0 — «стройплощадка» (полупрозрачный силуэт и табличка), 1 — постройка,
## 2 — + забор, цветы и детали, 3 — + золотой флажок, гирлянда и сияние.
## Координаты: квадрат -50..50, земля на y = 44.

const OL := Icons.OL


static func draw(ci: CanvasItem, index: int, stage: int, center: Vector2, size: float, time: float = 0.0) -> void:
	var u := size / 100.0
	var xf := Transform2D(0.0, Vector2(u, u), 0.0, center)
	ci.draw_set_transform_matrix(xf)
	draw_ground(ci, stage)
	if stage <= 0:
		_ghost(ci, index)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if stage >= 3:
		draw_rays(ci, time * 0.3, Vector2(0, -4))
	draw_body(ci, index, stage)
	if has_blades(index):
		draw_blades(ci, index, time, blades_hub(index))
	draw_top(ci, index, stage)
	draw_anim(ci, index, stage, time)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------------
# Слои (для запекания: статичные слои — текстуры, вращение/полёт — transform узлов).
# Все функции рисуют в единицах «квадрата -50..50» относительно текущего transform.
# Порядок: ground → rays → body → blades → top → anim.
# ---------------------------------------------------------------------

## Земля-островок (и силуэт для стадии 0 — в draw_body).
static func draw_ground(ci: CanvasItem, stage: int) -> void:
	ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(0, 46), 56, 10), Color(0.12, 0.35, 0.1, 0.25))
	ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(0, 43), 52, 9), Color("#7fe06a") if stage > 0 else Color("#d8c08a"))


## Сияние (стадия 3): лучи вокруг center, поворот angle.
static func draw_rays(ci: CanvasItem, angle: float, center: Vector2) -> void:
	for i in 10:
		var a := TAU * i / 10.0 + angle
		var tip := Vector2(cos(a), sin(a)) * 70 + center
		ci.draw_colored_polygon(PackedVector2Array([center + Vector2(cos(a + 0.12), sin(a + 0.12)) * 10, tip, center + Vector2(cos(a - 0.12), sin(a - 0.12)) * 10]), Color(1, 0.95, 0.6, 0.28))


static func has_blades(index: int) -> bool:
	return index % 8 == 2 or index % 8 == 6


static func blades_hub(index: int) -> Vector2:
	return Vector2(0, -18) if index % 8 == 2 else Vector2(0, -22)


## Есть ли у постройки анимация, кроме лопастей/лучей (пчёлы, брызги фонтана).
static func has_anim(index: int, stage: int) -> bool:
	return stage > 0 and (index % 8 == 4 or index % 8 == 7)


## Статичное тело постройки (забор, здание; стадия 0 — силуэт-стройплощадка).
static func draw_body(ci: CanvasItem, index: int, stage: int) -> void:
	if stage <= 0:
		_ghost(ci, index)
		return
	if stage >= 2:
		_fence(ci)
	match index % 8:
		0: _barn(ci, stage)
		1: _coop(ci, stage)
		2: _mill_body(ci)
		3: _greenhouse(ci, stage)
		4: _apiary(ci, stage)
		5: _dairy(ci, stage)
		6: _windmill_body(ci)
		7: _fountain(ci, stage)


## Лопасти мельниц вокруг hub (time — угол как в анимации).
static func draw_blades(ci: CanvasItem, index: int, time: float, hub: Vector2) -> void:
	if index % 8 == 2:
		var a0 := time * 0.8
		for i in 4:
			var a := a0 + TAU * i / 4.0
			var dir := Vector2(cos(a), sin(a))
			var nrm := Vector2(-dir.y, dir.x)
			var pts := PackedVector2Array([hub + nrm * 2, hub + dir * 40 + nrm * 2, hub + dir * 40 + nrm * 12, hub + dir * 10 + nrm * 12])
			Icons.shape(ci, pts, Color("#fff7e8"), OL, 2.5)
	elif index % 8 == 6:
		var a0 := time * 1.6
		for i in 3:
			var a := a0 + TAU * i / 3.0
			var dir := Vector2(cos(a), sin(a))
			var nrm := Vector2(-dir.y, dir.x)
			Icons.shape(ci, PackedVector2Array([hub + nrm * 3, hub + dir * 44, hub - nrm * 5 + dir * 12]), Color("#e8f4ff"), OL, 2.5)


## Статичный верхний слой: оси мельниц, детали, цветы, флажок, искорки.
static func draw_top(ci: CanvasItem, index: int, stage: int) -> void:
	if stage <= 0:
		return
	if index % 8 == 2:
		Icons.circle(ci, Vector2(0, -18), 5, Color("#ffd23f"), OL, 2.5)
	elif index % 8 == 6:
		Icons.circle(ci, Vector2(0, -22), 5, Color("#3fa9ff"), OL, 2.5)
		if stage >= 2:
			Icons.rrect(ci, Rect2(-34, 28, 22, 12), 2, Color("#3d8bff"), OL, 2)
			ci.draw_line(Vector2(-34, 34), Vector2(-12, 34), Color("#9cc6ff"), 1.5)
			Icons.rrect(ci, Rect2(14, 28, 22, 12), 2, Color("#3d8bff"), OL, 2)
	if stage >= 2:
		_flowers(ci)
	if stage >= 3:
		_flag(ci, Vector2(36, -30))
		if stage >= 4:
			_garland(ci)
		if stage >= 5:
			_flag(ci, Vector2(-42, -30))
			Icons.shape(ci, Icons.star_pts(Vector2(0, -55), 13, 6), Color("#ffd23f"), Color("#b86200"), 2.5)
			ci.draw_colored_polygon(Icons.star_pts(Vector2(-0.5, -56), 8.6, 4), Color("#fff0a0"))
		for p in [Vector2(-40, -36), Vector2(42, 8), Vector2(-30, 6)]:
			ci.draw_colored_polygon(Icons.star_pts(p, 7, 2.5, 4, 0.0), Color(1, 1, 0.85, 0.95))


## Мелкая анимация (пчёлы пасеки, брызги фонтана) — процедурно.
static func draw_anim(ci: CanvasItem, index: int, stage: int, time: float) -> void:
	if stage <= 0:
		return
	if index % 8 == 4:
		for b in 3:
			draw_bee(ci, bee_pos(b, time))
	elif index % 8 == 7:
		for k in 5:
			var d := drop_state(k, time)
			ci.draw_circle(Vector2(d.x, d.y), 3.0, Color(0.6, 0.9, 1.0, d.z))


static func bee_pos(b: int, time: float) -> Vector2:
	return Vector2(sin(time * 1.7 + b * 2.1) * 30, -26 + cos(time * 2.3 + b) * 10)


static func draw_bee(ci: CanvasItem, p: Vector2) -> void:
	ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(-2, -4), 4, 3), Color(1, 1, 1, 0.9))
	Icons.ellipse(ci, p, 5, 4, Color("#ffd23f"), OL, 1.5)
	ci.draw_line(p + Vector2(-1, -4), p + Vector2(-1, 4), OL, 1.5)


## Брызга фонтана k: (x, y, alpha).
static func drop_state(k: int, time: float) -> Vector3:
	var ph := fposmod(time * 0.9 + k * 0.2, 1.0)
	var x := lerpf(-2.0, -16.0 + k * 8.0, ph)
	var y := 2.0 - sin(ph * PI) * 22.0 + ph * 22.0
	return Vector3(x, y, 1.0 - ph * 0.5)


static func _ghost(ci: CanvasItem, index: int) -> void:
	# силуэт будущей постройки пунктиром + табличка
	var pts := PackedVector2Array([Vector2(-34, 40), Vector2(-34, -6), Vector2(0, -36), Vector2(34, -6), Vector2(34, 40)])
	if index == 2 or index == 6:
		pts = PackedVector2Array([Vector2(-20, 40), Vector2(-14, -20), Vector2(14, -20), Vector2(20, 40)])
	elif index == 7:
		pts = Icons.ellipse_pts(Vector2(0, 26), 38, 14)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.25))
	var cl := Icons.closed(pts)
	for i in cl.size() - 1:
		var a := cl[i]
		var b := cl[i + 1]
		var n := int(a.distance_to(b) / 8.0)
		for k in n:
			if k % 2 == 0:
				ci.draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), Color(1, 1, 1, 0.85), 3.0, true)
	# Табличка на столбике
	Icons.rrect(ci, Rect2(-3, 8, 6, 34), 2, Color("#b8692e"), OL, 2.5)
	Icons.rrect(ci, Rect2(-20, -8, 40, 22), 4, Color("#f2c14e"), OL, 3)
	var f := UiKit.font(900)
	ci.draw_string(f, Vector2(-6, 10), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, OL)


static func _roof(ci: CanvasItem, l: float, r: float, base_y: float, peak_y: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(l - 6, base_y), Vector2((l + r) * 0.5, peak_y), Vector2(r + 6, base_y)])
	Icons.shape(ci, pts, col, OL, 3.5)


static func _window(ci: CanvasItem, r: Rect2, lit: bool = true) -> void:
	Icons.rrect(ci, r, 3, Color("#fff3a0") if lit else Color("#9cc6ff"), OL, 2.5)
	ci.draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), OL, 2)
	ci.draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), OL, 2)


static func _barn(ci: CanvasItem, stage: int) -> void:
	Icons.shape(ci, PackedVector2Array([Vector2(-34, 40), Vector2(-34, -4), Vector2(0, -30), Vector2(34, -4), Vector2(34, 40)]), Color("#ff4d4d"), OL, 3.5)
	ci.draw_polyline(PackedVector2Array([Vector2(-40, 0), Vector2(0, -36), Vector2(40, 0)]), OL, 11, true)
	ci.draw_polyline(PackedVector2Array([Vector2(-39, 0), Vector2(0, -35), Vector2(39, 0)]), Color("#fff7e8"), 6, true)
	Icons.rrect(ci, Rect2(-14, 12, 28, 28), 2, Color("#fff7e8"), OL, 2.5)
	ci.draw_line(Vector2(-12, 14), Vector2(12, 38), Color("#ff4d4d"), 3.5)
	ci.draw_line(Vector2(12, 14), Vector2(-12, 38), Color("#ff4d4d"), 3.5)
	_window(ci, Rect2(-7, -14, 14, 12))
	if stage >= 2:
		# стог сена рядом
		Icons.ellipse(ci, Vector2(-42, 34), 12, 10, Color("#f2c14e"), OL, 2.5)
		ci.draw_line(Vector2(-48, 32), Vector2(-36, 30), Color("#b8791f"), 2)
	if stage >= 3:
		Icons.circle(ci, Vector2(0, -44), 6, Color("#ffd23f"), OL, 2.5)


static func _coop(ci: CanvasItem, stage: int) -> void:
	Icons.rrect(ci, Rect2(-30, 0, 60, 40), 4, Color("#ffd23f"), OL, 3.5)
	_roof(ci, -30, 30, 2, -28, Color("#3fa9ff"))
	Icons.circle(ci, Vector2(0, 16), 9, Color("#6b3a1c"), OL, 2.5)
	ci.draw_line(Vector2(6, 26), Vector2(26, 44), Color("#b8692e"), 4)
	# курочка
	var hx := 26.0 if stage >= 2 else 20.0
	Icons.ellipse(ci, Vector2(hx + 14, 34), 11, 9, Color.WHITE, OL, 2.5)
	Icons.circle(ci, Vector2(hx + 20, 25), 6, Color.WHITE, OL, 2.5)
	ci.draw_circle(Vector2(hx + 20, 18), 3.5, Color("#ff4d4d"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(hx + 25, 24), Vector2(hx + 31, 26), Vector2(hx + 25, 28)]), Color("#ff9f1c"))
	ci.draw_circle(Vector2(hx + 21, 24), 1.4, OL)
	if stage >= 3:
		Icons.ellipse(ci, Vector2(-40, 36), 8, 7, Color("#fff2d0"), OL, 2)
		Icons.ellipse(ci, Vector2(-28, 38), 7, 6, Color("#fff2d0"), OL, 2)


static func _mill_body(ci: CanvasItem) -> void:
	Icons.shape(ci, PackedVector2Array([Vector2(-22, 40), Vector2(-15, -14), Vector2(15, -14), Vector2(22, 40)]), Color("#e8d9c0"), OL, 3.5)
	for y in [0.0, 14.0, 28.0]:
		ci.draw_line(Vector2(-19 + y * 0.05, y), Vector2(19 - y * 0.05, y), Color("#c9b48f"), 2)
	_roof(ci, -15, 15, -12, -32, Color("#ff7b54"))
	Icons.rrect(ci, Rect2(-7, 22, 14, 18), 6, Color("#8a4a1c"), OL, 2.5)


static func _greenhouse(ci: CanvasItem, stage: int) -> void:
	var dome := PackedVector2Array([Vector2(-38, 40)])
	for i in 17:
		var a := PI + PI * i / 16.0
		dome.append(Vector2(cos(a) * 38, 8 + sin(a) * 40))
	dome.append(Vector2(38, 40))
	Icons.shape(ci, dome, Color(0.75, 0.95, 1.0, 0.85), OL, 3.5)
	for x in [-19.0, 0.0, 19.0]:
		ci.draw_line(Vector2(x, 40), Vector2(x, 8 - sqrt(maxf(0.0, 38.0 * 38.0 - x * x)) * 1.05 + 2), Color("#4fa8d8"), 2.5)
	ci.draw_line(Vector2(-37, 14), Vector2(37, 14), Color("#4fa8d8"), 2.5)
	# растения
	for i in 4:
		var x := -26.0 + i * 17.0
		ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(x, 30), 7, 10), Color("#35d05c"))
		if stage >= 2:
			ci.draw_circle(Vector2(x + 2, 24), 3.5, Palette.piece(i))
	Icons.gloss(ci, Vector2(-16, -16), 10, 6, 0.6)


static func _apiary(ci: CanvasItem, stage: int) -> void:
	var hives := 1 if stage == 1 else (2 if stage == 2 else 3)
	for h in hives:
		var x := -10.0 + (h - (hives - 1) * 0.5) * 30.0 + 10.0
		for k in 3:
			Icons.rrect(ci, Rect2(x - 14, 34 - k * 13 - 13, 28, 13), 4, Color("#ffc928") if k % 2 == 0 else Color("#ffb21f"), OL, 2.5)
		Icons.shape(ci, PackedVector2Array([Vector2(x - 17, -5), Vector2(x, -16), Vector2(x + 17, -5)]), Color("#b8692e"), OL, 2.5)
		ci.draw_circle(Vector2(x, 26), 3, OL)


static func _dairy(ci: CanvasItem, stage: int) -> void:
	Icons.rrect(ci, Rect2(-32, -2, 64, 42), 4, Color("#fff7e8"), OL, 3.5)
	_roof(ci, -32, 32, 0, -28, Color("#a65bff"))
	Icons.rrect(ci, Rect2(-8, 18, 16, 22), 3, Color("#8a4a1c"), OL, 2.5)
	_window(ci, Rect2(-26, 8, 13, 11))
	_window(ci, Rect2(13, 8, 13, 11))
	# сыр-вывеска
	Icons.shape(ci, PackedVector2Array([Vector2(-12, -6), Vector2(14, -16), Vector2(14, -4)]), Color("#ffd23f"), OL, 2.5)
	ci.draw_circle(Vector2(6, -9), 2.2, Color("#e0a800"))
	if stage >= 2:
		Icons.ellipse(ci, Vector2(-42, 34), 9, 8, Color("#ffd23f"), OL, 2.5)
		Icons.ellipse(ci, Vector2(-42, 31), 9, 3, Color("#ffe066"), OL, 0)


static func _windmill_body(ci: CanvasItem) -> void:
	Icons.shape(ci, PackedVector2Array([Vector2(-6, 42), Vector2(-3, -20), Vector2(3, -20), Vector2(6, 42)]), Color("#ffffff"), OL, 3)


static func _fountain(ci: CanvasItem, _stage: int) -> void:
	for i in 6:
		var r := 44.0 - i * 4.0
		ci.draw_arc(Vector2(0, 14), r, PI, TAU, 28, Palette.piece(i), 4.0, true)
	Icons.ellipse(ci, Vector2(0, 32), 36, 10, Color("#bfefff"), OL, 3)
	ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(0, 30), 30, 6), Color("#7fd8ff"))
	Icons.rrect(ci, Rect2(-5, 6, 10, 24), 3, Color("#e8d9c0"), OL, 2.5)
	Icons.ellipse(ci, Vector2(0, 6), 14, 5, Color("#e8d9c0"), OL, 2.5)


static func _fence(ci: CanvasItem) -> void:
	for side in [-1.0, 1.0]:
		var x0: float = 30.0 * side
		var x1: float = 50.0 * side
		ci.draw_line(Vector2(x0, 30), Vector2(x1, 30), Color("#fff7e8"), 3)
		ci.draw_line(Vector2(x0, 37), Vector2(x1, 37), Color("#fff7e8"), 3)
		for k in 3:
			var x := lerpf(x0, x1, k / 2.0)
			Icons.rrect(ci, Rect2(x - 2.5, 24, 5, 18), 2, Color("#fff7e8"), OL, 1.5)


static func _flowers(ci: CanvasItem) -> void:
	var spots := [Vector2(-46, 42), Vector2(-20, 46), Vector2(22, 46), Vector2(46, 42)]
	for i in spots.size():
		var p: Vector2 = spots[i]
		for k in 5:
			var a := TAU * k / 5.0
			ci.draw_circle(p + Vector2(cos(a), sin(a)) * 3.5, 3.0, Palette.piece(i + 1).lightened(0.2))
		ci.draw_circle(p, 2.2, Color("#ffd23f"))


static func _garland(ci: CanvasItem) -> void:
	for side in [-1.0, 1.0]:
		ci.draw_line(Vector2(48 * side, 42), Vector2(48 * side, 2), OL, 4)
		ci.draw_line(Vector2(48 * side, 42), Vector2(48 * side, 2), Color("#c98a4b"), 2)
	var pts := PackedVector2Array()
	for k in 17:
		var x := -48.0 + k * 6.0
		pts.append(Vector2(x, 22 - 20 * pow(absf(x) / 48.0, 2.0)))
	ci.draw_polyline(pts, OL, 1.6, true)
	for k in range(1, 16, 2):
		ci.draw_circle(pts[k] + Vector2(0, 3), 4.2, OL)
		ci.draw_circle(pts[k] + Vector2(0, 3), 3.1, Palette.piece((k / 2) % 6).lightened(0.25))


static func _flag(ci: CanvasItem, p: Vector2) -> void:
	ci.draw_line(p, p + Vector2(0, -34), OL, 3.5)
	Icons.shape(ci, PackedVector2Array([p + Vector2(1, -34), p + Vector2(20, -28), p + Vector2(1, -22)]), Color("#ffd23f"), OL, 2)
