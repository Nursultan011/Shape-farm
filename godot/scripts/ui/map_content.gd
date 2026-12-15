class_name MapContent
extends Control
## Полотно карты: зоны (фон, холмы, декор), извилистая дорога, кружки уровней, баннеры зон,
## постройки фермы в конце каждой зоны. Уровень 1 внизу, дорога идёт вверх.
##
## Производительность: вся статичная графика (зоны, декор, дорога, баннеры, кружки уровней)
## запекается кусками по CHUNK_H логических пикселей (ArtCache, ключ включает «подпись» состояния
## уровней куска). Рисуются только куски рядом с экраном (дочерние узлы — отсечение Godot),
## дальние текстуры освобождаются. Кружки перезапекаются только в кусках, где изменилось состояние.
## Постройки — отдельные узлы (MapBuilding), маркер текущего уровня — MapMarker (transform).

const SPACING := 150.0
const ZONE_GAP := 470.0
const BOTTOM_PAD := 420.0
const TOP_PAD := 520.0
const NODE_R := 44.0
## Цвет «земли» каждой зоны: сочная трава разных оттенков, зимняя зона — снег.
const ZONE_GROUND := ["#8fe063", "#a3e46e", "#b8e35a", "#c6dc5a", "#74d38c", "#93dcaa", "#e4f6ff", "#9ef08a"]

var level_count := 60
var zones := 6
var _decor: Array[Dictionary] = []
var _road: PackedVector2Array = PackedVector2Array()
var _buildings: Array[Control] = []

const CHUNK_H := 512.0
const BAKE_MARGIN := 0.5     ## запекать куски в пределах ±0.5 экрана от видимой области
const KEEP_MARGIN := 1.0     ## дальше ±1 экрана — освобождать текстуры (память)
var _chunks: Array[Control] = []
var _chunk_keys: PackedStringArray = PackedStringArray()
## Какие куски сейчас лежат в ArtCache (общий для всех экземпляров карты: экран карты
## пересоздаётся при каждом show_map, а текстуры переживают его).
static var _baked_keys: Dictionary = {}
static var _geo_cache: Dictionary = {}    ## "ширина:уровней" -> [дорога, декор]   ## индекс куска -> ключ ArtCache
var _built_width := -1.0
var _view := Vector2(0, 1280)
var _prefetch: Array[int] = []  ## (верх видимой области, высота) в координатах полотна


## Кусок запечённой карты.
class Chunk extends Control:
	var content: MapContent
	var index := 0
	var top := 0.0
	var _proc: Node2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tex := content.chunk_tex(index)
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			return
		# Без ArtCache (headless): процедурно, через смещённый дочерний узел.
		if _proc == null:
			_proc = Node2D.new()
			_proc.position = Vector2(0, -top)
			_proc.draw.connect(func() -> void: content.draw_region(_proc, top, top + size.y))
			add_child(_proc)
		_proc.queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(not _prefetch.is_empty())


func rebuild(width: float) -> void:
	level_count = Game.levels_count()
	zones = int(ceil(level_count / 10.0))
	var h := BOTTOM_PAD + (level_count - 1) * SPACING + (zones - 1) * ZONE_GAP + TOP_PAD
	var same := is_equal_approx(width, _built_width) and is_equal_approx(size.y, h)
	size = Vector2(width, h)
	custom_minimum_size = size
	if same:
		return
	if _baked_keys.size() > 0 and not _baked_keys.values().all(func(k: String) -> bool: return k.begins_with("map:%d:" % int(width))):
		ArtCache.forget("map:")   # ширина изменилась — старые куски не нужны
		_baked_keys.clear()
	_built_width = width
	# Дорога и декор зависят только от ширины и числа уровней — считаем один раз на процесс
	# (экран карты пересоздаётся при каждом show_map; раскладка декора — сотни тысяч проверок).
	var geo_key := "%d:%d" % [int(width), level_count]
	if _geo_cache.has(geo_key):
		_road = _geo_cache[geo_key][0]
		_decor = _geo_cache[geo_key][1]
	else:
		_build_road()
		_build_decor()
		_geo_cache[geo_key] = [_road, _decor]
	_build_chunks()
	_build_buildings()


func amplitude() -> float:
	return clampf(size.x * 0.3, 120.0, 230.0)


func level_pos(n: int) -> Vector2:
	var z := Game.zone_of(n)
	var y := size.y - BOTTOM_PAD - (n - 1) * SPACING - z * ZONE_GAP
	var x := size.x * 0.5 + sin((n - 1) * 0.78 + 0.6) * amplitude()
	return Vector2(x, y)


## Y-центр «паузы» между зонами z и z+1 (там стоит постройка зоны z).
func gap_center(z: int) -> float:
	var last := mini((z + 1) * 10, level_count)
	return level_pos(last).y - (SPACING + ZONE_GAP) * 0.5 + 40.0


func building_pos(z: int) -> Vector2:
	var y := gap_center(z) + 40.0
	var last := mini((z + 1) * 10, level_count)
	var road_x := level_pos(last).x
	var side := -1.0 if road_x > size.x * 0.5 else 1.0
	return Vector2(size.x * 0.5 + side * minf(size.x * 0.22, 170.0), y)


func banner_y(z: int) -> float:
	if z == 0:
		return size.y - BOTTOM_PAD + 120.0
	return gap_center(z - 1) - 170.0


## Границы зоны по Y (top < bottom).
func zone_bounds(z: int) -> Vector2:
	var bottom := size.y if z == 0 else gap_center(z - 1) - 60.0
	var top := 0.0 if z >= zones - 1 else gap_center(z) - 60.0
	return Vector2(top, bottom)


func zone_at_y(y: float) -> int:
	for z in zones:
		var b := zone_bounds(z)
		if y >= b.x and y <= b.y:
			return z
	return 0


func _build_road() -> void:
	var pts: Array[Vector2] = []
	pts.append(level_pos(1) + Vector2(0, 260))
	for n in range(1, level_count + 1):
		pts.append(level_pos(n))
		if n % 10 == 0 and n < level_count:
			# плавный изгиб через «паузу» между зонами
			var a := level_pos(n)
			var b := level_pos(n + 1)
			var mid_y := (a.y + b.y) * 0.5
			pts.append(Vector2(size.x * 0.5 + (a.x - size.x * 0.5) * -0.6, lerpf(a.y, mid_y, 0.55)))
			pts.append(Vector2(size.x * 0.5 + (b.x - size.x * 0.5) * -0.6, lerpf(mid_y, b.y, 0.45)))
	pts.append(level_pos(level_count) + Vector2(0, -280))
	# Catmull-Rom сглаживание
	_road = PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var steps := 14
		for k in steps:
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			_road.append(p)
	_road.append(pts[pts.size() - 1])


func _near_road(p: Vector2, margin: float) -> bool:
	# грубая проверка по ближайшим точкам дороги
	for i in range(0, _road.size(), 3):
		if absf(_road[i].y - p.y) < margin and _road[i].distance_to(p) < margin:
			return true
	return false


func _build_decor() -> void:
	_decor = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var count := int(size.y / 46.0)
	var tries := 0
	while _decor.size() < count and tries < count * 6:
		tries += 1
		var p := Vector2(rng.randf_range(10, size.x - 10), rng.randf_range(40, size.y - 40))
		if _near_road(p, 105.0):
			continue
		var z := zone_at_y(p.y)
		var skip := false
		for zz in zones:
			if building_pos(zz).distance_to(p) < 150.0:
				skip = true
			if absf(banner_y(zz) - p.y) < 70.0 and absf(p.x - size.x * 0.5) < 260.0:
				skip = true
		if skip:
			continue
		_decor.append({"pos": p, "zone": z, "kind": rng.randi_range(0, 5), "s": rng.randf_range(0.75, 1.25), "seed": rng.randi()})
	_decor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y)


func _build_buildings() -> void:
	for b in _buildings:
		b.queue_free()
	_buildings.clear()
	for z in zones:
		var spot := MapBuilding.new()
		spot.name = "Building%d" % z
		spot.index = z
		add_child(spot)
		var p := building_pos(z)
		spot.size = Vector2(240, 250)
		spot.position = p - Vector2(120, 150)
		_buildings.append(spot)


func _build_chunks() -> void:
	for c in _chunks:
		c.queue_free()
	_chunks.clear()
	var n := int(ceil(size.y / CHUNK_H))
	_chunk_keys.resize(n)
	for i in n:
		var c := Chunk.new()
		c.content = self
		c.index = i
		c.top = i * CHUNK_H
		c.position = Vector2(0, c.top)
		c.size = Vector2(size.x, minf(CHUNK_H, size.y - c.top))
		c.material = Baked.material()
		c.visible = false
		c.name = "Chunk%d" % i
		add_child(c)
		move_child(c, i)   # куски — самый нижний слой (под маркером и постройками)
		_chunks.append(c)
		_chunk_keys[i] = ""
	_update_chunks()


## Видимая область полотна (из MapScreen при прокрутке): показывает/запекает ближние куски,
## освобождает дальние.
func set_view(top: float, height: float) -> void:
	_view = Vector2(top, height)
	_update_chunks()


func _update_chunks() -> void:
	if _chunks.is_empty():
		return
	var h := maxf(_view.y, 1.0)
	var bake_top := _view.x - h * BAKE_MARGIN
	var bake_bottom := _view.x + h * (1.0 + BAKE_MARGIN)
	var keep_top := _view.x - h * KEEP_MARGIN
	var keep_bottom := _view.x + h * (1.0 + KEEP_MARGIN)
	_prefetch.clear()
	for i in _chunks.size():
		var c: Chunk = _chunks[i]
		var c_top := c.top
		var c_bottom := c.top + c.size.y
		var on_screen := c_bottom >= _view.x - 32.0 and c_top <= _view.x + h + 32.0
		var near := c_bottom >= bake_top and c_top <= bake_bottom
		if on_screen or (near and is_chunk_baked(i)):
			if not c.visible:
				c.visible = true
				c.queue_redraw()
		elif near:
			# запас вокруг экрана запекаем заранее, но не больше одного куска за кадр
			c.visible = false
			_prefetch.append(i)
		else:
			c.visible = false
			if c_bottom < keep_top or c_top > keep_bottom:
				_release_chunk(i)
	set_process(not _prefetch.is_empty())


func _process(_delta: float) -> void:
	if _prefetch.is_empty():
		set_process(false)
		return
	var i: int = _prefetch.pop_front()
	var c: Chunk = _chunks[i]
	c.visible = true
	c.queue_redraw()


func is_chunk_baked(i: int) -> bool:
	return _baked_keys.has(i) and ArtCache.has_tex(String(_baked_keys[i]))


func _release_chunk(i: int) -> void:
	if _baked_keys.has(i):
		ArtCache.forget(String(_baked_keys[i]))
		_baked_keys.erase(i)
	_chunk_keys[i] = ""


## Подпись состояния куска: всё, что в нём зависит от прогресса игрока.
func _chunk_sig(i: int) -> String:
	var top := i * CHUNK_H
	var bottom := top + CHUNK_H
	var parts := PackedStringArray()
	parts.append("%d" % int(size.x))
	var cur := Game.current_level()
	for n in range(1, level_count + 1):
		var y := level_pos(n).y
		if y < top - 120.0 or y > bottom + 120.0:
			continue
		var is_current := n == cur and not Game.is_completed(n)
		parts.append("%d:%d:%d:%d" % [n, int(Game.is_unlocked(n)), Game.stars_of(n), int(is_current)])
	return "|".join(parts)


## Текстура куска i (запекается при первом запросе) или null без ArtCache.
func chunk_tex(i: int) -> Texture2D:
	if not Baked.enabled():
		return null
	var key := "map:%d:%d:%s" % [int(size.x), i, _chunk_sig(i).md5_text()]
	if _chunk_keys[i] != key:
		var old: String = _baked_keys.get(i, "")
		if old != "" and old != key:
			# старая версия этого куска (другое состояние уровней) больше не нужна
			ArtCache.forget(old)
		_baked_keys[i] = key
		_chunk_keys[i] = key
	var c: Chunk = _chunks[i]
	var top := c.top
	var bottom := c.top + c.size.y
	return ArtCache.get_tex_logical(key, c.size, func(ci: CanvasItem) -> void:
		draw_region(ci, top, bottom), Vector2(0, top))


func refresh() -> void:
	for b in _buildings:
		(b as MapBuilding).refresh()
	# перезапекаются только куски, у которых изменилась подпись (см. chunk_tex)
	for c in _chunks:
		if c.visible:
			c.queue_redraw()


## Число запечённых сейчас кусков (для тестов/профилировщика).
func baked_chunks() -> int:
	var n := 0
	for i in _chunks.size():
		if _chunks[i].visible and is_chunk_baked(i):
			n += 1
	return n


# ---------------------------------------------------------------------
# Рисование (в координатах полотна; рисуется только то, что задевает полосу top..bottom)
# ---------------------------------------------------------------------

var _r0 := 0.0     ## текущая полоса отрисовки
var _r1 := 0.0


func _in(y0: float, y1: float) -> bool:
	return y1 >= _r0 and y0 <= _r1


func draw_region(ci: CanvasItem, top: float, bottom: float) -> void:
	_r0 = top
	_r1 = bottom
	_draw_zones(ci)
	for d in _decor:
		var p: Vector2 = d["pos"]
		if _in(p.y - 150.0, p.y + 20.0):
			_draw_decor(ci, d)
	_draw_road(ci)
	for z in zones:
		var by := banner_y(z)
		if _in(by - 90.0, by + 90.0):
			_draw_banner(ci, z)
	var ts := level_pos(level_count).y - 230.0
	if _in(ts - 60.0, ts + 60.0):
		_draw_top_sign(ci)
	for n in range(1, level_count + 1):
		var y := level_pos(n).y
		if _in(y - 110.0, y + 110.0):
			_draw_node(ci, n)


func _zone_ground(z: int) -> Color:
	return Color(ZONE_GROUND[z % ZONE_GROUND.size()])


func _draw_zones(ci: CanvasItem) -> void:
	for z in zones:
		var b := zone_bounds(z)
		var top := b.x
		var bottom := b.y
		var ground := _zone_ground(z)
		var next_ground := _zone_ground(z + 1) if z < zones - 1 else ground
		if not _in(top, bottom):
			continue
		# основная заливка + мягкий переход к следующей зоне сверху
		ci.draw_rect(Rect2(0, top + 120, size.x, bottom - top - 120), ground)
		var blend_top := top
		var cols := PackedColorArray([next_ground, next_ground, ground, ground])
		ci.draw_polygon(PackedVector2Array([Vector2(0, blend_top), Vector2(size.x, blend_top), Vector2(size.x, top + 121), Vector2(0, top + 121)]), cols)
		# холмы
		var zc := Palette.zone(z)
		var hill := ground.darkened(0.12) if z % 8 != 6 else Color("#c8e8f5")
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + z * 13
		var y := bottom - 60.0
		while y > top + 160.0:
			var cx := rng.randf_range(-0.1, 1.1) * size.x
			var rx := rng.randf_range(160, 300)
			var ry := rng.randf_range(50, 90)
			if _in(y - ry, y + ry):
				ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(cx, y), rx, ry, 36), Color(hill, 0.55))
				ci.draw_colored_polygon(Icons.ellipse_pts(Vector2(cx - rx * 0.15, y - ry * 0.25), rx * 0.6, ry * 0.45, 24), Color(1, 1, 1, 0.14))
			y -= rng.randf_range(160, 260)
		# грядки-полоски
		var rows_y := bottom - 260.0
		while rows_y > top + 300.0:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var x0 := size.x * 0.5 + side * size.x * 0.36
			for k in 4:
				if not _in(rows_y - 20.0, rows_y + 70.0):
					break
				var ry2 := rows_y + k * 14.0
				ci.draw_line(Vector2(x0 - 70, ry2), Vector2(x0 + 70, ry2 - 6), Color(ground.darkened(0.12), 0.7), 7.0, true)
			rows_y -= rng.randf_range(700, 1100)


func _draw_road(ci: CanvasItem) -> void:
	if _road.size() < 2:
		return
	# часть дороги, задевающая полосу (+1 точка с каждой стороны, концы — за краем полосы)
	var i0 := -1
	var i1 := -1
	for i in _road.size():
		if _road[i].y >= _r0 - 60.0 and _road[i].y <= _r1 + 60.0:
			if i0 < 0:
				i0 = i
			i1 = i
	if i0 >= 0:
		var part := _road.slice(maxi(0, i0 - 1), mini(_road.size(), i1 + 2))
		if part.size() >= 2:
			ci.draw_polyline(part, Color(0.2, 0.1, 0.05, 0.18), 88.0, true)
			ci.draw_polyline(part, Color("#d9a05b"), 76.0, true)
			ci.draw_polyline(part, Color("#ffe3a6"), 62.0, true)
			ci.draw_polyline(part, Color("#fff1cc"), 34.0, true)
	# пунктир
	var acc := 0.0
	for i in _road.size() - 1:
		var a := _road[i]
		var b := _road[i + 1]
		var seg := a.distance_to(b)
		if int(acc / 28.0) % 2 == 0 and _in(minf(a.y, b.y) - 6.0, maxf(a.y, b.y) + 6.0):
			ci.draw_line(a, b, Color(1, 1, 1, 0.9), 6.0, true)
		acc += seg
	# камешки по краям
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(0, _road.size() - 1, 4):
		var a := _road[i]
		var b := _road[mini(i + 1, _road.size() - 1)]
		var nrm := (b - a).normalized().orthogonal()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var rad := rng.randf_range(3, 6)
		var pp := a + nrm * side * 40.0
		if _in(pp.y - 8.0, pp.y + 8.0):
			ci.draw_circle(pp, rad, Color("#c98b46"))


func _draw_decor(ci: CanvasItem, d: Dictionary) -> void:
	var p: Vector2 = d["pos"]
	var s: float = d["s"]
	var z: int = d["zone"]
	var kind: int = d["kind"]
	ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(0, 4), 24 * s, 7 * s, 16), Color(0.1, 0.25, 0.05, 0.18))
	var theme_kind := z % 8
	if kind <= 1:
		_tree(ci, p, s, theme_kind)
	elif kind == 2:
		_bush(ci, p, s, theme_kind)
	elif kind == 3:
		_flower_patch(ci, p, s, z)
	elif kind == 4:
		_special_decor(ci, p, s, theme_kind)
	else:
		_tree(ci, p, s * 0.8, theme_kind)


func _tree(ci: CanvasItem, p: Vector2, s: float, t: int) -> void:
	if t == 4 or t == 6:
		# ёлка (лес / зима)
		ci.draw_rect(Rect2(p.x - 5 * s, p.y - 14 * s, 10 * s, 16 * s), Color("#8a4a1c"))
		var green := Color("#2f9e5a") if t == 4 else Color("#4caf8a")
		for k in 3:
			var w := (34.0 - k * 8.0) * s
			var y0 := p.y - (10.0 + k * 20.0) * s
			ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - w, y0), Vector2(p.x, y0 - 34 * s), Vector2(p.x + w, y0)]), green.lightened(k * 0.08))
		if t == 6:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 10 * s, p.y - 84 * s), Vector2(p.x, p.y - 104 * s), Vector2(p.x + 10 * s, p.y - 84 * s)]), Color.WHITE)
		return
	ci.draw_rect(Rect2(p.x - 6 * s, p.y - 30 * s, 12 * s, 32 * s), Color("#9a5a2a"))
	var canopy := Color("#3fbf55")
	if t == 7:
		canopy = Palette.piece(int(p.x) % 6).lightened(0.15)
	elif t == 5:
		canopy = Color("#8a6cff")
	elif t == 3:
		canopy = Color("#ff9f43")
	ci.draw_circle(p + Vector2(0, -50) * s, 30 * s, canopy.darkened(0.12))
	ci.draw_circle(p + Vector2(-18, -40) * s, 22 * s, canopy)
	ci.draw_circle(p + Vector2(18, -42) * s, 22 * s, canopy)
	ci.draw_circle(p + Vector2(0, -60) * s, 22 * s, canopy.lightened(0.12))
	ci.draw_circle(p + Vector2(-8, -66) * s, 8 * s, Color(1, 1, 1, 0.3))
	if t == 1:
		for k in 4:
			ci.draw_circle(p + Vector2(-16 + k * 11, -48 + (k % 2) * 12) * s, 4.5 * s, Color("#ff4d6d"))


func _bush(ci: CanvasItem, p: Vector2, s: float, t: int) -> void:
	var c := Color("#46c35a") if t != 6 else Color("#dff6ff")
	ci.draw_circle(p + Vector2(-14, -12) * s, 16 * s, c.darkened(0.1))
	ci.draw_circle(p + Vector2(14, -12) * s, 16 * s, c.darkened(0.1))
	ci.draw_circle(p + Vector2(0, -20) * s, 19 * s, c)
	ci.draw_circle(p + Vector2(-5, -27) * s, 6 * s, Color(1, 1, 1, 0.35))
	if t == 1 or t == 4:
		var berry := Color("#3d5bff") if t == 4 else Color("#ff4d6d")
		for k in 5:
			ci.draw_circle(p + Vector2(-14 + k * 7, -14 - (k % 2) * 9) * s, 4 * s, berry)


func _flower_patch(ci: CanvasItem, p: Vector2, s: float, z: int) -> void:
	for k in 4:
		var q := p + Vector2(-18 + k * 12, -(k % 2) * 8) * s
		ci.draw_line(q, q + Vector2(0, -16) * s, Color("#2f9e5a"), 3)
		var col := Palette.piece(z + k).lightened(0.25)
		for i in 5:
			var a := TAU * i / 5.0
			ci.draw_circle(q + Vector2(0, -18) * s + Vector2(cos(a), sin(a)) * 5 * s, 4 * s, col)
		ci.draw_circle(q + Vector2(0, -18) * s, 3 * s, Color("#ffd23f"))


func _special_decor(ci: CanvasItem, p: Vector2, s: float, t: int) -> void:
	match t:
		2:  # подсолнух
			ci.draw_line(p, p + Vector2(0, -50) * s, Color("#2f9e5a"), 5)
			for i in 12:
				var a := TAU * i / 12.0
				ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(0, -54) * s + Vector2(cos(a), sin(a)) * 14 * s, 7 * s, 7 * s, 8), Color("#ffc928"))
			ci.draw_circle(p + Vector2(0, -54) * s, 10 * s, Color("#8a4a1c"))
		3:  # тыква
			for k in 3:
				ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(-10 + k * 10, -18) * s, 13 * s, 17 * s, 16), Color("#ff8a1f").darkened(0.08 * (k % 2)))
			ci.draw_rect(Rect2(p.x - 3 * s, p.y - 40 * s, 6 * s, 8 * s), Color("#2f9e5a"))
		6:  # снеговик
			ci.draw_circle(p + Vector2(0, -16) * s, 17 * s, Color.WHITE)
			ci.draw_circle(p + Vector2(0, -42) * s, 12 * s, Color.WHITE)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -44) * s, p + Vector2(12, -41) * s, p + Vector2(0, -39) * s]), Color("#ff7a1a"))
		5:  # грибок
			ci.draw_rect(Rect2(p.x - 6 * s, p.y - 22 * s, 12 * s, 22 * s), Color("#fff7e8"))
			ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(0, -24) * s, 22 * s, 14 * s, 18, PI, TAU), Color("#ff4d6d"))
			ci.draw_circle(p + Vector2(-8, -30) * s, 3.5 * s, Color.WHITE)
			ci.draw_circle(p + Vector2(7, -32) * s, 3 * s, Color.WHITE)
		_:  # стожок сена
			ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(0, -16) * s, 26 * s, 20 * s, 20, PI, TAU), Palette.HAY)
			ci.draw_rect(Rect2(p.x - 26 * s, p.y - 16 * s, 52 * s, 14 * s), Palette.HAY)
			ci.draw_line(p + Vector2(-20, -10) * s, p + Vector2(20, -12) * s, Palette.HAY_DARK, 2)


func _draw_banner(ci: CanvasItem, z: int) -> void:
	var y := banner_y(z)
	var w := minf(size.x - 120.0, 470.0)
	var r := Rect2(size.x * 0.5 - w * 0.5, y - 34, w, 68)
	var zc := Palette.zone(z)
	Ribbon.draw_ribbon(ci, r, (zc["accent"] as Color).darkened(0.05))
	var f := UiKit.font(900)
	var fs := 34
	var t := Loc.t(String(zc["name"]))
	var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(size.x * 0.5 - ts.x * 0.5, y + fs * 0.33)
	ci.draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Icons.OL)
	ci.draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var sub := Loc.t("Зона %d") % (z + 1)
	var f2 := UiKit.font(800)
	var ts2 := f2.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var p2 := Vector2(size.x * 0.5 - ts2.x * 0.5, y - 44)
	UiKit.draw_round_rect(ci, Rect2(p2 + Vector2(-14, -22), Vector2(ts2.x + 28, 30)), 14, Icons.OL)
	ci.draw_string(f2, p2, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#ffd23f"))


func _draw_top_sign(ci: CanvasItem) -> void:
	var p := level_pos(level_count) + Vector2(0, -230)
	var r := Rect2(p.x - 170, p.y - 50, 340, 100)
	UiKit.draw_round_rect(ci, r.grow(6), 30, Icons.OL)
	UiKit.draw_round_rect(ci, r, 26, Color.WHITE)
	var f := UiKit.font(800)
	var t := Loc.t("Скоро новые уровни!")
	var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	ci.draw_string(f, Vector2(p.x - ts.x * 0.5, p.y + 9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK)


static func difficulty_color(diff: String, bonus: bool) -> Color:
	if bonus:
		return Color("#ffc21f")
	match diff:
		"hard":
			return Color("#ff4d5e")
		"super_hard":
			return Color("#a65bff")
	return Color("#35d05c")


static func difficulty_text(diff: String, bonus: bool) -> String:
	if bonus:
		return Loc.t("Бонус")
	match diff:
		"hard":
			return Loc.t("Сложный")
		"super_hard":
			return Loc.t("Очень сложный")
	return ""


func _draw_node(ci: CanvasItem, n: int) -> void:
	var p := level_pos(n)
	var data := Game.level_data(n)
	var diff := String(data.get("difficulty", "normal"))
	var bonus := Game.is_bonus_level(data)
	var unlocked := Game.is_unlocked(n)
	var stars := Game.stars_of(n)
	var is_current := n == Game.current_level() and not Game.is_completed(n)
	var r := NODE_R * (1.15 if is_current else 1.0)
	var base := difficulty_color(diff, bonus)
	if not unlocked:
		base = Color("#b7b0c8")
	ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(0, r * 0.75), r * 1.05, r * 0.35, 24), Color(0.15, 0.08, 0.02, 0.25))
	ci.draw_circle(p + Vector2(0, 6), r + 7, Icons.OL)
	ci.draw_circle(p, r + 7, Icons.OL)
	ci.draw_circle(p + Vector2(0, 5), r + 2, base.darkened(0.35))
	ci.draw_circle(p, r + 2, Color.WHITE if unlocked else Color("#ddd8e8"))
	ci.draw_circle(p, r - 4, base)
	ci.draw_circle(p + Vector2(0, 5), r - 10, base.darkened(0.08))
	ci.draw_circle(p, r - 10, base)
	ci.draw_colored_polygon(Icons.ellipse_pts(p + Vector2(-r * 0.25, -r * 0.42), r * 0.42, r * 0.2, 16), Color(1, 1, 1, 0.45))
	if unlocked:
		var f := UiKit.font(900)
		var fs := 36 if n < 100 else 30
		var t := str(n)
		var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := p + Vector2(-ts.x * 0.5, fs * 0.36)
		ci.draw_string_outline(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Icons.OL)
		ci.draw_string(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	else:
		Icons.draw(ci, "lock", p, r * 1.0)
	# звёзды
	if stars > 0:
		for i in 3:
			var a := -PI / 2 + (i - 1) * 0.62
			var sp := p + Vector2(cos(a), sin(a)) * (r + 14) + Vector2(0, -4)
			Icons.draw(ci, "star" if i < stars else "star_empty", sp, 32 if i == 1 else 28)
	# бейдж сложности
	var label := difficulty_text(diff, bonus)
	if label != "":
		var f2 := UiKit.font(800)
		var fs2 := 18
		var ts2 := f2.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
		var coin_w := 30.0 if (bonus and unlocked) else 0.0
		var bw := ts2.x + 24.0 + coin_w
		var br := Rect2(p.x - bw * 0.5, p.y + r + 6, bw, 30)
		UiKit.draw_round_rect(ci, br.grow(3), 15, Icons.OL)
		UiKit.draw_round_rect(ci, br, 13, base if unlocked else Color("#8f88a3"))
		if coin_w > 0.0:
			Icons.draw(ci, "coin", Vector2(br.position.x + 18, br.get_center().y), 24)
		ci.draw_string(f2, Vector2(br.position.x + 12 + coin_w, br.position.y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color.WHITE)


## Уровень под точкой (координаты полотна) или 0.
func level_at(pt: Vector2) -> int:
	var best := 0
	var best_d := NODE_R * 1.5
	for n in range(1, level_count + 1):
		var d := level_pos(n).distance_to(pt)
		if d < best_d:
			best_d = d
			best = n
	return best


func building_at(pt: Vector2) -> int:
	for b in _buildings:
		if Rect2(b.position, b.size).has_point(pt):
			return (b as MapBuilding).index
	return -1
