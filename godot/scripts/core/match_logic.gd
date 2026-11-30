class_name MatchLogic
extends RefCounted
## Чистая логика match-3 «Shape Farm: Match Party» (без узлов).
## Координаты Vector2i(c, r): c — колонка слева направо, r — ряд сверху вниз.
## Все массивы поля — [c][r]. Все изменения возвращаются списком шагов (steps) для анимации.
## Контракт описан в SPEC.md, раздел 1.

enum Special { NONE, ROCKET_H, ROCKET_V, BOMB, PROPELLER, RAINBOW }
enum Blocker { NONE, HAY, ICE }

const EMPTY := -1
const CARROT := 100

const SCORE_PIECE := 60
const SCORE_EFFECT := 150
const SCORE_BLOCKER := 100
const SCORE_FINALE_MOVE := 500
const MAX_CARROTS_ON_BOARD := 2
const MAX_CASCADES := 300

var cols: int = 0
var rows: int = 0
var colors: int = 5
var hole: Array = []        # [c][r] bool
var color: Array = []       # [c][r] int
var special: Array = []     # [c][r] Special
var blocker: Array = []     # [c][r] Blocker
var blocker_hp: Array = []  # [c][r] int
var grass: Array = []       # [c][r] int
var moves_left: int = 0
var score: int = 0
var goals: Dictionary = {}
var goals_left: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# --- дополнительно к SPEC (аддитивно) ---
var carrots_to_spawn: int = 0   # сколько морковок ещё появится сверху
var level_id: int = 0
var bonus: bool = false         # бонус-уровень (цель "score")
var spawn_damp: float = 0.7     # вероятность «гасить» матч у новой фигурки (см. _spawn_color)

# --- состояние текущей волны уничтожения ---
var _w_mark: PackedInt32Array = PackedInt32Array()   # id источника, последним ударившего клетку
var _w_prot: PackedByteArray = PackedByteArray()     # 1 = спец., созданная в этой волне (неуязвима)
var _w_src: int = 0
var _w_cells: Array = []
var _w_created: Array = []
var _w_effects: Array = []
var _w_damaged: Array = []
var _w_collected: Dictionary = {}
var _w_score: int = 0
var _w_queue: Array = []
var _w_cascade: int = 0
var _w_groups: Array = []


func _init(level: Dictionary = {}, seed_value: int = -1) -> void:
	rng = RandomNumberGenerator.new()
	if seed_value == -1:
		rng.randomize()
	else:
		rng.seed = seed_value
	if level.is_empty():
		return
	_build(level)


# =====================================================================
# Построение поля
# =====================================================================

func _alloc(c_count: int, r_count: int) -> void:
	cols = c_count
	rows = r_count
	hole = []
	color = []
	special = []
	blocker = []
	blocker_hp = []
	grass = []
	for c in cols:
		var h: Array = []
		var co: Array = []
		var sp: Array = []
		var bl: Array = []
		var hp: Array = []
		var gr: Array = []
		h.resize(rows)
		co.resize(rows)
		sp.resize(rows)
		bl.resize(rows)
		hp.resize(rows)
		gr.resize(rows)
		h.fill(false)
		co.fill(EMPTY)
		sp.fill(Special.NONE)
		bl.fill(Blocker.NONE)
		hp.fill(0)
		gr.fill(0)
		hole.append(h)
		color.append(co)
		special.append(sp)
		blocker.append(bl)
		blocker_hp.append(hp)
		grass.append(gr)


func _build(level: Dictionary) -> void:
	var layout := PackedStringArray(level.get("layout", PackedStringArray()))
	var r_count: int = int(level.get("rows", layout.size()))
	var c_count: int = int(level.get("cols", layout[0].length() if layout.size() > 0 else 8))
	if r_count <= 0:
		r_count = 9
	level_id = int(level.get("id", 0))
	bonus = bool(level.get("bonus", false))
	colors = clampi(int(level.get("colors", 5)), 3, 6)
	moves_left = int(level.get("moves", 20))
	carrots_to_spawn = int(level.get("carrots_spawn", 0))
	spawn_damp = float(level.get("spawn_damp", 0.7))
	goals = (level.get("goals", {}) as Dictionary).duplicate()
	goals_left = goals.duplicate()
	_alloc(c_count, r_count)
	var preset: Array = []  # [Vector2i, Special]
	var fixed: Dictionary = {}  # Vector2i -> true (цвет задан в layout цифрой)
	for r in rows:
		var line: String = layout[r] if r < layout.size() else ""
		for c in cols:
			var ch: String = line[c] if c < line.length() else "-"
			match ch:
				".":
					hole[c][r] = true
				"g":
					grass[c][r] = 1
				"G":
					grass[c][r] = 2
				"h":
					_set_blocker(c, r, Blocker.HAY, 1)
				"H":
					_set_blocker(c, r, Blocker.HAY, 2)
				"K":
					_set_blocker(c, r, Blocker.HAY, 3)
				"i":
					_set_blocker(c, r, Blocker.ICE, 1)
				"I":
					_set_blocker(c, r, Blocker.ICE, 2)
				"k":
					color[c][r] = CARROT
				"R":
					preset.append([Vector2i(c, r), Special.ROCKET_H])
				"V":
					preset.append([Vector2i(c, r), Special.ROCKET_V])
				"X":
					preset.append([Vector2i(c, r), Special.BOMB])
				"P":
					preset.append([Vector2i(c, r), Special.PROPELLER])
				"W":
					preset.append([Vector2i(c, r), Special.RAINBOW])
				_:
					if ch.is_valid_int() and int(ch) < colors:
						color[c][r] = int(ch)
						fixed[Vector2i(c, r)] = true
	_generate_colors(fixed)
	for p in preset:
		var cell: Vector2i = p[0]
		special[cell.x][cell.y] = p[1]
	_update_score_goal()


func _set_blocker(c: int, r: int, b: int, hp: int) -> void:
	blocker[c][r] = b
	blocker_hp[c][r] = hp


func _is_fillable(c: int, r: int) -> bool:
	return not hole[c][r] and blocker[c][r] != Blocker.HAY and color[c][r] != CARROT


## Заполнить поле случайными цветами без стартовых матчей и с гарантированным ходом.
## fixed — клетки с заданным в layout цветом (не перезаписываются).
func _generate_colors(fixed: Dictionary = {}) -> void:
	for attempt in 300:
		for r in rows:
			for c in cols:
				if _is_fillable(c, r) and not fixed.has(Vector2i(c, r)):
					color[c][r] = EMPTY
					special[c][r] = Special.NONE
		for r in rows:
			for c in cols:
				if color[c][r] == EMPTY and _is_fillable(c, r):
					color[c][r] = _pick_safe_color_full(c, r)
		if _find_groups().is_empty() and _has_any_move():
			return


# =====================================================================
# Простые запросы
# =====================================================================

func in_board(c: int, r: int) -> bool:
	return c >= 0 and r >= 0 and c < cols and r < rows and not hole[c][r]


func is_swappable(cell: Vector2i) -> bool:
	if not in_board(cell.x, cell.y):
		return false
	var b: int = blocker[cell.x][cell.y]
	if b == Blocker.HAY or b == Blocker.ICE:
		return false
	return color[cell.x][cell.y] != EMPTY


func add_moves(n: int) -> void:
	moves_left += n


func is_won() -> bool:
	for k in goals_left:
		if int(goals_left[k]) > 0:
			return false
	return true


func is_lost() -> bool:
	return moves_left <= 0 and not is_won()


func stars_for(score_value: int, thresholds: Array) -> int:
	var s := 0
	for t in thresholds:
		if score_value >= int(t):
			s += 1
	return s


## Цвет для матчинга: -1 если клетка не участвует в матчах.
func _mc(c: int, r: int) -> int:
	if c < 0 or r < 0 or c >= cols or r >= rows:
		return -1
	if hole[c][r] or blocker[c][r] == Blocker.HAY:
		return -1
	var v: int = color[c][r]
	if v < 0 or v >= colors:
		return -1
	if special[c][r] == Special.RAINBOW:
		return -1
	return v


func _is_free_normal(c: int, r: int) -> bool:
	if not in_board(c, r) or blocker[c][r] != Blocker.NONE:
		return false
	var v: int = color[c][r]
	return v >= 0 and v < colors and special[c][r] == Special.NONE


func count_carrots() -> int:
	var n := 0
	for c in cols:
		for r in rows:
			if color[c][r] == CARROT and not hole[c][r]:
				n += 1
	return n


func count_specials() -> int:
	var n := 0
	for c in cols:
		for r in rows:
			if not hole[c][r] and color[c][r] != EMPTY and special[c][r] != Special.NONE:
				n += 1
	return n


# =====================================================================
# Поиск матчей
# =====================================================================

## Группы матчей: [{"cells":Array[Vector2i], "color":int, "kind":Special, "pivot":Vector2i}]
func _find_groups() -> Array:
	var n := cols * rows
	var mc := _mc_flat()
	var runs: Array = []      # [PackedInt32Array, horizontal]
	var squares: Array = []   # PackedInt32Array(4)
	for r in rows:
		var c := 0
		while c < cols:
			var v := mc[c * rows + r]
			if v < 0:
				c += 1
				continue
			var e := c + 1
			while e < cols and mc[e * rows + r] == v:
				e += 1
			if e - c >= 3:
				var cells := PackedInt32Array()
				for x in range(c, e):
					cells.append(x * rows + r)
				runs.append([cells, true])
			c = e
	for c in cols:
		var r := 0
		var base := c * rows
		while r < rows:
			var v := mc[base + r]
			if v < 0:
				r += 1
				continue
			var e := r + 1
			while e < rows and mc[base + e] == v:
				e += 1
			if e - r >= 3:
				var cells := PackedInt32Array()
				for y in range(r, e):
					cells.append(base + y)
				runs.append([cells, false])
			r = e
	for c in cols - 1:
		for r in rows - 1:
			var i0 := c * rows + r
			var v := mc[i0]
			if v < 0:
				continue
			if mc[i0 + 1] == v and mc[i0 + rows] == v and mc[i0 + rows + 1] == v:
				squares.append(PackedInt32Array([i0, i0 + rows, i0 + 1, i0 + rows + 1]))
	if runs.is_empty() and squares.is_empty():
		return []
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	for run in runs:
		var cells: PackedInt32Array = run[0]
		for i in range(1, cells.size()):
			_uf_union(parent, cells[0], cells[i])
	for sq in squares:
		for i in range(1, 4):
			_uf_union(parent, sq[0], sq[i])
	var by_root: Dictionary = {}
	var order: Array = []
	for run in runs:
		var root := _uf_find(parent, (run[0] as PackedInt32Array)[0])
		if not by_root.has(root):
			by_root[root] = {"runs": [], "squares": []}
			order.append(root)
		(by_root[root]["runs"] as Array).append(run)
	for sq in squares:
		var root := _uf_find(parent, (sq as PackedInt32Array)[0])
		if not by_root.has(root):
			by_root[root] = {"runs": [], "squares": []}
			order.append(root)
		(by_root[root]["squares"] as Array).append(sq)
	var groups: Array = []
	for root in order:
		var info: Dictionary = by_root[root]
		var seen: Dictionary = {}
		var cells: Array[Vector2i] = []
		var g_runs: Array = info["runs"]
		var g_squares: Array = info["squares"]
		for run in g_runs:
			for idx in (run[0] as PackedInt32Array):
				if not seen.has(idx):
					seen[idx] = true
					cells.append(Vector2i(idx / rows, idx % rows))
		for sq in g_squares:
			for idx in (sq as PackedInt32Array):
				if not seen.has(idx):
					seen[idx] = true
					cells.append(Vector2i(idx / rows, idx % rows))
		var kind: int = Special.NONE
		var pivot: Vector2i = cells[0]
		var longest: Array = []
		for run in g_runs:
			if longest.is_empty() or (run[0] as PackedInt32Array).size() > (longest[0] as PackedInt32Array).size():
				longest = run
		var max_len := 0 if longest.is_empty() else (longest[0] as PackedInt32Array).size()
		var cross_idx := -1
		if max_len < 5:
			for hr in g_runs:
				if not hr[1]:
					continue
				for vr in g_runs:
					if vr[1]:
						continue
					for idx in (hr[0] as PackedInt32Array):
						if (vr[0] as PackedInt32Array).has(idx):
							cross_idx = idx
							break
					if cross_idx >= 0:
						break
				if cross_idx >= 0:
					break
		if max_len >= 5:
			kind = Special.RAINBOW
			var lc: PackedInt32Array = longest[0]
			var mid := lc[lc.size() / 2]
			pivot = Vector2i(mid / rows, mid % rows)
		elif cross_idx >= 0:
			kind = Special.BOMB
			pivot = Vector2i(cross_idx / rows, cross_idx % rows)
		elif max_len == 4:
			kind = Special.ROCKET_H if longest[1] else Special.ROCKET_V
			var lc4: PackedInt32Array = longest[0]
			pivot = Vector2i(lc4[1] / rows, lc4[1] % rows)
		elif not g_squares.is_empty():
			kind = Special.PROPELLER
			var s0: PackedInt32Array = g_squares[0]
			pivot = Vector2i(s0[0] / rows, s0[0] % rows)
		elif max_len == 3:
			var lc3: PackedInt32Array = longest[0]
			pivot = Vector2i(lc3[1] / rows, lc3[1] % rows)
		groups.append({"cells": cells, "color": mc[cells[0].x * rows + cells[0].y], "kind": kind, "pivot": pivot})
	return groups


func _uf_find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func _uf_union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _uf_find(parent, a)
	var rb := _uf_find(parent, b)
	if ra != rb:
		parent[rb] = ra


## Есть ли матч, проходящий через клетку (линия 3+ или квадрат 2x2).
func _match_at(c: int, r: int) -> bool:
	var v := _mc(c, r)
	if v < 0:
		return false
	var n := 1
	var x := c - 1
	while x >= 0 and _mc(x, r) == v:
		n += 1
		x -= 1
	x = c + 1
	while x < cols and _mc(x, r) == v:
		n += 1
		x += 1
	if n >= 3:
		return true
	n = 1
	var y := r - 1
	while y >= 0 and _mc(c, y) == v:
		n += 1
		y -= 1
	y = r + 1
	while y < rows and _mc(c, y) == v:
		n += 1
		y += 1
	if n >= 3:
		return true
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			if _mc(c + dx, r) == v and _mc(c, r + dy) == v and _mc(c + dx, r + dy) == v:
				return true
	return false


## Ценность «обычного» свапа для подсказки: длины линий/квадраты в клетке.
func _match_value_at(c: int, r: int) -> int:
	var v := _mc(c, r)
	if v < 0:
		return 0
	var h := 1
	var x := c - 1
	while x >= 0 and _mc(x, r) == v:
		h += 1
		x -= 1
	x = c + 1
	while x < cols and _mc(x, r) == v:
		h += 1
		x += 1
	var vv := 1
	var y := r - 1
	while y >= 0 and _mc(c, y) == v:
		vv += 1
		y -= 1
	y = r + 1
	while y < rows and _mc(c, y) == v:
		vv += 1
		y += 1
	var sq := false
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			if _mc(c + dx, r) == v and _mc(c, r + dy) == v and _mc(c + dx, r + dy) == v:
				sq = true
	var val := 0
	if h >= 3:
		val += h
	if vv >= 3:
		val += vv
	if h >= 5 or vv >= 5:
		val += 50
	elif h >= 3 and vv >= 3:
		val += 40
	elif h == 4 or vv == 4:
		val += 25
	elif sq:
		val += 20 + (4 if val == 0 else 0)
	return val


func _swap_cells(a: Vector2i, b: Vector2i) -> void:
	var tc: int = color[a.x][a.y]
	color[a.x][a.y] = color[b.x][b.y]
	color[b.x][b.y] = tc
	var ts: int = special[a.x][a.y]
	special[a.x][a.y] = special[b.x][b.y]
	special[b.x][b.y] = ts


## Плоские массивы для быстрых проверок ходов.
func _mc_flat() -> PackedInt32Array:
	var mc := PackedInt32Array()
	mc.resize(cols * rows)
	for c in cols:
		var h: Array = hole[c]
		var bl: Array = blocker[c]
		var co: Array = color[c]
		var sp: Array = special[c]
		var base := c * rows
		for r in rows:
			var v: int = co[r]
			if h[r] or bl[r] == Blocker.HAY or v < 0 or v >= colors or sp[r] == Special.RAINBOW:
				mc[base + r] = -1
			else:
				mc[base + r] = v
	return mc


## 0 — нельзя двигать, 1 — обычная (или морковка), 2 — спец.
func _swap_flags() -> PackedByteArray:
	var sw := PackedByteArray()
	sw.resize(cols * rows)
	for c in cols:
		var h: Array = hole[c]
		var bl: Array = blocker[c]
		var co: Array = color[c]
		var sp: Array = special[c]
		var base := c * rows
		for r in rows:
			if h[r] or bl[r] != Blocker.NONE or co[r] == EMPTY:
				sw[base + r] = 0
			elif sp[r] != Special.NONE:
				sw[base + r] = 2
			else:
				sw[base + r] = 1
	return sw


func _flat_match_at(mc: PackedInt32Array, c: int, r: int) -> bool:
	var i := c * rows + r
	var v := mc[i]
	if v < 0:
		return false
	var n := 1
	var x := c - 1
	while x >= 0 and mc[x * rows + r] == v:
		n += 1
		x -= 1
	x = c + 1
	while x < cols and mc[x * rows + r] == v:
		n += 1
		x += 1
	if n >= 3:
		return true
	n = 1
	var y := r - 1
	while y >= 0 and mc[i - (r - y)] == v:
		n += 1
		y -= 1
	y = r + 1
	while y < rows and mc[i + (y - r)] == v:
		n += 1
		y += 1
	if n >= 3:
		return true
	var up := r > 0 and mc[i - 1] == v
	var dn := r < rows - 1 and mc[i + 1] == v
	if c > 0 and mc[i - rows] == v:
		if up and mc[i - rows - 1] == v:
			return true
		if dn and mc[i - rows + 1] == v:
			return true
	if c < cols - 1 and mc[i + rows] == v:
		if up and mc[i + rows - 1] == v:
			return true
		if dn and mc[i + rows + 1] == v:
			return true
	return false


func _flat_swap_valid(mc: PackedInt32Array, sw: PackedByteArray, a: Vector2i, b: Vector2i) -> bool:
	if b.x >= cols or b.y >= rows:
		return false
	var ia := a.x * rows + a.y
	var ib := b.x * rows + b.y
	if sw[ia] == 0 or sw[ib] == 0:
		return false
	if sw[ia] == 2 or sw[ib] == 2:
		return true
	var va := mc[ia]
	var vb := mc[ib]
	if va == vb:
		return false
	mc[ia] = vb
	mc[ib] = va
	var ok := _flat_match_at(mc, a.x, a.y) or _flat_match_at(mc, b.x, b.y)
	mc[ia] = va
	mc[ib] = vb
	return ok


## Список всех легальных ходов (аддитивно): [{"a":V2i,"b":V2i}] и [{"tap":V2i}].
func list_moves() -> Array:
	var out: Array = []
	var mc := _mc_flat()
	var sw := _swap_flags()
	for c in cols:
		for r in rows:
			var i := c * rows + r
			if sw[i] == 0:
				continue
			var a := Vector2i(c, r)
			if sw[i] == 2:
				out.append({"tap": a})
			if _flat_swap_valid(mc, sw, a, Vector2i(c + 1, r)):
				out.append({"a": a, "b": Vector2i(c + 1, r)})
			if _flat_swap_valid(mc, sw, a, Vector2i(c, r + 1)):
				out.append({"a": a, "b": Vector2i(c, r + 1)})
	return out


func _swap_valid(a: Vector2i, b: Vector2i) -> bool:
	if a.x < 0 or a.y < 0 or b.x < 0 or b.y < 0:
		return false
	return _flat_swap_valid(_mc_flat(), _swap_flags(), a, b)


func _has_any_move() -> bool:
	var mc := _mc_flat()
	var sw := _swap_flags()
	for c in cols:
		for r in rows:
			var i := c * rows + r
			if sw[i] == 0:
				continue
			if sw[i] == 2:
				return true
			if _flat_swap_valid(mc, sw, Vector2i(c, r), Vector2i(c + 1, r)) \
					or _flat_swap_valid(mc, sw, Vector2i(c, r), Vector2i(c, r + 1)):
				return true
	return false


func has_moves() -> bool:
	return _has_any_move()


func find_hint() -> Array[Vector2i]:
	var best_val := -1
	var best: Array[Vector2i] = []
	for c in cols:
		for r in rows:
			var a := Vector2i(c, r)
			if not is_swappable(a):
				continue
			var sa: int = special[c][r]
			if sa != Special.NONE:
				var tv := 15 + (10 if sa == Special.RAINBOW else 0)
				if tv > best_val:
					best_val = tv
					best = [a]
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = a + d
				if not is_swappable(b):
					continue
				var sb: int = special[b.x][b.y]
				var val := 0
				if sa != Special.NONE and sb != Special.NONE:
					val = 100 + sa + sb
				elif sa == Special.RAINBOW or sb == Special.RAINBOW:
					val = 60
				elif sa != Special.NONE or sb != Special.NONE:
					val = 30
				else:
					if color[c][r] == color[b.x][b.y]:
						continue
					_swap_cells(a, b)
					val = _match_value_at(a.x, a.y) + _match_value_at(b.x, b.y)
					_swap_cells(a, b)
				if val > best_val:
					best_val = val
					best = [a, b]
	if best_val <= 0:
		var none: Array[Vector2i] = []
		return none
	return best


# =====================================================================
# Волна уничтожения
# =====================================================================

func _w_begin(cascade: int) -> void:
	var n := cols * rows
	if _w_mark.size() != n:
		_w_mark.resize(n)
		_w_prot.resize(n)
	_w_mark.fill(0)
	_w_prot.fill(0)
	_w_src = 1
	_w_cells = []
	_w_created = []
	_w_effects = []
	_w_damaged = []
	_w_collected = {}
	_w_score = 0
	_w_queue = []
	_w_cascade = cascade
	_w_groups = []


func _w_end() -> Dictionary:
	score += _w_score
	_update_score_goal()
	return {
		"type": "clear",
		"cascade": _w_cascade,
		"cells": _w_cells,
		"created": _w_created,
		"effects": _w_effects,
		"damaged": _w_damaged,
		"collected": _w_collected,
		"score": _w_score,
		"match_groups": _w_groups,
	}


func _update_score_goal() -> void:
	if goals.has("score"):
		goals_left["score"] = maxi(0, int(goals["score"]) - score)


func _w_collect(key: String, n: int) -> void:
	if key == "score" or not goals_left.has(key):
		return
	var left: int = int(goals_left[key])
	var d := mini(left, n)
	if d <= 0:
		return
	goals_left[key] = left - d
	_w_collected[key] = int(_w_collected.get(key, 0)) + d


func _w_damage_hay(c: int, r: int) -> void:
	var idx := c * rows + r
	if _w_mark[idx] == _w_src:
		return
	_w_mark[idx] = _w_src
	var hp: int = int(blocker_hp[c][r]) - 1
	_w_score += SCORE_BLOCKER
	if hp <= 0:
		hp = 0
		blocker[c][r] = Blocker.NONE
		_w_collect("hay", 1)
	blocker_hp[c][r] = hp
	_w_damaged.append({"cell": Vector2i(c, r), "layer": "hay", "hp": hp})


func _w_damage_grass(c: int, r: int) -> void:
	var g: int = grass[c][r]
	if g <= 0:
		return
	g -= 1
	grass[c][r] = g
	_w_score += SCORE_BLOCKER
	if g == 0:
		_w_collect("grass", 1)
	_w_damaged.append({"cell": Vector2i(c, r), "layer": "grass", "hp": g})


func _w_damage_adjacent_hay(c: int, r: int) -> void:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x: int = c + d.x
		var y: int = r + d.y
		if in_board(x, y) and blocker[x][y] == Blocker.HAY:
			_w_damage_hay(x, y)


## Удар по клетке. by_match — клетка входит в матч (тогда бьёт соседнее сено);
## can_activate — если в клетке спец., она срабатывает.
## Каждый источник (матч-группа / эффект) бьёт клетку максимум один раз.
func _w_hit_cell(cell: Vector2i, by_match: bool, can_activate: bool) -> void:
	var c := cell.x
	var r := cell.y
	if not in_board(c, r):
		return
	var idx := c * rows + r
	if _w_mark[idx] == _w_src:
		return
	_w_mark[idx] = _w_src
	var b: int = blocker[c][r]
	if b == Blocker.HAY:
		_w_mark[idx] = 0
		_w_damage_hay(c, r)
		return
	if b == Blocker.ICE:
		var hp: int = int(blocker_hp[c][r]) - 1
		_w_score += SCORE_BLOCKER
		if hp > 0:
			blocker_hp[c][r] = hp
			_w_damaged.append({"cell": cell, "layer": "ice", "hp": hp})
			if by_match:
				_w_damage_adjacent_hay(c, r)
			return
		blocker[c][r] = Blocker.NONE
		blocker_hp[c][r] = 0
		_w_damaged.append({"cell": cell, "layer": "ice", "hp": 0})
		_w_collect("ice", 1)
	if _w_prot[idx] != 0:
		return
	var col: int = color[c][r]
	if col == CARROT:
		if not by_match:
			_w_damage_grass(c, r)
		return
	if col != EMPTY:
		var sp: int = special[c][r]
		color[c][r] = EMPTY
		special[c][r] = Special.NONE
		_w_cells.append({"cell": cell, "color": col, "special": sp})
		_w_score += int(SCORE_PIECE * (1.0 + _w_cascade * 0.5))
		if sp != Special.RAINBOW and col >= 0 and col < colors:
			_w_collect("c%d" % col, 1)
		_w_damage_grass(c, r)
		if sp != Special.NONE and can_activate:
			_w_queue.append([cell, sp, col])
	elif not by_match:
		_w_damage_grass(c, r)
	if by_match:
		_w_damage_adjacent_hay(c, r)


func _w_new_source() -> void:
	_w_src += 1


## Записать эффект и ударить все его клетки.
func _w_effect(kind: String, origin: Vector2i, cells: Array, extra: Dictionary = {}) -> void:
	var e := {"kind": kind, "origin": origin, "cells": cells}
	e.merge(extra)
	_w_effects.append(e)
	_w_score += SCORE_EFFECT
	_w_new_source()
	for cell in cells:
		_w_hit_cell(cell, false, true)


func _w_apply_groups(groups: Array, moved: Array) -> void:
	for g in groups:
		var cells: Array = g["cells"]
		var gcol: int = g["color"]
		_w_groups.append({"cells": cells, "color": gcol})
		_w_new_source()
		for cell in cells:
			_w_hit_cell(cell, true, true)
		var kind: int = g["kind"]
		if kind == Special.NONE:
			continue
		var place := Vector2i(-1, -1)
		for m in moved:
			if cells.has(m) and _cell_cleared_for_place(m):
				place = m
				break
		if place.x < 0:
			var pivot: Vector2i = g["pivot"]
			if _cell_cleared_for_place(pivot):
				place = pivot
			else:
				var best_d := 1 << 30
				for cell in cells:
					if _cell_cleared_for_place(cell):
						var d: int = absi(cell.x - pivot.x) + absi(cell.y - pivot.y)
						if d < best_d:
							best_d = d
							place = cell
		if place.x < 0:
			continue
		color[place.x][place.y] = gcol
		special[place.x][place.y] = kind
		_w_prot[place.x * rows + place.y] = 1
		_w_created.append({"cell": place, "color": gcol, "special": kind})


func _cell_cleared_for_place(cell: Vector2i) -> bool:
	return in_board(cell.x, cell.y) and color[cell.x][cell.y] == EMPTY \
		and blocker[cell.x][cell.y] == Blocker.NONE and _w_prot[cell.x * rows + cell.y] == 0


func _w_process() -> void:
	var i := 0
	while i < _w_queue.size():
		var e: Array = _w_queue[i]
		i += 1
		_activate_special(e[0], e[1])
	_w_queue.clear()


func _activate_special(cell: Vector2i, sp: int) -> void:
	match sp:
		Special.ROCKET_H:
			_w_effect("rocket_h", cell, _row_cells(cell.y))
		Special.ROCKET_V:
			_w_effect("rocket_v", cell, _col_cells(cell.x))
		Special.BOMB:
			_w_effect("bomb", cell, _square_cells(cell, 2))
		Special.PROPELLER:
			_propeller(cell, Special.NONE)
		Special.RAINBOW:
			var k := _most_frequent_color()
			var cells := _cells_of_color(k) if k >= 0 else []
			_w_effect("rainbow", cell, cells, {"target": cell, "color": k})


func _propeller(origin: Vector2i, carry: int, with_neighbors: bool = true) -> void:
	var cells: Array = []
	if with_neighbors:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = origin + d
			if in_board(n.x, n.y):
				cells.append(n)
	var target := _pick_target(origin)
	if target.x < 0:
		target = origin
	if carry == Special.NONE:
		cells.append(target)
	var extra := {"target": target}
	if carry != Special.NONE:
		extra["carry"] = carry
	_w_effect("propeller", origin, cells, extra)
	if carry != Special.NONE:
		_activate_special(target, carry)


## «Лучшая цель» пропеллера: сено/лёд/трава/клетка под морковкой/цвет-цель/любая фигурка.
func _pick_target(origin: Vector2i) -> Vector2i:
	var lists: Array = [[], [], [], [], [], []]
	var g_hay: bool = int(goals_left.get("hay", 0)) > 0
	var g_ice: bool = int(goals_left.get("ice", 0)) > 0
	var g_grass: bool = int(goals_left.get("grass", 0)) > 0
	var g_carrot: bool = int(goals_left.get("carrot", 0)) > 0
	for c in cols:
		for r in rows:
			if hole[c][r]:
				continue
			if absi(c - origin.x) + absi(r - origin.y) <= 1:
				continue
			var idx := c * rows + r
			if _w_mark[idx] != 0 or _w_prot[idx] != 0:
				continue
			var cell := Vector2i(c, r)
			var b: int = blocker[c][r]
			var col: int = color[c][r]
			if b == Blocker.HAY:
				(lists[0 if g_hay else 5] as Array).append(cell)
				continue
			if b == Blocker.ICE and g_ice:
				(lists[1] as Array).append(cell)
				continue
			if grass[c][r] > 0 and g_grass and col != CARROT:
				(lists[2] as Array).append(cell)
				continue
			if col == CARROT:
				if g_carrot and in_board(c, r + 1) and color[c][r + 1] != CARROT \
						and blocker[c][r + 1] != Blocker.HAY:
					(lists[3] as Array).append(Vector2i(c, r + 1))
				continue
			if col >= 0 and col < colors:
				if int(goals_left.get("c%d" % col, 0)) > 0:
					(lists[4] as Array).append(cell)
				else:
					(lists[5] as Array).append(cell)
	for l in lists:
		var arr: Array = l
		if not arr.is_empty():
			return arr[rng.randi_range(0, arr.size() - 1)]
	return Vector2i(-1, -1)


func _most_frequent_color() -> int:
	var counts := PackedInt32Array()
	counts.resize(colors)
	counts.fill(0)
	for c in cols:
		for r in rows:
			var v := _mc(c, r)
			if v >= 0:
				counts[v] += 1
	var best := -1
	var best_n := 0
	for k in colors:
		if counts[k] > best_n:
			best_n = counts[k]
			best = k
	return best


func _cells_of_color(k: int) -> Array:
	var out: Array = []
	for c in cols:
		for r in rows:
			if _mc(c, r) == k:
				out.append(Vector2i(c, r))
	return out


func _row_cells(r: int) -> Array:
	var out: Array = []
	for c in cols:
		if in_board(c, r):
			out.append(Vector2i(c, r))
	return out


func _col_cells(c: int) -> Array:
	var out: Array = []
	for r in rows:
		if in_board(c, r):
			out.append(Vector2i(c, r))
	return out


func _square_cells(center: Vector2i, radius: int) -> Array:
	var out: Array = []
	for c in range(center.x - radius, center.x + radius + 1):
		for r in range(center.y - radius, center.y + radius + 1):
			if in_board(c, r):
				out.append(Vector2i(c, r))
	return out


func _all_cells() -> Array:
	var out: Array = []
	for c in cols:
		for r in rows:
			if not hole[c][r]:
				out.append(Vector2i(c, r))
	return out


# =====================================================================
# Гравитация, морковки, каскады, перемешивание
# =====================================================================

func _fall_step() -> Dictionary:
	var moves: Array = []
	var spawned: Array = []
	var spawn_by_col: Dictionary = {}
	for c in cols:
		var seg: Array[int] = []
		var r := rows - 1
		while r >= -1:
			var cut := r == -1
			if not cut and not hole[c][r]:
				var b: int = blocker[c][r]
				if b == Blocker.HAY or b == Blocker.ICE:
					cut = true
				else:
					seg.append(r)
			if cut:
				if not seg.is_empty():
					var k := 0
					for i in seg.size():
						var rr: int = seg[i]
						if color[c][rr] != EMPTY:
							var tr: int = seg[k]
							if tr != rr:
								color[c][tr] = color[c][rr]
								special[c][tr] = special[c][rr]
								color[c][rr] = EMPTY
								special[c][rr] = Special.NONE
								moves.append({"from": Vector2i(c, rr), "to": Vector2i(c, tr)})
							k += 1
					if r == -1 and k < seg.size():
						var col_sp: Array = []
						for i in range(k, seg.size()):
							var tr2: int = seg[i]
							var nc := _spawn_color(c, tr2)
							color[c][tr2] = nc
							special[c][tr2] = Special.NONE
							var e := {"cell": Vector2i(c, tr2), "color": nc, "special": Special.NONE, "from_row": -(i - k + 1)}
							spawned.append(e)
							col_sp.append(e)
						spawn_by_col[c] = col_sp
				seg = []
			r -= 1
	if carrots_to_spawn > 0 and not spawn_by_col.is_empty() and count_carrots() < MAX_CARROTS_ON_BOARD:
		var keys: Array = spawn_by_col.keys()
		var ck: int = keys[rng.randi_range(0, keys.size() - 1)]
		var sp_list: Array = spawn_by_col[ck]
		var e: Dictionary = sp_list[sp_list.size() - 1]
		var cell: Vector2i = e["cell"]
		color[cell.x][cell.y] = CARROT
		e["color"] = CARROT
		carrots_to_spawn -= 1
	if moves.is_empty() and spawned.is_empty():
		return {}
	return {"type": "fall", "moves": moves, "spawned": spawned}


## Цвет новой фигурки. С вероятностью spawn_damp перевыбирается, если сразу даёт матч
## с уже стоящими соседями (мягкое гашение «бесплатных» каскадов, иначе 4 цвета взрываются цепочками).
func _spawn_color(c: int, r: int) -> int:
	var nc := rng.randi_range(0, colors - 1)
	if spawn_damp <= 0.0 or rng.randf() >= spawn_damp:
		return nc
	for t in colors:
		color[c][r] = nc
		if not _match_at(c, r):
			return nc
		nc = (nc + 1) % colors
	return nc


func _bottom_row(c: int) -> int:
	for r in range(rows - 1, -1, -1):
		if not hole[c][r]:
			return r
	return -1


func _collect_carrots() -> Array:
	var out: Array = []
	for c in cols:
		var r := _bottom_row(c)
		if r >= 0 and color[c][r] == CARROT:
			color[c][r] = EMPTY
			special[c][r] = Special.NONE
			out.append(Vector2i(c, r))
	if not out.is_empty() and goals_left.has("carrot"):
		goals_left["carrot"] = maxi(0, int(goals_left["carrot"]) - out.size())
	return out


## Гравитация до стабилизации: вертикальное падение + новые сверху, сбор морковок,
## затем диагональное досыпание в клетки, недостижимые сверху (под сеном/льдом).
## Каждая волна — отдельный шаг "fall" (каждая фигурка в шаге двигается максимум один раз).
func _settle(steps: Array) -> void:
	for guard in 200:
		var f := _fall_step()
		if not f.is_empty():
			steps.append(f)
		var got := _collect_carrots()
		if not got.is_empty():
			steps.append({"type": "carrot", "cells": got})
			continue
		var d := _diagonal_step()
		if not d.is_empty():
			steps.append(d)
			continue
		if f.is_empty():
			return


## Следующая клетка ниже в колонке (через дыры), -1 если нет.
func _next_below(c: int, r: int) -> int:
	var y := r + 1
	while y < rows and hole[c][y]:
		y += 1
	return y if y < rows else -1


## Пустая клетка, которую можно заполнить (нет блокера) и которая «дно» своего пустого участка.
func _is_hungry(c: int, r: int) -> bool:
	if not in_board(c, r) or blocker[c][r] != Blocker.NONE or color[c][r] != EMPTY:
		return false
	var y := _next_below(c, r)
	if y >= 0 and blocker[c][y] == Blocker.NONE and color[c][y] == EMPTY:
		return false
	return not _fed_from_above(c, r)


## Может ли клетка получить фигурку сверху по вертикали (фигурка выше или вход колонки).
func _fed_from_above(c: int, r: int) -> bool:
	var y := r - 1
	while y >= 0:
		if not hole[c][y]:
			if blocker[c][y] != Blocker.NONE:
				return false
			if color[c][y] != EMPTY:
				return true
		y -= 1
	return true


## Фигурка, которая может соскользнуть по диагонали (свободная, не во льду).
func _can_slide_from(c: int, r: int) -> bool:
	return in_board(c, r) and blocker[c][r] == Blocker.NONE and color[c][r] != EMPTY


## Одна волна диагонального досыпания (после того как вертикальное падение устоялось).
## Источник — соседняя сверху-слева/сверху-справа фигурка; порядок сторон чередуется по колонке.
func _diagonal_step() -> Dictionary:
	var moves: Array = []
	var filled: Dictionary = {}
	for r in range(rows - 1, 0, -1):
		for c in cols:
			if not _is_hungry(c, r):
				continue
			var first := -1 if (c + r) % 2 == 0 else 1
			for side in [first, -first]:
				var sc: int = c + side
				var sr := r - 1
				if not _can_slide_from(sc, sr) or filled.has(Vector2i(sc, sr)):
					continue
				color[c][r] = color[sc][sr]
				special[c][r] = special[sc][sr]
				color[sc][sr] = EMPTY
				special[sc][sr] = Special.NONE
				filled[Vector2i(c, r)] = true
				moves.append({"from": Vector2i(sc, sr), "to": Vector2i(c, r)})
				break
	if moves.is_empty():
		return {}
	return {"type": "fall", "moves": moves, "spawned": [], "diagonal": true}


func _resolve(steps: Array, cascade: int, allow_shuffle: bool) -> void:
	for guard in MAX_CASCADES:
		_settle(steps)
		var groups := _find_groups()
		if groups.is_empty():
			break
		cascade += 1
		_w_begin(cascade)
		_w_apply_groups(groups, [])
		_w_process()
		steps.append(_w_end())
	if allow_shuffle and not _has_any_move():
		var s := _shuffle()
		if not s.is_empty():
			steps.append(s)


func _shuffle() -> Dictionary:
	var cells: Array[Vector2i] = []
	var pool: Array[int] = []
	for c in cols:
		for r in rows:
			if _is_free_normal(c, r):
				cells.append(Vector2i(c, r))
				pool.append(color[c][r])
	if cells.is_empty():
		return {}
	var done := false
	for attempt in 60:
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := pool[i]
			pool[i] = pool[j]
			pool[j] = t
		for i in cells.size():
			color[cells[i].x][cells[i].y] = pool[i]
		if _find_groups().is_empty() and _has_any_move():
			done = true
			break
	if not done:
		for attempt in 200:
			for cell in cells:
				color[cell.x][cell.y] = EMPTY
			for cell in cells:
				color[cell.x][cell.y] = _pick_safe_color_full(cell.x, cell.y)
			if _find_groups().is_empty() and _has_any_move():
				break
	return {"type": "shuffle", "colors": color.duplicate(true)}


## Безопасный цвет с учётом всех 4 сторон (для перегенерации при перемешивании).
func _pick_safe_color_full(c: int, r: int) -> int:
	var opts: Array[int] = []
	for k in colors:
		color[c][r] = k
		if not _match_at(c, r):
			opts.append(k)
	color[c][r] = EMPTY
	if opts.is_empty():
		return rng.randi_range(0, colors - 1)
	return opts[rng.randi_range(0, opts.size() - 1)]


# =====================================================================
# Ходы игрока
# =====================================================================

func try_swap(a: Vector2i, b: Vector2i) -> Dictionary:
	var fail := {"ok": false, "steps": []}
	if moves_left <= 0:
		return fail
	if absi(a.x - b.x) + absi(a.y - b.y) != 1:
		return fail
	if not is_swappable(a) or not is_swappable(b):
		return fail
	var sa: int = special[a.x][a.y]
	var sb: int = special[b.x][b.y]
	_swap_cells(a, b)
	var groups: Array = []
	if sa == Special.NONE and sb == Special.NONE:
		groups = _find_groups()
		if groups.is_empty():
			_swap_cells(a, b)
			return fail
	moves_left -= 1
	var steps: Array = [{"type": "swap", "a": a, "b": b}]
	# после свапа: фигурка из a стоит в b (спец. sa), фигурка из b — в a (спец. sb)
	if sa != Special.NONE and sb != Special.NONE:
		_combo(steps, b, sa, a, sb)
	elif sa != Special.NONE or sb != Special.NONE:
		var sp_cell: Vector2i = b if sa != Special.NONE else a
		var other: Vector2i = a if sa != Special.NONE else b
		var sp: int = special[sp_cell.x][sp_cell.y]
		groups = _find_groups()
		_w_begin(0)
		_w_apply_groups(groups, [a, b])
		if sp == Special.RAINBOW:
			var oc: int = color[other.x][other.y]
			var k: int = oc if (oc >= 0 and oc < colors) else _most_frequent_color()
			_w_new_source()
			_w_hit_cell(sp_cell, false, false)
			var cells := _cells_of_color(k) if k >= 0 else []
			if in_board(other.x, other.y) and oc == k and not cells.has(other) and color[other.x][other.y] != EMPTY:
				cells.append(other)
			_w_effect("rainbow", sp_cell, cells, {"target": other, "color": k})
		else:
			_w_new_source()
			_w_hit_cell(sp_cell, false, true)
		_w_process()
		steps.append(_w_end())
	else:
		_w_begin(0)
		_w_apply_groups(groups, [a, b])
		_w_process()
		steps.append(_w_end())
	_resolve(steps, 0, true)
	return {"ok": true, "steps": steps}


## Комбо двух спец.: p1 — клетка, куда пришла двигаемая фигурка (центр комбо).
func _combo(steps: Array, p1: Vector2i, s1: int, p2: Vector2i, s2: int) -> void:
	var has_rainbow := s1 == Special.RAINBOW or s2 == Special.RAINBOW
	if has_rainbow and not (s1 == Special.RAINBOW and s2 == Special.RAINBOW):
		var rb_cell: Vector2i = p1 if s1 == Special.RAINBOW else p2
		var x_cell: Vector2i = p2 if s1 == Special.RAINBOW else p1
		var xs: int = s2 if s1 == Special.RAINBOW else s1
		var k := _most_frequent_color()
		var tcells: Array = []
		var targets: Array = []
		if k >= 0:
			for c in cols:
				for r in rows:
					if _is_free_normal(c, r) and color[c][r] == k:
						var ns: int = xs
						if xs == Special.ROCKET_H or xs == Special.ROCKET_V:
							ns = Special.ROCKET_H if rng.randi_range(0, 1) == 0 else Special.ROCKET_V
						special[c][r] = ns
						tcells.append({"cell": Vector2i(c, r), "color": k, "special": ns})
						targets.append(Vector2i(c, r))
		if not tcells.is_empty():
			steps.append({"type": "transform", "cells": tcells})
		_w_begin(0)
		_w_new_source()
		_w_hit_cell(rb_cell, false, false)
		_w_hit_cell(x_cell, false, true)
		_w_effect("rainbow", rb_cell, targets, {"target": x_cell, "color": k})
		_w_process()
		steps.append(_w_end())
		return
	_w_begin(0)
	_w_new_source()
	_w_hit_cell(p1, false, false)
	_w_hit_cell(p2, false, false)
	var is_rocket1 := s1 == Special.ROCKET_H or s1 == Special.ROCKET_V
	var is_rocket2 := s2 == Special.ROCKET_H or s2 == Special.ROCKET_V
	if s1 == Special.RAINBOW and s2 == Special.RAINBOW:
		# весь экран + снять по слою со всех блокеров/травы
		var all := _all_cells()
		_w_effect("mega", p1, all)
		_w_new_source()
		for c in cols:
			for r in rows:
				if hole[c][r]:
					continue
				var b: int = blocker[c][r]
				if b == Blocker.HAY:
					_w_damage_hay(c, r)
				elif b == Blocker.ICE:
					_w_hit_cell(Vector2i(c, r), false, true)
				elif grass[c][r] > 0:
					_w_damage_grass(c, r)
	elif is_rocket1 and is_rocket2:
		var cells := _row_cells(p1.y)
		for cell in _col_cells(p1.x):
			if not cells.has(cell):
				cells.append(cell)
		_w_effect("cross", p1, cells, {"width": 1})
	elif (is_rocket1 and s2 == Special.BOMB) or (is_rocket2 and s1 == Special.BOMB):
		var cells: Array = []
		var seen: Dictionary = {}
		for d in [-1, 0, 1]:
			for cell in _row_cells(p1.y + d) + _col_cells(p1.x + d):
				if not seen.has(cell):
					seen[cell] = true
					cells.append(cell)
		_w_effect("cross", p1, cells, {"width": 3})
	elif s1 == Special.BOMB and s2 == Special.BOMB:
		_w_effect("big_bomb", p1, _square_cells(p1, 4))
	elif s1 == Special.PROPELLER and s2 == Special.PROPELLER:
		_propeller(p1, Special.NONE, true)
		_propeller(p1, Special.NONE, false)
		_propeller(p1, Special.NONE, false)
	else:
		# пропеллер + ракета/бомба: пропеллер уносит X в цель
		var carry: int = s2 if s1 == Special.PROPELLER else s1
		_propeller(p1, carry, true)
	_w_process()
	steps.append(_w_end())


func activate(cell: Vector2i) -> Dictionary:
	var fail := {"ok": false, "steps": []}
	if moves_left <= 0 or not is_swappable(cell) or special[cell.x][cell.y] == Special.NONE:
		return fail
	moves_left -= 1
	var steps: Array = []
	_w_begin(0)
	_w_hit_cell(cell, false, true)
	_w_process()
	steps.append(_w_end())
	_resolve(steps, 0, true)
	return {"ok": true, "steps": steps}


func use_booster(id: String, cell: Vector2i) -> Dictionary:
	var fail := {"ok": false, "steps": []}
	var cells: Array = []
	match id:
		"hammer":
			if not in_board(cell.x, cell.y):
				return fail
			cells = [cell]
		"rake":
			if cell.y < 0 or cell.y >= rows:
				return fail
			cells = _row_cells(cell.y)
		"pitchfork":
			if cell.x < 0 or cell.x >= cols:
				return fail
			cells = _col_cells(cell.x)
		"shuffle":
			var s := _shuffle()
			if s.is_empty():
				return fail
			var steps_s: Array = [s]
			_resolve(steps_s, 0, true)
			return {"ok": true, "steps": steps_s}
		_:
			return fail
	if cells.is_empty():
		return fail
	var steps: Array = []
	_w_begin(0)
	_w_effect(id, cell, cells)
	_w_process()
	steps.append(_w_end())
	_resolve(steps, 0, true)
	return {"ok": true, "steps": steps}


func place_pre_booster(id: String) -> Dictionary:
	var fail := {"ok": false, "steps": []}
	var sp: int = Special.NONE
	match id:
		"rocket":
			sp = Special.ROCKET_H if rng.randi_range(0, 1) == 0 else Special.ROCKET_V
		"bomb":
			sp = Special.BOMB
		"rainbow":
			sp = Special.RAINBOW
		"propeller":
			sp = Special.PROPELLER
		_:
			return fail
	var cand := _free_normal_cells()
	if cand.is_empty():
		return fail
	var cell: Vector2i = cand[rng.randi_range(0, cand.size() - 1)]
	special[cell.x][cell.y] = sp
	return {"ok": true, "steps": [{"type": "transform", "cells": [{"cell": cell, "color": color[cell.x][cell.y], "special": sp}]}]}


func _free_normal_cells() -> Array:
	var out: Array = []
	for c in cols:
		for r in rows:
			if _is_free_normal(c, r):
				out.append(Vector2i(c, r))
	return out


func finale() -> Dictionary:
	var steps: Array = []
	var guard := 0
	while moves_left > 0 and guard < 60:
		guard += 1
		var cand := _free_normal_cells()
		if cand.is_empty():
			break
		var n := mini(moves_left, cand.size())
		for i in n:
			var j := rng.randi_range(i, cand.size() - 1)
			var t: Vector2i = cand[i]
			cand[i] = cand[j]
			cand[j] = t
		var tcells: Array = []
		for i in n:
			var cell: Vector2i = cand[i]
			var sp: int = Special.ROCKET_H if rng.randi_range(0, 1) == 0 else Special.ROCKET_V
			special[cell.x][cell.y] = sp
			tcells.append({"cell": cell, "color": color[cell.x][cell.y], "special": sp})
		moves_left -= n
		var bonus_score := n * SCORE_FINALE_MOVE
		score += bonus_score
		steps.append({"type": "transform", "cells": tcells, "score": bonus_score, "finale": true})
		_w_begin(0)
		for i in n:
			_w_new_source()
			_w_hit_cell(cand[i], false, true)
		_w_process()
		steps.append(_w_end())
		_resolve(steps, 0, false)
	guard = 0
	while guard < 40:
		guard += 1
		var sp_cells: Array = []
		for c in cols:
			for r in rows:
				if in_board(c, r) and color[c][r] != EMPTY and color[c][r] != CARROT \
						and special[c][r] != Special.NONE:
					sp_cells.append(Vector2i(c, r))
		if sp_cells.is_empty():
			break
		_w_begin(0)
		for cell in sp_cells:
			_w_new_source()
			_w_hit_cell(cell, false, true)
		_w_process()
		steps.append(_w_end())
		_resolve(steps, 0, false)
	_update_score_goal()
	return {"ok": true, "steps": steps}


# =====================================================================
# Утилиты: снимок, клон, тестовые помощники
# =====================================================================

func snapshot() -> Dictionary:
	return {
		"cols": cols, "rows": rows, "colors": colors,
		"hole": hole.duplicate(true), "color": color.duplicate(true),
		"special": special.duplicate(true), "blocker": blocker.duplicate(true),
		"blocker_hp": blocker_hp.duplicate(true), "grass": grass.duplicate(true),
		"moves_left": moves_left, "score": score,
		"goals": goals.duplicate(), "goals_left": goals_left.duplicate(),
		"carrots_to_spawn": carrots_to_spawn,
	}


## Глубокая копия (для бота и «отмены хода»). RNG копируется с состоянием.
func clone() -> MatchLogic:
	var m := MatchLogic.new()
	m.cols = cols
	m.rows = rows
	m.colors = colors
	m.hole = hole.duplicate(true)
	m.color = color.duplicate(true)
	m.special = special.duplicate(true)
	m.blocker = blocker.duplicate(true)
	m.blocker_hp = blocker_hp.duplicate(true)
	m.grass = grass.duplicate(true)
	m.moves_left = moves_left
	m.score = score
	m.goals = goals.duplicate()
	m.goals_left = goals_left.duplicate()
	m.carrots_to_spawn = carrots_to_spawn
	m.level_id = level_id
	m.bonus = bonus
	m.spawn_damp = spawn_damp
	m.rng.seed = rng.seed
	m.rng.state = rng.state
	return m


## Тестовый помощник: задать поле строками (ряд = строка).
## Символы: '0'..'5' цвет, '.' дыра, 'k' морковка, 'h'/'H'/'K' сено hp1..3, '-' пусто.
## Спец./лёд/траву тесты ставят прямо в массивы.
func set_board_for_test(grid_rows: Array) -> void:
	var r_count := grid_rows.size()
	var c_count := String(grid_rows[0]).length()
	_alloc(c_count, r_count)
	for r in r_count:
		var line := String(grid_rows[r])
		for c in c_count:
			var ch := line[c]
			match ch:
				".":
					hole[c][r] = true
				"k":
					color[c][r] = CARROT
				"h":
					_set_blocker(c, r, Blocker.HAY, 1)
				"H":
					_set_blocker(c, r, Blocker.HAY, 2)
				"K":
					_set_blocker(c, r, Blocker.HAY, 3)
				"-":
					color[c][r] = EMPTY
				_:
					if ch.is_valid_int():
						color[c][r] = int(ch)


## Проверка инвариантов (для тестов/бота). Возвращает список ошибок.
func check_invariants() -> Array:
	var errs: Array = []
	for c in cols:
		var blocked := false
		for r in rows:
			if hole[c][r]:
				if color[c][r] != EMPTY:
					errs.append("piece in hole %d,%d" % [c, r])
				continue
			var b: int = blocker[c][r]
			if b == Blocker.HAY:
				if color[c][r] != EMPTY:
					errs.append("piece in hay %d,%d" % [c, r])
				blocked = true
				continue
			if b == Blocker.ICE:
				if color[c][r] == EMPTY:
					errs.append("empty ice %d,%d" % [c, r])
				blocked = true
				continue
			if color[c][r] == EMPTY and not blocked:
				errs.append("EMPTY reachable cell %d,%d" % [c, r])
			elif color[c][r] == EMPTY and _is_hungry(c, r) \
					and (_can_slide_from(c - 1, r - 1) or _can_slide_from(c + 1, r - 1)):
				errs.append("EMPTY cell fillable diagonally %d,%d" % [c, r])
			if color[c][r] == EMPTY and special[c][r] != Special.NONE:
				errs.append("special without piece %d,%d" % [c, r])
	if not _find_groups().is_empty():
		errs.append("unresolved matches")
	return errs
