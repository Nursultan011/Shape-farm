extends SceneTree
## Проверка всех уровней:
##   godot --headless --path godot --script tests/test_levels.gd

const ALLOWED := ".-gGhHKiIkRVXPW012345"
const GOAL_KEYS := ["c0", "c1", "c2", "c3", "c4", "c5", "hay", "ice", "grass", "carrot", "score"]
const DIFFS := ["normal", "hard", "super_hard"]
const TUTORIALS := ["", "swap", "rocket", "bomb", "propeller", "rainbow", "hay", "ice", "grass", "carrot", "booster"]

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("  FAIL ", msg)


func _init() -> void:
	print("Levels tests")
	check(Levels.count() >= 60, "count >= 60 (%d)" % Levels.count())
	check(Levels.zone_of(1) == 0 and Levels.zone_of(10) == 0 and Levels.zone_of(11) == 1 and Levels.zone_of(60) == 5, "zone_of")
	var seen_tutorials := {}
	var hard_count := 0
	var super_count := 0
	for n in range(1, Levels.count() + 1):
		var lv := Levels.get_level(n)
		_check_level(n, lv)
		seen_tutorials[lv["tutorial"]] = n
		if lv["difficulty"] == "hard":
			hard_count += 1
		if lv["difficulty"] == "super_hard":
			super_count += 1
			check(n >= 40, "L%d: super_hard not before 40" % n)
		# детерминированность генератора
		var again := Levels.get_level(n)
		check(str(again) == str(lv), "L%d: get_level deterministic" % n)
	for t in ["rocket", "bomb", "rainbow", "propeller", "hay", "grass", "ice", "carrot"]:
		check(seen_tutorials.has(t), "tutorial '%s' exists" % t)
	check(hard_count >= 4, "has hard levels (%d)" % hard_count)
	check(super_count >= 1, "has super_hard levels (%d)" % super_count)
	# обучение: первые 3 уровня — 4 цвета, механика приходит по очереди
	for n in [1, 2, 3, 4]:
		check(int(Levels.get_level(n)["colors"]) == 4, "L%d: 4 colors" % n)
	check(Levels.get_level(1)["tutorial"] == "rocket", "L1 rocket tutorial")
	check(Levels.get_level(2)["tutorial"] == "bomb", "L2 bomb tutorial")
	check(Levels.get_level(3)["tutorial"] == "rainbow", "L3 rainbow tutorial")
	check(Levels.get_level(4)["tutorial"] == "propeller", "L4 propeller tutorial")
	_check_tutorial_move(1, Vector2i(4, 5), Vector2i(4, 6), MatchLogic.Special.ROCKET_H)
	_check_tutorial_move(2, Vector2i(4, 5), Vector2i(4, 6), MatchLogic.Special.BOMB)
	_check_tutorial_move(3, Vector2i(4, 5), Vector2i(4, 6), MatchLogic.Special.RAINBOW)
	_check_tutorial_move(4, Vector2i(5, 7), Vector2i(4, 7), MatchLogic.Special.PROPELLER)
	print("%d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("PASS")
	else:
		print("FAIL")
	quit(0 if failures == 0 else 1)


func _check_level(n: int, lv: Dictionary) -> void:
	var tag := "L%d" % n
	check(int(lv.get("id", -1)) == n, tag + ": id")
	var cols: int = lv.get("cols", 0)
	var rows: int = lv.get("rows", 0)
	check(cols >= 5 and cols <= 9 and rows >= 5 and rows <= 9, tag + ": dims %dx%d" % [cols, rows])
	var layout: PackedStringArray = lv.get("layout", PackedStringArray())
	check(layout.size() == rows, tag + ": layout rows")
	var cnt := {"hay": 0, "ice": 0, "grass": 0, "carrot": 0, "cells": 0}
	for r in layout.size():
		var line := layout[r]
		check(line.length() == cols, tag + ": row %d length" % r)
		for ch in line:
			check(ALLOWED.contains(ch), tag + ": bad char '%s'" % ch)
			if ch != ".":
				cnt["cells"] += 1
			match ch:
				"h", "H", "K":
					cnt["hay"] += 1
				"i", "I":
					cnt["ice"] += 1
				"g", "G":
					cnt["grass"] += 1
				"k":
					cnt["carrot"] += 1
					check(r < rows - 1, tag + ": carrot not on bottom row")
	check(cnt["cells"] >= 30, tag + ": enough cells (%d)" % cnt["cells"])
	var colors_n: int = lv.get("colors", 0)
	check(colors_n >= 3 and colors_n <= 6, tag + ": colors %d" % colors_n)
	if n <= 40:
		check(colors_n == 4, tag + ": 4 colors up to 40")
	check(int(lv.get("moves", 0)) >= Levels.MIN_MOVES and int(lv.get("moves", 0)) <= Levels.MAX_MOVES, tag + ": moves 15..30 (%d)" % int(lv.get("moves", 0)))
	var goals: Dictionary = lv.get("goals", {})
	check(goals.size() >= 1 and goals.size() <= 3, tag + ": 1..3 goals")
	for k in goals:
		check(GOAL_KEYS.has(k), tag + ": goal key " + str(k))
		check(int(goals[k]) > 0, tag + ": goal %s > 0" % k)
		if String(k).begins_with("c"):
			check(int(String(k).substr(1)) < colors_n, tag + ": color goal in use " + str(k))
			check(int(goals[k]) <= Levels.MAX_COLOR_GOAL, tag + ": color goal <= 80")
	if goals.has("hay"):
		check(goals["hay"] == cnt["hay"], tag + ": hay goal == hay count")
	if goals.has("ice"):
		check(goals["ice"] == cnt["ice"], tag + ": ice goal == ice count")
	if goals.has("grass"):
		check(goals["grass"] == cnt["grass"], tag + ": grass goal == grass cells")
	if goals.has("carrot"):
		check(int(goals["carrot"]) <= cnt["carrot"] + int(lv.get("carrots_spawn", 0)), tag + ": carrot goal <= initial + spawn")
	else:
		check(cnt["carrot"] == 0 and int(lv.get("carrots_spawn", 0)) == 0, tag + ": carrots only with carrot goal")
	check(DIFFS.has(lv.get("difficulty", "")), tag + ": difficulty")
	check(TUTORIALS.has(lv.get("tutorial", "?")), tag + ": tutorial")
	var stars: Array = lv.get("stars", [])
	check(stars.size() == 3 and int(stars[0]) > 0 and int(stars[0]) < int(stars[1]) and int(stars[1]) < int(stars[2]), tag + ": stars ascending " + str(stars))
	if n % 10 == 0:
		check(bool(lv.get("bonus", false)) and goals.has("score") and goals.size() == 1, tag + ": bonus level with score goal")
		check(lv["difficulty"] == "normal", tag + ": bonus is normal")
	else:
		check(not bool(lv.get("bonus", false)) and not goals.has("score"), tag + ": not bonus")
	# поле строится: без стартовых матчей, с ходом, цели совпадают с полем
	for s in [1, 2, 3]:
		var L := MatchLogic.new(lv, s)
		check(L._find_groups().is_empty(), tag + ": no initial matches (seed %d)" % s)
		check(L.has_moves(), tag + ": has a move (seed %d)" % s)
		check(L.check_invariants().is_empty(), tag + ": invariants " + str(L.check_invariants()))
		var hay := 0
		var ice := 0
		var gr := 0
		for c in L.cols:
			for r in L.rows:
				if L.blocker[c][r] == MatchLogic.Blocker.HAY:
					hay += 1
				if L.blocker[c][r] == MatchLogic.Blocker.ICE:
					ice += 1
				if L.grass[c][r] > 0:
					gr += 1
		if goals.has("hay"):
			check(hay == goals["hay"], tag + ": logic hay count")
		if goals.has("ice"):
			check(ice == goals["ice"], tag + ": logic ice count")
		if goals.has("grass"):
			check(gr == goals["grass"], tag + ": logic grass count")


func _check_tutorial_move(n: int, a: Vector2i, b: Vector2i, expect: int) -> void:
	for s in [1, 7, 42]:
		var L := MatchLogic.new(Levels.get_level(n), s)
		var res := L.try_swap(a, b)
		check(res["ok"], "L%d tutorial move ok" % n)
		if not res["ok"]:
			continue
		var clear: Dictionary = res["steps"][1]
		var made := false
		for cr in clear["created"]:
			if cr["special"] == expect and cr["cell"] == b:
				made = true
		check(made, "L%d tutorial move creates special %d at %s (seed %d): %s" % [n, expect, b, s, str(clear["created"])])
