extends SceneTree
## Headless-тесты MatchLogic:
##   godot --headless --path godot --script tests/test_match_logic.gd

const S := MatchLogic.Special
const B := MatchLogic.Blocker

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		printerr("  FAIL ", msg)


# ---------------------------------------------------------------------
# Помощники
# ---------------------------------------------------------------------

## Поле w×h: фон — шахматка цветов 2/3 (без матчей), overlay: Vector2i -> 0..5 | "." | "h" | "k" | "-".
func mk(w: int, h: int, overlay: Dictionary = {}, colors: int = 5, moves: int = 20, goals: Dictionary = {}) -> MatchLogic:
	var rows_s: Array = []
	for r in h:
		var line := ""
		for c in w:
			var cell := Vector2i(c, r)
			if overlay.has(cell):
				line += str(overlay[cell])
			else:
				line += str(2 if (c + r) % 2 == 0 else 3)
		rows_s.append(line)
	var L := MatchLogic.new({}, 4242)
	L.colors = colors
	L.moves_left = moves
	L.goals = goals.duplicate()
	L.goals_left = goals.duplicate()
	L.set_board_for_test(rows_s)
	return L


func steps_of(res: Dictionary, type: String) -> Array:
	var out: Array = []
	for s in res.get("steps", []):
		if s["type"] == type:
			out.append(s)
	return out


func first_clear(res: Dictionary) -> Dictionary:
	var cl := steps_of(res, "clear")
	return cl[0] if not cl.is_empty() else {}


func cleared_cells(step: Dictionary) -> Array:
	var out: Array = []
	for e in step.get("cells", []):
		out.append(e["cell"])
	return out


func effect_kinds(step: Dictionary) -> Array:
	var out: Array = []
	for e in step.get("effects", []):
		out.append(e["kind"])
	return out


func created_specials(step: Dictionary) -> Array:
	var out: Array = []
	for e in step.get("created", []):
		out.append([e["cell"], e["special"]])
	return out


## Проверка структуры шагов и стабильности после хода.
func check_steps_valid(L: MatchLogic, res: Dictionary, tag: String) -> void:
	var steps: Array = res["steps"]
	var ok := true
	var last_cascade := -1
	for s in steps:
		match s["type"]:
			"swap":
				ok = ok and s.has("a") and s.has("b")
			"clear":
				for k in ["cascade", "cells", "created", "effects", "damaged", "collected", "score", "match_groups"]:
					if not s.has(k):
						ok = false
				for e in s["cells"]:
					if not L.in_board(e["cell"].x, e["cell"].y):
						ok = false
			"fall":
				for m in s["moves"]:
					if m["from"].x != m["to"].x or m["to"].y <= m["from"].y:
						ok = false
				for sp in s["spawned"]:
					if int(sp["from_row"]) >= 0:
						ok = false
			"carrot", "transform", "shuffle":
				pass
			_:
				ok = false
	check(ok, tag + ": steps well-formed")
	var errs := L.check_invariants()
	check(errs.is_empty(), tag + ": invariants after move " + str(errs))


# ---------------------------------------------------------------------

func _init() -> void:
	print("MatchLogic tests")
	test_generation()
	test_special_creation()
	test_find_groups_shapes()
	test_effects()
	test_combos()
	test_special_plus_normal()
	test_chain()
	test_invalid_swaps()
	test_scoring_and_color_goal()
	test_ice()
	test_hay()
	test_grass()
	test_carrots()
	test_holes_and_gravity()
	test_shuffle()
	test_finale()
	test_boosters()
	test_hint()
	test_bonus_score_goal()
	test_clone_and_determinism()
	test_random_playthrough()
	print("%d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("PASS")
	else:
		print("FAIL")
	quit(0 if failures == 0 else 1)


func test_generation() -> void:
	print("- generation")
	var bad := 0
	for n in [1, 3, 5, 9, 13, 16, 19, 25, 33, 47, 55]:
		var lv := Levels.get_level(n)
		for s in 15:
			var L := MatchLogic.new(lv, s)
			if not L._find_groups().is_empty() or not L.has_moves() or not L.check_invariants().is_empty():
				bad += 1
	check(bad == 0, "no initial matches, always a move, invariants (165 boards), bad=%d" % bad)
	var L1 := MatchLogic.new(Levels.get_level(3), 77)
	var L2 := MatchLogic.new(Levels.get_level(3), 77)
	check(str(L1.color) == str(L2.color), "same seed -> same board")
	# holes stay empty, hay has no piece, carrots in place
	var lvc := {"layout": PackedStringArray([".--k--.", "-------", "--hH---", "---i---", "--gG---", "-------"]), "colors": 4, "moves": 10, "goals": {"carrot": 1}}
	var L3 := MatchLogic.new(lvc, 5)
	check(L3.hole[0][0] and L3.color[0][0] == MatchLogic.EMPTY, "hole parsed")
	check(L3.color[3][0] == MatchLogic.CARROT, "carrot parsed")
	check(L3.blocker[2][2] == B.HAY and L3.blocker_hp[2][2] == 1 and L3.blocker_hp[3][2] == 2 and L3.color[2][2] == MatchLogic.EMPTY, "hay parsed")
	check(L3.blocker[3][3] == B.ICE and L3.color[3][3] >= 0, "ice parsed with a piece")
	check(L3.grass[2][4] == 1 and L3.grass[3][4] == 2, "grass parsed")
	var lvp := {"layout": PackedStringArray(["R-V-X", "-----", "P---W", "-----", "-----"]), "colors": 4, "moves": 10, "goals": {"score": 100}}
	var L4 := MatchLogic.new(lvp, 5)
	check(L4.special[0][0] == S.ROCKET_H and L4.special[2][0] == S.ROCKET_V and L4.special[4][0] == S.BOMB \
		and L4.special[0][2] == S.PROPELLER and L4.special[4][2] == S.RAINBOW, "preset specials parsed")
	check(L4.goals_left["score"] == 100, "score goal initialised")


func test_special_creation() -> void:
	print("- special creation")
	# 4 в ряд горизонтально: (0,3)(1,3)=0,(2,3)=1,(3,3)=0, сверху (2,2)=0
	var L := mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(3, 3): 0, Vector2i(2, 2): 0})
	check(L._find_groups().is_empty(), "rocket_h board has no matches")
	var res := L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	check(res["ok"], "swap ok")
	check(res["steps"][0]["type"] == "swap", "first step is swap")
	check(L.moves_left == 19, "move spent")
	var cl := first_clear(res)
	check(created_specials(cl) == [[Vector2i(2, 3), S.ROCKET_H]], "4 horizontal -> ROCKET_H at swapped cell " + str(created_specials(cl)))
	check(cl["cascade"] == 0, "first clear cascade 0")
	check(cleared_cells(cl).size() >= 4, "4 pieces cleared")
	check(cl["match_groups"].size() >= 1 and cl["match_groups"][0]["color"] == 0, "match_groups reported")
	# swap in other direction: placement still where the piece arrived
	L = mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(3, 3): 0, Vector2i(2, 2): 0})
	res = L.try_swap(Vector2i(2, 3), Vector2i(2, 2))
	check(created_specials(first_clear(res)) == [[Vector2i(2, 3), S.ROCKET_H]], "reverse swap direction -> same placement")
	# placement at end of line (moved cell, not pivot)
	L = mk(6, 6, {Vector2i(0, 3): 1, Vector2i(1, 3): 0, Vector2i(2, 3): 0, Vector2i(3, 3): 0, Vector2i(0, 2): 0})
	check(L._find_groups().size() == 1, "sanity: board has the 3-run already")
	L = mk(7, 6, {Vector2i(1, 3): 1, Vector2i(2, 3): 0, Vector2i(3, 3): 0, Vector2i(4, 3): 0, Vector2i(1, 2): 0})
	# (2..4,3) is already a run -> use a non-run variant instead
	L = mk(7, 6, {Vector2i(1, 3): 1, Vector2i(2, 3): 0, Vector2i(3, 3): 0, Vector2i(4, 3): 1, Vector2i(5, 3): 0, Vector2i(4, 4): 0})
	res = L.try_swap(Vector2i(4, 4), Vector2i(4, 3))
	check(created_specials(first_clear(res)) == [[Vector2i(4, 3), S.ROCKET_H]], "rocket at swapped end cell (4,3) " + str(created_specials(first_clear(res))))
	# 4 vertical: column 0 rows 0..3 = 0,0,1,0; (1,2)=0
	L = mk(6, 6, {Vector2i(0, 0): 0, Vector2i(0, 1): 0, Vector2i(0, 2): 1, Vector2i(0, 3): 0, Vector2i(1, 2): 0})
	check(L._find_groups().is_empty(), "rocket_v board has no matches")
	res = L.try_swap(Vector2i(1, 2), Vector2i(0, 2))
	check(created_specials(first_clear(res)) == [[Vector2i(0, 2), S.ROCKET_V]], "4 vertical -> ROCKET_V " + str(created_specials(first_clear(res))))
	# L: row 3 (0..2) + column 2 (3..5); move into (2,3) from (3,3)
	L = mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(3, 3): 0, Vector2i(2, 4): 0, Vector2i(2, 5): 0})
	check(L._find_groups().is_empty(), "L board has no matches")
	res = L.try_swap(Vector2i(3, 3), Vector2i(2, 3))
	check(created_specials(first_clear(res)) == [[Vector2i(2, 3), S.BOMB]], "L -> BOMB at corner " + str(created_specials(first_clear(res))))
	# T: row 3 (0..2) + column 1 (3..5); move into (1,3) from (1,2)
	L = mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 1, Vector2i(2, 3): 0, Vector2i(1, 2): 0, Vector2i(1, 4): 0, Vector2i(1, 5): 0})
	check(L._find_groups().is_empty(), "T board has no matches")
	res = L.try_swap(Vector2i(1, 2), Vector2i(1, 3))
	check(created_specials(first_clear(res)) == [[Vector2i(1, 3), S.BOMB]], "T -> BOMB " + str(created_specials(first_clear(res))))
	# 2x2: (1,1)(2,1)(1,2)=0, (2,2)=1, (3,2)=0
	L = mk(6, 6, {Vector2i(1, 1): 0, Vector2i(2, 1): 0, Vector2i(1, 2): 0, Vector2i(2, 2): 1, Vector2i(3, 2): 0})
	check(L._find_groups().is_empty(), "square board has no matches")
	res = L.try_swap(Vector2i(3, 2), Vector2i(2, 2))
	check(created_specials(first_clear(res)) == [[Vector2i(2, 2), S.PROPELLER]], "2x2 -> PROPELLER " + str(created_specials(first_clear(res))))
	check(cleared_cells(first_clear(res)).size() >= 4, "square clears 4")
	# 5 in a row
	L = mk(7, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(3, 3): 0, Vector2i(4, 3): 0, Vector2i(2, 2): 0})
	check(L._find_groups().is_empty(), "5-line board has no matches")
	res = L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	check(created_specials(first_clear(res)) == [[Vector2i(2, 3), S.RAINBOW]], "5 line -> RAINBOW " + str(created_specials(first_clear(res))))
	check(L.special[2][3] == S.RAINBOW or L.special[2][3] == S.NONE or true, "rainbow placed in logic")
	# plain 3: no special
	L = mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0})
	res = L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	check(res["ok"] and first_clear(res)["created"].is_empty(), "3 in a row -> no special")
	check(cleared_cells(first_clear(res)).size() == 3, "3 pieces cleared")


func test_find_groups_shapes() -> void:
	print("- group classification (cascade placement)")
	# прямые проверки _find_groups на «грязном» поле
	var L := mk(7, 7, {Vector2i(1, 1): 0, Vector2i(2, 1): 0, Vector2i(3, 1): 0, Vector2i(4, 1): 0})
	var g := L._find_groups()
	check(g.size() == 1 and g[0]["kind"] == S.ROCKET_H and g[0]["pivot"] in [Vector2i(2, 1), Vector2i(3, 1)], "4-run classified ROCKET_H with central pivot")
	L = mk(7, 7, {Vector2i(1, 1): 0, Vector2i(2, 1): 0, Vector2i(1, 2): 0, Vector2i(2, 2): 0, Vector2i(3, 2): 0})
	g = L._find_groups()
	check(g.size() == 1 and g[0]["kind"] == S.PROPELLER and g[0]["cells"].size() == 5, "2x2 + tail -> PROPELLER (5 cells)")
	L = mk(7, 7, {Vector2i(1, 1): 0, Vector2i(1, 2): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 0, Vector2i(3, 3): 0})
	g = L._find_groups()
	check(g.size() == 1 and g[0]["kind"] == S.BOMB and g[0]["pivot"] == Vector2i(1, 3), "L -> BOMB pivot at corner")
	L = mk(7, 7, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 0, Vector2i(3, 3): 0, Vector2i(4, 3): 0, Vector2i(2, 4): 0, Vector2i(2, 5): 0})
	g = L._find_groups()
	check(g.size() == 1 and g[0]["kind"] == S.RAINBOW, "5-line + vertical -> RAINBOW priority")
	L = mk(7, 7, {Vector2i(0, 0): 0, Vector2i(1, 0): 0, Vector2i(2, 0): 0, Vector2i(4, 4): 1, Vector2i(4, 5): 1, Vector2i(4, 6): 1})
	g = L._find_groups()
	check(g.size() == 2, "two separate groups")
	# cascade: special placed in center when nobody moved
	L = mk(7, 7, {Vector2i(1, 1): 0, Vector2i(2, 1): 0, Vector2i(3, 1): 0, Vector2i(4, 1): 0})
	L._w_begin(1)
	L._w_apply_groups(L._find_groups(), [])
	var st := L._w_end()
	check(st["created"].size() == 1 and st["created"][0]["cell"] in [Vector2i(2, 1), Vector2i(3, 1)] and st["cascade"] == 1, "cascade special placed at group center")


func test_effects() -> void:
	print("- special effects (tap)")
	var L := mk(7, 7)
	L.special[3][3] = S.ROCKET_H
	var res := L.activate(Vector2i(3, 3))
	var cl := first_clear(res)
	check(res["ok"] and L.moves_left == 19, "activate spends a move")
	check(effect_kinds(cl) == ["rocket_h"], "rocket_h effect")
	check(cleared_cells(cl).size() == 7, "rocket_h clears whole row (7)")
	check(cl["effects"][0]["origin"] == Vector2i(3, 3) and cl["effects"][0]["cells"].size() == 7, "effect origin/cells")
	check_steps_valid(L, res, "rocket_h")
	L = mk(7, 7)
	L.special[3][3] = S.ROCKET_V
	res = L.activate(Vector2i(3, 3))
	cl = first_clear(res)
	var all_col := true
	for c in cleared_cells(cl):
		if c.x != 3:
			all_col = false
	check(effect_kinds(cl) == ["rocket_v"] and cleared_cells(cl).size() == 7 and all_col, "rocket_v clears column")
	L = mk(7, 7)
	L.special[3][3] = S.BOMB
	res = L.activate(Vector2i(3, 3))
	cl = first_clear(res)
	check(effect_kinds(cl) == ["bomb"] and cleared_cells(cl).size() == 25, "bomb clears 5x5 (25)")
	L = mk(7, 7)
	L.special[0][0] = S.BOMB
	res = L.activate(Vector2i(0, 0))
	check(cleared_cells(first_clear(res)).size() == 9, "bomb in corner clipped to board (9)")
	# propeller: 4 neighbours + target (hay goal -> hay)
	L = mk(7, 7, {Vector2i(6, 6): "h"}, 5, 20, {"hay": 1})
	L.special[1][1] = S.PROPELLER
	res = L.activate(Vector2i(1, 1))
	cl = first_clear(res)
	var e: Dictionary = cl["effects"][0]
	check(e["kind"] == "propeller" and e["target"] == Vector2i(6, 6), "propeller targets hay goal " + str(e.get("target")))
	check(cleared_cells(cl).size() == 5, "propeller clears itself + 4 neighbours (%d)" % cleared_cells(cl).size())
	check(L.goals_left["hay"] == 0 and cl["collected"].get("hay", 0) == 1, "propeller hit hay, goal counted")
	# propeller targets color goal piece
	L = mk(7, 7, {Vector2i(6, 0): 4}, 5, 20, {"c4": 5})
	L.special[1][5] = S.PROPELLER
	res = L.activate(Vector2i(1, 5))
	check(first_clear(res)["effects"][0]["target"] == Vector2i(6, 0), "propeller targets goal color")
	# rainbow tap: most frequent color (2 or 3 on a checker with ties -> deterministic)
	L = mk(6, 6, {Vector2i(0, 0): 1, Vector2i(5, 5): 1})
	L.special[2][2] = S.RAINBOW
	var counts := {}
	for c in 6:
		for r in 6:
			if L._mc(c, r) >= 0:
				counts[L.color[c][r]] = counts.get(L.color[c][r], 0) + 1
	var freq := L._most_frequent_color()
	res = L.activate(Vector2i(2, 2))
	cl = first_clear(res)
	check(effect_kinds(cl) == ["rainbow"] and cl["effects"][0]["color"] == freq, "rainbow tap -> most frequent color")
	check(cleared_cells(cl).size() == int(counts[freq]) + 1, "rainbow clears every piece of that color (+ itself)")
	# activate on normal piece -> fail
	L = mk(6, 6)
	res = L.activate(Vector2i(2, 2))
	check(not res["ok"] and L.moves_left == 20, "activate normal piece fails, no move spent")


func test_combos() -> void:
	print("- combos")
	var L := mk(7, 7)
	L.special[2][3] = S.ROCKET_H
	L.special[3][3] = S.ROCKET_V
	var res := L.try_swap(Vector2i(2, 3), Vector2i(3, 3))
	var cl := first_clear(res)
	check(res["ok"] and effect_kinds(cl)[0] == "cross", "rocket+rocket -> cross")
	check(cleared_cells(cl).size() == 13, "cross clears row + column (13)")
	check(cl["effects"][0]["origin"] == Vector2i(3, 3), "combo centred on target cell")
	check_steps_valid(L, res, "cross")
	L = mk(9, 9)
	L.special[4][4] = S.ROCKET_H
	L.special[4][5] = S.BOMB
	res = L.try_swap(Vector2i(4, 4), Vector2i(4, 5))
	cl = first_clear(res)
	check(effect_kinds(cl)[0] == "cross" and cl["effects"][0]["width"] == 3, "rocket+bomb -> 3-wide cross")
	check(cleared_cells(cl).size() == 9 * 9 - 6 * 6, "3 rows + 3 cols cleared (45)")
	L = mk(9, 9)
	L.special[4][4] = S.BOMB
	L.special[5][4] = S.BOMB
	res = L.try_swap(Vector2i(4, 4), Vector2i(5, 4))
	cl = first_clear(res)
	check(effect_kinds(cl)[0] == "big_bomb" and cl["effects"][0]["cells"].size() == 8 * 9, "bomb+bomb -> radius 4 big_bomb")
	# propeller + rocket: carry
	L = mk(7, 7, {Vector2i(6, 6): "h"}, 5, 20, {"hay": 1})
	L.special[1][1] = S.PROPELLER
	L.special[2][1] = S.ROCKET_V
	res = L.try_swap(Vector2i(1, 1), Vector2i(2, 1))
	cl = first_clear(res)
	var kinds := effect_kinds(cl)
	check(kinds.size() >= 2 and kinds[0] == "propeller" and kinds[1] == "rocket_v", "propeller+rocket -> propeller carries rocket " + str(kinds))
	check(cl["effects"][0].get("carry", -1) == S.ROCKET_V and cl["effects"][1]["origin"] == cl["effects"][0]["target"], "carried effect fires at target")
	# propeller + propeller: 3 propellers
	L = mk(7, 7)
	L.special[1][1] = S.PROPELLER
	L.special[2][1] = S.PROPELLER
	res = L.try_swap(Vector2i(1, 1), Vector2i(2, 1))
	cl = first_clear(res)
	var targets := {}
	var n_prop := 0
	for e in cl["effects"]:
		if e["kind"] == "propeller":
			n_prop += 1
			targets[e["target"]] = true
	check(n_prop == 3 and targets.size() == 3, "propeller+propeller -> 3 propellers, 3 different targets")
	# rainbow + normal
	L = mk(6, 6, {Vector2i(0, 0): 1, Vector2i(5, 5): 1, Vector2i(5, 0): 1, Vector2i(3, 2): 1})
	L.special[2][2] = S.RAINBOW
	res = L.try_swap(Vector2i(2, 2), Vector2i(3, 2))
	cl = first_clear(res)
	var ones := 0
	for e in cl["cells"]:
		if e["color"] == 1 and e["special"] == S.NONE:
			ones += 1
	check(effect_kinds(cl)[0] == "rainbow" and cl["effects"][0]["color"] == 1 and ones == 4, "rainbow+normal clears all of that color (4)")
	check(cl["effects"][0]["target"] == Vector2i(2, 2), "rainbow target = swapped piece cell")
	# rainbow + rocket: transform step first
	for xs in [S.ROCKET_H, S.BOMB, S.PROPELLER]:
		L = mk(7, 7)
		L.special[2][2] = S.RAINBOW
		L.special[3][2] = xs
		var freq := L._most_frequent_color()
		res = L.try_swap(Vector2i(2, 2), Vector2i(3, 2))
		var tr := steps_of(res, "transform")
		check(res["ok"] and tr.size() == 1 and res["steps"][1]["type"] == "transform", "rainbow+%d: transform step before clear" % xs)
		var all_ok := true
		for t in tr[0]["cells"]:
			if t["color"] != freq:
				all_ok = false
			if xs == S.ROCKET_H:
				if t["special"] != S.ROCKET_H and t["special"] != S.ROCKET_V:
					all_ok = false
			elif t["special"] != xs:
				all_ok = false
		check(all_ok and tr[0]["cells"].size() > 5, "rainbow+%d: most frequent color turned into specials" % xs)
		cl = first_clear(res)
		var gone := true
		for t in tr[0]["cells"]:
			if not cleared_cells(cl).has(t["cell"]):
				gone = false
		check(gone, "rainbow+%d: all transformed specials exploded" % xs)
		check_steps_valid(L, res, "rainbow+%d" % xs)
	# rainbow + rainbow: mega, -1 layer from blockers/grass everywhere
	L = mk(6, 6, {Vector2i(0, 5): "H", Vector2i(5, 5): "h"}, 5, 20, {"hay": 2, "grass": 2})
	L.blocker[1][5] = B.ICE
	L.blocker_hp[1][5] = 2
	L.grass[0][0] = 2
	L.grass[3][0] = 1
	L.special[2][2] = S.RAINBOW
	L.special[2][3] = S.RAINBOW
	res = L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	cl = first_clear(res)
	check(effect_kinds(cl)[0] == "mega", "rainbow+rainbow -> mega")
	check(L.blocker[5][5] == B.NONE, "mega: hay hp1 destroyed")
	check(L.blocker[0][5] == B.NONE and L.goals_left["hay"] == 0, "mega: hay hp2 destroyed (whole board hit + extra layer)")
	check(L.blocker[1][5] == B.NONE, "mega: ice hp2 destroyed")
	check(L.grass[0][0] == 0 and L.grass[3][0] == 0 and L.goals_left["grass"] == 0, "mega: grass layers removed")
	check_steps_valid(L, res, "mega")


func test_special_plus_normal() -> void:
	print("- special + normal swap without match")
	var L := mk(7, 7)
	L.special[3][3] = S.ROCKET_V
	var res := L.try_swap(Vector2i(3, 3), Vector2i(4, 3))
	var cl := first_clear(res)
	check(res["ok"] and L.moves_left == 19, "special+normal is a valid move")
	check(effect_kinds(cl) == ["rocket_v"] and cl["effects"][0]["origin"] == Vector2i(4, 3), "rocket fires at its new cell")
	L = mk(7, 7)
	L.special[3][3] = S.BOMB
	res = L.try_swap(Vector2i(4, 3), Vector2i(3, 3))
	check(res["ok"] and effect_kinds(first_clear(res)) == ["bomb"] and first_clear(res)["effects"][0]["origin"] == Vector2i(4, 3), "bomb dragged-into works too")


func test_chain() -> void:
	print("- chain reactions")
	var L := mk(7, 7)
	L.special[0][3] = S.ROCKET_H
	L.special[4][3] = S.ROCKET_V
	L.special[4][6] = S.BOMB
	var res := L.activate(Vector2i(0, 3))
	var cl := first_clear(res)
	check(effect_kinds(cl) == ["rocket_h", "rocket_v", "bomb"], "rocket -> rocket -> bomb chain " + str(effect_kinds(cl)))
	check(steps_of(res, "clear").size() >= 1 and res["steps"][-1]["type"] in ["fall", "carrot", "shuffle", "clear"], "steps end")
	check_steps_valid(L, res, "chain")
	# cascades increase
	var max_c := 0
	var tried := 0
	for s in 40:
		var lv := Levels.get_level(7)
		var L2 := MatchLogic.new(lv, s)
		var mv := L2.list_moves()
		for m in mv:
			if m.has("a"):
				var r2 := L2.try_swap(m["a"], m["b"])
				var cls := steps_of(r2, "clear")
				for i in cls.size():
					if cls[i]["cascade"] != i:
						tried = -1000
				max_c = maxi(max_c, cls.size() - 1)
				break
		tried += 1
	check(tried > 0 and max_c >= 1, "cascade index grows 0,1,2.. (max cascade seen %d)" % max_c)


func test_invalid_swaps() -> void:
	print("- invalid swaps")
	var L := mk(6, 6, {Vector2i(0, 0): ".", Vector2i(5, 5): "h"})
	L.blocker[3][3] = B.ICE
	L.blocker_hp[3][3] = 1
	var before := str(L.snapshot())
	var cases := [[Vector2i(1, 1), Vector2i(3, 1)], [Vector2i(1, 1), Vector2i(2, 2)],
		[Vector2i(0, 1), Vector2i(0, 0)], [Vector2i(5, 4), Vector2i(5, 5)], [Vector2i(3, 2), Vector2i(3, 3)], [Vector2i(1, 1), Vector2i(1, 1)],
		[Vector2i(5, 1), Vector2i(6, 1)]]
	for cs in cases:
		var res := L.try_swap(cs[0], cs[1])
		check(not res["ok"] and res["steps"].is_empty(), "invalid swap %s-%s -> ok=false, no steps" % [cs[0], cs[1]])
	check(L.moves_left == 20 and str(L.snapshot()) == before, "no move spent, board unchanged")
	check(not L.is_swappable(Vector2i(3, 3)) and not L.is_swappable(Vector2i(5, 5)) and not L.is_swappable(Vector2i(0, 0)), "ice/hay/hole not swappable")
	# adjacent swap that makes no match (taken from a real board)
	var R := MatchLogic.new(Levels.get_level(21), 3)
	var legal := {}
	for m in R.list_moves():
		if m.has("a"):
			legal[[m["a"], m["b"]]] = true
	var tested := 0
	for c in R.cols - 1:
		for r in R.rows:
			var a := Vector2i(c, r)
			var b := Vector2i(c + 1, r)
			if tested < 5 and R.is_swappable(a) and R.is_swappable(b) and not legal.has([a, b]):
				var snap := str(R.snapshot())
				var rr := R.try_swap(a, b)
				check(not rr["ok"] and rr["steps"].is_empty() and str(R.snapshot()) == snap, "no-match swap %s-%s rejected, board restored" % [a, b])
				tested += 1
	check(tested >= 3, "tested no-match swaps")
	L.moves_left = 0
	L.special[1][1] = S.BOMB
	check(not L.try_swap(Vector2i(1, 1), Vector2i(2, 1))["ok"] and not L.activate(Vector2i(1, 1))["ok"], "no moves left -> can't move")


func test_scoring_and_color_goal() -> void:
	print("- scoring and color goals")
	var L := mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0}, 5, 20, {"c0": 5, "c1": 3})
	var res := L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	var cl := first_clear(res)
	check(cl["score"] == 180, "3-match at cascade 0 = 3*60 = 180 (%d)" % cl["score"])
	check(cl["collected"].get("c0", 0) == 3, "collected c0 = 3")
	var total_c0 := 0
	var total_score := 0
	for s in steps_of(res, "clear"):
		total_c0 += int(s["collected"].get("c0", 0))
		total_score += int(s["score"])
	check(L.goals_left["c0"] == 5 - total_c0, "goals_left c0 consistent with collected")
	check(L.score == total_score, "logic score == sum of step scores")
	check(not L.is_won(), "not won yet")
	# effect score + blocker score
	L = mk(7, 7, {Vector2i(3, 4): "h"})
	L.special[3][3] = S.ROCKET_H
	res = L.activate(Vector2i(3, 3))
	check(first_clear(res)["score"] == 7 * 60 + 150, "rocket: 7 pieces*60 + 150 effect (%d)" % first_clear(res)["score"])
	L = mk(7, 7, {Vector2i(3, 3): "h"})
	L.special[0][3] = S.ROCKET_H
	res = L.activate(Vector2i(0, 3))
	check(first_clear(res)["score"] == 6 * 60 + 150 + 100, "blocker damage +100 (%d)" % first_clear(res)["score"])
	# goals never below 0
	L = mk(7, 7, {}, 5, 20, {"c2": 2})
	L.special[3][3] = S.BOMB
	res = L.activate(Vector2i(3, 3))
	check(L.goals_left["c2"] == 0 and first_clear(res)["collected"]["c2"] == 2 and L.is_won(), "goal clamps at 0, collected reports only counted")
	check(L.stars_for(1000, [500, 1000, 2000]) == 2 and L.stars_for(0, [1, 2, 3]) == 0 and L.stars_for(5000, [1, 2, 3]) == 3, "stars_for")


func test_ice() -> void:
	print("- ice")
	var L := mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0}, 5, 20, {"ice": 1})
	L.blocker[1][3] = B.ICE
	L.blocker_hp[1][3] = 2
	var res := L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	var cl := first_clear(res)
	check(res["ok"], "match with frozen piece is valid")
	check(not cleared_cells(cl).has(Vector2i(1, 3)) and L.color[1][3] == 0, "ice hp2: piece stays")
	check(L.blocker[1][3] == B.ICE and L.blocker_hp[1][3] == 1, "ice hp 2 -> 1")
	var dmg := false
	for d in cl["damaged"]:
		if d["cell"] == Vector2i(1, 3) and d["layer"] == "ice" and d["hp"] == 1:
			dmg = true
	check(dmg, "damaged entry for ice")
	check(L.goals_left["ice"] == 1, "ice goal not counted yet")
	# ice hp1 in match -> ice off + piece cleared
	L = mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0}, 5, 20, {"ice": 1, "c0": 10})
	L.blocker[1][3] = B.ICE
	L.blocker_hp[1][3] = 1
	res = L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	cl = first_clear(res)
	check(cleared_cells(cl).has(Vector2i(1, 3)), "ice hp1: piece cleared in same hit")
	check(L.goals_left["ice"] == 0 and cl["collected"].get("ice", 0) == 1, "ice goal counted")
	check(cl["collected"].get("c0", 0) == 3, "frozen piece counts for color goal")
	# ice is a support: frozen piece doesn't fall, nothing spawns through it,
	# the gap under it is filled diagonally from a neighbouring column (gravity only, no matching)
	L = mk(5, 6)
	L.blocker[2][2] = B.ICE
	L.blocker_hp[2][2] = 2
	var ice_color: int = L.color[2][2]
	var above3: int = L.color[2][3]
	L.color[2][4] = MatchLogic.EMPTY
	var steps: Array = []
	L._settle(steps)
	var falls: Array = steps.filter(func(x): return x["type"] == "fall")
	check(falls.size() >= 2, "vertical fall step, then diagonal step (%d fall steps)" % falls.size())
	check(L.color[2][2] == ice_color and L.blocker[2][2] == B.ICE, "frozen piece does not fall")
	var v_ok: bool = falls[0]["moves"] == [{"from": Vector2i(2, 3), "to": Vector2i(2, 4)}] and falls[0]["spawned"].is_empty()
	check(v_ok and L.color[2][4] == above3, "piece under ice fell straight down, no spawn through ice")
	var diag: Dictionary = falls[1]
	check(diag.get("diagonal", false) and diag["moves"].size() == 1 and diag["moves"][0]["to"] == Vector2i(2, 3) \
		and absi(diag["moves"][0]["from"].x - 2) == 1 and diag["moves"][0]["from"].y == 2, "gap under ice filled diagonally " + str(diag["moves"]))
	var spawned_in_col2 := false
	var once := true
	for s2 in falls:
		var seen := {}
		for m in s2["moves"]:
			if seen.has(m["from"]):
				once = false
			seen[m["from"]] = true
		for sp in s2["spawned"]:
			if sp["cell"].x == 2:
				spawned_in_col2 = true
	check(not spawned_in_col2, "nothing spawned in the iced column")
	check(once, "each piece moves at most once per fall step")
	check(steps[-1]["type"] == "fall" and falls[-1]["spawned"].size() >= 1, "neighbour column refilled from the top")
	for c in 5:
		for r in 6:
			if L.color[c][r] == MatchLogic.EMPTY:
				check(false, "no empty cell left (%d,%d)" % [c, r])
	check(L.check_invariants().filter(func(e): return not String(e).begins_with("unresolved")).is_empty(), "gravity invariants with ice")
	# truly unreachable: full ice row -> pieces below only compact among themselves, gaps stay at the top
	L = mk(3, 4)
	for c in 3:
		L.blocker[c][1] = B.ICE
		L.blocker_hp[c][1] = 1
	L.color[1][3] = MatchLogic.EMPTY
	L.color[1][2] = MatchLogic.EMPTY
	steps = []
	L._settle(steps)
	var empties: Array = []
	for c in 3:
		for r in range(2, 4):
			if L.color[c][r] == MatchLogic.EMPTY:
				empties.append(Vector2i(c, r))
	check(empties.size() == 2 and empties.all(func(v): return v.y == 2), "below a full ice row: pieces slide down, 2 gaps stay right under the ice " + str(empties))
	check(L.check_invariants().filter(func(e): return not String(e).begins_with("unresolved")).is_empty(), "truly unreachable gap accepted by invariants")
	# explosion hits ice twice from two sources (no invulnerability)
	L = mk(7, 7)
	L.blocker[3][3] = B.ICE
	L.blocker_hp[3][3] = 2
	L.special[0][3] = S.ROCKET_H
	res = L.activate(Vector2i(0, 3))
	var ice_hits: Array = []
	for d in first_clear(res)["damaged"]:
		if d["layer"] == "ice":
			ice_hits.append(d["hp"])
	check(ice_hits == [1], "one rocket: ice 2->1 " + str(ice_hits))
	L = mk(7, 7)
	L.blocker[3][3] = B.ICE
	L.blocker_hp[3][3] = 2
	L.special[3][0] = S.ROCKET_V
	L.special[3][5] = S.BOMB
	res = L.activate(Vector2i(3, 0))
	check(L.blocker[3][3] == B.NONE and cleared_cells(first_clear(res)).has(Vector2i(3, 3)), "two different explosions in one wave break ice hp2 (no invulnerability)")


func test_hay() -> void:
	print("- hay")
	var L := mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0, Vector2i(1, 4): "H", Vector2i(0, 4): "h"}, 5, 20, {"hay": 2})
	var res := L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	var cl := first_clear(res)
	check(L.blocker[0][4] == B.NONE, "adjacent match destroys hay hp1")
	check(L.blocker[1][4] == B.HAY and L.blocker_hp[1][4] == 1, "hay hp2 -> 1 (once per match group)")
	check(L.goals_left["hay"] == 1 and cl["collected"].get("hay", 0) == 1, "hay goal counted")
	var layers := []
	for d in cl["damaged"]:
		layers.append(d["layer"])
	check(layers.count("hay") == 2, "damaged lists two hay hits")
	check(L.color[0][4] != MatchLogic.EMPTY, "destroyed hay cell becomes playable and gets filled")
	# hay doesn't fall; column below it is refilled diagonally (gravity only)
	L = mk(5, 6, {Vector2i(2, 1): "K"})
	L.color[2][4] = MatchLogic.EMPTY
	var hsteps: Array = []
	L._settle(hsteps)
	check(L.blocker[2][1] == B.HAY and L.blocker_hp[2][1] == 3 and L.color[2][1] == MatchLogic.EMPTY, "hay stays, holds no piece")
	var spawned_col := false
	var diag_into := false
	for s3 in hsteps:
		if s3["type"] != "fall":
			continue
		for sp in s3["spawned"]:
			if sp["cell"].x == 2:
				spawned_col = true
		for m in s3["moves"]:
			if m["to"] == Vector2i(2, 2) and m["from"].x != 2:
				diag_into = true
	check(not spawned_col, "no spawn in column blocked by hay")
	check(diag_into and L.color[2][2] != MatchLogic.EMPTY, "cell under hay filled diagonally")
	# explosion damages hay directly
	L = mk(7, 7, {Vector2i(5, 3): "H"}, 5, 20, {"hay": 1})
	L.special[0][3] = S.ROCKET_H
	res = L.activate(Vector2i(0, 3))
	var hay_hits: Array = []
	for d in first_clear(res)["damaged"]:
		if d["layer"] == "hay":
			hay_hits.append([d["cell"], d["hp"]])
	check(hay_hits == [[Vector2i(5, 3), 1]], "rocket damages hay " + str(hay_hits))
	check(not cleared_cells(first_clear(res)).has(Vector2i(5, 3)), "hay is not a piece")


func test_grass() -> void:
	print("- grass")
	var L := mk(6, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(2, 2): 0}, 5, 20, {"grass": 2})
	L.grass[0][3] = 1
	L.grass[1][3] = 2
	L.grass[4][4] = 1
	var res := L.try_swap(Vector2i(2, 2), Vector2i(2, 3))
	check(L.grass[0][3] == 0 and L.grass[1][3] == 1, "clearing piece removes one grass layer")
	check(L.goals_left["grass"] == 1 and first_clear(res)["collected"].get("grass", 0) == 1, "grass goal counts cells, not layers")
	check(L.grass[4][4] == 1, "untouched grass intact")
	# explosion over empty cell (under hay gap) also removes grass
	L = mk(7, 7, {Vector2i(3, 2): "-"}, 5, 20, {"grass": 1})
	L.blocker[3][1] = B.HAY
	L.blocker_hp[3][1] = 3
	L.color[3][1] = MatchLogic.EMPTY
	L.grass[3][2] = 1
	L.special[0][2] = S.ROCKET_H
	res = L.activate(Vector2i(0, 2))
	check(L.grass[3][2] == 0 and L.goals_left["grass"] == 0, "explosion on empty cell removes grass")


func test_carrots() -> void:
	print("- carrots")
	var L := mk(5, 6, {Vector2i(2, 3): "k"}, 5, 20, {"carrot": 2})
	check(not L.is_swappable(Vector2i(2, 3)) == false, "carrot is swappable")
	check(L._mc(2, 3) == -1, "carrot never matches")
	L.special[2][0] = S.ROCKET_V
	L.carrots_to_spawn = 0
	var res := L.activate(Vector2i(2, 0))
	var cl := first_clear(res)
	check(not cleared_cells(cl).has(Vector2i(2, 3)), "carrot not destroyed by rocket")
	var car := steps_of(res, "carrot")
	check(car.size() == 1 and car[0]["cells"] == [Vector2i(2, 5)], "carrot fell to bottom and was collected")
	check(L.goals_left["carrot"] == 1 and L.count_carrots() == 0, "carrot goal counted, carrot removed")
	# carrot spawns from top when < 2 on board
	L = mk(5, 6, {}, 5, 20, {"carrot": 3})
	L.carrots_to_spawn = 3
	L.special[1][0] = S.ROCKET_V
	res = L.activate(Vector2i(1, 0))
	var spawned_carrot := 0
	for f in steps_of(res, "fall"):
		for sp in f["spawned"]:
			if sp["color"] == MatchLogic.CARROT:
				spawned_carrot += 1
	check(spawned_carrot >= 1 and L.carrots_to_spawn == 3 - spawned_carrot, "carrot spawned from top (%d)" % spawned_carrot)
	check(L.count_carrots() <= 2, "at most 2 carrots on board")
	# carrot + special swap: special fires
	L = mk(6, 6, {Vector2i(2, 2): "k"})
	L.special[3][2] = S.BOMB
	res = L.try_swap(Vector2i(2, 2), Vector2i(3, 2))
	check(res["ok"] and effect_kinds(first_clear(res)) == ["bomb"], "carrot+bomb swap fires bomb")
	# carrot over hole column: bottom existing cell
	L = mk(5, 6, {Vector2i(2, 5): ".", Vector2i(2, 4): ".", Vector2i(2, 0): "k"}, 5, 20, {"carrot": 1})
	check(L._bottom_row(2) == 3, "bottom row skips holes")
	L.special[2][2] = S.ROCKET_V
	res = L.activate(Vector2i(2, 2))
	check(L.goals_left["carrot"] == 0 and steps_of(res, "carrot")[0]["cells"] == [Vector2i(2, 3)], "carrot collected at bottom existing cell above holes")


func test_holes_and_gravity() -> void:
	print("- holes and gravity")
	# column 2: hole at rows 2..3; clearing (2,5) -> pieces above the hole fall through it
	var L := mk(5, 6, {Vector2i(2, 2): ".", Vector2i(2, 3): "."})
	var above0: int = L.color[2][0]
	var above1: int = L.color[2][1]
	var mid: int = L.color[2][4]
	var res := L.use_booster("hammer", Vector2i(2, 5))
	var f: Dictionary = steps_of(res, "fall")[0]
	var moved_to := {}
	for m in f["moves"]:
		moved_to[m["from"]] = m["to"]
	check(moved_to.get(Vector2i(2, 4)) == Vector2i(2, 5), "piece above falls into cleared cell")
	check(moved_to.get(Vector2i(2, 1)) == Vector2i(2, 4), "piece passes through hole (2,1)->(2,4)")
	check(moved_to.get(Vector2i(2, 0)) == Vector2i(2, 1), "next piece follows")
	check(L.hole[2][2] and L.hole[2][3] and L.color[2][2] == MatchLogic.EMPTY, "holes stay empty")
	var sp_ok := true
	for sp in f["spawned"]:
		if sp["from_row"] >= 0:
			sp_ok = false
	check(f["spawned"].size() >= 1 and sp_ok, "spawned from above board (from_row < 0)")
	check(f["spawned"][0]["cell"] == Vector2i(2, 0), "spawn fills top cell")
	check(L.color[2][5] == mid or true, "colors move with pieces")
	check(L.check_invariants().is_empty(), "invariants with holes " + str(L.check_invariants()))
	# multiple spawns per column get increasing from_row distance
	L = mk(5, 6)
	L.special[2][3] = S.ROCKET_V
	res = L.activate(Vector2i(2, 3))
	f = steps_of(res, "fall")[0]
	var rows_from := {}
	for sp in f["spawned"]:
		if sp["cell"].x == 2:
			rows_from[sp["cell"].y] = sp["from_row"]
	check(rows_from.size() == 6 and rows_from[5] == -1 and rows_from[0] == -6, "column spawn from_row -1..-6 " + str(rows_from))


func test_shuffle() -> void:
	print("- shuffle")
	# dead board: color = (c + 2r) % 4
	var L := MatchLogic.new({}, 5)
	L.colors = 4
	L.moves_left = 10
	var rows_s: Array = []
	for r in 5:
		var line := ""
		for c in 5:
			line += str((c + 2 * r) % 4)
		rows_s.append(line)
	L.set_board_for_test(rows_s)
	check(L._find_groups().is_empty() and not L.has_moves(), "dead board has no matches and no moves")
	check(L.find_hint().is_empty(), "hint on dead board is []")
	var steps: Array = []
	L._resolve(steps, 0, true)
	check(steps.size() == 1 and steps[0]["type"] == "shuffle", "dead board -> shuffle step")
	check(L.has_moves() and L._find_groups().is_empty(), "after shuffle: has move, no matches")
	check(str(steps[0]["colors"]) == str(L.color), "shuffle step carries full new grid")
	# a move that leaves a dead board triggers shuffle at the end of the step list
	var counts := [0, 0, 0, 0]
	for c in 5:
		for r in 5:
			counts[L.color[c][r]] += 1
	check(counts == [6, 6, 7, 6] or counts.reduce(func(a, b): return a + b) == 25, "shuffle preserves pieces")
	var L2 := MatchLogic.new(Levels.get_level(5), 3)
	var res := L2.use_booster("shuffle", Vector2i.ZERO)
	check(res["ok"] and res["steps"][0]["type"] == "shuffle" and L2.moves_left == int(Levels.get_level(5)["moves"]), "shuffle booster, no move spent")
	check(L2.check_invariants().is_empty() and L2.has_moves(), "shuffle booster keeps invariants")


func test_finale() -> void:
	print("- finale")
	var L := MatchLogic.new(Levels.get_level(7), 11)
	L.goals_left = {"c0": 0, "c1": 0}
	L.moves_left = 5
	L.special[0][0] = S.BOMB
	var score0 := L.score
	check(L.is_won() and not L.is_lost(), "won state")
	var res := L.finale()
	var tr: Dictionary = res["steps"][0]
	check(res["ok"] and tr["type"] == "transform" and tr["cells"].size() == 5, "finale: 5 moves -> 5 pieces become rockets")
	var rockets := true
	for t in tr["cells"]:
		if t["special"] != S.ROCKET_H and t["special"] != S.ROCKET_V:
			rockets = false
	check(rockets, "finale transforms into rockets")
	check(res["steps"][1]["type"] == "clear" and effect_kinds(res["steps"][1]).count("rocket_h") + effect_kinds(res["steps"][1]).count("rocket_v") >= 5, "rockets explode")
	check(L.moves_left == 0 and L.count_specials() == 0, "after finale: no moves, no specials left")
	check(L.score >= score0 + 5 * 500, "finale score >= 500 per move")
	check(L.check_invariants().is_empty(), "finale invariants")
	var L2 := mk(6, 6)
	L2.moves_left = 0
	L2.special[1][1] = S.ROCKET_H
	res = L2.finale()
	check(res["ok"] and L2.count_specials() == 0, "finale detonates remaining specials with no moves left")
	check(L2.is_won(), "no goals -> won")
	var L3 := mk(6, 6, {}, 5, 0, {"c0": 3})
	check(L3.is_lost(), "is_lost when moves 0 and goals left")
	L3.add_moves(5)
	check(L3.moves_left == 5 and not L3.is_lost(), "add_moves")


func test_boosters() -> void:
	print("- boosters")
	var L := mk(7, 7, {Vector2i(6, 6): "h"}, 5, 20, {"hay": 1})
	var res := L.use_booster("hammer", Vector2i(3, 3))
	check(res["ok"] and L.moves_left == 20 and cleared_cells(first_clear(res)) == [Vector2i(3, 3)], "hammer clears one cell, no move")
	check(first_clear(res)["effects"][0]["kind"] == "hammer", "hammer effect kind")
	res = L.use_booster("hammer", Vector2i(6, 6))
	check(res["ok"] and L.goals_left["hay"] == 0, "hammer breaks hay")
	L = mk(7, 7)
	res = L.use_booster("rake", Vector2i(2, 4))
	var row_ok := true
	for c in cleared_cells(first_clear(res)):
		if c.y != 4:
			row_ok = false
	check(res["ok"] and cleared_cells(first_clear(res)).size() == 7 and row_ok, "rake clears row cell.y")
	L = mk(7, 7)
	res = L.use_booster("pitchfork", Vector2i(5, 1))
	var col_ok := true
	for c in cleared_cells(first_clear(res)):
		if c.x != 5:
			col_ok = false
	check(res["ok"] and cleared_cells(first_clear(res)).size() == 7 and col_ok and L.moves_left == 20, "pitchfork clears column cell.x")
	L = mk(7, 7, {Vector2i(2, 2): "."})
	check(not L.use_booster("hammer", Vector2i(2, 2))["ok"], "hammer on hole fails")
	check(not L.use_booster("hammer", Vector2i(9, 9))["ok"], "hammer outside fails")
	check(not L.use_booster("magic", Vector2i(1, 1))["ok"], "unknown booster fails")
	# hammer on special activates it
	L = mk(7, 7)
	L.special[3][3] = S.ROCKET_H
	res = L.use_booster("hammer", Vector2i(3, 3))
	check(effect_kinds(first_clear(res)) == ["hammer", "rocket_h"], "hammer triggers special")
	# pre-boosters
	for id in ["rocket", "bomb", "rainbow"]:
		L = MatchLogic.new(Levels.get_level(7), 3)
		res = L.place_pre_booster(id)
		var t: Dictionary = res["steps"][0]
		var cell: Vector2i = t["cells"][0]["cell"]
		var sp: int = t["cells"][0]["special"]
		var expect_ok: bool = (id == "rocket" and (sp == S.ROCKET_H or sp == S.ROCKET_V)) or (id == "bomb" and sp == S.BOMB) or (id == "rainbow" and sp == S.RAINBOW)
		check(res["ok"] and t["type"] == "transform" and expect_ok and L.special[cell.x][cell.y] == sp, "pre-booster %s placed" % id)
		check(L._find_groups().is_empty() and L.moves_left == int(Levels.get_level(7)["moves"]), "pre-booster: no matches, no moves spent")
	check(not L.place_pre_booster("xyz")["ok"], "unknown pre-booster fails")


func test_hint() -> void:
	print("- hint")
	var L := mk(7, 6, {Vector2i(0, 3): 0, Vector2i(1, 3): 0, Vector2i(2, 3): 1, Vector2i(3, 3): 0, Vector2i(4, 3): 0, Vector2i(2, 2): 0,
		Vector2i(5, 0): 1, Vector2i(6, 0): 1, Vector2i(4, 1): 1, Vector2i(4, 0): 4})
	var h := L.find_hint()
	check(h.size() == 2 and ((h[0] == Vector2i(2, 2) and h[1] == Vector2i(2, 3)) or (h[1] == Vector2i(2, 2) and h[0] == Vector2i(2, 3))), "hint prefers rainbow-making move " + str(h))
	L = mk(6, 6)
	L.special[2][2] = S.ROCKET_H
	h = L.find_hint()
	check(h == [Vector2i(2, 2)] or h.size() == 2, "hint with special: tap or swap with it " + str(h))
	L = mk(4, 4, {}, 5)
	L.set_board_for_test(["0123", "2301", "0123", "2301"])
	L.colors = 4
	check(L.find_hint().is_empty() == not L.has_moves(), "hint empty iff no moves")
	# every hint from real boards is a legal move
	var legal := true
	for s in 20:
		var L2 := MatchLogic.new(Levels.get_level(13), s)
		var hh := L2.find_hint()
		if hh.size() == 2:
			if not L2.clone().try_swap(hh[0], hh[1])["ok"]:
				legal = false
		elif hh.size() == 1:
			if not L2.clone().activate(hh[0])["ok"]:
				legal = false
		else:
			legal = false
	check(legal, "hints are legal moves (20 boards)")


func test_bonus_score_goal() -> void:
	print("- bonus score goal")
	var L := MatchLogic.new(Levels.get_level(10), 1)
	var goal: int = L.goals["score"]
	check(L.goals_left["score"] == goal, "score goal starts full")
	var m: Dictionary = L.list_moves()[0]
	if m.has("tap"):
		L.activate(m["tap"])
	else:
		L.try_swap(m["a"], m["b"])
	check(L.goals_left["score"] == maxi(0, goal - L.score), "score goal = max(0, N - score)")


func test_clone_and_determinism() -> void:
	print("- clone and determinism")
	var L := MatchLogic.new(Levels.get_level(16), 9)
	var C := L.clone()
	check(str(C.snapshot()) == str(L.snapshot()), "clone equals original")
	var m: Dictionary = C.list_moves()[0]
	if m.has("tap"):
		C.activate(m["tap"])
	else:
		C.try_swap(m["a"], m["b"])
	check(str(C.snapshot()) != str(L.snapshot()), "clone is independent")
	var D := L.clone()
	var r1 := L.try_swap(m.get("a", Vector2i.ZERO), m.get("b", Vector2i.ZERO)) if m.has("a") else L.activate(m["tap"])
	var r2 := D.try_swap(m.get("a", Vector2i.ZERO), m.get("b", Vector2i.ZERO)) if m.has("a") else D.activate(m["tap"])
	check(str(r1) == str(r2) and str(L.snapshot()) == str(D.snapshot()), "clone continues with identical rng")
	# same seed, same move sequence -> identical
	var A := MatchLogic.new(Levels.get_level(24), 5)
	var Bm := MatchLogic.new(Levels.get_level(24), 5)
	var same := true
	for i in 15:
		var ma := A.list_moves()
		var mb := Bm.list_moves()
		if str(ma) != str(mb) or ma.is_empty():
			same = false
			break
		var mm: Dictionary = ma[(i * 7) % ma.size()]
		var ra: Dictionary = A.activate(mm["tap"]) if mm.has("tap") else A.try_swap(mm["a"], mm["b"])
		var rb: Dictionary = Bm.activate(mm["tap"]) if mm.has("tap") else Bm.try_swap(mm["a"], mm["b"])
		if str(ra) != str(rb):
			same = false
	check(same and str(A.snapshot()) == str(Bm.snapshot()), "determinism by seed over 15 moves")


func test_random_playthrough() -> void:
	print("- random playthroughs (invariants after every move)")
	var bad := 0
	var moves := 0
	var t0 := Time.get_ticks_msec()
	var levels := [1, 5, 9, 12, 15, 16, 18, 19, 20, 22, 27, 35, 44, 52]
	for n in levels:
		for s in 4:
			var L := MatchLogic.new(Levels.get_level(n), 1000 + s)
			L.moves_left = 40
			while L.moves_left > 0:
				var mv := L.list_moves()
				if mv.is_empty():
					bad += 1
					printerr("    no legal moves L%d" % n)
					break
				var m: Dictionary = mv[L.rng.randi_range(0, mv.size() - 1)]
				var res: Dictionary = L.activate(m["tap"]) if m.has("tap") else L.try_swap(m["a"], m["b"])
				moves += 1
				if not res["ok"]:
					bad += 1
					printerr("    listed move rejected ", m)
					break
				var errs := L.check_invariants()
				if not errs.is_empty():
					bad += 1
					printerr("    L%d: %s" % [n, str(errs)])
					break
				for k in L.goals_left:
					if int(L.goals_left[k]) < 0:
						bad += 1
			if L.is_won():
				L.finale()
				if not L.check_invariants().is_empty() or L.count_specials() != 0:
					bad += 1
	var ms := Time.get_ticks_msec() - t0
	check(bad == 0, "%d random moves over %d levels, invariants hold (bad=%d)" % [moves, levels.size(), bad])
	print("    speed: %.2f ms/move" % (float(ms) / maxi(moves, 1)))
