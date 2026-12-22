class_name ShopPopup
extends GamePopup
## Магазин за игровые монеты: бустеры поштучно и украшения фермы (каждое покупается один раз).
## Никаких случайных наборов и таймеров — цена и товар видны сразу.

signal decor_bought(id: String)

var tab := "boosters"
var _coins: PanelContainer
var _tabs := {}
var _grid: GridContainer
var _scroll: ScrollContainer


func _init(t: String = "boosters") -> void:
	tab = t
	title = Loc.t("Магазин")
	ribbon_color = Color("#35d05c")
	close_on_dim = true
	panel_width = 680.0


func _build() -> void:
	var top := UiKit.hbox(12)
	_coins = UiKit.counter_pill("coin", UiKit.format_int(Game.coins))
	top.add_child(_coins)
	if Game.shop_discount_pct() > 0:
		top.add_child(UiKit.ink_label(Loc.t("Скидка Ветряка: %d%%") % Game.shop_discount_pct(), 22, Color("#1e7a35")))
	content.add_child(top)
	var th := UiKit.hbox(12)
	for d in [["boosters", Loc.t("Бустеры"), "hammer"], ["decor", Loc.t("Украшения"), "barn"]]:
		var id := String(d[0])
		var b := UiKit.button(String(d[1]), "grey", 26, String(d[2]), Vector2(280, 78))
		b.name = "Tab_" + id
		b.pressed.connect(func() -> void: _show_tab(id))
		th.add_child(b)
		_tabs[id] = b
	content.add_child(th)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, clampf(get_viewport_rect().size.y - 520.0, 280.0, 800.0))
	content.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	Game.coins_changed.connect(_on_coins)
	_show_tab(tab)


func _on_coins(v: int) -> void:
	UiKit.set_pill_text(_coins, UiKit.format_int(v))


func _show_tab(id: String) -> void:
	tab = id
	for k in _tabs.keys():
		(_tabs[k] as ChunkyButton).set_color("green" if k == id else "grey")
	_scroll.scroll_vertical = 0
	_fill()


func _fill() -> void:
	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	if tab == "boosters":
		for id in Game.ALL_BOOSTERS:
			_grid.add_child(_booster_card(id))
		return
	# сначала то, что ещё можно купить
	for owned in [false, true]:
		for it in Game.DECOR:
			if Game.has_decor(String(it["id"])) == owned:
				_grid.add_child(_decor_card(it))


func _card(owned: bool) -> Array:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color("#e3f8e6") if owned else Color("#ffe8c2"), 24)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(v)
	return [p, v]


func _price_button(price: int) -> ChunkyButton:
	return UiKit.button(UiKit.format_int(price), "gold" if Game.coins >= price else "grey", 28, "coin", Vector2(0, 72))


func _booster_card(id: String) -> Control:
	var c := _card(false)
	var v: VBoxContainer = c[1]
	var ic := UiKit.icon(id, 92)
	v.add_child(ic)
	v.add_child(UiKit.ink_label(Loc.t(String(Game.BOOSTER_INFO[id]["name"])), 25))
	var d := UiKit.ink_label(Loc.t(String(Game.BOOSTER_INFO[id]["desc"])), 17, Palette.INK_SOFT, true)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	if not Game.is_booster_unlocked(id):
		ic.modulate = Color(0.6, 0.6, 0.7, 0.7)
		v.add_child(UiKit.button(Loc.t("Уровень %d") % Game.booster_unlock_level(id), "grey", 24, "lock", Vector2(0, 72)))
		return c[0]
	var have := UiKit.ink_label(Loc.t("У тебя: %d") % Game.booster_count(id), 20, Color("#1e7a35"))
	v.add_child(have)
	var price := Game.shop_price(int(Game.SHOP_PRICES[id]))
	var b := _price_button(price)
	b.name = "Buy_" + id
	b.pressed.connect(func() -> void:
		if not Game.buy_booster(id):
			_poor(price)
			return
		Sfx.play("coin")
		have.text = Loc.t("У тебя: %d") % Game.booster_count(id)
		UiKit.bounce(ic, 1.3, 0.35)
		UiFx.burst(self, ic.global_position - global_position + ic.size * 0.5, 14)
		_recolor())
	b.set_meta("price", price)
	v.add_child(b)
	return c[0]


func _decor_card(it: Dictionary) -> Control:
	var id := String(it["id"])
	var owned := Game.has_decor(id)
	var c := _card(owned)
	var v: VBoxContainer = c[1]
	var view := DecorView.new(id)
	view.custom_minimum_size = Vector2(0, 150)
	v.add_child(view)
	v.add_child(UiKit.ink_label(Loc.t(String(it["name"])), 24))
	if owned:
		var h := UiKit.hbox(8)
		h.custom_minimum_size = Vector2(0, 72)
		h.add_child(UiKit.icon("check", 40))
		h.add_child(UiKit.ink_label(Loc.t("На ферме"), 24, Color("#1e7a35")))
		v.add_child(h)
		return c[0]
	var price := Game.shop_price(int(it["price"]))
	var b := _price_button(price)
	b.name = "Decor_" + id
	b.set_meta("price", price)
	b.pressed.connect(func() -> void:
		if _closing:
			return
		if not Game.buy_decor(id):
			_poor(price)
			return
		Sfx.play("coin")
		decor_bought.emit(id)
		close("decor"))
	v.add_child(b)
	return c[0]


func _recolor() -> void:
	for b in _grid.find_children("*", "ChunkyButton", true, false):
		if b.has_meta("price"):
			(b as ChunkyButton).set_color("gold" if Game.coins >= int(b.get_meta("price")) else "grey")


func _poor(price: int) -> void:
	Sfx.play("bad")
	if main != null and main.has_method("toast"):
		main.call("toast", Loc.t("Не хватает монет: %d. Их дают за уровни и задания!") % (price - Game.coins))
