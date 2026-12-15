class_name Baked
extends RefCounted
## Хелперы «запечённой» UI-графики поверх ArtCache (см. scripts/core/art_cache.gd).
##
## Процедурная отрисовка (Icons, BuildingArt, кружки, панели…) в Godot 4 — это десятки draw call
## на элемент. Здесь мы один раз рисуем её в текстуру и дальше выводим одним draw_texture_rect.
## Узел, который рисует такие текстуры, должен иметь material = Baked.material()
## (премультиплицированная альфа, корректная с modulate). Текст на таком узле не рисовать
## (шрифты не премультиплицированы) — текст либо Label, либо внутри запечённой текстуры.
##
## Когда ArtCache недоступен (headless), все функции рисуют процедурно, как раньше.
##
## Память: мелкие текстуры через 2 кадра копируются в ImageTexture, а SubViewport освобождается
## (как BakedTex у поля). Узлы, нарисовавшие ViewportTexture, перерисовываются автоматически
## (регистрация через параметр user). Большие куски карты остаются вьюпортами (map_content.gd):
## копирование мегабайтных текстур через get_image() дало бы рывки при прокрутке.

static var _final: Dictionary = {}      ## полный ключ -> ImageTexture
static var _pending: Dictionary = {}    ## полный ключ -> true (ждёт копирования)
static var _users: Dictionary = {}      ## полный ключ -> {instance_id: true}
static var _final_density := -1.0

const ICON_PAD := 1.5      ## запас вокруг иконки (часть иконок выходит за квадрат size)


static func enabled() -> bool:
	return ArtCache.enabled


static func material() -> Material:
	return BakedTex.material()   # общий с полем шейдер premult.gdshader (корректный modulate)


## Текстура иконки Icons (id, size логических пикселей) или null.
static func icon_tex(id: String, size: float, user: CanvasItem = null) -> Texture2D:
	if not ArtCache.enabled:
		return null
	var s := ceilf(size * ICON_PAD)
	var key := "ico:%s:%d" % [id, int(round(size * 4.0))]
	return tex(key, Vector2(s, s), func(ci: CanvasItem) -> void:
		Icons.draw(ci, id, Vector2(s, s) * 0.5, size), user)


## Нарисовать иконку: текстурой, если можно, иначе процедурно. ci должен иметь Baked.material().
static func draw_icon(ci: CanvasItem, id: String, center: Vector2, size: float, rot: float = 0.0, mod: Color = Color.WHITE) -> void:
	var t := icon_tex(id, size, ci)
	if t == null:
		Icons.draw(ci, id, center, size, rot)
		return
	var s := ceilf(size * ICON_PAD)
	if rot != 0.0:
		ci.draw_set_transform(center, rot, Vector2.ONE)
		ci.draw_texture_rect(t, Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), false, mod)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture_rect(t, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false, mod)


## Произвольная запечённая картинка: draw(ci) рисует в логических координатах 0..size.
## user — узел, который рисует результат: его перерисуют, когда текстура станет ImageTexture.
static func tex(key: String, size: Vector2, draw: Callable, user: CanvasItem = null) -> Texture2D:
	if not ArtCache.enabled:
		return null
	if _final_density != ArtCache.density:
		# плотность сменилась (ArtCache очищен) — копии другой плотности больше не нужны
		_final.clear()
		_pending.clear()
		_users.clear()
		_final_density = ArtCache.density
	var fk := "%s@%.1f" % [key, ArtCache.density]
	if _final.has(fk):
		return _final[fk]
	if user != null:
		if not _users.has(fk):
			_users[fk] = {}
		(_users[fk] as Dictionary)[user.get_instance_id()] = true
	var t := ArtCache.get_tex_logical(key, size, draw)
	if t != null and not _pending.has(fk):
		_pending[fk] = true
		_finalize(fk, key, t)
	return t


static func _finalize(fk: String, key: String, vt: Texture2D) -> void:
	# кадр 1: вьюпорт рендерится (UPDATE_ONCE); кадр 2: данные точно готовы
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not _pending.has(fk) or not ArtCache.has_tex(key):
		_pending.erase(fk)
		return
	_pending.erase(fk)
	var img := vt.get_image()
	if img == null or img.is_empty():
		return
	_final[fk] = ImageTexture.create_from_image(img)
	ArtCache.forget(key + "@")
	var users: Dictionary = _users.get(fk, {})
	_users.erase(fk)
	for id in users.keys():
		var o := instance_from_id(int(id))
		if o is CanvasItem and is_instance_valid(o):
			(o as CanvasItem).queue_redraw()


## Забыть все готовые копии (кэш ArtCache сброшен не из-за плотности, а, например, из-за языка).
static func reset() -> void:
	_final.clear()
	_pending.clear()
	_users.clear()


## Число готовых копий (для профилировщика).
static func final_count() -> int:
	return _final.size()


static func final_bytes() -> int:
	var b := 0
	for t in _final.values():
		b += (t as Texture2D).get_width() * (t as Texture2D).get_height() * 4
	return b


## Нарисовать запечённую картинку в rect (или процедурно со сдвигом, если кэша нет).
static func draw_baked(ci: CanvasItem, key: String, rect: Rect2, draw: Callable, mod: Color = Color.WHITE) -> void:
	var t := tex(key, rect.size, draw, ci)
	if t != null:
		ci.draw_texture_rect(t, rect, false, mod)
		return
	ci.draw_set_transform(rect.position, 0.0, Vector2.ONE)
	draw.call(ci)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Подписать узел на смену плотности (кэш очищается) — перерисовать.
static func watch(ci: CanvasItem) -> void:
	if not ArtCache.density_changed.is_connected(ci.queue_redraw):
		ArtCache.density_changed.connect(ci.queue_redraw)
