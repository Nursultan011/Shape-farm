extends SceneTree
## Жадный бот для проверки баланса уровней.
##   godot --headless --path godot --script tests/bot_balance.gd -- [from] [to] [--runs=N] [--calibrate] [--stars]
## Бот перебирает все легальные ходы (свапы и тапы по спец.), симулирует каждый на клоне
## и выбирает лучший по прогрессу целей, затем по очкам.
## --calibrate: играет без лимита ходов и печатает рекомендуемые ходы (MOVES_TUNED) по квантилю
##              (normal 80%, hard 55%, super_hard 35%), для бонус-уровней — цель по очкам.
## --stars: печатает рекомендуемые пороги звёзд по очкам побед (STARS_TUNED).

const TARGET_Q := {"normal": 0.80, "hard": 0.55, "super_hard": 0.35}
const CAL_MOVES := 120

var runs := 20
var seed_base := 50000   # проверка баланса; калибровка использует другие seed'ы (90000)
var bot_rng := RandomNumberGenerator.new()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var nums: Array[int] = []
	var calibrate := false
	var stars := false
	var only: Array[int] = []
	for a in args:
		if a.begins_with("--only="):
			for x in a.substr(7).split(","):
				only.append(int(x))
			continue
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a == "--calibrate":
			calibrate = true
		elif a == "--stars":
			stars = true
		elif a.is_valid_int():
			nums.append(int(a))
	var from := nums[0] if nums.size() > 0 else 1
	var to := nums[1] if nums.size() > 1 else Levels.count()
	var levels: Array[int] = []
	if not only.is_empty():
		levels = only
	else:
		for n in range(from, to + 1):
			levels.append(n)
	var t0 := Time.get_ticks_msec()
	var fails := 0
	if calibrate:
		seed_base = 90000
		_calibrate(levels)
	else:
		print("level | diff       | goals                          | moves | win%  | avg left | avg score | stars(1/2/3)")
		for n in levels:
			var res := _play_level(n, -1)
			var lv := Levels.get_level(n)
			var diff: String = lv["difficulty"]
			var ok := _in_band(diff, res["win"], bool(lv.get("bonus", false)))
			if not ok:
				fails += 1
			print("%5d | %-10s | %-30s | %5d | %5.1f | %8.1f | %9d | %s%s" % [n, diff, _goals_str(lv["goals"]), lv["moves"],
				res["win"] * 100.0, res["left"], res["score"], str(lv["stars"]), "" if ok else "  <-- out of band"])
			if stars:
				print("  STARS %d: %s," % [n, str(res["stars_suggest"])])
	print("bot time: %.1f s, out of band: %d" % [(Time.get_ticks_msec() - t0) / 1000.0, fails])
	quit(0)


func _in_band(diff: String, w: float, bonus: bool) -> bool:
	if bonus:
		return w >= 0.8
	match diff:
		"hard":
			return w >= 0.4 and w <= 0.7
		"super_hard":
			return w >= 0.2 and w <= 0.5
	return w >= 0.7


func _goals_str(g: Dictionary) -> String:
	var parts: Array = []
	for k in g:
		parts.append("%s:%d" % [k, g[k]])
	return ",".join(parts)


func _play_level(n: int, moves_override: int) -> Dictionary:
	var lv := Levels.get_level(n)
	if moves_override > 0:
		lv["moves"] = moves_override
	var wins := 0
	var left_sum := 0
	var score_sum := 0
	var win_scores: Array = []
	var used: Array = []
	for s in runs:
		var L := MatchLogic.new(lv, seed_base + n * 131 + s)
		bot_rng.seed = 555 + s
		var start_moves := L.moves_left
		play(L)
		if L.is_won():
			wins += 1
			left_sum += L.moves_left
			used.append(start_moves - L.moves_left)
			L.finale()
			win_scores.append(L.score)
		score_sum += L.score
	win_scores.sort()
	var st: Array = [0, 0, 0]
	if not win_scores.is_empty():
		var med: int = win_scores[win_scores.size() / 2]
		st = [_round(med * 0.35), _round(med * 0.8), _round(med * 1.2)]
	return {"win": float(wins) / runs, "left": float(left_sum) / maxi(wins, 1),
		"score": score_sum / runs, "used": used, "stars_suggest": st}


func _round(v: float) -> int:
	return int(round(v / 500.0)) * 500 if v > 1000 else int(v)


func _calibrate(levels: Array[int]) -> void:
	for n in levels:
		var lv := Levels.get_level(n)
		var diff: String = lv["difficulty"]
		if lv.get("bonus", false):
			# цель по очкам: 20-й перцентиль очков за отведённые ходы
			var scores: Array = []
			for s in runs:
				var lv2 := lv.duplicate(true)
				lv2["goals"] = {"score": 10000000}
				var L := MatchLogic.new(lv2, seed_base + n * 131 + s)
				play(L)
				scores.append(L.score)
			scores.sort()
			print("  BONUS %d: score goal %d  (min %d med %d)" % [n, _round(scores[int(runs * 0.2)]), scores[0], scores[runs / 2]])
			continue
		var res := _play_level(n, CAL_MOVES)
		var used: Array = res["used"]
		used.sort()
		var q: float = TARGET_Q[diff]
		var idx := clampi(int(ceil(q * runs)) - 1, 0, runs - 1)
		var m := CAL_MOVES
		if idx < used.size():
			m = used[idx]
		print("  MOVES %d: %d,   # %s win@%d=%.0f%% used=%s" % [n, m, diff, CAL_MOVES, res["win"] * 100, str(used)])


## Сыграть до победы/конца ходов.
func play(L: MatchLogic) -> void:
	var guard := 0
	while L.moves_left > 0 and not L.is_won() and guard < 400:
		guard += 1
		var mv := choose(L)
		if mv.is_empty():
			break
		var res: Dictionary = L.activate(mv["tap"]) if mv.has("tap") else L.try_swap(mv["a"], mv["b"])
		if not res["ok"]:
			printerr("bot: illegal move ", mv)
			break


func choose(L: MatchLogic) -> Dictionary:
	var moves := L.list_moves()
	if moves.is_empty():
		return {}
	var base := _progress(L)
	var best_v := -INF
	var best: Dictionary = moves[0]
	for mv in moves:
		var sim := L.clone()
		# бот не должен «видеть будущее»: случайные новые фигурки в симуляции — свои
		sim.rng.seed = bot_rng.randi()
		var res: Dictionary = sim.activate(mv["tap"]) if mv.has("tap") else sim.try_swap(mv["a"], mv["b"])
		if not res["ok"]:
			continue
		var v := _progress(sim) - base
		if v > best_v:
			best_v = v
			best = mv
	return best


## Оценка позиции: выполненные цели, частичный урон блокерам, продвижение морковок, спец. на поле, очки.
func _progress(L: MatchLogic) -> float:
	var v := 0.0
	var g := L.goals_left
	for k in g:
		if k == "score":
			v -= float(g[k]) * 0.02
		else:
			v -= float(g[k]) * 100.0
	var hp := 0
	var grass_layers := 0
	var carrot_depth := 0
	var specials := 0
	for c in L.cols:
		for r in L.rows:
			if L.hole[c][r]:
				continue
			if L.blocker[c][r] != MatchLogic.Blocker.NONE:
				hp += int(L.blocker_hp[c][r])
			grass_layers += int(L.grass[c][r])
			var col: int = L.color[c][r]
			if col == MatchLogic.CARROT:
				carrot_depth += r
			elif col != MatchLogic.EMPTY and L.special[c][r] != MatchLogic.Special.NONE:
				specials += 1
	if g.has("hay") or g.has("ice"):
		v -= hp * 40.0
	if g.has("grass"):
		v -= grass_layers * 40.0
	if g.has("carrot"):
		v += carrot_depth * 15.0
	v += specials * 25.0
	v += L.score * 0.005
	return v
