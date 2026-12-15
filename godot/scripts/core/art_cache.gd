extends Node
## Autoload «ArtCache»: «запекает» процедурную отрисовку в текстуры.
##
## Зачем: в Godot 4 каждый draw_polygon/draw_colored_polygon/draw_circle — отдельный draw call,
## их не батчит. Процедурные фигурки/карта давали 2–5 тыс. draw call в кадр → лаги на телефонах.
## Текстуры (draw_texture_rect) батчатся, поэтому статичную графику рисуем один раз в SubViewport
## и дальше выводим как текстуру.
##
## Использование:
##   var tex := ArtCache.get_tex("piece:3:0", Vector2(64, 64), func(ci: CanvasItem, px: float) -> void:
##       PieceArt.draw_piece(ci, 3, 0, Vector2(32, 32) * px, 64.0 * px))
##   if tex: draw_texture_rect(tex, Rect2(pos - Vector2(32, 32), Vector2(64, 64)), false)
##   else:   рисовать процедурно как раньше (headless / до первого кадра)
##
## draw(ci, px): рисовать в ЛОКАЛЬНЫХ координатах текстуры, умножая все размеры на px
## (px — плотность пикселей: логический размер × px = размер текстуры в пикселях).
## Текстура готова через 1 кадр (ViewportTexture с UPDATE_ONCE); до этого она прозрачная —
## для фигурок на старте уровня это незаметно (они появляются с анимацией scale 0→1).

signal density_changed

const MAX_DENSITY := 3.0
const MIN_DENSITY := 1.0

var enabled := true
var density := 1.0           ## пикселей текстуры на 1 логический пиксель (учитывает растяжение окна)
var _cache := {}             ## key -> ViewportTexture
var _viewports := {}         ## key -> SubViewport
var _holder: Node


func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	_holder = Node.new()
	_holder.name = "ArtCacheViewports"
	add_child(_holder)
	_update_density()
	get_viewport().size_changed.connect(_on_resized)


func _on_resized() -> void:
	var old := density
	_update_density()
	if absf(old - density) > 0.01:
		clear()
		density_changed.emit()


func _update_density() -> void:
	var s := get_viewport().get_final_transform().get_scale().x
	# Округляем вверх до шага 0.5, чтобы не пересоздавать кэш на каждом пикселе ресайза.
	density = clampf(ceilf(maxf(s, 0.01) * 2.0) / 2.0, MIN_DENSITY, MAX_DENSITY)


## Возвращает текстуру размера size (логические пиксели) или null, если запекание недоступно.
func get_tex(key: String, size: Vector2, draw: Callable) -> Texture2D:
	if not enabled:
		return null
	var full := "%s@%.1f" % [key, density]
	if _cache.has(full):
		return _cache[full]
	var px := density
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(1, ceili(size.x * px)), maxi(1, ceili(size.y * px)))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var drawer := Node2D.new()
	drawer.draw.connect(func() -> void: draw.call(drawer, px))
	vp.add_child(drawer)
	_holder.add_child(vp)
	var tex := vp.get_texture()
	_cache[full] = tex
	_viewports[full] = vp
	return tex


## [PERF_UI, аддитивно] Вариант get_tex, где draw(ci) рисует в ЛОГИЧЕСКИХ координатах
## (узел-рисовальщик сам масштабирован на density, шрифты растеризуются с oversampling = density,
## поэтому текст остаётся чётким). origin — логическая точка, попадающая в левый верхний угол
## текстуры (для кусков большого полотна). msaa по умолчанию выключен (как в основном окне).
func get_tex_logical(key: String, size: Vector2, draw: Callable, origin: Vector2 = Vector2.ZERO, msaa: bool = false) -> Texture2D:
	if not enabled:
		return null
	var full := "%s@%.1f" % [key, density]
	if _cache.has(full):
		return _cache[full]
	var px := density
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(1, ceili(size.x * px)), maxi(1, ceili(size.y * px)))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X if msaa else Viewport.MSAA_DISABLED
	vp.oversampling_override = px
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var drawer := Node2D.new()
	drawer.scale = Vector2(px, px)
	drawer.position = -origin * px
	drawer.draw.connect(func() -> void: draw.call(drawer))
	vp.add_child(drawer)
	_holder.add_child(vp)
	var tex := vp.get_texture()
	_cache[full] = tex
	_viewports[full] = vp
	return tex


## [PERF_UI, аддитивно] Примерный объём видеопамяти кэша (байт): RGBA8 × (4 при MSAA 4x).
func memory_bytes() -> int:
	var total := 0
	for vp in _viewports.values():
		var v := vp as SubViewport
		var b := v.size.x * v.size.y * 4
		if v.msaa_2d != Viewport.MSAA_DISABLED:
			b *= 5
		total += b
	return total


func has_tex(key: String) -> bool:
	return _cache.has("%s@%.1f" % [key, density])


## Перерисовать уже запечённую текстуру (если исходные данные изменились, например слои поля).
func refresh(key: String) -> void:
	var full := "%s@%.1f" % [key, density]
	var vp: SubViewport = _viewports.get(full)
	if vp:
		for c in vp.get_children():
			(c as CanvasItem).queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func forget(prefix: String) -> void:
	for k in _cache.keys():
		if String(k).begins_with(prefix):
			var vp: SubViewport = _viewports.get(k)
			if vp:
				vp.queue_free()
			_viewports.erase(k)
			_cache.erase(k)


func clear() -> void:
	for vp in _viewports.values():
		(vp as Node).queue_free()
	_viewports.clear()
	_cache.clear()


## Сбросить весь кэш и перерисовать подписчиков (например, после смены языка: в запечённых
## текстурах есть текст).
func invalidate() -> void:
	clear()
	Baked.reset()
	density_changed.emit()


func count() -> int:
	return _cache.size()
