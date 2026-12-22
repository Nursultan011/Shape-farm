class_name Board
extends Node2D
## Вью поля match-3 + ввод. Логика — MatchLogic; Board проигрывает её шаги (steps) по очереди.
## Встраивание: добавить узел Board в экран, вызвать fit_to_rect(rect в координатах родителя),
## затем start_level(Levels.get_level(n), pre_boosters). Ввод читается в _unhandled_input,
## поэтому Control-узлы поверх поля должны иметь mouse_filter = IGNORE/PASS.

signal moves_changed(moves_left: int)
signal goals_changed(goals_left: Dictionary)
signal score_changed(score: int)
signal goal_hit(goal_key: String, from_world: Vector2)
signal cascade_praise(level: int, world_pos: Vector2)
signal special_triggered(kind: String)
signal pieces_cleared(counts: Dictionary)   ## {цвет: сколько} за один шаг
signal booster_consumed(id: String)
signal booster_cancelled(id: String)
signal level_won(result: Dictionary)
signal level_failed(result: Dictionary)
## Звуковые события для синтезатора (см. SPEC/оркестратор).
signal sfx(name: String, pitch: float)
## Доп.: ход (или бустер/пре-бустер) полностью проигран, поле стабильно.
signal resolved
## Доп.: тряска поля (amp px, dur s) — если экран хочет трясти что-то ещё.
signal shake_requested(amp: float, dur: float)

const PRAISE_WORDS: Array[String] = ["", "Хорошо!", "Отлично!", "Супер!", "Невероятно!", "Фермер-легенда!"]
const PRAISE_COLORS: Array[Color] = [Color.WHITE, Color("#3ddc5a"), Color("#3d8bff"), Color("#ff8a1f"), Color("#ff4d6d"), Color("#a65bff")]
const SP_NONE := 0
const SP_ROCKET_H := 1
const SP_ROCKET_V := 2
const SP_BOMB := 3
const SP_PROPELLER := 4
const SP_RAINBOW := 5
const EMPTY := -1
const CARROT := 100
const BL_HAY := 1
const BL_ICE := 2

const T_SWAP := 0.15
const T_POP := 0.2
const FALL_ACC := 62.0      # клеток/с²
const FALL_STAGGER := 0.04  # задержка между фигурками в колонке
const ROCKET_STEP := 0.035  # с на клетку
const HINT_DELAY := 5.0
const PIECE_SCALE := 1.04

var logic: MatchLogic
var busy: bool = false
## Настройки (экран настроек): скорость анимаций 1/1.5/2 и тряска.
var anim_speed: float = 1.0:
	set(v):
		anim_speed = maxf(0.1, v)
		_apply_speed()
var shake_enabled: bool = true
## Сид для MatchLogic (-1 = случайный). Тесты ставят фиксированный.
var seed_value: int = -1

## Сколько раз вью пришлось принудительно сверять с логикой (для тестов; должно быть 0).
var resync_count: int = 0
var level: Dictionary = {}
var cell_size: float = 72.0
var cols: int = 0
var rows: int = 0

var _root: Node2D
var _back: Node2D
var _mask: Node2D
var _pieces: Node2D
var _over: Node2D
var _fx: Fx
var _grid: Array = []          # [c][r] -> Piece | null
var _v_hay: Array = []         # [c][r] hp
var _v_ice: Array = []
var _v_grass: Array = []
var _v_goals: Dictionary = {}
var _v_score: int = 0
var _v_moves: int = 0

var _selected: Vector2i = Vector2i(-1, -1)
var _pressing: bool = false
var _press_cell: Vector2i = Vector2i(-1, -1)
var _press_pos: Vector2 = Vector2.ZERO
var _booster: String = ""
var _hover: Vector2i = Vector2i(-1, -1)
var _idle: float = 0.0
var _hint_cells: Array[Vector2i] = []
var _shake_t: float = 0.0
var _shake_dur: float = 0.0
var _shake_amp: float = 0.0
var _in_finale: bool = false
var _ff: bool = false
var _game_over: bool = false
var _time: float = 0.0
var _move_cleared: int = 0
var _move_cascade: int = 0
var _land_sfx_t: float = 0.0
var _fit_rect: Rect2 = Rect2()
var _has_fit: bool = false

# Запечённая графика (null → процедурная отрисовка, например headless).
var _atlas: PieceAtlas
var _base: BakedTex                 ## тень, рамки, шахматка
var _base_key: String = ""
var _base_margin: float = 0.0
var _layer_pages: Array = []        ## [BakedTex] — все состояния травы/сена/льда каждой клетки
var _layer_regions: Dictionary = {} ## "g|h|i:c:r:hp" -> [page, Rect2(px)]
var _layer_key: String = ""
var _layer_pad: float = 0.0
var _veil: BakedTex                 ## режим бустера: вуаль
var _edge: BakedTex                 ## режим бустера: контур поля
var _overlay_key: String = ""


func _init() -> void:
	_root = Node2D.new()
	_root.name = "Root"
	add_child(_root)
	_back = Node2D.new()
	_back.name = "Back"
	_root.add_child(_back)
	_back.draw.connect(_draw_back)
	_mask = Node2D.new()
	_mask.name = "Mask"
	_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_root.add_child(_mask)
	_mask.draw.connect(_draw_mask)
	_pieces = Node2D.new()
	_pieces.name = "Pieces"
	_mask.add_child(_pieces)
	_over = Node2D.new()
	_over.name = "Over"
	_root.add_child(_over)
	_over.draw.connect(_draw_over)
	_fx = Fx.new()
	_fx.name = "Fx"
	_root.add_child(_fx)
	# запечённые текстуры — premultiplied alpha; процедурный fallback через этот материал тоже верен
	var mat := BakedTex.material()
	_back.material = mat
	_over.material = mat


func _ready() -> void:
	var ac := get_node_or_null("/root/ArtCache")
	if ac != null and ac.has_signal("density_changed"):
		ac.connect("density_changed", _on_density_changed)


func _on_density_changed() -> void:
	PieceAtlas.clear_cache()
	_base_key = ""
	_layer_key = ""
	_overlay_key = ""
	if cols > 0:
		_layout_cells()


# =============================================================================================
# Публичный API
# =============================================================================================

func start_level(p_level: Dictionary, pre_boosters: Array = []) -> void:
	level = p_level
	logic = MatchLogic.new(p_level, seed_value)
	cols = logic.cols
	rows = logic.rows
	busy = true
	_game_over = false
	_in_finale = false
	_ff = false
	_booster = ""
	_selected = Vector2i(-1, -1)
	_hint_cells.clear()
	_idle = 0.0
	_fx.clear_all()
	for ch in _pieces.get_children():
		ch.queue_free()
	_grid = []
	_v_hay = []
	_v_ice = []
	_v_grass = []
	for c in cols:
		_grid.append([])
		_v_hay.append([])
		_v_ice.append([])
		_v_grass.append([])
		for r in rows:
			(_grid[c] as Array).append(null)
			(_v_hay[c] as Array).append(0)
			(_v_ice[c] as Array).append(0)
			(_v_grass[c] as Array).append(0)
	_sync_layers_from_logic()
	_base_key = ""
	_layer_key = ""
	_overlay_key = ""
	if _has_fit:
		_layout_cells()
	var appear_max := 0.0
	for c in cols:
		for r in rows:
			if not logic.in_board(c, r):
				continue
			var col: int = logic.color[c][r]
			if col == EMPTY:
				continue
			var p := _make_piece(Vector2i(c, r), col, int(logic.special[c][r]))
			var d := (float(r) * 0.045 + float(c) * 0.025)
			appear_max = maxf(appear_max, d)
			p.appear(d)
	_v_goals = logic.goals_left.duplicate()
	_v_score = logic.score
	_v_moves = logic.moves_left
	moves_changed.emit(_v_moves)
	goals_changed.emit(_v_goals.duplicate())
	score_changed.emit(_v_score)
	_redraw_layers()
	_run_start(pre_boosters, appear_max)


func fit_to_rect(rect: Rect2) -> void:
	_fit_rect = rect
	_has_fit = true
	if cols > 0:
		_layout_cells()


func begin_booster(id: String) -> void:
	if logic == null or busy or _game_over:
		booster_cancelled.emit(id)
		return
	_clear_hint()
	_deselect()
	if id == "shuffle":
		var res := logic.use_booster("shuffle", Vector2i.ZERO)
		if not bool(res.get("ok", false)):
			booster_cancelled.emit(id)
			return
		booster_consumed.emit(id)
		_play_move(res["steps"], false)
		return
	_booster = id
	_hover = Vector2i(-1, -1)
	_over.queue_redraw()


func cancel_booster() -> void:
	if _booster == "":
		return
	var id := _booster
	_booster = ""
	_over.queue_redraw()
	booster_cancelled.emit(id)


func continue_with_moves(n: int) -> void:
	if logic == null:
		return
	logic.add_moves(n)
	_v_moves = logic.moves_left
	moves_changed.emit(_v_moves)
	_game_over = false
	busy = false
	_idle = 0.0


## Центр клетки в глобальных (canvas) координатах.
func cell_world_center(cell: Vector2i) -> Vector2:
	return to_global(_cell_center(cell))


## Размер всего поля в локальных координатах.
func board_size() -> Vector2:
	return Vector2(cols, rows) * cell_size


## Программный свап (для тестов/туториала). Возвращает true, если ход принят.
func request_swap(a: Vector2i, b: Vector2i) -> bool:
	if busy or logic == null or _game_over:
		return false
	return _try_swap(a, b)


## Программный тап по клетке (выбор / активация спец. / бустер).
func request_tap(cell: Vector2i) -> void:
	if busy or logic == null or _game_over:
		return
	_tap(cell)


func is_booster_mode() -> bool:
	return _booster != ""


## Сверка узлов с логикой. Пустой массив = всё совпадает.
func verify_view() -> Array[String]:
	var errs: Array[String] = []
	if logic == null:
		return errs
	for c in cols:
		for r in rows:
			var p: Piece = _grid[c][r]
			if not logic.in_board(c, r):
				if p != null:
					errs.append("piece in hole %d,%d" % [c, r])
				continue
			var lc: int = logic.color[c][r]
			if lc == EMPTY:
				if p != null:
					errs.append("extra piece at %d,%d" % [c, r])
			else:
				if p == null:
					errs.append("missing piece at %d,%d (color %d)" % [c, r, lc])
				elif p.color_idx != lc or p.special != int(logic.special[c][r]):
					errs.append("mismatch at %d,%d: view %d/%d logic %d/%d" % [c, r, p.color_idx, p.special, lc, int(logic.special[c][r])])
				elif p.position.distance_to(_cell_center(Vector2i(c, r))) > 1.0:
					errs.append("piece off-cell at %d,%d" % [c, r])
			var b: int = logic.blocker[c][r]
			var hp: int = logic.blocker_hp[c][r]
			if int(_v_hay[c][r]) != (hp if b == BL_HAY else 0):
				errs.append("hay mismatch at %d,%d" % [c, r])
			if int(_v_ice[c][r]) != (hp if b == BL_ICE else 0):
				errs.append("ice mismatch at %d,%d" % [c, r])
			if int(_v_grass[c][r]) != int(logic.grass[c][r]):
				errs.append("grass mismatch at %d,%d" % [c, r])
	return errs


# =============================================================================================
# Раскладка и слои
# =============================================================================================

func _layout_cells() -> void:
	if cols <= 0:
		return
	if _has_fit:
		var pad := 0.36
		cell_size = floorf(minf(_fit_rect.size.x / (float(cols) + pad), _fit_rect.size.y / (float(rows) + pad)))
		cell_size = maxf(8.0, cell_size)
		var sz := Vector2(cols, rows) * cell_size
		# целые координаты: запечённые спрайты ложатся на пиксельную сетку
		position = (_fit_rect.position + (_fit_rect.size - sz) * 0.5).round()
	_fx.unit = cell_size
	_bake_art()
	for c in _grid.size():
		for r in (_grid[c] as Array).size():
			var p: Piece = _grid[c][r]
			if p != null:
				p.size = cell_size * PIECE_SCALE
				p.atlas = _atlas
				p.position = _cell_center(Vector2i(c, r))
				p.queue_redraw()
	_redraw_layers()


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * cell_size, (float(cell.y) + 0.5) * cell_size)


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * cell_size, Vector2(cell_size, cell_size))


func _cell_at(local: Vector2) -> Vector2i:
	var c := int(floor(local.x / cell_size))
	var r := int(floor(local.y / cell_size))
	if logic != null and logic.in_board(c, r):
		return Vector2i(c, r)
	return Vector2i(-1, -1)


func _inb(c: int, r: int) -> bool:
	return logic != null and logic.in_board(c, r)


func _redraw_layers() -> void:
	_back.queue_redraw()
	_mask.queue_redraw()
	_over.queue_redraw()


# =============================================================================================
# Запекание статичной графики (ArtCache): атлас фигурок, подложка поля, слои клеток, вуаль бустера
# =============================================================================================

const LAYER_PAGE_PX := 2048.0


func _bake_art() -> void:
	if logic == null or not BakedTex.enabled():
		return
	var a := PieceAtlas.make(cell_size * PIECE_SCALE, cell_size)
	if a != _atlas:
		_atlas = a
		if a != null and not a.baked.is_final:
			a.baked.ready.connect(_on_art_ready, CONNECT_ONE_SHOT)
	var mask := PackedByteArray()
	mask.resize(cols * rows)
	for c in cols:
		for r in rows:
			mask[c * rows + r] = 1 if logic.in_board(c, r) else 0
	var layout_id := "%dx%d:%d:%d" % [cols, rows, hash(mask), int(cell_size)]
	# подложка: тень, рамки, шахматка
	if _base_key != layout_id:
		_base_key = layout_id
		_base_margin = ceilf(cell_size * 0.3)
		var m := _base_margin
		var cmds := _base_commands()
		_base = BakedTex.make("bbase:" + layout_id, board_size() + Vector2(m, m) * 2.0, func(ci: CanvasItem, px: float) -> void:
			ci.draw_set_transform(Vector2(m, m) * px, 0.0, Vector2(px, px))
			for cmd: Array in cmds:
				if cmd[0] == 0:
					ci.draw_colored_polygon(cmd[1], cmd[2])
				else:
					ci.draw_rect(cmd[1], cmd[2]))
		_watch(_base)
	# вуаль/контур режима бустера
	if _overlay_key != layout_id:
		_overlay_key = layout_id
		var veil_rects: Array[Rect2] = []
		var edges: Array = []
		var w := maxf(3.0, cell_size * 0.07)
		for c in cols:
			for r in rows:
				if not logic.in_board(c, r):
					continue
				var cr := _cell_rect(Vector2i(c, r))
				veil_rects.append(cr)
				if not _inb(c - 1, r):
					edges.append([cr.position, Vector2(cr.position.x, cr.end.y)])
				if not _inb(c + 1, r):
					edges.append([Vector2(cr.end.x, cr.position.y), cr.end])
				if not _inb(c, r - 1):
					edges.append([cr.position, Vector2(cr.end.x, cr.position.y)])
				if not _inb(c, r + 1):
					edges.append([Vector2(cr.position.x, cr.end.y), cr.end])
		var e := ceilf(w)
		var bs := board_size() + Vector2(e, e) * 2.0
		_veil = BakedTex.make("bveil:" + layout_id, bs, func(ci: CanvasItem, px: float) -> void:
			ci.draw_set_transform(Vector2(e, e) * px, 0.0, Vector2(px, px))
			for rr: Rect2 in veil_rects:
				ci.draw_rect(rr, Color.WHITE))
		_edge = BakedTex.make("bedge:" + layout_id, bs, func(ci: CanvasItem, px: float) -> void:
			ci.draw_set_transform(Vector2(e, e) * px, 0.0, Vector2(px, px))
			for L: Array in edges:
				ci.draw_line(L[0], L[1], Color.WHITE, w))
		_watch(_veil)
		_watch(_edge)
	_bake_layers(layout_id)


## Команды отрисовки подложки (как в процедурном _draw_back), посчитанные заранее.
func _base_commands() -> Array:
	var s := cell_size
	var cmds: Array = []
	var cells: Array[Vector2i] = []
	for c in cols:
		for r in rows:
			if logic.in_board(c, r):
				cells.append(Vector2i(c, r))
	for cell in cells:
		cmds.append([0, _exposed_rect(cell, s * 0.14, Vector2(0, s * 0.10)), Color(0.15, 0.03, 0.3, 0.16)])
	for cell in cells:
		cmds.append([0, _cell_poly(cell, s * 0.13, s * 0.32), Color("#fffaf0")])
	for cell in cells:
		cmds.append([0, _cell_poly(cell, s * 0.075, s * 0.26), Color("#7a4fd0")])
	for cell in cells:
		cmds.append([0, _cell_poly(cell, s * 0.045, s * 0.22), Color("#5a34a8")])
	for cell in cells:
		var col := Color("#fff6de") if (cell.x + cell.y) % 2 == 0 else Color("#ffe6b5")
		cmds.append([0, _cell_poly(cell, 0.0, s * 0.18), col])
	for cell in cells:
		if not _inb(cell.x, cell.y - 1):
			var rr := _cell_rect(cell)
			cmds.append([1, Rect2(rr.position + Vector2(s * 0.1, 0), Vector2(rr.size.x - s * 0.2, s * 0.06)), Color(0.35, 0.15, 0.5, 0.12)])
	return cmds


## Все состояния (hp от текущего до 1) травы/сена/льда каждой клетки — в атлас(ы) один раз за уровень.
## Урон слою потом = просто другой регион текстуры, без перезапекания.
func _bake_layers(layout_id: String) -> void:
	var entries: Array = []   # [kind, cell, hp]
	var sig := PackedInt32Array()
	for c in cols:
		for r in rows:
			var g: int = _v_grass[c][r]
			var h: int = _v_hay[c][r]
			var ic: int = _v_ice[c][r]
			sig.append_array([g, h, ic])
			for k in range(g, 0, -1):
				entries.append(["g", Vector2i(c, r), k])
			for k in range(h, 0, -1):
				entries.append(["h", Vector2i(c, r), k])
			for k in range(ic, 0, -1):
				entries.append(["i", Vector2i(c, r), k])
	var key := "blay:%s:%d" % [layout_id, hash(sig)]
	if key == _layer_key:
		return
	_layer_key = key
	_layer_pages.clear()
	_layer_regions.clear()
	if entries.is_empty():
		return
	var px := BakedTex.density()
	_layer_pad = ceilf(cell_size * 0.12)
	var pad := _layer_pad
	var spx := (cell_size + pad * 2.0) * px
	var stride := ceilf(spx) + 2.0
	var per_row := maxi(1, int(floorf(LAYER_PAGE_PX / stride)))
	var per_page := per_row * per_row
	var page := 0
	var i0 := 0
	while i0 < entries.size():
		var chunk := entries.slice(i0, i0 + per_page)
		var n := chunk.size()
		var pr := mini(per_row, ceili(sqrt(float(n))))
		var rws := ceili(float(n) / float(pr))
		var jobs: Array = []
		for j in n:
			var e: Array = chunk[j]
			var cell: Vector2i = e[1]
			var o := Vector2(float(j % pr) * stride + 1.0, float(j / pr) * stride + 1.0)
			_layer_regions["%s:%d:%d:%d" % [e[0], cell.x, cell.y, e[2]]] = [page, Rect2(o, Vector2(spx, spx))]
			jobs.append([e[0], e[2], _cell_rect(cell), o])
		var bt := BakedTex.make("%s:p%d" % [key, page], Vector2(pr, rws) * stride / px, func(ci: CanvasItem, dpx: float) -> void:
			for jb: Array in jobs:
				var rect: Rect2 = jb[2]
				ci.draw_set_transform((jb[3] as Vector2) - (rect.position - Vector2(pad, pad)) * dpx, 0.0, Vector2(dpx, dpx))
				var kind := String(jb[0])
				if kind == "g":
					PieceArt.draw_grass(ci, jb[1], rect)
				elif kind == "h":
					PieceArt.draw_hay(ci, jb[1], rect)
				else:
					PieceArt.draw_ice(ci, jb[1], rect))
		_layer_pages.append(bt)
		_watch(bt)
		i0 += per_page
		page += 1


func _watch(bt: BakedTex) -> void:
	if bt != null and not bt.is_final:
		bt.ready.connect(_redraw_layers, CONNECT_ONE_SHOT)


func _on_art_ready() -> void:
	for p in _pieces.get_children():
		(p as CanvasItem).queue_redraw()
	_fx.queue_redraw()


## Нарисовать запечённое состояние слоя клетки; false — нет в атласе (рисовать процедурно).
func _blit_layer(ci: CanvasItem, kind: String, cell: Vector2i, hp: int) -> bool:
	var reg: Array = _layer_regions.get("%s:%d:%d:%d" % [kind, cell.x, cell.y, hp], [])
	if reg.is_empty():
		return false
	var bt: BakedTex = _layer_pages[reg[0]]
	if bt == null or bt.tex == null:
		return false
	ci.draw_texture_rect_region(bt.tex, _cell_rect(cell).grow(_layer_pad), reg[1])
	return true


func _sync_layers_from_logic() -> void:
	for c in cols:
		for r in rows:
			var b: int = logic.blocker[c][r]
			var hp: int = logic.blocker_hp[c][r]
			_v_hay[c][r] = hp if b == BL_HAY else 0
			_v_ice[c][r] = hp if b == BL_ICE else 0
			_v_grass[c][r] = int(logic.grass[c][r])


## Полигон клетки с расширением grow; внешние углы (нет соседей с обеих сторон) скругляются.
func _cell_poly(cell: Vector2i, grow: float, radius: float, off: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var r := _cell_rect(cell).grow(grow)
	r.position += off
	var pts := PackedVector2Array()
	var corners: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
	var pos: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var start_ang: Array[float] = [PI, -PI * 0.5, 0.0, PI * 0.5]
	for k in 4:
		var d := corners[k]
		var round_it := not _inb(cell.x + d.x, cell.y) and not _inb(cell.x, cell.y + d.y)
		if round_it and radius > 0.5:
			var center := pos[k] - Vector2(d) * radius
			for i in 7:
				var a := start_ang[k] + (PI * 0.5) * float(i) / 6.0
				pts.append(center + Vector2(cos(a), sin(a)) * radius)
		else:
			pts.append(pos[k])
	return pts


## Прямоугольник клетки, расширенный только в стороны без соседей (без наложений для полупрозрачных слоёв).
func _exposed_rect(cell: Vector2i, grow: float, off: Vector2) -> PackedVector2Array:
	var r := _cell_rect(cell)
	var l := 0.0 if _inb(cell.x - 1, cell.y) else grow
	var rt := 0.0 if _inb(cell.x + 1, cell.y) else grow
	var t := 0.0 if _inb(cell.x, cell.y - 1) else grow
	var b := 0.0 if _inb(cell.x, cell.y + 1) else grow
	var rr := Rect2(r.position - Vector2(l, t) + off, r.size + Vector2(l + rt, t + b))
	return PackedVector2Array([rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)])


func _draw_back() -> void:
	if logic == null:
		return
	if _base != null and _base.tex != null and _base_key != "":
		var m := _base_margin
		_back.draw_texture_rect(_base.tex, Rect2(-Vector2(m, m), board_size() + Vector2(m, m) * 2.0), false)
		for c in cols:
			for r in rows:
				var g: int = _v_grass[c][r]
				if g > 0 and not _blit_layer(_back, "g", Vector2i(c, r), g):
					PieceArt.draw_grass(_back, g, _cell_rect(Vector2i(c, r)))
		for c in cols:
			for r in rows:
				var h: int = _v_hay[c][r]
				if h > 0 and not _blit_layer(_back, "h", Vector2i(c, r), h):
					PieceArt.draw_hay(_back, h, _cell_rect(Vector2i(c, r)))
		return
	var s := cell_size
	var cells: Array[Vector2i] = []
	for c in cols:
		for r in rows:
			if logic.in_board(c, r):
				cells.append(Vector2i(c, r))
	# мягкая тень под полем
	for cell in cells:
		_back.draw_colored_polygon(_exposed_rect(cell, s * 0.14, Vector2(0, s * 0.10)), Color(0.15, 0.03, 0.3, 0.16))
	# белая рамка
	for cell in cells:
		_back.draw_colored_polygon(_cell_poly(cell, s * 0.13, s * 0.32), Color("#fffaf0"))
	# внутренняя рамка (фиолетовая)
	for cell in cells:
		_back.draw_colored_polygon(_cell_poly(cell, s * 0.075, s * 0.26), Color("#7a4fd0"))
	for cell in cells:
		_back.draw_colored_polygon(_cell_poly(cell, s * 0.045, s * 0.22), Color("#5a34a8"))
	# клетки шахматкой
	for cell in cells:
		var col := Color("#fff6de") if (cell.x + cell.y) % 2 == 0 else Color("#ffe6b5")
		_back.draw_colored_polygon(_cell_poly(cell, 0.0, s * 0.18), col)
	# лёгкая внутренняя тень по верхнему краю клеток, у которых сверху нет клетки
	for cell in cells:
		if not _inb(cell.x, cell.y - 1):
			var rr := _cell_rect(cell)
			_back.draw_rect(Rect2(rr.position + Vector2(s * 0.1, 0), Vector2(rr.size.x - s * 0.2, s * 0.06)), Color(0.35, 0.15, 0.5, 0.12))
	# грядки и сено
	for cell in cells:
		var g: int = _v_grass[cell.x][cell.y]
		if g > 0:
			PieceArt.draw_grass(_back, g, _cell_rect(cell))
	for cell in cells:
		var h: int = _v_hay[cell.x][cell.y]
		if h > 0:
			PieceArt.draw_hay(_back, h, _cell_rect(cell))


func _draw_mask() -> void:
	if logic == null:
		return
	for c in cols:
		for r in rows:
			if logic.in_board(c, r):
				_mask.draw_rect(_cell_rect(Vector2i(c, r)).grow(cell_size * 0.04), Color.WHITE)


func _draw_over() -> void:
	if logic == null:
		return
	for c in cols:
		for r in rows:
			var hp: int = _v_ice[c][r]
			if hp > 0 and not _blit_layer(_over, "i", Vector2i(c, r), hp):
				PieceArt.draw_ice(_over, hp, _cell_rect(Vector2i(c, r)))
	if _booster == "":
		return
	var pulse := 0.5 + 0.5 * sin(_time * 6.0)
	# подсветка всего поля: лёгкая вуаль + пульсирующий золотой контур
	var edge_col := Color(1.0, 0.85, 0.25, 0.55 + 0.45 * pulse)
	var w := maxf(3.0, cell_size * 0.07)
	if _veil != null and _veil.tex != null and _edge != null and _edge.tex != null and _overlay_key != "":
		var e := ceilf(w)
		var rr := Rect2(-Vector2(e, e), board_size() + Vector2(e, e) * 2.0)
		_over.draw_texture_rect(_veil.tex, rr, false, Color(1, 1, 1, 0.08 + 0.06 * pulse))
		_over.draw_texture_rect(_edge.tex, rr, false, edge_col)
	else:
		for c in cols:
			for r in rows:
				if not logic.in_board(c, r):
					continue
				var cr := _cell_rect(Vector2i(c, r))
				_over.draw_rect(cr, Color(1, 1, 1, 0.08 + 0.06 * pulse))
				if not _inb(c - 1, r):
					_over.draw_line(cr.position, Vector2(cr.position.x, cr.end.y), edge_col, w)
				if not _inb(c + 1, r):
					_over.draw_line(Vector2(cr.end.x, cr.position.y), cr.end, edge_col, w)
				if not _inb(c, r - 1):
					_over.draw_line(cr.position, Vector2(cr.end.x, cr.position.y), edge_col, w)
				if not _inb(c, r + 1):
					_over.draw_line(Vector2(cr.position.x, cr.end.y), cr.end, edge_col, w)
	if _hover.x >= 0:
		var targets: Array[Vector2i] = []
		match _booster:
			"hammer":
				targets.append(_hover)
			"rake":
				for c in cols:
					if logic.in_board(c, _hover.y):
						targets.append(Vector2i(c, _hover.y))
			"pitchfork":
				for r in rows:
					if logic.in_board(_hover.x, r):
						targets.append(Vector2i(_hover.x, r))
		for t in targets:
			var rect := _cell_rect(t).grow(-cell_size * 0.03)
			_over.draw_rect(rect, Color(1.0, 0.95, 0.5, 0.25 + 0.15 * pulse))
			_over.draw_rect(rect, Color("#ffd23f"), false, maxf(2.0, cell_size * 0.05))


func _make_piece(cell: Vector2i, col: int, sp: int) -> Piece:
	var p := Piece.new()
	p.atlas = _atlas
	p.material = BakedTex.material()
	p.setup(col, sp, cell, cell_size * PIECE_SCALE)
	p.speed = _spd()
	p.position = _cell_center(cell)
	_pieces.add_child(p)
	_grid[cell.x][cell.y] = p
	return p


func _piece_at(cell: Vector2i) -> Piece:
	if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
		return null
	var p: Piece = _grid[cell.x][cell.y]
	if p != null and not is_instance_valid(p):
		_grid[cell.x][cell.y] = null
		return null
	return p


# =============================================================================================
# Время, тряска, подсказка
# =============================================================================================

func _spd() -> float:
	return anim_speed * (4.0 if _ff else 1.0)


func _apply_speed() -> void:
	if _fx != null:
		_fx.speed = _spd()
	for p in _pieces.get_children() if _pieces != null else []:
		(p as Piece).speed = _spd()


func _wait(t: float) -> void:
	await get_tree().create_timer(t / _spd(), false).timeout


## Ждать, пока все фигурки в сетке реально дошли до своих клеток и сменили вид.
## Таймеры SceneTree срабатывают раньше твинов в том же кадре, поэтому одного _wait мало.
func _settle_view(max_ms: int = 3000) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		if _view_settled():
			return
		await get_tree().process_frame
	# страховка: дотянуть принудительно
	for c in _grid.size():
		for r in (_grid[c] as Array).size():
			var p := _piece_at(Vector2i(c, r))
			if p == null:
				continue
			if p.pending_look:
				p.set_look(p._pending_color, p._pending_special)
			p.cell = Vector2i(c, r)
			p.position = _cell_center(p.cell)


func _view_settled() -> bool:
	for c in _grid.size():
		for r in (_grid[c] as Array).size():
			var p := _piece_at(Vector2i(c, r))
			if p == null:
				continue
			if p.pending_look:
				return false
			if p.position.distance_squared_to(_cell_center(Vector2i(c, r))) > 0.25:
				return false
	return true


func _at(t: float, cb: Callable) -> void:
	if t <= 0.0:
		cb.call()
		return
	get_tree().create_timer(t / _spd(), false).timeout.connect(cb)


func _shake(amp: float, dur: float) -> void:
	shake_requested.emit(amp, dur)
	if not shake_enabled:
		return
	if amp >= _shake_amp * (_shake_t / maxf(0.001, _shake_dur)):
		_shake_amp = amp
		_shake_dur = dur
		_shake_t = dur


func _process(delta: float) -> void:
	_time += delta
	if _shake_t > 0.0:
		_shake_t -= delta
		var k := maxf(0.0, _shake_t / _shake_dur)
		_root.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_amp * k
		if _shake_t <= 0.0:
			_root.position = Vector2.ZERO
	if _booster != "":
		_over.queue_redraw()
	if logic != null and not busy and not _game_over and _booster == "":
		_idle += delta
		if _idle >= HINT_DELAY and _hint_cells.is_empty():
			_show_hint()


func _show_hint() -> void:
	var h: Array[Vector2i] = logic.find_hint()
	_hint_cells = h
	if h.is_empty():
		_idle = 0.0
		return
	for cell in h:
		var p := _piece_at(cell)
		if p != null:
			p.hinting = true


func _clear_hint() -> void:
	for cell in _hint_cells:
		var p := _piece_at(cell)
		if p != null:
			p.hinting = false
	_hint_cells.clear()
	_idle = 0.0


# =============================================================================================
# Ввод
# =============================================================================================

func _unhandled_input(event: InputEvent) -> void:
	if logic == null:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var local := get_global_transform_with_canvas().affine_inverse() * mb.position
		var cell := _cell_at(local)
		if mb.pressed:
			if _in_finale:
				_set_ff(true)
				return
			if busy or _game_over:
				return
			_clear_hint()
			if _booster != "":
				if cell.x < 0:
					cancel_booster()
				else:
					_hover = cell
					_over.queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if cell.x >= 0:
				_pressing = true
				_press_cell = cell
				_press_pos = local
				get_viewport().set_input_as_handled()
			elif _selected.x >= 0:
				_deselect()
		else:
			if _booster != "" and not busy:
				if cell.x >= 0 and cell == _hover:
					_apply_booster(cell)
				get_viewport().set_input_as_handled()
				return
			if _pressing:
				_pressing = false
				if not busy and cell == _press_cell:
					_tap(cell)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var local2 := get_global_transform_with_canvas().affine_inverse() * mm.position
		if _booster != "":
			var hc := _cell_at(local2)
			if hc != _hover and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_hover = hc
				_over.queue_redraw()
			return
		if _pressing and not busy:
			var d := local2 - _press_pos
			if d.length() >= cell_size * 0.3:
				_pressing = false
				var dir := Vector2i(signi(int(signf(d.x))), 0) if absf(d.x) > absf(d.y) else Vector2i(0, int(signf(d.y)))
				var from := _press_cell
				_deselect()
				_try_swap(from, from + dir)
				get_viewport().set_input_as_handled()


func _set_ff(v: bool) -> void:
	if _ff == v:
		return
	_ff = v
	_apply_speed()


func _select(cell: Vector2i) -> void:
	_deselect()
	_selected = cell
	var p := _piece_at(cell)
	if p != null:
		p.selected = true
	sfx.emit("select", 1.0)


func _deselect() -> void:
	if _selected.x >= 0:
		var p := _piece_at(_selected)
		if p != null:
			p.selected = false
	_selected = Vector2i(-1, -1)


func _tap(cell: Vector2i) -> void:
	if _booster != "":
		_apply_booster(cell)
		return
	if cell.x < 0:
		_deselect()
		return
	if _selected.x >= 0:
		if cell == _selected:
			_deselect()
			return
		var diff := cell - _selected
		if absi(diff.x) + absi(diff.y) == 1:
			var a := _selected
			_deselect()
			_try_swap(a, cell)
			return
	var sp: int = logic.special[cell.x][cell.y]
	if sp != SP_NONE and logic.color[cell.x][cell.y] != EMPTY and logic.is_swappable(cell):
		_deselect()
		var res := logic.activate(cell)
		if bool(res.get("ok", false)):
			_v_moves = logic.moves_left
			moves_changed.emit(_v_moves)
			_play_move(res["steps"], true)
		return
	if logic.is_swappable(cell):
		_select(cell)
	else:
		_deselect()


func _try_swap(a: Vector2i, b: Vector2i) -> bool:
	if not _inb(b.x, b.y) or not _inb(a.x, a.y):
		return false
	var res := logic.try_swap(a, b)
	if bool(res.get("ok", false)):
		_v_moves = logic.moves_left
		moves_changed.emit(_v_moves)
		_play_move(res["steps"], true)
		return true
	_bad_swap(a, b)
	return false


func _bad_swap(a: Vector2i, b: Vector2i) -> void:
	sfx.emit("bad_swap", 1.0)
	var pa := _piece_at(a)
	var pb := _piece_at(b)
	var can_b := logic.is_swappable(b)
	if pa != null:
		pa.bad_swap(_cell_center(b) if can_b else _cell_center(a).lerp(_cell_center(b), 0.35))
	if pb != null and can_b and logic.is_swappable(a):
		pb.bad_swap(_cell_center(a))


func _apply_booster(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	var id := _booster
	var res := logic.use_booster(id, cell)
	if not bool(res.get("ok", false)):
		return
	_booster = ""
	_hover = Vector2i(-1, -1)
	_over.queue_redraw()
	booster_consumed.emit(id)
	_play_move(res["steps"], false)


# =============================================================================================
# Проигрывание шагов
# =============================================================================================

func _run_start(pre_boosters: Array, appear_max: float) -> void:
	sfx.emit("appear", 1.0)
	await _wait(appear_max + 0.35)
	var any := false
	for id in pre_boosters:
		var res := logic.place_pre_booster(String(id))
		if bool(res.get("ok", false)):
			any = true
			await _play_steps(res["steps"])
	await _settle_view()
	if any:
		await _wait(0.2)
	_finish_sync()
	busy = false
	_idle = 0.0
	resolved.emit()


func _play_move(steps: Array, counts_as_move: bool) -> void:
	busy = true
	_clear_hint()
	_move_cleared = 0
	_move_cascade = 0
	await _play_steps(steps)
	await _settle_view()
	_praise_for_move()
	_finish_sync()
	await _after_move(counts_as_move)


func _play_steps(steps: Array) -> void:
	for step: Dictionary in steps:
		match String(step.get("type", "")):
			"swap":
				await _anim_swap(step)
			"transform":
				await _anim_transform(step)
			"clear":
				await _anim_clear(step)
			"fall":
				await _anim_fall(step)
			"carrot":
				await _anim_carrot(step)
			"shuffle":
				await _anim_shuffle(step)


func _finish_sync() -> void:
	if not _view_settled():
		push_warning("Board: view not settled at sync")
	var errs := verify_view()
	if not errs.is_empty():
		resync_count += 1
		push_warning("Board: view/logic mismatch, resync: %s" % str(errs.slice(0, 4)))
		_hard_resync()
	_v_goals = logic.goals_left.duplicate()
	_v_score = logic.score
	_v_moves = logic.moves_left
	goals_changed.emit(_v_goals.duplicate())
	score_changed.emit(_v_score)


## Полная пересборка узлов из логики (страховка).
func _hard_resync() -> void:
	for c in cols:
		for r in rows:
			var p: Piece = _grid[c][r]
			var lc: int = logic.color[c][r] if logic.in_board(c, r) else EMPTY
			var ls: int = logic.special[c][r] if logic.in_board(c, r) else SP_NONE
			if lc == EMPTY:
				if p != null and is_instance_valid(p):
					p.queue_free()
				_grid[c][r] = null
			elif p == null or not is_instance_valid(p):
				_make_piece(Vector2i(c, r), lc, ls)
			else:
				p.set_look(lc, ls)
				p.position = _cell_center(Vector2i(c, r))
				p.scale = Vector2.ONE
				p.modulate = Color.WHITE
	_sync_layers_from_logic()
	_redraw_layers()


func _after_move(_counts_as_move: bool) -> void:
	if logic.is_won():
		await _run_finale()
		return
	if logic.is_lost():
		_game_over = true
		busy = true
		resolved.emit()
		level_failed.emit({"score": logic.score, "moves_left": 0, "stars": _stars()})
		return
	busy = false
	_idle = 0.0
	resolved.emit()


func _stars() -> int:
	return logic.stars_for(logic.score, level.get("stars", [1, 2, 3]))


func _run_finale() -> void:
	_game_over = true
	busy = true
	var moves_before := logic.moves_left
	var has_specials := logic.count_specials() > 0
	if moves_before > 0 or has_specials:
		_in_finale = true
		_fx.praise(Vector2(cols, rows) * cell_size * 0.5, Loc.t("Урожай!"), Color("#ff8a1f"), 1.3, 1.35)
		sfx.emit("finale_tick", 0.8)
		_shake(4.0, 0.2)
		await _wait(1.0)
		var res := logic.finale()
		await _play_steps(res["steps"])
		await _settle_view()
		_finish_sync()
		await _wait(0.4)
	_in_finale = false
	_set_ff(false)
	resolved.emit()
	level_won.emit({"score": logic.score, "moves_left": moves_before, "stars": _stars()})


func _praise_for_move() -> void:
	var lvl := 0
	var by_cells: Array[int] = [16, 24, 34, 46, 60]
	var by_casc: Array[int] = [3, 4, 5, 6, 8]
	for i in 5:
		if _move_cleared >= by_cells[i] or _move_cascade >= by_casc[i]:
			lvl = i + 1
	if lvl <= 0 or _in_finale:
		return
	var center := Vector2(cols, rows) * cell_size * 0.5
	_fx.praise(center, Loc.t(PRAISE_WORDS[lvl]), PRAISE_COLORS[lvl], 1.15, 0.85 + 0.08 * lvl)
	if lvl >= 3:
		_shake(5.0, 0.2)
	cascade_praise.emit(lvl, to_global(center))
	sfx.emit("praise", 1.0 + 0.1 * lvl)


# --------------------------------------------------------------------------------- swap


func _anim_swap(step: Dictionary) -> void:
	var a: Vector2i = step["a"]
	var b: Vector2i = step["b"]
	var pa := _piece_at(a)
	var pb := _piece_at(b)
	_grid[a.x][a.y] = pb
	_grid[b.x][b.y] = pa
	if pa != null:
		pa.cell = b
		pa.z_index = 1
		pa.swap_to(_cell_center(b), T_SWAP)
	if pb != null:
		pb.cell = a
		pb.swap_to(_cell_center(a), T_SWAP)
	sfx.emit("swap", 1.0)
	await _wait(T_SWAP + 0.01)
	await _settle_view()
	if pa != null and is_instance_valid(pa):
		pa.z_index = 0


# --------------------------------------------------------------------------------- transform


func _anim_transform(step: Dictionary) -> void:
	var cells: Array = step["cells"]
	var finale := bool(step.get("finale", false))
	var interval := 0.08 if finale else 0.035
	var i := 0
	for e: Dictionary in cells:
		var cell: Vector2i = e["cell"]
		var p := _piece_at(cell)
		var col: int = e["color"]
		var sp: int = e["special"]
		var d := float(i) * interval
		if p != null:
			p.transform_to(col, sp, d)
		_at(d, func() -> void:
			_fx.glow(_cell_center(cell), cell_size * 0.8, Color(1, 1, 0.8, 0.9), 0.3)
			_fx.sparkles(_cell_center(cell), 4, Color.WHITE, 0.4)
			if finale:
				sfx.emit("finale_tick", 1.0 + 0.03 * float(i))
				if _v_moves > 0:
					_v_moves -= 1
					moves_changed.emit(_v_moves)
		)
		i += 1
	if not finale:
		sfx.emit("special_create", 1.0)
	if step.has("score"):
		_v_score += int(step["score"])
		score_changed.emit(_v_score)
	await _wait(float(cells.size()) * interval + 0.3)
	await _settle_view()


# --------------------------------------------------------------------------------- clear


func _anim_clear(step: Dictionary) -> void:
	var cells: Array = step.get("cells", [])
	var effects: Array = step.get("effects", [])
	var created: Array = step.get("created", [])
	var groups: Array = step.get("match_groups", [])
	var damaged: Array = step.get("damaged", [])
	var collected: Dictionary = (step.get("collected", {}) as Dictionary).duplicate()
	var cascade: int = int(step.get("cascade", 0))
	_move_cleared += cells.size()
	_move_cascade = maxi(_move_cascade, cascade)
	var s := cell_size
	var delays: Dictionary = {}
	var trig: Dictionary = {}
	var override: Dictionary = {}
	for g: Dictionary in groups:
		for c: Vector2i in g["cells"]:
			delays[c] = 0.0
	var t_end := 0.0
	var shake_amp := 0.0
	var shake_dur := 0.0
	for e: Dictionary in effects:
		var kind := String(e.get("kind", ""))
		var origin: Vector2i = e.get("origin", Vector2i.ZERO)
		var start: float = float(trig.get(origin, delays.get(origin, 0.0)))
		var ecells: Array = e.get("cells", [])
		var o_pos := _cell_center(origin)
		var ci := _color_at_origin(origin, cells)
		var cell_delay := {}
		match kind:
			"rocket_h", "rocket_v", "cross":
				var width: int = int(e.get("width", 1)) if kind == "cross" else 1
				var horiz := kind == "rocket_h" or kind == "cross"
				var vert := kind == "rocket_v" or kind == "cross"
				var half := width / 2
				for c: Vector2i in ecells:
					var best := INF
					if horiz and absi(c.y - origin.y) <= half:
						best = minf(best, absf(c.x - origin.x))
					if vert and absi(c.x - origin.x) <= half:
						best = minf(best, absf(c.y - origin.y))
					if best == INF:
						best = absf(c.x - origin.x) + absf(c.y - origin.y)
					cell_delay[c] = start + 0.05 + best * ROCKET_STEP
				var launches: Array = []
				for k in range(-half, half + 1):
					if horiz:
						launches.append([Vector2(-0.9 * s, o_pos.y + k * s), Vector2((cols + 0.9) * s, o_pos.y + k * s)])
					if vert:
						launches.append([Vector2(o_pos.x + k * s, -0.9 * s), Vector2(o_pos.x + k * s, (rows + 0.9) * s)])
				var ci_local := ci
				_at(start, func() -> void:
					for L: Array in launches:
						var a: Vector2 = L[0]
						var b: Vector2 = L[1]
						var from := Vector2(o_pos.x, a.y) if a.y == b.y else Vector2(a.x, o_pos.y)
						_fx.rocket(from, b, ci_local, from.distance_to(b) / s * ROCKET_STEP)
						_fx.rocket(from, a, ci_local, from.distance_to(a) / s * ROCKET_STEP)
					_fx.glow(o_pos, s * 1.2, Color(1, 0.9, 0.6, 0.9), 0.25)
				)
				var reach := float(maxi(cols, rows)) * ROCKET_STEP
				t_end = maxf(t_end, start + reach + 0.05)
				if kind == "cross":
					shake_amp = maxf(shake_amp, 8.0)
					shake_dur = 0.25
			"bomb", "big_bomb":
				var big := kind == "big_bomb"
				for c: Vector2i in ecells:
					var cheb := maxi(absi(c.x - origin.x), absi(c.y - origin.y))
					cell_delay[c] = start + 0.06 + float(cheb) * 0.045
				_at(start, func() -> void:
					_fx.ring(o_pos, s * (4.6 if big else 2.7), Color("#ffb347"), 0.45)
					_fx.ring(o_pos, s * (3.6 if big else 2.0), Color.WHITE, 0.3, s * 0.1)
					_fx.glow(o_pos, s * (3.0 if big else 1.8), Color(1, 0.85, 0.5, 1.0), 0.3)
					_fx.burst(o_pos, Color("#ffb347"), 14, 1.6)
				)
				shake_amp = maxf(shake_amp, 8.0 if big else 4.0)
				shake_dur = maxf(shake_dur, 0.25 if big else 0.15)
			"rainbow":
				var n := ecells.size()
				var beam_col := Palette.piece(int(e.get("color", ci)))
				var idx := 0
				for c: Vector2i in ecells:
					cell_delay[c] = start + 0.22 + float(idx) * 0.02
					idx += 1
				var targets := ecells.duplicate()
				_at(start, func() -> void:
					var j := 0
					for c: Vector2i in targets:
						_fx.beam(o_pos, _cell_center(c), beam_col.lerp(Color.WHITE, 0.2), 0.45, float(j) * 0.02)
						j += 1
					_fx.glow(o_pos, s * 1.6, Color(1, 1, 1, 0.9), 0.4)
				)
				override[origin] = start + 0.24 + float(n) * 0.02
				if n >= 10:
					shake_amp = maxf(shake_amp, 8.0)
					shake_dur = maxf(shake_dur, 0.25)
			"propeller":
				var target: Vector2i = e.get("target", origin)
				var flight := 0.5
				for c: Vector2i in ecells:
					cell_delay[c] = start + (0.05 + flight if c == target else 0.05)
				trig[target] = start + 0.05 + flight
				var t_pos := _cell_center(target)
				var carry: int = int(e.get("carry", 0))
				_at(start, func() -> void:
					_fx.propeller(o_pos, t_pos, ci, flight)
					_fx.ring(o_pos, s * 1.4, Palette.piece_light(ci), 0.3, s * 0.12)
				)
				if carry != 0:
					shake_amp = maxf(shake_amp, 8.0)
					shake_dur = maxf(shake_dur, 0.25)
				t_end = maxf(t_end, start + 0.05 + flight)
			"mega":
				for c: Vector2i in ecells:
					cell_delay[c] = start + 0.15 + (absf(c.x - origin.x) + absf(c.y - origin.y)) * 0.03
				_at(start, func() -> void:
					_fx.flash(Rect2(Vector2.ZERO, Vector2(cols, rows) * s), Color(1, 1, 1, 0.85), 0.45)
					_fx.ring(o_pos, s * 9.0, Color("#ff5c9a"), 0.6)
					_fx.ring(o_pos, s * 7.0, Color("#ffd23f"), 0.5)
					_fx.ring(o_pos, s * 5.0, Color("#3d8bff"), 0.4)
				)
				shake_amp = maxf(shake_amp, 12.0)
				shake_dur = maxf(shake_dur, 0.4)
			"hammer":
				for c: Vector2i in ecells:
					cell_delay[c] = start + 0.3
				_fx.tool_hit("hammer", o_pos, 0.3)
				_at(start + 0.3, func() -> void:
					_fx.ring(o_pos, s * 1.3, Color.WHITE, 0.3, s * 0.12)
				)
				shake_amp = maxf(shake_amp, 4.0)
				shake_dur = maxf(shake_dur, 0.15)
			"rake", "pitchfork":
				var horiz2 := kind == "rake"
				for c: Vector2i in ecells:
					var dist := absf(c.x - origin.x) if horiz2 else absf(c.y - origin.y)
					cell_delay[c] = start + 0.32 + dist * 0.035
				_fx.tool_hit(kind, o_pos, 0.3)
				_at(start + 0.3, func() -> void:
					var a2 := Vector2(-0.6 * s, o_pos.y) if horiz2 else Vector2(o_pos.x, -0.6 * s)
					var b2 := Vector2((cols + 0.6) * s, o_pos.y) if horiz2 else Vector2(o_pos.x, (rows + 0.6) * s)
					_fx.beam(o_pos, a2, Color("#ffd23f"), 0.4)
					_fx.beam(o_pos, b2, Color("#ffd23f"), 0.4)
				)
				shake_amp = maxf(shake_amp, 4.0)
				shake_dur = maxf(shake_dur, 0.15)
			_:
				for c: Vector2i in ecells:
					cell_delay[c] = start
		for c: Vector2i in cell_delay:
			delays[c] = minf(float(delays.get(c, INF)), float(cell_delay[c]))
		var kind_l := kind
		_at(start, func() -> void:
			special_triggered.emit(kind_l)
			sfx.emit(_sfx_for_effect(kind_l), 1.0)
		)
	for c: Vector2i in override:
		delays[c] = maxf(float(delays.get(c, 0.0)), float(override[c]))
	if shake_amp > 0.0:
		_shake(shake_amp, shake_dur)
	# куда «всасываются» фигурки ради новой спец.
	var suck: Dictionary = {}
	for cr: Dictionary in created:
		var ccell: Vector2i = cr["cell"]
		for g: Dictionary in groups:
			var gc: Array = g["cells"]
			if gc.has(ccell):
				for c: Vector2i in gc:
					suck[c] = ccell
	# убрать фигурки
	var goal_left := collected.duplicate()
	var max_d := 0.0
	var cleared: Dictionary = {}
	for entry: Dictionary in cells:
		var ccol: int = entry["color"]
		if ccol >= 0 and ccol < 6 and int(entry["special"]) != SP_RAINBOW:
			cleared[ccol] = int(cleared.get(ccol, 0)) + 1
	if not cleared.is_empty():
		pieces_cleared.emit(cleared)
	for entry: Dictionary in cells:
		var cell: Vector2i = entry["cell"]
		var p := _piece_at(cell)
		_grid[cell.x][cell.y] = null
		var d: float = float(delays.get(cell, 0.0))
		max_d = maxf(max_d, d)
		var col: int = entry["color"]
		var sp: int = entry["special"]
		var key := ""
		if col >= 0 and col < 6 and sp != SP_RAINBOW:
			key = "c%d" % col
			if int(goal_left.get(key, 0)) > 0:
				goal_left[key] = int(goal_left[key]) - 1
			else:
				key = ""
		if p == null:
			continue
		if suck.has(cell) and not override.has(cell):
			var to_cell: Vector2i = suck[cell]
			p.suck_to(_cell_center(to_cell), 0.15)
			if key != "":
				var k2 := key
				_at(0.12, func() -> void: _emit_goal(k2, _cell_center(to_cell)))
		else:
			p.pop(d)
			var pos := _cell_center(cell)
			var gk := key
			var is_sp := sp != SP_NONE
			_at(d + 0.05, func() -> void:
				var bcol := Palette.piece(col) if col >= 0 and col < 6 else Color("#ffb347")
				_fx.burst(pos, bcol, 9 if not is_sp else 14)
				if is_sp:
					_fx.glow(pos, cell_size * 1.0, Color(1, 1, 1, 0.9), 0.25)
				if gk != "":
					_emit_goal(gk, pos)
			)
	# новые спец.
	for cr: Dictionary in created:
		var ccell2: Vector2i = cr["cell"]
		var np := _make_piece(ccell2, int(cr["color"]), int(cr["special"]))
		np.spawn_special(0.14)
		var cpos := _cell_center(ccell2)
		_at(0.14, func() -> void:
			_fx.glow(cpos, cell_size * 1.3, Color(1, 1, 0.85, 1.0), 0.35)
			_fx.sparkles(cpos, 8, Color.WHITE, 0.6)
			sfx.emit("special_create", 1.0)
		)
	# урон слоям
	var hit_sfx: Dictionary = {}
	for dm: Dictionary in damaged:
		var dcell: Vector2i = dm["cell"]
		var layer := String(dm["layer"])
		var hp: int = int(dm["hp"])
		var d2: float = float(delays.get(dcell, 0.04))
		if layer == "grass":
			d2 = maxf(d2, float(delays.get(dcell, 0.0)) + 0.06)
		max_d = maxf(max_d, d2)
		var gkey := ""
		if hp == 0 and int(goal_left.get(layer, 0)) > 0:
			goal_left[layer] = int(goal_left[layer]) - 1
			gkey = layer
		var play_sfx := not hit_sfx.has(layer)
		hit_sfx[layer] = true
		_at(d2, _apply_damage.bind(dcell, layer, hp, gkey, play_sfx))
	# очки
	var sc: int = int(step.get("score", 0))
	if sc > 0:
		var spos := _score_pos(groups, effects, cells)
		var scol := Color("#ffd23f")
		if not groups.is_empty():
			scol = Palette.piece(int((groups[0] as Dictionary)["color"]))
		_at(minf(max_d, 0.3) + 0.08, func() -> void:
			_fx.score_text(spos, "+%d" % sc, scol, sc >= 500)
			_v_score += sc
			score_changed.emit(_v_score)
			if logic.goals.has("score"):
				_v_goals["score"] = maxi(0, int(logic.goals["score"]) - _v_score)
				goals_changed.emit(_v_goals.duplicate())
		)
	if not cells.is_empty():
		sfx.emit("pop", 1.0 + 0.06 * float(cascade))
	var total := maxf(max_d, t_end) + T_POP + 0.03
	if not created.is_empty():
		total = maxf(total, 0.4)
	await _wait(total)


func _apply_damage(cell: Vector2i, layer: String, hp: int, gkey: String, play_sfx: bool) -> void:
	var pos := _cell_center(cell)
	match layer:
		"hay":
			_v_hay[cell.x][cell.y] = hp
			_fx.debris(pos, Fx.K_STRAW, Palette.HAY, 10 if hp == 0 else 6)
			if play_sfx:
				sfx.emit("hay_hit", 1.0)
		"ice":
			_v_ice[cell.x][cell.y] = hp
			_fx.debris(pos, Fx.K_SHARD, Color("#d8f6ff"), 10 if hp == 0 else 6)
			var p := _piece_at(cell)
			if p != null and hp > 0:
				p.jolt()
			if play_sfx:
				sfx.emit("ice_hit", 1.0)
		"grass":
			_v_grass[cell.x][cell.y] = hp
			_fx.debris(pos, Fx.K_LEAF, Palette.GRASS_1 if hp == 0 else Palette.GRASS_2, 6)
			if play_sfx:
				sfx.emit("grass", 1.0)
	_redraw_layers()
	if gkey != "":
		_emit_goal(gkey, pos)


func _emit_goal(key: String, local_pos: Vector2) -> void:
	if _v_goals.has(key):
		_v_goals[key] = maxi(0, int(_v_goals[key]) - 1)
		goals_changed.emit(_v_goals.duplicate())
	goal_hit.emit(key, to_global(local_pos))
	sfx.emit("goal", 1.0)


func _sfx_for_effect(kind: String) -> String:
	match kind:
		"rocket_h", "rocket_v", "cross":
			return "rocket"
		"bomb", "big_bomb", "hammer", "rake", "pitchfork":
			return "bomb"
		"rainbow", "mega":
			return "rainbow"
		"propeller":
			return "propeller"
	return "pop"


func _color_at_origin(origin: Vector2i, cells: Array) -> int:
	for entry: Dictionary in cells:
		if entry["cell"] == origin:
			var c: int = entry["color"]
			if c >= 0 and c < 6:
				return c
	var p := _piece_at(origin)
	if p != null and p.color_idx >= 0 and p.color_idx < 6:
		return p.color_idx
	return 3


func _score_pos(groups: Array, effects: Array, cells: Array) -> Vector2:
	var pts: Array = []
	if not groups.is_empty():
		pts = (groups[0] as Dictionary)["cells"]
	elif not effects.is_empty():
		return _cell_center((effects[0] as Dictionary)["origin"])
	else:
		for entry: Dictionary in cells:
			pts.append(entry["cell"])
	if pts.is_empty():
		return Vector2(cols, rows) * cell_size * 0.5
	var sum := Vector2.ZERO
	for c: Vector2i in pts:
		sum += _cell_center(c)
	return sum / float(pts.size())


# --------------------------------------------------------------------------------- fall


func _anim_fall(step: Dictionary) -> void:
	var moves: Array = step.get("moves", [])
	var spawned: Array = step.get("spawned", [])
	var diagonal := bool(step.get("diagonal", false))
	var jobs: Array = []   # [piece, to_cell, from_y_cells]
	var taken: Array = []
	for m: Dictionary in moves:
		var from: Vector2i = m["from"]
		var to: Vector2i = m["to"]
		var p := _piece_at(from)
		taken.append([p, from, to])
	for t: Array in taken:
		var from2: Vector2i = t[1]
		if _grid[from2.x][from2.y] == t[0]:
			_grid[from2.x][from2.y] = null
	for t: Array in taken:
		var p2: Piece = t[0]
		var to2: Vector2i = t[2]
		var from3: Vector2i = t[1]
		_grid[to2.x][to2.y] = p2
		if p2 != null:
			p2.cell = to2
			jobs.append([p2, to2, float(to2.y - from3.y)])
	for e: Dictionary in spawned:
		var cell: Vector2i = e["cell"]
		var fr: int = int(e.get("from_row", -1))
		var p3 := _make_piece(cell, int(e["color"]), int(e.get("special", 0)))
		p3.position = _cell_center(Vector2i(cell.x, fr))
		jobs.append([p3, cell, float(cell.y - fr)])
	# порядок в колонке: снизу вверх
	var by_col: Dictionary = {}
	for j: Array in jobs:
		var c: int = (j[1] as Vector2i).x
		if not by_col.has(c):
			by_col[c] = []
		(by_col[c] as Array).append(j)
	var longest := 0.0
	var first_land := INF
	for c: int in by_col:
		var arr: Array = by_col[c]
		arr.sort_custom(func(x: Array, y: Array) -> bool: return (x[1] as Vector2i).y > (y[1] as Vector2i).y)
		for i in arr.size():
			var j2: Array = arr[i]
			var p4: Piece = j2[0]
			var dist: float = maxf(0.3, float(j2[2]))
			var dur := sqrt(2.0 * dist / FALL_ACC)
			var delay := float(i) * FALL_STAGGER
			if diagonal:
				dur = 0.17
				delay = float(i) * 0.03
				p4.slide_to(_cell_center(j2[1]), delay, dur)
			else:
				p4.fall_to(_cell_center(j2[1]), delay, dur)
			longest = maxf(longest, delay + dur)
			first_land = minf(first_land, delay + dur)
	if first_land < INF and _time - _land_sfx_t > 0.25:
		_land_sfx_t = _time
		_at(first_land, func() -> void: sfx.emit("land", 1.0))
	await _wait(longest + (0.03 if diagonal else 0.06))
	await _settle_view()


# --------------------------------------------------------------------------------- carrot


func _anim_carrot(step: Dictionary) -> void:
	var cells: Array = step.get("cells", [])
	for cell: Vector2i in cells:
		var p := _piece_at(cell)
		_grid[cell.x][cell.y] = null
		var pos := _cell_center(cell)
		if p != null:
			p.collect_up(cell_size * 1.2)
		_fx.sparkles(pos, 10, Color("#fff6b0"), 0.6)
		_fx.glow(pos, cell_size, Color(1, 0.8, 0.4, 0.9), 0.3)
		if logic.goals.has("carrot"):
			_emit_goal("carrot", pos)
	sfx.emit("carrot", 1.0)
	await _wait(0.4)


# --------------------------------------------------------------------------------- shuffle


func _anim_shuffle(step: Dictionary) -> void:
	var grid: Array = step.get("colors", [])
	sfx.emit("shuffle", 1.0)
	_fx.praise(Vector2(cols, rows) * cell_size * 0.5, Loc.t("Перемешиваем!"), Color("#3d8bff"), 1.0, 0.7)
	for c in cols:
		for r in rows:
			var p := _piece_at(Vector2i(c, r))
			if p == null or c >= grid.size():
				continue
			var nc: int = (grid[c] as Array)[r]
			if nc == EMPTY:
				continue
			p.shuffle_to(nc, randf() * 0.15)
	await _wait(0.75)
	await _settle_view()
