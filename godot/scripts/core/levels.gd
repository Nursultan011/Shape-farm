class_name Levels
extends RefCounted
## Уровни «Shape Farm: Match Party».
## 1..20 — ручные (обучение механикам по очереди), 21+ — генератор с фиксированным seed на уровень.
## Символы layout: '.' дыра, '-' обычная, 'g'/'G' трава 1/2, 'h'/'H'/'K' сено hp1/2/3,
## 'i'/'I' лёд hp1/2 (с фигуркой), 'k' морковка; аддитивно: '0'..'5' фигурка заданного цвета
## (для обучающих раскладок), 'R'/'V'/'X'/'P'/'W' — заранее стоящая ракета H/V, бомба, пропеллер, радуга.

const ZONE_SIZE := 10
const LEVEL_COUNT := 60

const MAX_COLS := 9
const MAX_COLOR_GOAL := 80
const MIN_MOVES := 15
const MAX_MOVES := 30
const MAX_ROWS := 9

## Формы поля (маски). '-' — клетка, '.' — дыра.
const SHAPES := {
	"rect8": ["--------", "--------", "--------", "--------", "--------", "--------", "--------", "--------", "--------"],
	"rect9": ["---------", "---------", "---------", "---------", "---------", "---------", "---------", "---------", "---------"],
	"corners8": [".------.", "--------", "--------", "--------", "--------", "--------", "--------", "--------", ".------."],
	"barn8": ["...--...", "..----..", ".------.", "--------", "--------", "--------", "--------", "--------", "--------"],
	"heart9": [".---.---.", "---------", "---------", "---------", "---------", ".-------.", "..-----..", "...---...", "....-...."],
	"diamond9": ["...---...", "..-----..", ".-------.", "---------", "---------", "---------", ".-------.", "..-----..", "...---..."],
	"hourglass9": ["---------", "---------", ".-------.", "..-----..", "...---...", "..-----..", ".-------.", "---------", "---------"],
	"plus9": ["..-----..", "..-----..", "---------", "---------", "---------", "---------", "---------", "..-----..", "..-----.."],
	"towers9": ["----.----", "----.----", "----.----", "----.----", "----.----", "----.----", "----.----", "----.----", "----.----"],
	"donut9": ["---------", "---------", "---------", "---...---", "---...---", "---...---", "---------", "---------", "---------"],
	"pyramid9": ["....-....", "...---...", "..-----..", ".-------.", "---------", "---------", "---------", "---------", "---------"],
	"castle9": ["-.-.-.-.-", "---------", "---------", "---------", "---------", "---------", "---------", "---------", "---------"],
	"butterfly9": ["--.....--", "---...---", "----.----", "---------", "---------", "---------", "----.----", "---...---", "--.....--"],
	"tulip8": ["-.-..-.-", "--------", "--------", "--------", ".------.", "..----..", "..----..", "..----..", ".------."],
}

const GEN_SHAPES := ["rect8", "rect9", "corners8", "barn8", "heart9", "diamond9", "hourglass9", "plus9",
	"towers9", "donut9", "pyramid9", "castle9", "butterfly9", "tulip8"]

## Ручные уровни 1..20 (moves/stars могут быть переопределены таблицами калибровки ниже).
const HAND := {
	1: {"tutorial": "rocket", "colors": 4, "moves": 20, "goals": {"c0": 30},
		"layout": [".------.", "--------", "--------", "--------", "----3---", "----0---", "--00102-", "----2---", ".------."]},
	2: {"tutorial": "bomb", "colors": 4, "moves": 20, "goals": {"c0": 36},
		"layout": ["...---...", "..-----..", ".-------.", "---------", "---------", "----0----", ".-0012--.", "..--0--..", "...-0-..."]},
	3: {"tutorial": "rainbow", "colors": 4, "moves": 22, "goals": {"c1": 40},
		"layout": [".---.---.", "---------", "---------", "---------", "---------", ".---0---.", "..00100..", "...-2-...", "....-...."]},
	4: {"tutorial": "propeller", "colors": 4, "moves": 22, "goals": {"c0": 30, "c2": 30},
		"layout": ["...--...", "..----..", ".------.", "--------", "--------", "--------", "---00---", "--3010--", "----2---"]},
	5: {"tutorial": "hay", "colors": 4, "moves": 22, "goals": {"hay": 1},
		"layout": ["--------", "--------", "--------", "--------", "--------", "-h-hh-h-", "hhhhhhhh", "hhhhhhhh", "hhhhhhhh"]},
	6: {"tutorial": "booster", "colors": 4, "moves": 22, "goals": {"hay": 1, "c3": 35},
		"layout": ["...---...", "..-----..", ".-------.", "---------", "---------", "--h---h--", ".hHhhhHh.", "..HHhHH..", "...HHH..."]},
	7: {"tutorial": "", "colors": 4, "moves": 24, "goals": {"c0": 45, "c1": 45},
		"layout": SHAPES["towers9"]},
	8: {"tutorial": "grass", "colors": 4, "moves": 24, "goals": {"grass": 1},
		"layout": ["--------", "--------", "gggggggg", "gggggggg", "gggggggg", "gggggggg", "gggggggg", "gggggggg", "gggggggg"]},
	9: {"tutorial": "", "colors": 4, "moves": 24, "goals": {"grass": 1, "c2": 35},
		"layout": [".---.---.", "---------", "---------", "ggggggggg", "GGGGGGGGG", ".GGGGGGG.", "..GgggG..", "...GGG...", "....G...."]},
	10: {"tutorial": "", "bonus": true, "colors": 4, "moves": 15, "goals": {"score": 9000},
		"layout": ["---------", "-R-----R-", "---------", "---X-X---", "----W----", "---P-P---", "---------", "-V-----V-", "---------"]},
	11: {"tutorial": "", "colors": 4, "moves": 24, "goals": {"grass": 1, "c3": 40},
		"layout": ["-.-.-.-.-", "G-------G", "GG-----GG", "GGG---GGG", "GGGGGGGGG", "GGGGGGGGG", "GGG---GGG", "GG-----GG", "G-------G"]},
	12: {"tutorial": "ice", "colors": 4, "moves": 24, "goals": {"ice": 1},
		"layout": ["--------", "--------", "--------", "--------", "--------", "--------", "-iiiiii-", "iiiiiiii", "iiiiiiii"]},
	13: {"tutorial": "", "colors": 4, "moves": 25, "goals": {"ice": 1, "c1": 35},
		"layout": ["...---...", "..-----..", ".-------.", "---------", "---------", "-i-i-i-i-", ".IiIiIiI.", "..IiIiI..", "...III..."]},
	14: {"tutorial": "", "colors": 4, "moves": 25, "goals": {"hay": 1, "c0": 40},
		"layout": ["...--...", "..----..", ".------.", "--------", "--------", "-h----h-", "HHhHHhHH", "HKHHHHKH", "KHHKKHHK"]},
	15: {"tutorial": "", "difficulty": "hard", "colors": 4, "moves": 26, "goals": {"grass": 1, "hay": 1},
		"layout": ["---------", "---------", ".GGGGGGG.", "..GGGGG..", "...GGG...", "..GGGGG..", ".GGGGGGG.", "GGGGGGGGG", "KHKHKHKHK"]},
	16: {"tutorial": "", "colors": 4, "moves": 26, "goals": {"ice": 1, "grass": 1},
		"layout": ["---------", "---------", "GGG---GGG", "GGG...GGG", "GGG...GGG", "GGG...GGG", "IGGGGGGGI", "IIGGGGGII", "IIIIIIIII"]},
	17: {"tutorial": "carrot", "colors": 4, "moves": 22, "carrots_spawn": 3, "goals": {"carrot": 1},
		"layout": ["---kk---", "--------", "--------", "--------", "--------", "--------", "--------", "--------", "--------"]},
	18: {"tutorial": "", "colors": 4, "moves": 25, "carrots_spawn": 4, "goals": {"carrot": 1, "hay": 1},
		"layout": ["....-....", "...-k-...", "..--k--..", ".-------.", "---------", "---------", "h-H-h-H-h", "HhHhHhHhH", "-H-H-H-H-"]},
	19: {"tutorial": "", "colors": 4, "moves": 25, "carrots_spawn": 4, "goals": {"carrot": 1, "ice": 1},
		"layout": ["..-k-k-..", "..-----..", "---------", "---------", "---------", "I-------I", "IIiiiiiII", "..IIIII..", "..iiiii.."]},
	20: {"tutorial": "", "bonus": true, "colors": 4, "moves": 16, "goals": {"score": 11000},
		"layout": [".---.---.", "-R-----V-", "----X----", "---------", "-P--W--P-", ".-------.", "..-X-X-..", "...---...", "....-...."]},
}

const HARD_LEVELS := [15, 23, 28, 34, 38, 43, 48, 53, 57]
const SUPER_HARD_LEVELS := [45, 52, 59]

## Калибровка ботом (tests/bot_balance.gd --calibrate): уровень -> ходы / пороги звёзд.
const MOVES_TUNED := {1: 20, 2: 20, 3: 20, 4: 20, 5: 15, 6: 16, 7: 18, 8: 15, 9: 17, 11: 18, 12: 15, 13: 15, 14: 21, 15: 15, 16: 26, 17: 17, 18: 24, 19: 30, 21: 17, 22: 15, 23: 20, 24: 18, 25: 20, 26: 19, 27: 21, 28: 23, 29: 17, 31: 22, 32: 16, 33: 22, 34: 17, 35: 23, 36: 25, 37: 16, 38: 18, 39: 23, 41: 25, 42: 24, 43: 25, 44: 24, 45: 23, 46: 30, 47: 30, 48: 19, 49: 27, 51: 22, 52: 30, 53: 22, 54: 24, 55: 25, 56: 23, 57: 25, 58: 23, 59: 23}
## Ручка сложности генератора (уровень -> k, по умолчанию 0): >0 — больше слоёв/больше цель.
const TWEAK := {21: 1, 22: 3, 23: 8, 24: 4, 25: 8, 26: 3, 27: 8, 28: 8, 29: 2, 31: 2, 32: 1, 34: 8, 37: 4, 38: 8, 39: 4, 41: -1, 42: -2, 45: -2, 46: -1, 47: -1, 49: -3, 52: -1, 55: -1, 56: -2, 57: -7, 58: -1, 59: -8}
## Уровни, для которых взят другой вариант раскладки (смещение seed генератора).
const RESEED := {41: 1}
const MECH_CYCLE := ["grass", "hay", "ice", "carrot", "grass", "hay", "ice", "grass", "hay", "carrot", "ice"]
const STARS_TUNED := {1: [12000, 27000, 40500], 2: [12500, 29000, 43500], 3: [11500, 26500, 40000], 4: [12000, 27000, 40500], 5: [13000, 30000, 45000], 6: [12000, 27500, 41000], 7: [10000, 23500, 35000], 8: [19500, 45000, 67500], 9: [14500, 33500, 50500], 10: [24000, 54500, 81500], 11: [22500, 52000, 77500], 12: [15000, 34000, 50500], 13: [14000, 32000, 48000], 14: [20500, 46500, 69500], 15: [20000, 45500, 68000], 16: [19000, 43500, 65500], 17: [19500, 45000, 67500], 18: [14000, 32500, 49000], 19: [25500, 58000, 87000], 20: [15000, 34500, 51500], 21: [12500, 29000, 43000], 22: [17500, 39500, 59500], 23: [18000, 41000, 61000], 24: [19000, 43000, 64500], 25: [29500, 67500, 101000], 26: [21000, 48000, 72000], 27: [19500, 44000, 66000], 28: [22500, 51500, 77000], 29: [11000, 25500, 38500], 30: [11000, 25500, 38500], 31: [13500, 31000, 46000], 32: [17000, 39500, 59000], 33: [28500, 64500, 97000], 34: [20500, 46500, 70000], 35: [12500, 29000, 43000], 36: [15500, 35500, 53000], 37: [19000, 43500, 65000], 38: [31500, 72000, 108000], 39: [30500, 69500, 104500], 40: [24500, 56000, 84500], 41: [9000, 20500, 30500], 42: [8500, 19500, 29000], 43: [14500, 33000, 49500], 44: [11000, 25500, 38500], 45: [8500, 19000, 29000], 46: [14500, 32500, 49000], 47: [12000, 27500, 41000], 48: [9000, 21000, 31500], 49: [8500, 19500, 29000], 50: [7500, 16500, 25000], 51: [9500, 21500, 32500], 52: [21000, 48000, 71500], 53: [12500, 28500, 42500], 54: [12500, 28500, 43000], 55: [8500, 19000, 29000], 56: [12500, 28000, 42000], 57: [9000, 21000, 31000], 58: [10000, 23000, 34500], 59: [9500, 22000, 33000], 60: [12500, 28000, 42000]}
## Бонус-уровни: цель по очкам (≈55% медианы очков бота за отведённые ходы).
const SCORE_GOAL_TUNED := {10: 46500, 20: 30500, 30: 20500, 40: 55500, 50: 14000, 60: 23000}

static var _cache: Dictionary = {}


static func count() -> int:
	return LEVEL_COUNT


static func zone_of(n: int) -> int:
	return (n - 1) / ZONE_SIZE


static func is_bonus(n: int) -> bool:
	return n % 10 == 0


static func difficulty_of(n: int) -> String:
	if SUPER_HARD_LEVELS.has(n):
		return "super_hard"
	if HARD_LEVELS.has(n):
		return "hard"
	return "normal"


static func get_level(n: int) -> Dictionary:
	n = clampi(n, 1, LEVEL_COUNT)
	if not _cache.has(n):
		_cache[n] = _make(n)
	return (_cache[n] as Dictionary).duplicate(true)


static func _make(n: int) -> Dictionary:
	var d: Dictionary
	if HAND.has(n):
		d = (HAND[n] as Dictionary).duplicate(true)
	else:
		d = _generate(n)
	var layout := PackedStringArray(d["layout"])
	d["layout"] = layout
	d["id"] = n
	d["rows"] = layout.size()
	d["cols"] = layout[0].length()
	d["colors"] = int(d.get("colors", 4))
	d["carrots_spawn"] = int(d.get("carrots_spawn", 0))
	d["difficulty"] = difficulty_of(n)
	d["tutorial"] = String(d.get("tutorial", ""))
	d["bonus"] = is_bonus(n)
	# цели, которые считаются по полю, выставляем точно
	var goals: Dictionary = d["goals"]
	var cnt := _count_layout(layout)
	for key in ["hay", "ice", "grass"]:
		if goals.has(key):
			goals[key] = cnt[key]
	if goals.has("carrot"):
		goals["carrot"] = cnt["carrot"] + int(d["carrots_spawn"])
	for key in goals.keys():
		if int(goals[key]) <= 0:
			goals.erase(key)
	if goals.has("score") and SCORE_GOAL_TUNED.has(n):
		goals["score"] = SCORE_GOAL_TUNED[n]
	if MOVES_TUNED.has(n):
		d["moves"] = MOVES_TUNED[n]
	if STARS_TUNED.has(n):
		d["stars"] = (STARS_TUNED[n] as Array).duplicate()
	elif not d.has("stars"):
		d["stars"] = _default_stars(d)
	return d


static func _count_layout(layout: PackedStringArray) -> Dictionary:
	var out := {"hay": 0, "ice": 0, "grass": 0, "carrot": 0, "cells": 0}
	for line in layout:
		for ch in line:
			if ch == ".":
				continue
			out["cells"] += 1
			match ch:
				"h", "H", "K":
					out["hay"] += 1
				"i", "I":
					out["ice"] += 1
				"g", "G":
					out["grass"] += 1
				"k":
					out["carrot"] += 1
	return out


static func _default_stars(d: Dictionary) -> Array:
	var m: int = int(d["moves"])
	var base := m * 450
	if d.get("bonus", false):
		base = int((d["goals"] as Dictionary).get("score", 8000))
	return [int(base * 0.4), int(base * 0.9), int(base * 1.4)]


# =====================================================================
# Генератор уровней 21+
# =====================================================================

static func _generate(n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000003 * n + 7777 + 31 * int(RESEED.get(n, 0))
	var diff := difficulty_of(n)
	var k: int = int(TWEAK.get(n, 0))
	var shape_name: String = GEN_SHAPES[rng.randi_range(0, GEN_SHAPES.size() - 1)]
	var grid: Array = []  # [r] -> Array of chars
	for line in SHAPES[shape_name]:
		var row: Array = []
		for ch in String(line):
			row.append(ch)
		grid.append(row)
	var colors := 4 if n <= 40 else 5
	var d := {"colors": colors, "tutorial": ""}
	if is_bonus(n):
		_place_bonus_specials(grid, rng, 6 + n / 20)
		d["goals"] = {"score": 9000 + n * 60}
		d["moves"] = 16
		d["layout"] = _grid_to_layout(grid)
		return d
	# основная механика — по циклу, вторая — случайно (все броски rng делаются всегда,
	# чтобы ручка сложности TWEAK не меняла раскладку)
	var primary: String = MECH_CYCLE[(n - 21) % MECH_CYCLE.size()]
	var second_roll := rng.randf()
	var second_pick := rng.randi_range(0, 2)
	var color_roll := rng.randf()
	var color_k := rng.randi_range(0, colors - 1)
	var color_amt := rng.randi_range(0, 4)
	var mech: Array = [primary]
	var two_chance := 0.4 + (0.25 if diff != "normal" else 0.0) + (n - 20) * 0.005
	var others: Array = ["grass", "hay", "ice", "color"]
	others.erase(primary)
	if second_roll < two_chance:
		mech.append(others[second_pick])
	var goals := {}
	var spawn := 0
	var strength := clampf((n - 20) / 40.0, 0.0, 1.0) + 0.25 * k
	# сильная ручка меняет и площадь блокеров: k>4 — больше рядов, k<-4 — меньше
	var extent := 0
	if k > 4:
		extent = k - 4
	elif k < -4:
		extent = k + 4
	for m in mech:
		match m:
			"hay":
				_place_hay(grid, rng, strength, diff, extent)
				goals["hay"] = 1
			"grass":
				_place_grass(grid, rng, strength, diff, extent)
				goals["grass"] = 1
			"ice":
				_place_ice(grid, rng, strength, diff, extent)
				goals["ice"] = 1
			"carrot":
				spawn = _place_carrots(grid, rng, strength)
				goals["carrot"] = 1
	if mech.size() == 1 or mech.has("color") or color_roll < 0.25:
		var amt := (30 + color_amt * 4 + int(clampf(strength, 0.0, 1.5) * 12)) * (1.0 + 0.2 * k)
		goals["c%d" % color_k] = clampi(int(amt), 12, MAX_COLOR_GOAL)
	d["goals"] = goals
	d["carrots_spawn"] = spawn
	d["layout"] = _grid_to_layout(grid)
	d["moves"] = 26
	return d


static func _grid_to_layout(grid: Array) -> Array:
	var out: Array = []
	for row in grid:
		out.append("".join(PackedStringArray(row)))
	return out


static func _is_cell(grid: Array, c: int, r: int) -> bool:
	if r < 0 or r >= grid.size():
		return false
	var row: Array = grid[r]
	if c < 0 or c >= row.size():
		return false
	return row[c] != "."


static func _set_sym(grid: Array, c: int, r: int, ch: String) -> void:
	var cols: int = (grid[0] as Array).size()
	for x in [c, cols - 1 - c]:
		if _is_cell(grid, x, r) and grid[r][x] == "-":
			grid[r][x] = ch


static func _place_hay(grid: Array, rng: RandomNumberGenerator, strength: float, diff: String, extent: int = 0) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var hp_roll := rng.randf() * (0.6 + strength) + 0.2 + (0.3 if diff != "normal" else 0.0)
	var ch := "h"
	if hp_roll > 0.95:
		ch = "K"
	elif hp_roll > 0.5:
		ch = "H"
	var pattern := rng.randi_range(0, 3)
	match pattern:
		0:  # пол: нижняя клетка каждой колонки (+ иногда вторая)
			var depth := maxi(1, 1 + (1 if rng.randf() < 0.5 else 0) + extent)
			for c in (cols + 1) / 2:
				var placed := 0
				for r in range(rows - 1, -1, -1):
					if placed >= depth:
						break
					if _is_cell(grid, c, r):
						_set_sym(grid, c, r, ch)
						placed += 1
		1:  # шахматка в двух нижних рядах
			for r in range(rows - clampi(2 + extent, 1, 4), rows):
				for c in (cols + 1) / 2:
					if (c + r) % 2 == 0:
						_set_sym(grid, c, r, ch)
		2:  # столбики
			for c in range(0, (cols + 1) / 2, 2):
				for r in range(rows - clampi(3 + extent, 1, 5), rows):
					_set_sym(grid, c, r, ch)
		3:  # угловые блоки + нижний ряд по центру
			for r in range(rows - clampi(2 + extent, 1, 4), rows):
				for c in 2:
					_set_sym(grid, c, r, ch)
			for c in range(2, (cols + 1) / 2):
				_set_sym(grid, c, rows - 1, ch)


static func _place_grass(grid: Array, rng: RandomNumberGenerator, strength: float, diff: String, extent: int = 0) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var double_chance := 0.35 + strength * 0.5 + (0.2 if diff != "normal" else 0.0)
	var pattern := rng.randi_range(0, 4)
	if extent >= 2:
		pattern = 4
	elif extent == 1 and pattern != 4:
		pattern = 0 if pattern == 2 or pattern == 3 else pattern
	for r in rows:
		for c in (cols + 1) / 2:
			var put := false
			match pattern:
				0:
					put = r >= rows / 2
				1:
					put = c >= 1 and r >= 2 and r <= rows - 2
				2:
					put = r % 2 == 1
				3:
					put = c == 0 or r == rows - 1 or r == 0
				4:
					put = true
			if put:
				var ch := "G" if rng.randf() < double_chance else "g"
				_set_sym(grid, c, r, ch)


static func _place_ice(grid: Array, rng: RandomNumberGenerator, strength: float, diff: String, extent: int = 0) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var double_chance := 0.3 + strength * 0.5 + (0.2 if diff != "normal" else 0.0)
	var pattern := rng.randi_range(0, 2)
	for r in range(rows - clampi(3 + extent, 1, 5), rows):
		for c in (cols + 1) / 2:
			var put := false
			match pattern:
				0:
					put = r >= rows - clampi(2 + extent, 1, 5)
				1:
					put = (c + r) % 2 == 0
				2:
					put = c >= 1
			if put:
				_set_sym(grid, c, r, "I" if rng.randf() < double_chance else "i")


static func _place_carrots(grid: Array, rng: RandomNumberGenerator, strength: float) -> int:
	var cols: int = (grid[0] as Array).size()
	var placed := 0
	var c := rng.randi_range(1, cols / 2 - 1)
	for r in 3:
		if _is_cell(grid, c, r) and grid[r][c] == "-":
			_set_sym(grid, c, r, "k")
			placed = 2 if c != cols - 1 - c else 1
			break
	if placed == 0:
		for r in 3:
			for x in cols:
				if placed == 0 and _is_cell(grid, x, r) and grid[r][x] == "-":
					grid[r][x] = "k"
					placed = 1
	return maxi(1, 1 + int(strength * 2.0) + rng.randi_range(0, 1))


static func _place_bonus_specials(grid: Array, rng: RandomNumberGenerator, n: int) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var kinds := ["R", "V", "X", "P", "R", "V", "X", "P", "W"]
	var placed := 0
	var tries := 0
	while placed < n and tries < 200:
		tries += 1
		var c := rng.randi_range(0, cols - 1)
		var r := rng.randi_range(1, rows - 2)
		if _is_cell(grid, c, r) and grid[r][c] == "-":
			grid[r][c] = kinds[rng.randi_range(0, kinds.size() - 1)]
			placed += 1
