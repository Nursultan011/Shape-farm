extends Node
## Autoload «Game»: профиль игрока и вся экономика «Shape Farm: Match Party».
##
## Звёзды за уровни, монеты, бустеры, мягкая серия побед, «помощь фермера», сундуки,
## ежедневный календарь, достижения, ферма (8 построек), настройки, сохранение и миграция
## старого сохранения idle-версии. Экономические формулы — статические чистые функции
## (их удобно тестировать), состояние — в полях автозагрузки.

signal profile_changed
signal coins_changed(coins: int)
signal boosters_changed
signal settings_changed
signal achievement_unlocked(id: String)
signal reward_granted(kind: String, amount: int)

const SAVE_PATH := "user://shape_farm_m3.json"
const OLD_SAVE_PATH := "user://shape_farm_save.json"
const SAVE_VERSION := 1
const LEVELS_SCRIPT := "res://scripts/core/levels.gd"

const WELCOME_GIFT_CAP := 5000
const WELCOME_GIFT_MIN := 300

## Игровые бустеры (во время уровня) и пре-бустеры (перед уровнем).
const BOOSTERS: Array[String] = ["hammer", "rake", "pitchfork", "shuffle"]
const PRE_BOOSTERS: Array[String] = ["rocket", "bomb", "rainbow"]
const ALL_BOOSTERS: Array[String] = ["hammer", "rake", "pitchfork", "shuffle", "rocket", "bomb", "rainbow"]
const BOOSTER_UNLOCK := {"hammer": 6, "rake": 9, "pitchfork": 12, "shuffle": 16}
const PRE_BOOSTER_UNLOCK := 7
const UNLOCK_GIFT := 3
const BOOSTER_INFO := {
	"hammer": {"name": "Молоток", "desc": "Разбивает одну любую фигурку или блок. Ход не тратится."},
	"rake": {"name": "Грабли", "desc": "Сгребают целый ряд. Ход не тратится."},
	"pitchfork": {"name": "Вилы", "desc": "Пробивают всю колонку. Ход не тратится."},
	"shuffle": {"name": "Ветер", "desc": "Перемешивает фигурки на поле. Ход не тратится."},
	"rocket": {"name": "Ракета", "desc": "Ракета появится на поле в начале уровня."},
	"bomb": {"name": "Бомба", "desc": "Бомба появится на поле в начале уровня."},
	"rainbow": {"name": "Радуга", "desc": "Радужный шар появится на поле в начале уровня."},
}

## Серия побед: ступень 1/2/3 даёт бесплатные пре-бустеры. При поражении — минус одна ступень.
const STREAK_MAX_TIER := 3
const STREAK_GIFTS := [[], ["rocket"], ["rocket", "bomb"], ["rocket", "bomb", "rainbow"]]

## «Помощь фермера»: после 3 поражений подряд на уровне — +3 хода на старте.
const FARMER_HELP_LOSSES := 3
const FARMER_HELP_MOVES := 3

## «+5 ходов» после проигрыша: первый раз за попытку бесплатно, дальше за монеты.
const EXTRA_MOVES := 5
const EXTRA_MOVES_COSTS := [0, 300, 600, 900, 1200]

## Сундуки.
const CHEST_EVERY_LEVELS := 10
const CHEST_EVERY_STARS := 30

## Ежедневный календарь (7 дней по кругу, пропуск дня ничего не сбрасывает).
const DAILY_REWARDS := [
	{"coins": 100},
	{"hammer": 1},
	{"coins": 200},
	{"rake": 1, "pitchfork": 1},
	{"coins": 300},
	{"rocket": 1, "bomb": 1},
	{"coins": 500, "rainbow": 1, "shuffle": 1},
]

## Ферма: по постройке на зону, 3 стадии, покупаются звёздами.
const BUILDINGS := [
	{"id": "barn", "name": "Амбар"},
	{"id": "coop", "name": "Курятник"},
	{"id": "mill", "name": "Мельница"},
	{"id": "greenhouse", "name": "Теплица"},
	{"id": "apiary", "name": "Пасека"},
	{"id": "dairy", "name": "Сыроварня"},
	{"id": "windmill", "name": "Ветряк"},
	{"id": "fountain", "name": "Радужный фонтан"},
]
const BUILDING_STAGES := 3

const ACHIEVEMENTS := [
	{"id": "first_win", "name": "Первый урожай", "desc": "Пройди первый уровень", "stat": "wins", "goal": 1, "coins": 100},
	{"id": "first_rainbow", "name": "Радуга!", "desc": "Взорви радужный шар", "stat": "rainbow", "goal": 1, "coins": 150},
	{"id": "rockets_100", "name": "Ракетный фермер", "desc": "Запусти 100 ракет", "stat": "rocket", "goal": 100, "coins": 400},
	{"id": "bombs_50", "name": "Подрывник", "desc": "Взорви 50 бомб", "stat": "bomb", "goal": 50, "coins": 400},
	{"id": "propellers_30", "name": "Пчелиный рой", "desc": "Запусти 30 пропеллеров", "stat": "propeller", "goal": 30, "coins": 300},
	{"id": "combo_10", "name": "Комбо-мастер", "desc": "Соедини 10 супер-фигурок между собой", "stat": "combo", "goal": 10, "coins": 300},
	{"id": "stars3_10", "name": "Отличник", "desc": "Собери 3 звезды на 10 уровнях", "stat": "three_star_levels", "goal": 10, "coins": 500},
	{"id": "streak_5", "name": "На волне", "desc": "Выиграй 5 уровней подряд", "stat": "best_streak", "goal": 5, "coins": 300},
	{"id": "levels_20", "name": "Бывалый фермер", "desc": "Пройди 20 уровней", "stat": "levels_done", "goal": 20, "coins": 500},
	{"id": "cascade_4", "name": "Фермер-легенда", "desc": "Сделай каскад из 4 волн", "stat": "cascade_max", "goal": 4, "coins": 200},
	{"id": "boosters_10", "name": "Мастер инструментов", "desc": "Используй 10 бустеров", "stat": "boosters_used", "goal": 10, "coins": 200},
	{"id": "farm_first", "name": "Строитель", "desc": "Улучши первую постройку фермы", "stat": "farm_upgrades", "goal": 1, "coins": 150},
	{"id": "chests_5", "name": "Кладоискатель", "desc": "Открой 5 сундуков", "stat": "chests", "goal": 5, "coins": 300},
	{"id": "daily_7", "name": "Верный друг", "desc": "Забери 7 ежедневных наград", "stat": "daily_claims", "goal": 7, "coins": 300},
]

const DEFAULT_SETTINGS := {"sound": true, "music": true, "anim_speed": 1.0, "shake": true, "lang": ""}

# ---------- состояние профиля ----------
var coins := 0
var level_stars := {}          # "n" -> 1..3
var level_best := {}           # "n" -> лучший счёт
var level_losses := {}         # "n" -> поражений подряд
var boosters := {}             # id -> count
var unlocked := {}             # id -> true (бустер выдан/открыт), "pre" — пре-бустеры
var streak := 0
var stats := {}
var achievements_state := {}   # id -> "done" | "claimed"
var daily := {"next_day": 0, "last_date": "", "claims": 0}
var chests_opened := {"level": 0, "star": 0}
var farm := {}                 # building id -> stage 0..3
var stars_spent := 0
var settings := DEFAULT_SETTINGS.duplicate()
var seen := {}                 # одноразовые флаги: туториалы, подсказки
var welcome_gift := 0          # ожидающий подарок за старое сохранение
var migrated_old_save := false

var _levels_script: Script = null
var _save_queued := false
var save_enabled := true       # тесты могут выключать запись на диск


func _ready() -> void:
	_reset_state()
	load_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


# =====================================================================
# Уровни
# =====================================================================

func _levels() -> Script:
	if _levels_script == null and ResourceLoader.exists(LEVELS_SCRIPT):
		_levels_script = load(LEVELS_SCRIPT) as Script
	return _levels_script


func levels_count() -> int:
	var s := _levels()
	if s != null:
		return int(s.call("count"))
	return 60


func level_data(n: int) -> Dictionary:
	var s := _levels()
	if s != null:
		return s.call("get_level", n)
	# Запасной вариант, если Levels недоступен.
	return {"id": n, "cols": 8, "rows": 9, "colors": 4, "moves": 25,
		"layout": PackedStringArray(), "goals": {"c0": 15, "c1": 15}, "stars": [1000, 3000, 6000],
		"difficulty": "normal", "tutorial": "", "carrots_spawn": 0}


static func zone_of(n: int) -> int:
	return int((n - 1) / 10)


static func zone_name(index: int) -> String:
	return Loc.t(String(Palette.zone(index)["name"]))


static func is_bonus_level(data: Dictionary) -> bool:
	return bool(data.get("bonus", false)) or String(data.get("difficulty", "")) == "bonus"


func stars_of(n: int) -> int:
	return int(level_stars.get(str(n), 0))


func is_completed(n: int) -> bool:
	return stars_of(n) > 0


## Следующий непройденный уровень (или последний, если всё пройдено).
func current_level() -> int:
	var total := levels_count()
	for n in range(1, total + 1):
		if not is_completed(n):
			return n
	return total


func max_completed() -> int:
	var best := 0
	for k in level_stars.keys():
		if int(level_stars[k]) > 0:
			best = maxi(best, int(k))
	return best


func levels_done() -> int:
	var cnt := 0
	for k in level_stars.keys():
		if int(level_stars[k]) > 0:
			cnt += 1
	return cnt


func is_unlocked(n: int) -> bool:
	return n >= 1 and n <= levels_count() and (n <= current_level() or is_completed(n))


func total_stars() -> int:
	var s := 0
	for k in level_stars.keys():
		s += int(level_stars[k])
	return s


func three_star_levels() -> int:
	var cnt := 0
	for k in level_stars.keys():
		if int(level_stars[k]) >= 3:
			cnt += 1
	return cnt


func is_fresh() -> bool:
	return level_stars.is_empty() and not bool(seen.get("started", false))


# =====================================================================
# Экономика — чистые функции
# =====================================================================

## Монеты за победу. hard ×2, super_hard ×3, бонус-уровень ×2 +100. Повторное прохождение — четверть.
static func coin_reward(difficulty: String, stars: int, first_win: bool, bonus: bool = false) -> int:
	var base := 50 + 25 * clampi(stars, 1, 3)
	match difficulty:
		"hard":
			base *= 2
		"super_hard":
			base *= 3
	if bonus:
		base = base * 2 + 100
	if not first_win:
		base = maxi(10, base / 4)
	return base


static func streak_tier(streak_value: int) -> int:
	return clampi(streak_value, 0, STREAK_MAX_TIER)


static func streak_gifts(streak_value: int) -> Array:
	return (STREAK_GIFTS[streak_tier(streak_value)] as Array).duplicate()


## Мягкий сброс серии: минус одна ступень, а не ноль.
static func streak_after_loss(streak_value: int) -> int:
	return maxi(0, streak_tier(streak_value) - 1)


static func extra_moves_cost(times_bought: int) -> int:
	return int(EXTRA_MOVES_COSTS[clampi(times_bought, 0, EXTRA_MOVES_COSTS.size() - 1)])


static func building_cost(index: int, stage: int) -> int:
	return 1 + index + stage * 2


static func chest_rewards(kind: String, opened_count: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + opened_count * 7919 + 17
	var out := {}
	var base := 150 if kind == "level" else 120
	out["coins"] = base + rng.randi_range(0, 6) * 25
	var pool: Array[String] = ["hammer", "rake", "pitchfork", "shuffle", "rocket", "bomb", "rainbow"]
	var picks := 2 if kind == "level" else 1
	for i in picks:
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		out[id] = int(out.get(id, 0)) + 1
	return out


# =====================================================================
# Монеты и бустеры
# =====================================================================

func add_coins(amount: int, kind: String = "coins") -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	if amount > 0:
		stats["coins_earned"] = int(stats.get("coins_earned", 0)) + amount
		reward_granted.emit(kind, amount)
	coins_changed.emit(coins)
	_changed()


func spend_coins(amount: int) -> bool:
	if amount <= 0:
		return true
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	_changed()
	return true


func booster_count(id: String) -> int:
	return int(boosters.get(id, 0))


func add_booster(id: String, amount: int) -> void:
	boosters[id] = maxi(0, booster_count(id) + amount)
	if amount > 0:
		reward_granted.emit(id, amount)
	boosters_changed.emit()
	_changed()


## Списать бустер (вызывается, когда Board сообщил booster_consumed).
func consume_booster(id: String) -> bool:
	if booster_count(id) <= 0:
		return false
	boosters[id] = booster_count(id) - 1
	bump_stat("boosters_used")
	boosters_changed.emit()
	_changed()
	return true


func grant(rewards: Dictionary) -> void:
	for k in rewards.keys():
		var amount := int(rewards[k])
		if String(k) == "coins":
			add_coins(amount, "coins")
		else:
			add_booster(String(k), amount)


func is_booster_unlocked(id: String) -> bool:
	if PRE_BOOSTERS.has(id):
		return bool(unlocked.get("pre", false))
	return bool(unlocked.get(id, false))


static func booster_unlock_level(id: String) -> int:
	if PRE_BOOSTERS.has(id):
		return PRE_BOOSTER_UNLOCK
	return int(BOOSTER_UNLOCK.get(id, 1))


## Открывает бустеры, положенные к уровню n (при первом заходе), дарит по 3 штуки.
## Возвращает список открытых id ("pre" — набор пре-бустеров).
func grant_unlocks_for(n: int) -> Array[String]:
	var out: Array[String] = []
	for id in BOOSTERS:
		if n >= int(BOOSTER_UNLOCK[id]) and not bool(unlocked.get(id, false)):
			unlocked[id] = true
			boosters[id] = booster_count(id) + UNLOCK_GIFT
			out.append(id)
	if n >= PRE_BOOSTER_UNLOCK and not bool(unlocked.get("pre", false)):
		unlocked["pre"] = true
		for id in PRE_BOOSTERS:
			boosters[id] = booster_count(id) + UNLOCK_GIFT
		out.append("pre")
	if not out.is_empty():
		boosters_changed.emit()
		_changed()
	return out


# =====================================================================
# Уровень: старт, победа, поражение
# =====================================================================

func farmer_help_available(n: int) -> bool:
	return int(level_losses.get(str(n), 0)) >= FARMER_HELP_LOSSES


func losses_on(n: int) -> int:
	return int(level_losses.get(str(n), 0))


## Готовит запуск уровня: бесплатные пре-бустеры серии + выбранные игроком (списываются),
## +ходы помощи фермера. Возвращает {"pre_boosters": Array, "extra_moves": int, "streak_gifts": Array}.
func prepare_level(n: int, selected: Array, use_help: bool = true) -> Dictionary:
	var gifts := streak_gifts(streak)
	var pre: Array = gifts.duplicate()
	for id in selected:
		var sid := String(id)
		if PRE_BOOSTERS.has(sid) and is_booster_unlocked(sid) and booster_count(sid) > 0:
			boosters[sid] = booster_count(sid) - 1
			bump_stat("boosters_used")
			pre.append(sid)
	var extra := FARMER_HELP_MOVES if (use_help and farmer_help_available(n)) else 0
	seen["started"] = true
	boosters_changed.emit()
	_changed()
	return {"pre_boosters": pre, "extra_moves": extra, "streak_gifts": gifts}


## Победа. Возвращает сводку для экрана победы.
func record_win(n: int, stars: int, score: int) -> Dictionary:
	stars = clampi(stars, 1, 3)
	var prev := stars_of(n)
	var first := prev == 0
	var data := level_data(n)
	var reward := coin_reward(String(data.get("difficulty", "normal")), stars, first, is_bonus_level(data))
	var level_chests_before := chests_available_count("level")
	var star_chests_before := chests_available_count("star")
	level_stars[str(n)] = maxi(prev, stars)
	level_best[str(n)] = maxi(int(level_best.get(str(n), 0)), score)
	level_losses.erase(str(n))
	streak += 1
	bump_stat("wins")
	stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), streak)
	coins += reward
	stats["coins_earned"] = int(stats.get("coins_earned", 0)) + reward
	coins_changed.emit(coins)
	reward_granted.emit("level_win", reward)
	_check_achievements()
	_changed()
	save_game()
	return {
		"level": n, "stars": stars, "prev_stars": prev, "score": score, "coins": reward,
		"first": first, "streak": streak, "streak_tier": streak_tier(streak),
		"level_chest_ready": chests_available_count("level") > level_chests_before,
		"star_chest_ready": chests_available_count("star") > star_chests_before,
		"next_level": current_level(),
	}


## Поражение (игрок сдался после окончания ходов или вышел из начатого уровня).
func record_loss(n: int) -> Dictionary:
	var before := streak
	level_losses[str(n)] = losses_on(n) + 1
	streak = streak_after_loss(streak)
	bump_stat("losses")
	_changed()
	save_game()
	return {"level": n, "streak_before": before, "streak": streak, "losses": losses_on(n),
		"help": farmer_help_available(n)}


# =====================================================================
# Статистика и достижения
# =====================================================================

func bump_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func note_special(kind: String) -> void:
	match kind:
		"rocket_h", "rocket_v", "rocket":
			bump_stat("rocket")
		"bomb":
			bump_stat("bomb")
		"propeller":
			bump_stat("propeller")
		"rainbow":
			bump_stat("rainbow")
		"cross", "big_bomb", "mega", "rocket_bomb", "combo":
			bump_stat("combo")
		_:
			if kind.begins_with("rainbow"):
				bump_stat("rainbow")
				bump_stat("combo")
	_check_achievements()


func note_cascade(level: int) -> void:
	if level > int(stats.get("cascade_max", 0)):
		stats["cascade_max"] = level
		_check_achievements()


func stat_value(key: String) -> int:
	match key:
		"three_star_levels":
			return three_star_levels()
		"levels_done":
			return levels_done()
	return int(stats.get(key, 0))


func achievement_progress(a: Dictionary) -> int:
	return mini(stat_value(String(a["stat"])), int(a["goal"]))


func achievement_status(id: String) -> String:
	return String(achievements_state.get(id, ""))


func _check_achievements() -> void:
	for a in ACHIEVEMENTS:
		var id := String(a["id"])
		if achievements_state.has(id):
			continue
		if stat_value(String(a["stat"])) >= int(a["goal"]):
			achievements_state[id] = "done"
			achievement_unlocked.emit(id)


func achievements_to_claim() -> int:
	var cnt := 0
	for id in achievements_state.keys():
		if String(achievements_state[id]) == "done":
			cnt += 1
	return cnt


func claim_achievement(id: String) -> int:
	if achievement_status(id) != "done":
		return 0
	for a in ACHIEVEMENTS:
		if String(a["id"]) == id:
			achievements_state[id] = "claimed"
			add_coins(int(a["coins"]), "achievement")
			save_game()
			return int(a["coins"])
	return 0


# =====================================================================
# Ежедневный календарь
# =====================================================================

static func today_string() -> String:
	return Time.get_date_string_from_system()


func can_claim_daily(today: String = "") -> bool:
	if today == "":
		today = today_string()
	return String(daily.get("last_date", "")) != today


func daily_day() -> int:
	return int(daily.get("next_day", 0)) % DAILY_REWARDS.size()


func claim_daily(today: String = "") -> Dictionary:
	if today == "":
		today = today_string()
	if not can_claim_daily(today):
		return {}
	var day := daily_day()
	var rewards: Dictionary = (DAILY_REWARDS[day] as Dictionary).duplicate()
	daily["next_day"] = (day + 1) % DAILY_REWARDS.size()
	daily["last_date"] = today
	daily["claims"] = int(daily.get("claims", 0)) + 1
	bump_stat("daily_claims")
	grant(rewards)
	_check_achievements()
	save_game()
	return rewards


# =====================================================================
# Сундуки
# =====================================================================

func chests_available_count(kind: String) -> int:
	var earned := 0
	if kind == "level":
		earned = max_completed() / CHEST_EVERY_LEVELS
	else:
		earned = total_stars() / CHEST_EVERY_STARS
	return maxi(0, earned - int(chests_opened.get(kind, 0)))


func chest_ready() -> String:
	if chests_available_count("level") > 0:
		return "level"
	if chests_available_count("star") > 0:
		return "star"
	return ""


## Прогресс к следующему сундуку: {"value", "goal"}.
func chest_progress(kind: String) -> Dictionary:
	if kind == "level":
		var opened := int(chests_opened.get("level", 0))
		return {"value": clampi(max_completed() - opened * CHEST_EVERY_LEVELS, 0, CHEST_EVERY_LEVELS), "goal": CHEST_EVERY_LEVELS}
	var opened_s := int(chests_opened.get("star", 0))
	return {"value": clampi(total_stars() - opened_s * CHEST_EVERY_STARS, 0, CHEST_EVERY_STARS), "goal": CHEST_EVERY_STARS}


func open_chest(kind: String) -> Dictionary:
	if chests_available_count(kind) <= 0:
		return {}
	var count := int(chests_opened.get(kind, 0))
	var rewards := chest_rewards(kind, count)
	chests_opened[kind] = count + 1
	bump_stat("chests")
	grant(rewards)
	_check_achievements()
	save_game()
	return rewards


# =====================================================================
# Ферма
# =====================================================================

func stars_available() -> int:
	return maxi(0, total_stars() - stars_spent)


func building_stage(index: int) -> int:
	return int(farm.get(String(BUILDINGS[index]["id"]), 0))


func building_next_cost(index: int) -> int:
	var st := building_stage(index)
	if st >= BUILDING_STAGES:
		return 0
	return building_cost(index, st)


## Постройка доступна, когда игрок дошёл до её зоны (или прошёл все уровни).
func building_unlocked(index: int) -> bool:
	if index == 0:
		return true
	return zone_of(current_level()) >= index or levels_done() >= levels_count()


func can_upgrade_building(index: int) -> bool:
	return building_unlocked(index) and building_stage(index) < BUILDING_STAGES \
		and stars_available() >= building_next_cost(index)


func upgrade_building(index: int) -> bool:
	if not can_upgrade_building(index):
		return false
	stars_spent += building_next_cost(index)
	farm[String(BUILDINGS[index]["id"])] = building_stage(index) + 1
	bump_stat("farm_upgrades")
	_check_achievements()
	_changed()
	save_game()
	return true


func farm_upgrades_total() -> int:
	var s := 0
	for i in BUILDINGS.size():
		s += building_stage(i)
	return s


# =====================================================================
# Настройки и флаги
# =====================================================================

func setting(key: String) -> Variant:
	return settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	settings_changed.emit()
	save_game()


## true, пока игрок не выбрал язык: main.gd покажет окно выбора (первый запуск).
func needs_language_choice() -> bool:
	return Loc.forced == "" and String(setting("lang")) == ""


## Запомнить язык интерфейса ("ru" / "en" / "es") и сразу включить его.
func set_language(code: String) -> void:
	if not (code in Loc.LANGS):
		return
	set_setting("lang", code)
	Loc.apply(code)


func anim_speed() -> float:
	return float(setting("anim_speed"))


func mark_seen(key: String) -> void:
	seen[key] = true
	queue_save()


func was_seen(key: String) -> bool:
	return bool(seen.get(key, false))


func claim_welcome_gift() -> int:
	var g := welcome_gift
	if g <= 0:
		return 0
	welcome_gift = 0
	add_coins(g, "welcome_gift")
	save_game()
	return g


# =====================================================================
# Публичный профиль (Bridge)
# =====================================================================

func to_public_dict() -> Dictionary:
	var b := {}
	for id in ALL_BOOSTERS:
		b[id] = booster_count(id)
	var lvl := current_level()
	var z := zone_of(lvl)
	return {
		"coins": coins,
		"level": lvl,
		"max_level": max_completed(),
		"total_stars": total_stars(),
		"streak": streak,
		"boosters": b,
		"zone": {"index": z, "name": zone_name(z)},
		"levels_count": levels_count(),
	}


# =====================================================================
# Сохранение
# =====================================================================

func _reset_state() -> void:
	coins = 0
	level_stars = {}
	level_best = {}
	level_losses = {}
	boosters = {}
	for id in ALL_BOOSTERS:
		boosters[id] = 0
	unlocked = {}
	streak = 0
	stats = {}
	achievements_state = {}
	daily = {"next_day": 0, "last_date": "", "claims": 0}
	chests_opened = {"level": 0, "star": 0}
	farm = {}
	stars_spent = 0
	seen = {}
	welcome_gift = 0


func to_save_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"coins": coins,
		"level_stars": level_stars,
		"level_best": level_best,
		"level_losses": level_losses,
		"boosters": boosters,
		"unlocked": unlocked,
		"streak": streak,
		"stats": stats,
		"achievements": achievements_state,
		"daily": daily,
		"chests_opened": chests_opened,
		"farm": farm,
		"stars_spent": stars_spent,
		"settings": settings,
		"seen": seen,
		"welcome_gift": welcome_gift,
		"migrated_old_save": migrated_old_save,
		"saved_at": int(Time.get_unix_time_from_system()),
	}


# ---------- типобезопасное чтение сохранения ----------

static func _as_int(v: Variant, def: int = 0) -> int:
	match typeof(v):
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return int(v) if is_finite(v) else def
		TYPE_BOOL:
			return 1 if v else 0
		TYPE_STRING, TYPE_STRING_NAME:
			var t := String(v).strip_edges()
			if t.is_valid_int():
				return t.to_int()
			if t.is_valid_float():
				return int(t.to_float())
	return def


static func _as_float(v: Variant, def: float = 0.0) -> float:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return float(v) if is_finite(float(v)) else def
		TYPE_STRING, TYPE_STRING_NAME:
			if String(v).is_valid_float():
				return String(v).to_float()
	return def


static func _as_bool(v: Variant, def: bool = false) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return v
		TYPE_INT, TYPE_FLOAT:
			return float(v) != 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			var t := String(v).strip_edges().to_lower()
			if t in ["true", "1", "on", "yes", "да", "вкл"]:
				return true
			if t in ["false", "0", "off", "no", "нет", "выкл", ""]:
				return false
	return def


static func _as_str(v: Variant, def: String = "") -> String:
	if typeof(v) == TYPE_STRING or typeof(v) == TYPE_STRING_NAME:
		return String(v)
	return def


static func _as_dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## Словарь "ключ" -> неотрицательное целое (мусорные значения отбрасываются).
static func _int_dict(v: Variant, lo: int = 0, hi: int = 1 << 30) -> Dictionary:
	var out := {}
	for k in _as_dict(v).keys():
		var val: Variant = v[k]
		var t := typeof(val)
		if t == TYPE_INT or t == TYPE_FLOAT or ((t == TYPE_STRING) and String(val).is_valid_float()):
			out[str(k)] = clampi(_as_int(val), lo, hi)
	return out


static func _bool_dict(v: Variant) -> Dictionary:
	var out := {}
	for k in _as_dict(v).keys():
		if _as_bool(v[k]):
			out[str(k)] = true
	return out


func from_save_dict(d: Dictionary) -> void:
	_reset_state()
	coins = maxi(0, _as_int(d.get("coins", 0)))
	level_stars = _int_dict(d.get("level_stars", {}), 0, 3)
	for k in level_stars.keys():
		if int(level_stars[k]) <= 0 or not String(k).is_valid_int():
			level_stars.erase(k)
	level_best = _int_dict(d.get("level_best", {}))
	level_losses = _int_dict(d.get("level_losses", {}))
	var b := _int_dict(d.get("boosters", {}), 0, 9999)
	for id in ALL_BOOSTERS:
		boosters[id] = int(b.get(id, 0))
	unlocked = _bool_dict(d.get("unlocked", {}))
	streak = maxi(0, _as_int(d.get("streak", 0)))
	stats = _int_dict(d.get("stats", {}))
	achievements_state = {}
	var ach := _as_dict(d.get("achievements", {}))
	for k in ach.keys():
		var st_v := _as_str(ach[k])
		if st_v == "done" or st_v == "claimed":
			achievements_state[str(k)] = st_v
	var dd := _as_dict(d.get("daily", {}))
	daily = {"next_day": posmod(_as_int(dd.get("next_day", 0)), DAILY_REWARDS.size()),
		"last_date": _as_str(dd.get("last_date", "")), "claims": maxi(0, _as_int(dd.get("claims", 0)))}
	var co := _as_dict(d.get("chests_opened", {}))
	chests_opened = {"level": maxi(0, _as_int(co.get("level", 0))), "star": maxi(0, _as_int(co.get("star", 0)))}
	farm = _int_dict(d.get("farm", {}), 0, BUILDING_STAGES)
	stars_spent = maxi(0, _as_int(d.get("stars_spent", 0)))
	settings = DEFAULT_SETTINGS.duplicate()
	var st := _as_dict(d.get("settings", {}))
	settings["sound"] = _as_bool(st.get("sound", true), true)
	settings["music"] = _as_bool(st.get("music", true), true)
	settings["shake"] = _as_bool(st.get("shake", true), true)
	var spd := _as_float(st.get("anim_speed", 1.0), 1.0)
	settings["anim_speed"] = spd if spd in [1.0, 1.5, 2.0] else 1.0
	var lg := _as_str(st.get("lang", ""))
	settings["lang"] = lg if lg in Loc.LANGS else ""
	Loc.apply(String(settings["lang"]))
	seen = _bool_dict(d.get("seen", {}))
	welcome_gift = clampi(_as_int(d.get("welcome_gift", 0)), 0, WELCOME_GIFT_CAP)
	migrated_old_save = _as_bool(d.get("migrated_old_save", false))


const SAVE_TMP_SUFFIX := ".tmp"
const SAVE_BAK_SUFFIX := ".bak"


static func _read_save_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data if json.data is Dictionary else null


## Атомарное сохранение: пишем во временный файл, прежний сейв уходит в .bak, затем rename.
## Нечитаемый сейв никогда не затирается без копии (.corrupt).
func save_game() -> void:
	_save_queued = false
	if not save_enabled:
		return
	var abs_path := ProjectSettings.globalize_path(SAVE_PATH)
	var tmp := abs_path + SAVE_TMP_SUFFIX
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Game: не удалось сохранить профиль")
		return
	f.store_string(JSON.stringify(to_save_dict()))
	f.flush()
	f.close()
	if FileAccess.file_exists(SAVE_PATH):
		if _read_save_file(SAVE_PATH) != null:
			DirAccess.remove_absolute(abs_path + SAVE_BAK_SUFFIX)
			DirAccess.rename_absolute(abs_path, abs_path + SAVE_BAK_SUFFIX)
		else:
			_backup_corrupt()
	if DirAccess.rename_absolute(tmp, abs_path) != OK:
		# запасной путь: прямая запись
		var f2 := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f2 != null:
			f2.store_string(FileAccess.get_file_as_string(tmp))
			f2.close()
		DirAccess.remove_absolute(tmp)


func _backup_corrupt() -> void:
	var abs_path := ProjectSettings.globalize_path(SAVE_PATH)
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var dst := abs_path + ".corrupt-%d" % int(Time.get_unix_time_from_system())
	DirAccess.copy_absolute(abs_path, dst)
	push_warning("Game: сохранение повреждено, копия: " + dst)


func queue_save() -> void:
	if _save_queued:
		return
	_save_queued = true
	call_deferred("save_game")


func load_game() -> void:
	var data: Variant = _read_save_file(SAVE_PATH)
	if data == null and FileAccess.file_exists(SAVE_PATH):
		_backup_corrupt()
	if data == null:
		# прерванная запись: свежий .tmp, иначе предыдущая версия .bak
		data = _read_save_file(SAVE_PATH + SAVE_TMP_SUFFIX)
		if data == null:
			data = _read_save_file(SAVE_PATH + SAVE_BAK_SUFFIX)
		if data != null:
			print("Game: основной сейв недоступен, загружена резервная копия")
	if data is Dictionary:
		from_save_dict(data)
	migrate_old_save()
	_check_achievements()
	Loc.apply(String(setting("lang")))
	profile_changed.emit()


## Однократно превращает монеты старой idle-версии в приветственный подарок.
func migrate_old_save() -> int:
	if migrated_old_save or not FileAccess.file_exists(OLD_SAVE_PATH):
		return 0
	var parsed: Variant = _read_save_file(OLD_SAVE_PATH)
	var old_coins := 0
	if parsed is Dictionary:
		old_coins = _as_int((parsed as Dictionary).get("coins", 0))
	migrated_old_save = true
	var gift := clampi(old_coins, WELCOME_GIFT_MIN, WELCOME_GIFT_CAP)
	welcome_gift += gift
	save_game()
	return gift


## Полный сброс прогресса (настройки и факт миграции сохраняются).
func reset() -> void:
	var keep_settings := settings.duplicate()
	var keep_migrated := migrated_old_save
	_reset_state()
	settings = keep_settings
	migrated_old_save = keep_migrated
	save_game()
	coins_changed.emit(coins)
	boosters_changed.emit()
	profile_changed.emit()


func _changed() -> void:
	profile_changed.emit()
	queue_save()
