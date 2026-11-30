class_name BakedTex
extends RefCounted
## Обёртка над ArtCache: запекает процедурную отрисовку в текстуру, затем (через пару кадров)
## копирует её в ImageTexture и освобождает SubViewport (MSAA-буферы вьюпорта весят много,
## а ImageTexture переживает ArtCache.clear()). Пока копия не готова, tex = ViewportTexture.
## Выводить через material() (premultiplied alpha).

signal ready

var key: String
var tex: Texture2D
var size: Vector2          ## логический размер
var px: float = 1.0        ## пикселей текстуры на логический пиксель
var is_final: bool = false

static var _mat: ShaderMaterial
static var _pending: Array[BakedTex] = []   ## держим живыми до окончания _finalize


## Общий материал для запечённых текстур (premultiplied alpha + корректный modulate).
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/premult.gdshader")
	return _mat


static func enabled() -> bool:
	var ac := _art_cache()
	return ac != null and bool(ac.get("enabled"))


static func density() -> float:
	var ac := _art_cache()
	return float(ac.get("density")) if ac != null else 1.0


static func _art_cache() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null:
		return null
	return ml.root.get_node_or_null("ArtCache")


## draw(ci, px): рисовать в локальных координатах текстуры (размеры × px). null — запекание недоступно.
static func make(p_key: String, p_size: Vector2, draw: Callable, mipmaps: bool = false) -> BakedTex:
	var ac := _art_cache()
	if ac == null or not bool(ac.get("enabled")):
		return null
	var b := BakedTex.new()
	b.key = p_key + "|"
	b.size = p_size
	b.px = float(ac.get("density"))
	b.tex = ac.call("get_tex", b.key, p_size, draw)
	if b.tex == null:
		return null
	_pending.append(b)
	b._finalize(mipmaps)
	return b


func _finalize(mipmaps: bool) -> void:
	# кадр 1: вьюпорт рендерится (UPDATE_ONCE); кадр 2: данные точно готовы
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_pending.erase(self)
	var ac := _art_cache()
	if tex == null or ac == null or not bool(ac.call("has_tex", key)):
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	if mipmaps:
		img.generate_mipmaps()
	tex = ImageTexture.create_from_image(img)
	is_final = true
	ac.call("forget", key)
	ready.emit()
