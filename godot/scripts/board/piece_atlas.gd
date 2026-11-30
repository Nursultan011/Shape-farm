class_name PieceAtlas
extends RefCounted
## Атлас фигурок: все виды фигурок/спец-фигурок и их анимируемые части запекаются ОДИН раз в одну
## текстуру (через ArtCache/BakedTex). Дальше фигурка = несколько draw_texture_rect_region из
## одной текстуры, и Godot батчит всё поле в единицы draw call.
## Анимация: ореол — масштаб/альфа; наконечники ракет — сдвиг; искра бомбы — масштаб;
## лопасти пропеллера — BLADE_FRAMES кадров; колесо радуги — WHEEL_FRAMES кадров с плавным
## переходом; конфетти/искры радуги и ботва морковки — трансформы отдельных спрайтов.
## Если запекание недоступно (headless), find()/make() вернут null → рисовать процедурно (PieceArt).

const BLADE_FRAMES := 16
const WHEEL_FRAMES := 12
const SPARK_R := 0.12          ## радиус запечённой искорки (доля размера фигурки)
const HALO_R := 0.52           ## радиус запечённого диска ореола радуги
const GLOW_MID := 0.5          ## пульс, при котором запечён ореол спец-фигурки
const MAX_CACHED := 3

static var _cache: Dictionary = {}     ## key -> PieceAtlas
static var _order: Array[String] = []
static var last: PieceAtlas            ## последний созданный/запрошенный (для эффектов)

var size: float = 72.0                 ## размер фигурки (как Piece.size)
var cell: float = 96.0                 ## логический размер ячейки спрайта
var baked: BakedTex
var regions: Dictionary = {}           ## name -> Rect2 (пиксели текстуры)
var _spark_off: Vector2
var _carrot_pivot: Vector2
var _half: Vector2


static func _key(p_size: float, p_cell: float) -> String:
	return "patlas:%d:%d@%.1f" % [roundi(p_size * 100.0), roundi(p_cell), BakedTex.density()]


## Ячейка спрайта: целое число, чётность как у размера клетки поля → спрайт в покое ложится
## на пиксельную сетку (без размытия билинейной фильтрацией).
static func cell_for(p_size: float, board_cell: float) -> float:
	var s := ceilf(p_size * 1.3)
	if posmod(int(s) - int(roundf(board_cell)), 2) != 0:
		s += 1.0
	return s


## Существующий атлас (или null).
static func find(p_size: float, p_cell: float) -> PieceAtlas:
	var a: PieceAtlas = _cache.get(_key(p_size, p_cell))
	return a


## Атлас для фигурок размера p_size (создаёт и запекает при необходимости). null — headless.
static func make(p_size: float, board_cell: float) -> PieceAtlas:
	if not BakedTex.enabled():
		return null
	var c := cell_for(p_size, board_cell)
	var k := _key(p_size, c)
	if _cache.has(k):
		last = _cache[k]
		return last
	var a := PieceAtlas.new()
	a.size = p_size
	a.cell = c
	a._build(k)
	if a.baked == null:
		return null
	_cache[k] = a
	_order.append(k)
	while _order.size() > MAX_CACHED:
		_cache.erase(_order.pop_front())
	last = a
	return a


static func clear_cache() -> void:
	_cache.clear()
	_order.clear()
	last = null


func is_ready() -> bool:
	return baked != null and baked.tex != null


func _names() -> Array[String]:
	var n: Array[String] = []
	for i in 6:
		n.append("b%d" % i)
	for i in 6:
		n.append("rh%d" % i)
		n.append("rv%d" % i)
		n.append("x%d" % i)
		n.append("p%d" % i)
		for o in ["h", "v"]:
			for sd in ["r", "l"]:
				n.append("t%d%s%s" % [i, o, sd])
	for k in BLADE_FRAMES:
		n.append("bl%d" % k)
	for k in WHEEL_FRAMES:
		n.append("rw%d" % k)
	for i in 7:
		n.append("rc%d" % i)
	n.append_array(["glow", "spark", "rb_base", "rb_top", "spk", "disc", "cl", "cb", "sel"])
	return n


func _build(k: String) -> void:
	_half = Vector2(cell, cell) * 0.5
	_spark_off = PieceArt.bomb_spark_offset(size)
	_carrot_pivot = PieceArt.carrot_pivot(size, 0.0)
	var names := _names()
	var px := BakedTex.density()
	var cols := ceili(sqrt(float(names.size())))
	var rows := ceili(float(names.size()) / float(cols))
	var cpx := cell * px
	var stride := ceilf(cpx) + 2.0
	var origins: Dictionary = {}
	for i in names.size():
		var o := Vector2(float(i % cols) * stride + 1.0, float(i / cols) * stride + 1.0)
		origins[names[i]] = o
		regions[names[i]] = Rect2(o, Vector2(cpx, cpx))
	var tex_size := Vector2(cols, rows) * stride / px
	var p_size := size
	baked = BakedTex.make(k, tex_size, func(ci: CanvasItem, dpx: float) -> void:
		for name: String in origins:
			_bake_sprite(ci, name, (origins[name] as Vector2) + Vector2(cpx, cpx) * 0.5, p_size * dpx))


static func _bake_sprite(ci: CanvasItem, name: String, c: Vector2, sz: float) -> void:
	var s := sz * 0.5 * PieceArt.UNIT_FILL / 100.0
	match name:
		"glow":
			PieceArt.special_glow_pulse(ci, c, sz, Color.WHITE, GLOW_MID)
		"spark":
			PieceArt.bomb_spark(ci, c, sz, 1.0)
		"rb_base":
			PieceArt.rainbow_base(ci, c, sz)
		"rb_top":
			PieceArt.rainbow_top(ci, c, sz)
		"spk":
			PieceArt.sparkle(ci, c, sz * SPARK_R)
		"disc":
			ci.draw_circle(c, sz * HALO_R, Color.WHITE)
		"cl":
			PieceArt.carrot_leaves(ci, c, sz, 0.0)
		"cb":
			PieceArt.carrot_body(ci, c, sz, 0.0)
		"sel":
			ci.draw_circle(c, sz * 0.52, Color(1, 1, 1, 0.35))
			ci.draw_arc(c, sz * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.9), sz * 0.05, true)
		_:
			var head := name.substr(0, 2)
			if head == "bl":
				PieceArt.propeller_blades(ci, c, sz, PI * float(int(name.substr(2))) / float(BLADE_FRAMES))
			elif head == "rw":
				PieceArt.rainbow_wheel(ci, c, sz, float(int(name.substr(2))) / float(WHEEL_FRAMES))
			elif head == "rc":
				PieceArt.rainbow_confetto(ci, int(name.substr(2)), c, Vector2.RIGHT, s)
			elif head == "rh" or head == "rv":
				PieceArt.rocket_body(ci, int(name.substr(2)), c, sz, head == "rv")
			elif name[0] == "b":
				PieceArt.draw_basic(ci, int(name.substr(1)), c, sz)
			elif name[0] == "x":
				PieceArt.bomb_body(ci, int(name.substr(1)), c, sz)
			elif name[0] == "p":
				PieceArt.propeller_body(ci, int(name.substr(1)), c, sz)
			elif name[0] == "t":
				PieceArt.rocket_tip(ci, int(name[1]), c, sz, name[2] == "v", 1.0 if name[3] == "r" else -1.0, 0.0)


## Нарисовать спрайт name; xf — преобразование из координат фигурки (центр = 0) в координаты ci.
func blit(ci: CanvasItem, name: String, xf: Transform2D, mod: Color = Color.WHITE) -> void:
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect_region(baked.tex, Rect2(-_half, _half * 2.0), regions[name], mod)


## Фигурка целиком. xf — преобразование фигурки размера size (центр = 0) в координаты ci.
## После вызова трансформ ci остаётся изменённым — вызывающий сбрасывает его сам.
func draw_piece(ci: CanvasItem, color_idx: int, special: int, xf: Transform2D, t: float) -> void:
	if color_idx == PieceArt.CARROT_COLOR:
		var sway := sin(t * 3.0) * 0.06
		var body_xf := xf * Transform2D(sway, Vector2.ZERO)
		var leaves_xf := body_xf * Transform2D(0.0, _carrot_pivot) * Transform2D(sway * 2.0, Vector2.ZERO) * Transform2D(0.0, -_carrot_pivot)
		blit(ci, "cl", leaves_xf)
		blit(ci, "cb", body_xf)
		return
	if color_idx < 0:
		return
	var idx := posmod(color_idx, 6)
	match special:
		PieceArt.SP_ROCKET_H, PieceArt.SP_ROCKET_V:
			var vert := special == PieceArt.SP_ROCKET_V
			_glow(ci, xf, Palette.piece(idx), t)
			var off := PieceArt.rocket_push_px(size, vert, sin(t * 7.0) * 3.0)
			var o := "v" if vert else "h"
			blit(ci, "t%d%sr" % [idx, o], xf * Transform2D(0.0, off))
			blit(ci, "t%d%sl" % [idx, o], xf * Transform2D(0.0, -off))
			blit(ci, ("rv%d" if vert else "rh%d") % idx, xf)
		PieceArt.SP_BOMB:
			_glow(ci, xf, Color("#ffb347"), t)
			blit(ci, "x%d" % idx, xf)
			var flick := 0.75 + 0.25 * sin(t * 23.0) + 0.1 * sin(t * 37.0)
			blit(ci, "spark", xf * Transform2D(0.0, Vector2(flick, flick), 0.0, _spark_off))
		PieceArt.SP_PROPELLER:
			_glow(ci, xf, Palette.piece(idx), t)
			blit(ci, "p%d" % idx, xf)
			var f := int(fposmod(t * 9.0, PI) / PI * float(BLADE_FRAMES)) % BLADE_FRAMES
			blit(ci, "bl%d" % f, xf)
		PieceArt.SP_RAINBOW:
			for i in 3:
				var hs := (HALO_R - 0.03 * i) / HALO_R
				blit(ci, "disc", xf * Transform2D(0.0, Vector2(hs, hs), 0.0, Vector2.ZERO), PieceArt.rainbow_halo_color(i, t))
			blit(ci, "rb_base", xf)
			var ph := fposmod(t * 0.25, 1.0) * float(WHEEL_FRAMES)
			var k0 := int(ph) % WHEEL_FRAMES
			blit(ci, "rw%d" % k0, xf)
			blit(ci, "rw%d" % ((k0 + 1) % WHEEL_FRAMES), xf, Color(1, 1, 1, ph - floorf(ph)))
			for i in 7:
				blit(ci, "rc%d" % i, xf * PieceArt.rainbow_confetto_xf(Vector2.ZERO, size, i, t))
			blit(ci, "rb_top", xf)
			for i in 3:
				var sp := PieceArt.rainbow_sparkle(Vector2.ZERO, size, i, t)
				var sc := sp.z / (size * SPARK_R)
				blit(ci, "spk", xf * Transform2D(0.0, Vector2(sc, sc), 0.0, Vector2(sp.x, sp.y)))
		_:
			blit(ci, "b%d" % idx, xf)


func _glow(ci: CanvasItem, xf: Transform2D, col: Color, t: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	var sc := (0.50 + 0.03 * pulse) / (0.50 + 0.03 * GLOW_MID)
	var a := (0.07 + 0.03 * pulse) / (0.07 + 0.03 * GLOW_MID)
	var c := col.lightened(0.5)
	blit(ci, "glow", xf * Transform2D(0.0, Vector2(sc, sc), 0.0, Vector2.ZERO), Color(c, a))


## Белое кольцо выбора.
func draw_selection(ci: CanvasItem, xf: Transform2D) -> void:
	blit(ci, "sel", xf)
