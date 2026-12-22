class_name FarmArt
extends RefCounted
## Доступ к спрайтам фермы. Картинки отрендерены из собственных 3D-моделей (tools/farm3d) в одной
## изометрии: мелочь лежит в атласах art/farm/atlas_N.png, постройки — отдельными файлами, чтобы
## в памяти были только выбранные виды. Размеры и опорные точки — в FarmLayout.

const DIR := "res://art/farm/"
## Проекция: один шаг сетки вдоль gx — вправо-вниз, вдоль gy — влево-вниз, вверх — z.
const AX := Vector2(42.426, 25.456)
const AY := Vector2(-42.426, 25.456)
const UP := 48.0
const UNIT := 60.0
## Картинка товара для магазина украшений.
const DECOR_ICON := {"flowers": "flowers", "fence": "picket_x", "bench": "bench", "trees": "tree_apple", "scarecrow": "scarecrow", "sheep": "sheep",
	"lanterns": "lantern", "pig": "pig", "well": "well", "cow": "cow", "dog": "dog", "pond": "pond", "tractor": "tractor", "balloon": "balloon",
	"rainbow_arc": "rainbow", "statue": "statue"}


static func grid(gx: float, gy: float) -> Vector2:
	return AX * gx + AY * gy


static func page(i: int) -> Texture2D:
	return load(DIR + "atlas_%d.png" % i)


static func has(id: String) -> bool:
	return FarmLayout.SPRITES.has(id)


## Прямоугольник спрайта вокруг точки «земли» (логические пиксели).
static func rect_of(id: String) -> Rect2:
	var s: Array = FarmLayout.SPRITES[id]
	return Rect2(-float(s[5]), -float(s[6]), float(s[3]) / FarmLayout.SPRITE_SCALE, float(s[4]) / FarmLayout.SPRITE_SCALE)


static func draw(ci: CanvasItem, id: String, at: Vector2 = Vector2.ZERO, k: float = 1.0, mod: Color = Color.WHITE) -> void:
	var s: Array = FarmLayout.SPRITES[id]
	var r := rect_of(id)
	var tex := page(int(s[0]))
	ci.set_meta("tex", tex)      # команда рисования не держит текстуру — держим сами, пока жив узел
	ci.draw_texture_rect_region(tex, Rect2(at + r.position * k, r.size * k), Rect2(s[1], s[2], s[3], s[4]), mod)


static func building_tex(id: String, version: int, style: int) -> Texture2D:
	return load(DIR + "buildings/b_%s_%d_%d.png" % [id, version, style])
