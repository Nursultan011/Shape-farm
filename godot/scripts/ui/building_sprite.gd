class_name BuildingSprite
extends Control
## Постройка фермы из запечённых слоёв BuildingArt (см. building_art.gd):
## статичные слои — по одной текстуре, вращающиеся лучи/лопасти — текстура + rotation узла,
## пчёлы/брызги — маленькие текстуры, двигаются через position/modulate. Никаких
## перерисовок в кадре: _process меняет только transform и только пока узел на экране.
## Без ArtCache (headless) рисует BuildingArt.draw процедурно (статично).

var index := 0
var stage := 0
var art_size := 100.0
var art_center := Vector2.ZERO
var _t := 0.0
var _built_key := ""
var _rays: Node2D
var _blades: Node2D
var _blade_speed := 0.0
var _bees: Array[Node2D] = []
var _drops: Array[Node2D] = []
var _animated := false
var _configured := false
## Тонировка, применяемая к КАЖДОМУ примитиву при запекании (как прежний modulate узла
## поверх процедурной отрисовки: полупрозрачные слои просвечивают друг через друга).
var tint := Color.WHITE


class _Tex extends Node2D:
	var key := ""
	var tex_size := Vector2.ONE
	var art: Callable
	var rect := Rect2()
	func _ready() -> void:
		Baked.watch(self)
	func _draw() -> void:
		var t := Baked.tex(key, tex_size, art, self)
		if t != null:
			draw_texture_rect(t, rect, false)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	ArtCache.density_changed.connect(_rebuild_force)
	set_process(false)
	_rebuild()


## Задать постройку и геометрию (центр и размер — как у BuildingArt.draw).
func configure(i: int, st: int, center: Vector2, sz: float, tint_color: Color = Color.WHITE) -> void:
	tint = tint_color
	index = i
	stage = st
	art_center = center
	art_size = sz
	_configured = true
	if is_inside_tree():
		_rebuild()


func _rebuild_force() -> void:
	_built_key = ""
	_rebuild()


func _rebuild() -> void:
	if not _configured:
		return
	var key := "%d:%d:%.1f:%.1f:%.1f:%s" % [index, stage, art_size, art_center.x, art_center.y, tint.to_html()]
	if key == _built_key:
		return
	_built_key = key
	for ch in get_children():
		ch.queue_free()
	_rays = null
	_blades = null
	_bees.clear()
	_drops.clear()
	_animated = false
	if not Baked.enabled() or art_size <= 1.0:
		set_process(false)
		self_modulate = tint
		queue_redraw()
		return
	queue_redraw()
	var u := art_size / 100.0
	var idx := index
	var st := stage
	var tn := tint
	var tkey := "" if tint == Color.WHITE else ":" + tint.to_html()
	var sz := int(round(art_size))
	var rays := st >= 3
	var blades := st > 0 and BuildingArt.has_blades(idx)
	# слой 1: земля (+тело, если нет лучей) (+верх, если нет ни лучей, ни лопастей)
	var groups: Array = []
	if rays:
		groups.append(["g"])
		groups.append("rays")
		groups.append(["b"] if blades else ["b", "t"])
	else:
		groups.append(["g", "b"] if blades else ["g", "b", "t"])
	if blades:
		groups.append("blades")
		groups.append(["t"])
	for g in groups:
		if g is String:
			if g == "rays":
				_rays = _add_rotor("bldrays:%d" % sz, 76.0, u, art_center + Vector2(0, -4) * u, func(ci: CanvasItem) -> void:
					BuildingArt.draw_rays(ci, 0.0, Vector2.ZERO))
			else:
				var hub := BuildingArt.blades_hub(idx)
				_blades = _add_rotor("bldblades:%d:%d" % [idx % 8, sz], 50.0, u, art_center + hub * u, func(ci: CanvasItem) -> void:
					BuildingArt.draw_blades(ci, idx, 0.0, Vector2.ZERO))
				_blade_speed = 0.8 if idx % 8 == 2 else 1.6
			continue
		var layers: Array = g
		var gid := "".join(layers)
		var t := _Tex.new()
		t.material = Baked.material()
		var half := 76.0 * u
		t.rect = Rect2(art_center - Vector2(half, half), Vector2(half, half) * 2.0)
		t.key = "bld:%d:%d:%s:%d%s" % [idx, st, gid, sz, tkey]
		t.tex_size = Vector2(half, half) * 2.0
		t.art = func(ci: CanvasItem) -> void:
			ci.self_modulate = tn
			ci.draw_set_transform(Vector2(half, half), 0.0, Vector2(u, u))
			for l in layers:
				match l:
					"g": BuildingArt.draw_ground(ci, st)
					"b": BuildingArt.draw_body(ci, idx, st)
					"t": BuildingArt.draw_top(ci, idx, st)
				# слои сами могут сбросить transform — восстанавливаем
				ci.draw_set_transform(Vector2(half, half), 0.0, Vector2(u, u))
		add_child(t)
	if BuildingArt.has_anim(idx, st):
		if idx % 8 == 4:
			for b in 3:
				var n := _add_small("bldbee:%d" % sz, 8.0, u, func(ci: CanvasItem) -> void:
					BuildingArt.draw_bee(ci, Vector2.ZERO))
				_bees.append(n)
		else:
			for k in 5:
				var n := _add_small("blddrop:%d" % sz, 4.0, u, func(ci: CanvasItem) -> void:
					ci.draw_circle(Vector2.ZERO, 3.0, Color(0.6, 0.9, 1.0)))
				_drops.append(n)
	_animated = _rays != null or _blades != null or not _bees.is_empty() or not _drops.is_empty()
	set_process(_animated)
	_update_anim()


func _add_rotor(key: String, radius: float, u: float, pos: Vector2, draw: Callable) -> Node2D:
	var t := _Tex.new()
	t.material = Baked.material()
	var r := radius * u
	t.rect = Rect2(-Vector2(r, r), Vector2(r, r) * 2.0)
	t.position = pos
	t.modulate = tint
	t.key = key
	t.tex_size = Vector2(r, r) * 2.0
	t.art = func(ci: CanvasItem) -> void:
		ci.draw_set_transform(Vector2(r, r), 0.0, Vector2(u, u))
		draw.call(ci)
	add_child(t)
	return t


func _add_small(key: String, radius: float, u: float, draw: Callable) -> Node2D:
	return _add_rotor(key, radius, u, art_center, draw)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var vr := get_viewport_rect()
	if not get_global_rect().grow(art_size * 0.3).intersects(vr):
		return
	_t += delta
	_update_anim()


func _update_anim() -> void:
	var u := art_size / 100.0
	if _rays != null:
		_rays.rotation = _t * 0.3
	if _blades != null:
		_blades.rotation = _t * _blade_speed
	for b in _bees.size():
		_bees[b].position = art_center + BuildingArt.bee_pos(b, _t) * u
	for k in _drops.size():
		var d := BuildingArt.drop_state(k, _t)
		_drops[k].position = art_center + Vector2(d.x, d.y) * u
		_drops[k].modulate.a = d.z


func _draw() -> void:
	if Baked.enabled() or not _configured:
		return
	BuildingArt.draw(self, index, stage, art_center, art_size, _t)
