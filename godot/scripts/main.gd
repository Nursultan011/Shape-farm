extends Control
## Главная сцена: менеджер экранов (карта / уровень / ферма), попапы, тосты, обработка Bridge.
## Первый запуск сразу открывает уровень 1 с обучением; дальше — карта.

const LanguagePopup := preload("res://scripts/ui/language_popup.gd")
const POPUP_LAYER := 10
const FX_LAYER := 20

var sky: SkyBackground
var screen_root: Control
var popup_root: Control
var fx_root: Control
var map_screen: MapScreen
var level_screen: LevelScreen
var farm_screen: FarmScreen
var current := ""
var current_level := 0
var last_selected: Array = []
var last_use_help := true
var _toast_box: VBoxContainer
var _hud_visible := true


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	sky = SkyBackground.new()
	add_child(sky)
	process_mode = Node.PROCESS_MODE_ALWAYS
	sky.process_mode = Node.PROCESS_MODE_PAUSABLE
	screen_root = Control.new()
	screen_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen_root)
	UiKit.full_rect(screen_root)
	var pl := CanvasLayer.new()
	pl.layer = POPUP_LAYER
	pl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pl)
	popup_root = Control.new()
	popup_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_root.theme = UiKit.theme()
	pl.add_child(popup_root)
	UiKit.full_rect(popup_root)
	var fl := CanvasLayer.new()
	fl.layer = FX_LAYER
	fl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(fl)
	fx_root = Control.new()
	fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_root.theme = UiKit.theme()
	fl.add_child(fx_root)
	UiKit.full_rect(fx_root)
	_toast_box = UiKit.vbox(8)
	fx_root.add_child(_toast_box)
	_toast_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_box.offset_left = 0
	_toast_box.offset_right = 0
	_toast_box.offset_top = 236
	_toast_box.offset_bottom = 520
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	Bridge.message_received.connect(_on_bridge)
	Game.achievement_unlocked.connect(_on_achievement)
	Game.quest_completed.connect(_on_quest_completed)
	if Game.needs_language_choice():
		_ask_language()
	else:
		_start()


## Обычный старт: новичок сразу попадает на уровень 1, остальные — на карту.
func _start() -> void:
	if Game.is_fresh() and Game.welcome_gift <= 0:
		start_level(1, [], true)
	else:
		show_map()
		_show_welcome_gift()


## Первый запуск: логотип и выбор языка, затем обычный старт.
func _ask_language() -> void:
	var p := LanguagePopup.new()
	p.chosen.connect(func(code: String) -> void: Game.set_language(code))
	p.closed.connect(func(_r: Variant) -> void: _start())
	show_popup(p)


## Смена языка из настроек: тексты запечены в текстуры и уже построенные экраны,
## поэтому сбрасываем кэш и пересобираем карту.
func change_language(code: String) -> void:
	if code == Loc.lang and String(Game.setting("lang")) == code:
		return
	Game.set_language(code)
	ArtCache.invalidate()
	show_map()
	open_settings()


# =====================================================================
# Экраны
# =====================================================================

func _swap_screen(node: Control, name_id: String) -> void:
	for ch in screen_root.get_children():
		if ch == node:
			continue
		var old := ch as Control
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		old.set_process_input(false)
		if old.has_method("get_board") and old.call("get_board") != null:
			(old.call("get_board") as Node).set_process_unhandled_input(false)
		var tw := old.create_tween()
		tw.tween_property(old, "modulate:a", 0.0, 0.18)
		tw.tween_callback(old.queue_free)
	screen_root.add_child(node)
	node.modulate.a = 0.0
	var t2 := node.create_tween()
	t2.tween_property(node, "modulate:a", 1.0, 0.25)
	# Карта полностью закрывает небо — после появления не тратим на него заливку экрана
	# (шейдер неба — самая дорогая по пикселям вещь в кадре).
	if sky != null:
		sky.visible = true
		if name_id == "map":
			t2.tween_callback(func() -> void:
				if current == "map" and map_screen == node and is_instance_valid(node):
					sky.visible = false)
	current = name_id
	map_screen = node as MapScreen if name_id == "map" else null
	level_screen = node as LevelScreen if name_id == "level" else null
	farm_screen = node as FarmScreen if name_id == "farm" else null


func show_map(focus: int = -1, auto_open_next: bool = false) -> void:
	close_all_popups()
	var m := MapScreen.new()
	_swap_screen(m, "map")
	m.level_pressed.connect(open_level_start)
	m.farm_pressed.connect(open_farm)
	m.daily_pressed.connect(open_daily)
	m.chests_pressed.connect(open_chests)
	m.achievements_pressed.connect(open_achievements)
	m.settings_pressed.connect(open_settings)
	m.shop_pressed.connect(open_shop)
	m.quests_pressed.connect(open_quests)
	if focus > 0:
		m.focus_level(maxi(1, focus - 1), false)
		m.call_deferred("focus_level", focus, true)
	if auto_open_next and Game.is_unlocked(Game.current_level()) and not Game.is_completed(Game.current_level()):
		get_tree().create_timer(0.9, false).timeout.connect(func() -> void:
			if current == "map" and popup_count() == 0:
				open_level_start(Game.current_level()))


func open_farm() -> void:
	close_all_popups()
	var f := FarmScreen.new()
	_swap_screen(f, "farm")
	f.back_pressed.connect(func() -> void: show_map())
	f.building_pressed.connect(open_building)
	f.shop_pressed.connect(open_shop)
	f.quests_pressed.connect(open_quests)
	f.plans_pressed.connect(open_plans)
	sky.set_zone(Game.zone_of(Game.current_level()))


func set_sky_zone(z: int) -> void:
	if sky != null:
		sky.set_zone(z)


# =====================================================================
# Уровень
# =====================================================================

func open_level_start(n: int) -> void:
	if not Game.is_unlocked(n):
		toast(Loc.t("Сначала пройди уровень %d") % Game.current_level())
		Sfx.play("bad")
		return
	var unlocks := Game.grant_unlocks_for(n)
	_show_unlocks(unlocks, func() -> void: _show_start_popup(n))


func _show_unlocks(ids: Array, done: Callable) -> void:
	if ids.is_empty():
		done.call()
		return
	var id := String(ids[0])
	var rest := ids.slice(1)
	var p := UnlockPopup.new(id)
	p.closed.connect(func(_r: Variant) -> void: _show_unlocks(rest, done))
	show_popup(p)


func _show_start_popup(n: int) -> void:
	var p := LevelStartPopup.new(n)
	p.play_pressed.connect(func(sel: Array, help: bool) -> void: start_level(n, sel, help))
	show_popup(p)


func start_level(n: int, selected: Array = [], use_help: bool = true) -> void:
	close_all_popups()
	Game.grant_unlocks_for(n)
	last_selected = selected.duplicate()
	last_use_help = use_help
	current_level = n
	var data := Game.level_data(n)
	var prep := Game.prepare_level(n, selected, use_help)
	var ls := LevelScreen.new()
	ls.fx_root = fx_root
	_swap_screen(ls, "level")
	ls.setup(n, data, prep)
	ls.won.connect(_on_level_won)
	ls.failed.connect(_on_level_failed)
	ls.pause_requested.connect(_on_pause)
	sky.set_zone(Game.zone_of(n))
	Bridge.send("level_start", {"level": n})
	if not (prep.get("streak_gifts", []) as Array).is_empty():
		toast(Loc.t("Подарок за серию побед уже на поле!"))
	if int(prep.get("extra_moves", 0)) > 0:
		toast(Loc.t("Помощь фермера: +%d хода!") % int(prep["extra_moves"]))
	if bool(prep.get("bee_gift", false)):
		toast(Loc.t("Пчёлы с пасеки подарили пропеллер!"))


## Мгновенный рестарт: без экранов и без повторного списания пре-бустеров
## (бесплатные подарки серии и помощь фермера по-прежнему работают).
func restart_level() -> void:
	start_level(current_level, [], last_use_help)


func _on_level_won(result: Dictionary) -> void:
	var n := current_level
	var stars := int(result.get("stars", 1))
	var score := int(result.get("score", 0))
	var r := Game.record_win(n, stars, score)
	Bridge.send("level_end", {"level": n, "won": true, "stars": r["stars"], "score": score, "coins": r["coins"]})
	var p := WinPopup.new(r)
	p.next_pressed.connect(_after_win)
	show_popup(p)


func _after_win() -> void:
	var kind := Game.chest_ready()
	if kind != "":
		var rewards := Game.open_chest(kind)
		var cp := ChestOpenPopup.new(kind, rewards)
		cp.closed.connect(func(_r: Variant) -> void: show_map(Game.current_level(), true))
		show_popup(cp)
		return
	show_map(Game.current_level(), true)


func _on_level_failed(_result: Dictionary) -> void:
	var left: Dictionary = {}
	if level_screen != null and level_screen.board != null:
		var lg: Variant = level_screen.board.get("logic")
		if lg != null:
			left = (lg.get("goals_left") as Dictionary).duplicate()
	var bought := level_screen.extra_bought if level_screen != null else 0
	var p := LosePopup.new(left, bought)
	p.extra_moves.connect(func(cost: int) -> void:
		if cost > 0 and not Game.spend_coins(cost):
			return
		if level_screen != null:
			level_screen.continue_with_moves(Game.EXTRA_MOVES))
	p.restart_pressed.connect(func() -> void:
		_give_up()
		restart_level())
	p.map_pressed.connect(func() -> void:
		_give_up()
		show_map(current_level))
	show_popup(p)


func _give_up() -> void:
	set_paused(false)
	if level_screen != null and level_screen.is_game_won():
		return   # уровень уже выигран (идёт «Урожай!») — это не поражение
	var score := 0
	if level_screen != null and level_screen.board != null:
		var lg: Variant = level_screen.board.get("logic")
		if lg != null:
			score = int(lg.get("score"))
	Game.record_loss(current_level)
	Bridge.send("level_end", {"level": current_level, "won": false, "stars": 0, "score": score, "coins": 0})


func _on_pause() -> void:
	if popup_count() > 0 or level_screen == null or not level_screen.can_pause():
		return
	var p := PausePopup.new(current_level)
	set_paused(true)
	p.closed.connect(func(_r: Variant) -> void: set_paused(false))
	p.restart_pressed.connect(func() -> void:
		set_paused(false)
		if level_screen != null and level_screen.moves_made > 0 and level_screen.can_pause():
			_give_up()
		restart_level())
	p.map_pressed.connect(func() -> void:
		set_paused(false)
		if level_screen != null and level_screen.moves_made > 0 and level_screen.can_pause():
			_give_up()
		show_map(current_level))
	show_popup(p)


## Настоящая пауза: замирает всё, кроме попапов, тостов и звука.
func set_paused(v: bool) -> void:
	if get_tree().paused != v:
		get_tree().paused = v


# =====================================================================
# Попапы
# =====================================================================

func show_popup(p: GamePopup) -> GamePopup:
	p.main = self
	popup_root.add_child(p)
	return p


func popup_count() -> int:
	var cnt := 0
	for ch in popup_root.get_children():
		if ch is GamePopup and not (ch as GamePopup).is_closing():
			cnt += 1
	return cnt


func top_popup() -> GamePopup:
	var kids := popup_root.get_children()
	for i in range(kids.size() - 1, -1, -1):
		if kids[i] is GamePopup and not (kids[i] as GamePopup).is_closing():
			return kids[i]
	return null


func close_all_popups() -> void:
	set_paused(false)
	for ch in popup_root.get_children():
		if ch is GamePopup:
			var gp := ch as GamePopup
			if not gp.is_closing():
				gp._closing = true
				gp.queue_free()


func open_daily() -> DailyPopup:
	var p := DailyPopup.new()
	p.claimed.connect(func(_r: Dictionary) -> void: _refresh_map())
	show_popup(p)
	return p


func open_chests() -> void:
	var p := ChestsPopup.new()
	p.open_requested.connect(open_chest)
	show_popup(p)


func open_chest(kind: String) -> void:
	var rewards := Game.open_chest(kind)
	if rewards.is_empty():
		toast(Loc.t("Сундук ещё не готов"))
		return
	var cp := ChestOpenPopup.new(kind, rewards)
	cp.closed.connect(func(_r: Variant) -> void: _refresh_map())
	show_popup(cp)


func open_achievements() -> void:
	var p := AchievementsPopup.new()
	p.closed.connect(func(_r: Variant) -> void: _refresh_map())
	show_popup(p)


func open_quests() -> QuestsPopup:
	var p := QuestsPopup.new()
	p.chest_opened.connect(func(rewards: Dictionary) -> void:
		var cp := ChestOpenPopup.new("quests", rewards)
		cp.closed.connect(func(_r: Variant) -> void: _refresh_map())
		show_popup(cp))
	show_popup(p)
	return p


func open_shop(tab: String = "boosters") -> ShopPopup:
	var p := ShopPopup.new(tab)
	p.decor_bought.connect(_on_decor_bought)
	show_popup(p)
	return p


## Купили украшение — сразу показываем, как оно появилось на ферме.
func _on_decor_bought(id: String) -> void:
	if farm_screen == null:
		open_farm()
	farm_screen.celebrate_decor.call_deferred(id)


func open_plans() -> PlansPopup:
	var p := PlansPopup.new()
	p.step_chosen.connect(do_farm_step)
	show_popup(p)
	return p


## Сделать дело из планов. Первую ступень и нехватку звёзд обсуждаем в окне постройки
## (там выбирается вид), остальное выполняем сразу.
func do_farm_step(i: int) -> void:
	if Game.building_stage(i) > 0 and Game.upgrade_building(i):
		if farm_screen != null:
			farm_screen.celebrate_building(i)
		return
	if farm_screen != null:
		farm_screen.focus_on(farm_screen.world.building_center(i))
	open_building(i)


func open_building(i: int) -> BuildingPopup:
	var p := BuildingPopup.new(i)
	p.upgraded.connect(func(idx: int) -> void:
		if farm_screen != null:
			farm_screen.celebrate_building(idx))
	show_popup(p)
	return p


## Бустер закончился — предложить купить один (игра на это время замирает).
func offer_booster(id: String) -> BoosterOfferPopup:
	var p := BoosterOfferPopup.new(id)
	if current == "level":
		set_paused(true)
		p.closed.connect(func(_r: Variant) -> void: set_paused(false))
	show_popup(p)
	return p


func open_settings() -> SettingsPopup:
	var p := SettingsPopup.new()
	p.language_picked.connect(change_language)
	p.reset_confirmed.connect(func() -> void:
		Game.reset()
		toast(Loc.t("Прогресс сброшен"))
		show_map(1))
	show_popup(p)
	return p


func _refresh_map() -> void:
	if map_screen != null and is_instance_valid(map_screen):
		map_screen.refresh()


func _show_welcome_gift() -> void:
	if Game.welcome_gift <= 0:
		return
	var amount := Game.welcome_gift
	var p := GiftPopup.new(Loc.t("С возвращением!"), Loc.t("Shape Farm теперь — весёлая головоломка «три в ряд»! Твои монеты из старой фермы превратились в подарок."), amount)
	p.closed.connect(func(_r: Variant) -> void: Game.claim_welcome_gift())
	show_popup(p)


# =====================================================================
# Тосты, достижения, Bridge
# =====================================================================

func toast(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.pill_style(Color(0.17, 0.08, 0.35, 0.9)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiKit.label(text, 26)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(560.0, get_viewport_rect().size.x - 80.0), 0)
	p.add_child(l)
	_toast_box.add_child(p)
	if _toast_box.get_child_count() > 3:
		_toast_box.get_child(0).queue_free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(p.queue_free)


func _on_achievement(id: String) -> void:
	for a in Game.ACHIEVEMENTS:
		if String(a["id"]) == id:
			toast(Loc.t("Достижение: «%s»!") % Loc.t(String(a["name"])))
			Sfx.play("unlock")
			return


func _on_quest_completed(i: int) -> void:
	var q: Dictionary = Game.quests["list"][i]
	toast(Loc.t("Задание выполнено: %s") % (Loc.t(String(Game.quest_def(String(q["id"]))["text"])) % int(q["goal"])))
	Sfx.play("unlock")


func _on_bridge(msg: Dictionary) -> void:
	match String(msg.get("type", "")):
		"open_level":
			var n := int(msg.get("level", Game.current_level()))
			if Game.is_unlocked(n):
				start_level(n)
			else:
				toast(Loc.t("Уровень %d пока закрыт") % n)
		"reset":
			close_all_popups()
			show_map(1)
		"toast":
			toast(String(msg.get("text", "")))
		"set_hud":
			_hud_visible = bool(msg.get("visible", true))


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		go_back()


## «Назад» на Android / Esc: закрыть попап, иначе пауза или карта, а с карты — свернуть игру.
func go_back() -> void:
	var p := top_popup()
	if p != null:
		if p.closable:
			p.close(null)
	elif current == "level":
		_on_pause()
	elif current == "farm":
		show_map()
	elif current == "map" and OS.has_feature("android"):
		Game.save_game()
		get_tree().quit()
