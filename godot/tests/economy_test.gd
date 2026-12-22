extends Node
## Монеты, украшения, бонусы построек и ежедневные задания (без графики).
## Запуск: godot --headless --path . tests/economy_test.tscn

const LOC_DATA := preload("res://scripts/core/loc_data.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	Game.save_enabled = false
	Game.reset()
	Game.today_override = "2026-12-22"

	print("[магазин]")
	Game.coins = 249
	Game.grant_unlocks_for(20)
	check(not Game.buy_booster("hammer") and Game.coins == 249, "не хватает монет — покупки нет")
	Game.coins = 1000
	var had := Game.booster_count("hammer")
	check(Game.buy_booster("hammer") and Game.booster_count("hammer") == had + 1 and Game.coins == 750, "молоток куплен за 250")
	check(Game.buy_decor("flowers") and Game.coins == 600, "клумбы куплены")
	check(not Game.buy_decor("flowers") and Game.coins == 600, "второй раз не купить")
	check(not Game.buy_decor("нет такого"), "неизвестное украшение")
	Game.farm["windmill"] = 5
	check(Game.shop_price(250) == 200, "скидка Ветряка 20%")
	Game.farm = {}
	for it in Game.DECOR:
		check(FarmArt.has(FarmArt.DECOR_ICON[it["id"]]) and not FarmWorld.spots(it["id"]).is_empty(), "рисунок и место: %s" % it["id"])

	print("[постройки]")
	for n in range(1, 31):
		Game.level_stars[str(n)] = 3
	for k in 3:
		check(Game.building_next_currency(0) == "star" and Game.upgrade_building(0), "ступень %d за звёзды" % (k + 1))
	var spent := Game.stars_spent
	Game.coins = 399
	check(Game.building_next_currency(0) == "coin" and not Game.upgrade_building(0), "ступень 4 стоит монеты")
	Game.coins = 1200
	check(Game.upgrade_building(0) and Game.upgrade_building(0) and Game.coins == 0 and Game.stars_spent == spent, "ступени 4 и 5")
	check(not Game.upgrade_building(0), "дальше пятой некуда")
	var r := Game.record_win(1, 3, 100)
	check(int(r["barn_bonus"]) == roundi((int(r["coins"]) - int(r["barn_bonus"])) * 0.25), "Амбар: +25% за победу")
	Game.farm["coop"] = 2
	var c := Game.coins
	check(Game.collect_income(1) == {"coins": 60} and Game.coins == c + 60, "Курятник: 60 монет")
	check(Game.collect_income(1).is_empty(), "только раз в день")
	Game.today_override = "2026-12-23"
	check(Game.income_ready(1), "завтра снова готов")
	Game.farm["apiary"] = 2
	var got := [0, 0, 0].map(func(_x: int) -> bool: return Game.prepare_level(2, [], false)["bee_gift"])
	check(got == [true, true, false], "Пасека: два пропеллера в день")
	Game.farm["mill"] = 2
	var base := Game.chest_rewards("level", int(Game.chests_opened["level"]))
	var opened := Game.open_chest("level")
	check(int(opened["coins"]) == int(base["coins"]) + 50, "Мельница: +50 монет в сундуке")

	Game.set_building_style(0, 2)
	check(Game.building_style(0) == 2 and Game.building_style(1) == 0, "вид постройки выбирается")
	for i in Game.BUILDINGS.size():
		var id := String(Game.BUILDINGS[i]["id"])
		var ok: bool = FarmLayout.STEPS[i].size() == 5
		for v in [1, 2]:
			for st in Game.BUILDING_STYLES:
				ok = ok and ResourceLoader.exists("res://art/farm/buildings/b_%s_%d_%d.png" % [id, v, st]) and FarmLayout.BUILDINGS.has("b_%s_%d_%d" % [id, v, st])
		for k in range(1, 6):
			ok = ok and LOC_DATA.T.has(Game.step_name(i, k))
		check(ok, "участок %s: ступени, все виды и переводы на месте" % id)
	var bad: Array = []
	for group in [FarmLayout.STEPS, FarmLayout.RUINS, FarmLayout.WILD]:
		for z in group:
			for d in z:
				for e in (d if d.size() > 0 and d[0] is Array else ([] if d.is_empty() else [d])):
					if not FarmArt.has(e[0]):
						bad.append(e[0])
	check(bad.is_empty(), "у всех предметов есть рисунок %s" % [bad])

	print("[задания]")
	Game.quests = {"date": "", "list": [], "chest": false}
	Game.ensure_quests()
	var ids: Array = Game.quests["list"].map(func(q: Dictionary) -> String: return q["id"])
	check(ids.size() == 3, "три задания: %s" % [ids])
	Game.quests["date"] = ""
	Game.ensure_quests()
	check(Game.quests["list"].map(func(q: Dictionary) -> String: return q["id"]) == ids, "для даты набор один и тот же")
	for lvl in [1, 4, 8, 20, 60]:
		Game.level_stars = {}
		for n in range(1, lvl):
			Game.level_stars[str(n)] = 1
		var ok := true
		for d in 40:
			var list := Game._make_quests("2027-01-%02d" % (d + 1))
			var groups := {}
			for q in list:
				groups[Game.quest_def(q["id"])["group"]] = true
				ok = ok and int(Game.quest_def(q["id"])["min_level"]) <= Game.current_level()
			ok = ok and list.size() == 3 and groups.size() == 3
		check(ok, "уровень %d: всегда три разных посильных задания" % lvl)
	Game.farm = {}
	Game.quests = {"date": Game.today(), "chest": false, "list": [
		{"id": "c2", "goal": 5, "progress": 0, "claimed": false},
		{"id": "rocket", "goal": 1, "progress": 0, "claimed": false},
		{"id": "cascade", "goal": 1, "progress": 0, "claimed": false}]}
	Game.note_pieces({2: 3, 0: 9})
	check(Game.quests["list"][0]["progress"] == 3 and Game.claim_quest(0) == 0, "листики считаются, награда рано")
	Game.note_pieces({2: 9})
	c = Game.coins
	check(Game.claim_quest(0) == 80 and Game.coins == c + 80 and Game.claim_quest(0) == 0, "награда выдаётся один раз")
	check(Game.claim_quest_chest().is_empty(), "сундук закрыт")
	Game.note_special("rocket_h")
	Game.note_cascade(2)
	check(Game.quest_chest_ready() and Game.quests_to_claim() == 3, "всё выполнено")

	print("[сохранение]")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save_dict()))
	Game.reset()
	check(not Game.has_decor("flowers"), "сброс чистит украшения")
	Game.from_save_dict(snap)
	check(Game.has_decor("flowers") and Game.building_style(0) == 2 and Game.quest_chest_ready(), "украшения и задания восстановлены")
	c = Game.coins
	Game.today_override = "2026-12-24"
	Game.ensure_quests()
	check(Game.coins >= c + 160 + 200 and Game.quests["chest"] == false, "незабранное начислено при смене дня")
	for k in ["decor", "farm_income", "bees", "quests"]:
		snap.erase(k)
	Game.from_save_dict(snap)
	Game.ensure_quests()
	check(Game.decor.is_empty() and Game.quests["list"].size() == 3, "старое сохранение загружается")
	snap["decor"] = "мусор"
	snap["quests"] = {"date": 5, "list": [1, {"id": "x"}], "chest": []}
	snap["bees"] = []
	snap["farm_income"] = 7
	Game.from_save_dict(snap)
	Game.ensure_quests()
	check(Game.quests["list"].size() == 3, "испорченные поля не ломают загрузку")

	print("[переводы]")
	var missing: Array = []
	for q in Game.QUEST_POOL:
		if not LOC_DATA.T.has(q["text"]):
			missing.append(q["text"])
	for it in Game.DECOR:
		if not LOC_DATA.T.has(it["name"]):
			missing.append(it["name"])
	check(missing.is_empty(), "всё переведено %s" % [missing])
	print("ИТОГ: %s" % ("всё в порядке" if fails == 0 else "%d ошибок" % fails))
	get_tree().quit(1 if fails > 0 else 0)
