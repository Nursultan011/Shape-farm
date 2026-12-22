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
signal quest_completed(index: int)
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
## Дела на участках: что сделает каждая ступень (сами предметы — FarmLayout.STEPS).
const BUILDING_STEPS := {
	"barn": ["Построить амбар", "Посеять пшеницу", "Завести коровок", "Расширить амбар", "Посадить кукурузу и клумбу"],
	"coop": ["Построить курятник", "Посадить клубнику", "Огородить птичий двор", "Расширить курятник", "Посадить капусту и клумбу"],
	"mill": ["Построить мельницу", "Посадить подсолнухи", "Завести овечек", "Надстроить мельницу", "Засеять второе поле"],
	"greenhouse": ["Построить теплицу", "Посадить тыквы", "Открыть ярмарочный прилавок", "Расширить теплицу", "Посадить морковку и клумбу"],
	"apiary": ["Поставить пасеку", "Посадить лаванду", "Разбить цветущий луг", "Расширить пасеку", "Посадить подсолнухи для пчёл"],
	"dairy": ["Построить сыроварню", "Вырастить волшебные грибы", "Завести молочных коров", "Расширить сыроварню", "Посадить лаванду и клумбу"],
	"windmill": ["Построить ветряк", "Посадить зимнюю капусту", "Сделать снежный дворик", "Надстроить ветряк", "Украсить зимний уголок"],
	"fountain": ["Построить фонтан", "Разбить цветник", "Сделать живой уголок", "Украсить фонтан", "Зажечь фонари"],
}
const BUILDING_STYLES := 3       ## сколько видов на выбор у каждой постройки
const BUILDING_STAGES := 5
const STAR_STAGES := 3          ## первые ступени покупаются за звёзды, остальные — за монеты

## Постройки, которые раз в день дают подарок (собирается тапом на ферме, пропуск дня ничего не отнимает).
const INCOME_BUILDINGS := ["coop", "greenhouse", "fountain"]
const COOP_COINS := 30          ## × ступень
const BARN_WIN_PCT := 5         ## × ступень: +% монет за победу
const MILL_CHEST_COINS := 25    ## × ступень: + монеты в каждом сундуке, и ещё +1 бустер
const DAIRY_QUEST_PCT := 10     ## × ступень: +% к наградам заданий
const WINDMILL_SHOP_PCT := 4    ## × ступень: скидка в магазине

## Магазин: цены бустеров в монетах.
const SHOP_PRICES := {"hammer": 250, "rake": 350, "pitchfork": 350, "shuffle": 200, "rocket": 300, "bomb": 350, "rainbow": 500}

## Украшения фермы (покупаются один раз за монеты, места на ферме — FarmWorld.SPOTS).
const DECOR := [
	{"id": "flowers", "name": "Клумбы", "price": 150},
	{"id": "fence", "name": "Заборчик", "price": 250},
	{"id": "bench", "name": "Скамейка", "price": 250},
	{"id": "trees", "name": "Яблони", "price": 350},
	{"id": "scarecrow", "name": "Пугало", "price": 350},
	{"id": "sheep", "name": "Овечки", "price": 400},
	{"id": "lanterns", "name": "Фонарики", "price": 400},
	{"id": "pig", "name": "Поросёнок", "price": 450},
	{"id": "well", "name": "Колодец", "price": 500},
	{"id": "cow", "name": "Коровка", "price": 600},
	{"id": "dog", "name": "Пёсик", "price": 700},
	{"id": "pond", "name": "Пруд с утками", "price": 900},
	{"id": "tractor", "name": "Трактор", "price": 1200},
	{"id": "balloon", "name": "Воздушный шар", "price": 1600},
	{"id": "rainbow_arc", "name": "Радуга в небе", "price": 2500},
	{"id": "statue", "name": "Золотая звезда", "price": 4000},
]

## Ежедневные задания: три в день, одинаковые для даты. group — чтобы не повторялись похожие.
const QUESTS_PER_DAY := 3
const QUEST_CHEST_COINS := 200
const QUEST_POOL := [
	{"id": "win", "group": "win", "text": "Пройди уровни: %d", "icon": "trophy", "goals": [2, 3], "min_level": 1, "coins": 100},
	{"id": "win3", "group": "win", "text": "Победы на 3 звезды: %d", "icon": "star", "goals": [1, 2], "min_level": 4, "coins": 120},
	{"id": "c0", "group": "color", "text": "Собери сердечки: %d", "icon": "goal:c0", "goals": [60, 90], "min_level": 1, "coins": 80},
	{"id": "c1", "group": "color", "text": "Собери синие квадраты: %d", "icon": "goal:c1", "goals": [60, 90], "min_level": 1, "coins": 80},
	{"id": "c2", "group": "color", "text": "Собери листики: %d", "icon": "goal:c2", "goals": [60, 90], "min_level": 1, "coins": 80},
	{"id": "c3", "group": "color", "text": "Собери жёлтые ромбы: %d", "icon": "goal:c3", "goals": [60, 90], "min_level": 1, "coins": 80},
	{"id": "cascade", "group": "cascade", "text": "Сделай каскады: %d", "icon": "flame", "goals": [5, 8], "min_level": 1, "coins": 80},
	{"id": "rocket", "group": "rocket", "text": "Запусти ракеты: %d", "icon": "rocket", "goals": [5, 8], "min_level": 4, "coins": 80},
	{"id": "bomb", "group": "bomb", "text": "Взорви бомбы: %d", "icon": "bomb", "goals": [3, 5], "min_level": 5, "coins": 90},
	{"id": "propeller", "group": "propeller", "text": "Запусти пропеллеры: %d", "icon": "propeller", "goals": [3, 5], "min_level": 6, "coins": 90},
	{"id": "rainbow", "group": "rainbow", "text": "Взорви радужные шары: %d", "icon": "rainbow", "goals": [1, 2], "min_level": 8, "coins": 120},
	{"id": "booster", "group": "booster", "text": "Используй бустеры: %d", "icon": "hammer", "goals": [1, 2], "min_level": 8, "coins": 80},
	{"id": "combo", "group": "combo", "text": "Соедини супер-фигурки: %d", "icon": "shuffle", "goals": [1, 2], "min_level": 12, "coins": 120},
]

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
var decor := {}                # id украшения -> true
var farm_styles := {}          # id постройки -> выбранный вид 0..2
var farm_income := {}          # id постройки -> дата последнего сбора
var bees := {"date": "", "used": 0}   # сколько пропеллеров пасека уже подарила сегодня
var quests := {"date": "", "list": [], "chest": false}
var today_override := ""       # тесты: подменить «сегодня»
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


## Цена следующей ступени: 0..2 — звёзды, 3..4 — монеты (см. building_next_currency).
static func building_cost(index: int, stage: int) -> int:
	if stage >= STAR_STAGES:
		return (400 + 100 * index) * (stage - STAR_STAGES + 1)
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
	quest_event("booster")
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
			quest_event("booster")
			pre.append(sid)
	var bee_gift := propellers_left() > 0
	if bee_gift:
		bees = {"date": today(), "used": propellers_used() + 1}
		pre.append("propeller")
	var extra := FARMER_HELP_MOVES if (use_help and farmer_help_available(n)) else 0
	seen["started"] = true
	boosters_changed.emit()
	_changed()
	return {"pre_boosters": pre, "extra_moves": extra, "streak_gifts": gifts, "bee_gift": bee_gift}


## Победа. Возвращает сводку для экрана победы.
func record_win(n: int, stars: int, score: int) -> Dictionary:
	stars = clampi(stars, 1, 3)
	var prev := stars_of(n)
	var first := prev == 0
	var data := level_data(n)
	var reward := coin_reward(String(data.get("difficulty", "normal")), stars, first, is_bonus_level(data))
	var barn_bonus := roundi(reward * barn_win_pct() / 100.0)
	reward += barn_bonus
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
	quest_event("win")
	if stars >= 3:
		quest_event("win3")
	_check_achievements()
	_changed()
	save_game()
	return {
		"level": n, "stars": stars, "prev_stars": prev, "score": score, "coins": reward, "barn_bonus": barn_bonus,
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
			quest_event("rocket")
		"bomb", "propeller", "rainbow":
			quest_event(kind)
		"cross", "big_bomb", "mega", "rocket_bomb", "combo":
			quest_event("combo")
		_:
			if kind.begins_with("rainbow"):
				quest_event("rainbow")
				quest_event("combo")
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


## Собранные на поле фигурки: {цвет: количество}.
func note_pieces(counts: Dictionary) -> void:
	for c in counts.keys():
		quest_event("c%d" % int(c), int(counts[c]))


func note_cascade(level: int) -> void:
	quest_event("cascade")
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
	var mill := building_stage_by_id("mill")
	if mill > 0:
		rewards["coins"] = int(rewards.get("coins", 0)) + mill * MILL_CHEST_COINS
		var extra := ALL_BOOSTERS[(count * 3 + (1 if kind == "star" else 0)) % ALL_BOOSTERS.size()]
		rewards[extra] = int(rewards.get(extra, 0)) + 1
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
	if not building_unlocked(index) or building_stage(index) >= BUILDING_STAGES:
		return false
	var have := stars_available() if building_next_currency(index) == "star" else coins
	return have >= building_next_cost(index)


func upgrade_building(index: int) -> bool:
	if not can_upgrade_building(index):
		return false
	var cost := building_next_cost(index)
	if building_next_currency(index) == "star":
		stars_spent += cost
	elif not spend_coins(cost):
		return false
	farm[String(BUILDINGS[index]["id"])] = building_stage(index) + 1
	bump_stat("farm_upgrades")
	_check_achievements()
	_changed()
	save_game()
	return true


## Название дела для ступени stage (1..5).
func step_name(index: int, stage: int) -> String:
	return String(BUILDING_STEPS[String(BUILDINGS[index]["id"])][clampi(stage, 1, BUILDING_STAGES) - 1])


func building_style(index: int) -> int:
	return clampi(int(farm_styles.get(String(BUILDINGS[index]["id"]), 0)), 0, BUILDING_STYLES - 1)


## Вид постройки можно менять бесплатно и когда угодно.
func set_building_style(index: int, style: int) -> void:
	farm_styles[String(BUILDINGS[index]["id"])] = clampi(style, 0, BUILDING_STYLES - 1)
	_changed()


func building_next_currency(index: int) -> String:
	return "star" if building_stage(index) < STAR_STAGES else "coin"


func building_index(id: String) -> int:
	for i in BUILDINGS.size():
		if String(BUILDINGS[i]["id"]) == id:
			return i
	return -1


func building_stage_by_id(id: String) -> int:
	return int(farm.get(id, 0))


# ---------- бонусы построек ----------

func barn_win_pct() -> int:
	return building_stage_by_id("barn") * BARN_WIN_PCT


func quest_bonus_pct() -> int:
	return building_stage_by_id("dairy") * DAIRY_QUEST_PCT


func shop_discount_pct() -> int:
	return building_stage_by_id("windmill") * WINDMILL_SHOP_PCT


func propellers_used() -> int:
	return int(bees.get("used", 0)) if String(bees.get("date", "")) == today() else 0


## Сколько пропеллеров пасека ещё подарит сегодня (по одному на старт уровня).
func propellers_left() -> int:
	return maxi(0, building_stage_by_id("apiary") - propellers_used())


## Что даёт постройка на ступени stage (для окна постройки).
func building_bonus_text(index: int, stage: int) -> String:
	if stage <= 0:
		return Loc.t("Пока ничего — построй её!")
	var amount := gift_count(stage)
	match String(BUILDINGS[index]["id"]):
		"barn": return Loc.t("+%d%% монет за каждую победу") % (stage * BARN_WIN_PCT)
		"coop": return Loc.t("%d монет каждый день") % (stage * COOP_COINS)
		"mill": return Loc.t("+1 бустер и +%d монет в каждом сундуке") % (stage * MILL_CHEST_COINS)
		"greenhouse": return Loc.t("Бустеры для уровня каждый день: %d") % amount
		"apiary": return Loc.t("Пропеллер на старте, раз в день: %d") % stage
		"dairy": return Loc.t("+%d%% к наградам за задания") % (stage * DAIRY_QUEST_PCT)
		"windmill": return Loc.t("Скидка в магазине: %d%%") % (stage * WINDMILL_SHOP_PCT)
		"fountain": return Loc.t("Стартовые бустеры каждый день: %d") % amount
	return ""


static func gift_count(stage: int) -> int:
	return 2 if stage >= 4 else 1


# ---------- ежедневный сбор ----------

func today() -> String:
	return today_override if today_override != "" else today_string()


## Номер дня — чтобы подарки построек чередовались.
func _day_number() -> int:
	return int(Time.get_unix_time_from_datetime_string(today() + "T00:00:00") / 86400.0)


func income_ready(index: int) -> bool:
	var id := String(BUILDINGS[index]["id"])
	return id in INCOME_BUILDINGS and building_stage(index) > 0 and String(farm_income.get(id, "")) != today()


func income_ready_count() -> int:
	var n := 0
	for i in BUILDINGS.size():
		if income_ready(i):
			n += 1
	return n


## Подарок постройки на сегодня.
func income_of(index: int) -> Dictionary:
	var st := building_stage(index)
	if st <= 0:
		return {}
	match String(BUILDINGS[index]["id"]):
		"coop":
			return {"coins": st * COOP_COINS}
		"greenhouse":
			return {BOOSTERS[posmod(_day_number(), BOOSTERS.size())]: gift_count(st)}
		"fountain":
			return {PRE_BOOSTERS[posmod(_day_number(), PRE_BOOSTERS.size())]: gift_count(st)}
	return {}


func collect_income(index: int) -> Dictionary:
	if not income_ready(index):
		return {}
	var rewards := income_of(index)
	farm_income[String(BUILDINGS[index]["id"])] = today()
	grant(rewards)
	_changed()
	save_game()
	return rewards


# =====================================================================
# Магазин и украшения
# =====================================================================

## Цена со скидкой Ветряка, округлённая до 5 монет.
func shop_price(base: int) -> int:
	return int(ceil(base * (100 - shop_discount_pct()) / 500.0)) * 5


func buy_booster(id: String) -> bool:
	if not SHOP_PRICES.has(id) or not is_booster_unlocked(id):
		return false
	if not spend_coins(shop_price(int(SHOP_PRICES[id]))):
		return false
	add_booster(id, 1)
	save_game()
	return true


func has_decor(id: String) -> bool:
	return bool(decor.get(id, false))


func buy_decor(id: String) -> bool:
	if has_decor(id):
		return false
	for it in DECOR:
		if String(it["id"]) == id:
			if not spend_coins(shop_price(int(it["price"]))):
				return false
			decor[id] = true
			_changed()
			save_game()
			return true
	return false


# =====================================================================
# Ежедневные задания
# =====================================================================

static func quest_def(id: String) -> Dictionary:
	for q in QUEST_POOL:
		if String(q["id"]) == id:
			return q
	return {}


func _read_quests(d: Dictionary) -> Dictionary:
	var out := {"date": _as_str(d.get("date", "")), "list": [], "chest": _as_bool(d.get("chest", false))}
	var raw: Variant = d.get("list", [])
	if raw is Array:
		for e in raw:
			var q := _as_dict(e)
			var id := _as_str(q.get("id", ""))
			var goal := _as_int(q.get("goal", 0))
			if quest_def(id).is_empty() or goal <= 0:
				continue
			out["list"].append({"id": id, "goal": goal, "progress": clampi(_as_int(q.get("progress", 0)), 0, goal),
				"claimed": _as_bool(q.get("claimed", false))})
	if (out["list"] as Array).size() != QUESTS_PER_DAY:
		return {"date": "", "list": [], "chest": false}
	return out


## Задания на сегодня. При смене дня выполненное, но не забранное, начисляется само.
func ensure_quests() -> void:
	var day := today()
	if String(quests.get("date", "")) == day:
		return
	var leftover := {}
	for i in (quests["list"] as Array).size():
		if quest_done(i) and not bool(quests["list"][i]["claimed"]):
			leftover["coins"] = int(leftover.get("coins", 0)) + quest_reward(i)
	if quest_chest_ready():
		for k in quest_chest_rewards().keys():
			leftover[k] = int(leftover.get(k, 0)) + int(quest_chest_rewards()[k])
	quests = {"date": day, "list": _make_quests(day), "chest": false}
	if not leftover.is_empty():
		grant(leftover)
	queue_save()


func _make_quests(day: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("quests:" + day)
	var lvl := current_level()
	var pool: Array = QUEST_POOL.filter(func(q: Dictionary) -> bool: return lvl >= int(q["min_level"]))
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	# первое задание всегда про победы, остальные — из разных групп
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["group"] == "win" and b["group"] != "win")
	var out: Array = []
	var groups := {}
	for q in pool:
		if groups.has(q["group"]) or out.size() >= QUESTS_PER_DAY:
			continue
		groups[q["group"]] = true
		var goals: Array = q["goals"]
		var hard := lvl >= 15 and rng.randf() < 0.5
		out.append({"id": q["id"], "goal": int(goals[1 if hard else 0]), "progress": 0, "claimed": false})
	return out


func quest_event(kind: String, amount: int = 1) -> void:
	ensure_quests()
	for i in (quests["list"] as Array).size():
		var q: Dictionary = quests["list"][i]
		if String(q["id"]) != kind or int(q["progress"]) >= int(q["goal"]):
			continue
		q["progress"] = mini(int(q["goal"]), int(q["progress"]) + amount)
		if int(q["progress"]) >= int(q["goal"]):
			quest_completed.emit(i)
			queue_save()


func quest_done(i: int) -> bool:
	var q: Dictionary = quests["list"][i]
	return int(q["progress"]) >= int(q["goal"])


## Награда за задание с бонусом Сыроварни.
func quest_reward(i: int) -> int:
	return _with_quest_bonus(int(quest_def(String(quests["list"][i]["id"])).get("coins", 80)))


func _with_quest_bonus(v: int) -> int:
	return roundi(v * (100 + quest_bonus_pct()) / 100.0)


func claim_quest(i: int) -> int:
	if i < 0 or i >= (quests["list"] as Array).size() or not quest_done(i) or bool(quests["list"][i]["claimed"]):
		return 0
	var amount := quest_reward(i)
	quests["list"][i]["claimed"] = true
	bump_stat("quests_done")
	add_coins(amount, "quest")
	save_game()
	return amount


## Сундук дня: открыт, когда выполнены все три задания.
func quest_chest_ready() -> bool:
	var n := (quests["list"] as Array).size()
	if n == 0 or bool(quests.get("chest", false)):
		return false
	for i in n:
		if not quest_done(i):
			return false
	return true


func quest_chest_rewards() -> Dictionary:
	var out := {"coins": _with_quest_bonus(QUEST_CHEST_COINS)}
	var open := ALL_BOOSTERS.filter(func(id: String) -> bool: return is_booster_unlocked(id))
	if open.is_empty():
		out["coins"] = int(out["coins"]) + 100
	else:
		out[open[posmod(hash("chest:" + String(quests["date"])), open.size())]] = 1
	return out


func claim_quest_chest() -> Dictionary:
	if not quest_chest_ready():
		return {}
	var rewards := quest_chest_rewards()
	quests["chest"] = true
	grant(rewards)
	save_game()
	return rewards


func quests_to_claim() -> int:
	ensure_quests()
	var n := 1 if quest_chest_ready() else 0
	for i in (quests["list"] as Array).size():
		if quest_done(i) and not bool(quests["list"][i]["claimed"]):
			n += 1
	return n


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
	decor = {}
	farm_income = {}
	farm_styles = {}
	bees = {"date": "", "used": 0}
	quests = {"date": "", "list": [], "chest": false}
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
		"decor": decor,
		"farm_income": farm_income,
		"farm_styles": farm_styles,
		"bees": bees,
		"quests": quests,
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
	var owned := _bool_dict(d.get("decor", {}))
	for it in DECOR:
		if owned.has(String(it["id"])):
			decor[String(it["id"])] = true
	farm_styles = _int_dict(d.get("farm_styles", {}), 0, BUILDING_STYLES - 1)
	var inc := _as_dict(d.get("farm_income", {}))
	for id in INCOME_BUILDINGS:
		if inc.has(id):
			farm_income[id] = _as_str(inc[id])
	var bd := _as_dict(d.get("bees", {}))
	bees = {"date": _as_str(bd.get("date", "")), "used": maxi(0, _as_int(bd.get("used", 0)))}
	quests = _read_quests(_as_dict(d.get("quests", {})))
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
