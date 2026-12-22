class_name BuildingPopup
extends GamePopup
## Окно постройки: как выглядит, что даёт сейчас, что даст следующая ступень и сколько стоит.

signal upgraded(index: int)

var index := 0
var upgrade_button: ChunkyButton
var _view: BuildingView
var _style_cards: Array[PanelContainer] = []


func _init(i: int = 0) -> void:
	index = i
	title = Loc.t(String(Game.BUILDINGS[i]["name"]))
	ribbon_color = Color("#ff9f1c")
	close_on_dim = true
	panel_width = 580.0


func _build() -> void:
	var st := Game.building_stage(index)
	var full := st >= Game.BUILDING_STAGES
	var open := Game.building_unlocked(index)
	var view := BuildingView.new(index)
	view.custom_minimum_size = Vector2(0, 280)
	_view = view
	# показываем, какой постройка станет после улучшения
	view.stage_override = mini(st + 1, Game.BUILDING_STAGES)
	if not open:
		view.tint = Color(0.75, 0.72, 0.85, 0.75)
	content.add_child(view)
	var stars := UiKit.hbox(4)
	for k in Game.BUILDING_STAGES:
		stars.add_child(UiKit.icon("star" if k < st else "star_empty", 40))
	content.add_child(stars)
	if open:
		content.add_child(_styles())
	if st > 0:
		content.add_child(_bonus(Loc.t("Сейчас"), Game.building_bonus_text(index, st), Color("#e3f8e6")))
	if not full:
		content.add_child(_bonus(Loc.t(Game.step_name(index, st + 1)), Game.building_bonus_text(index, st + 1), Color("#fff1c9")))
	if String(Game.BUILDINGS[index]["id"]) in Game.INCOME_BUILDINGS and st > 0 and not Game.income_ready(index):
		add_text(Loc.t("Сегодняшний подарок уже собран — загляни завтра!"), 20, Palette.INK_SOFT)
	if not open:
		add_text(Loc.t("Откроется, когда дойдёшь до зоны %d") % (index + 1), 24)
		add_button(Loc.t("Понятно"), "blue", func() -> void: close(null), "", 34)
	elif full:
		add_button(Loc.t("Готово!"), "green", func() -> void: close(null), "check", 34)
	else:
		var cost := Game.building_next_cost(index)
		upgrade_button = add_button((Loc.t("Построить") if st == 0 else Loc.t("Улучшить")) + "  " + UiKit.format_int(cost),
			"gold" if Game.can_upgrade_building(index) else "grey", _on_upgrade, Game.building_next_currency(index), 36, 104)
		upgrade_button.name = "Upgrade_%d" % index


func _bonus(head: String, text: String, col: Color) -> Control:
	var p := PanelContainer.new()
	var sb := UiKit.box(col, 22)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UiKit.vbox(2)
	p.add_child(v)
	v.add_child(UiKit.ink_label(head, 19, Palette.INK_SOFT))
	v.add_child(UiKit.ink_label(text, 25, Palette.INK, true))
	return p


## Три вида постройки на выбор — бесплатно и в любой момент.
func _styles() -> Control:
	var v := UiKit.vbox(4)
	v.add_child(UiKit.ink_label(Loc.t("Выбери, как она будет выглядеть"), 20, Palette.INK_SOFT))
	var h := UiKit.hbox(12)
	v.add_child(h)
	for k in Game.BUILDING_STYLES:
		var c := PanelContainer.new()
		c.name = "Style_%d" % k
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		var b := BuildingView.new(index)
		b.custom_minimum_size = Vector2(136, 112)
		b.stage_override = _view.stage_override
		b.style_override = k
		c.add_child(b)
		c.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				pick_style(k))
		h.add_child(c)
		_style_cards.append(c)
	_mark_style()
	return v


func pick_style(k: int) -> void:
	if k == Game.building_style(index):
		return
	Game.set_building_style(index, k)
	Sfx.play("click")
	_mark_style()
	_view.refresh()
	UiKit.bounce(_view, 1.06, 0.25)


func _mark_style() -> void:
	for k in _style_cards.size():
		var on := k == Game.building_style(index)
		var sb := UiKit.box(Color("#d9f7dc") if on else Color("#ffe8c2"), 20, 5, Color("#35d05c") if on else Color("#ffb347"))
		if on:
			sb.set_border_width_all(5)
		sb.set_content_margin_all(8)
		_style_cards[k].add_theme_stylebox_override("panel", sb)


func _on_upgrade() -> void:
	if _closing:
		return
	if Game.upgrade_building(index):
		upgraded.emit(index)
		close("upgraded")
		return
	UiKit.bounce(upgrade_button, 1.08, 0.2)
	Sfx.play("bad")
	if main == null or not main.has_method("toast"):
		return
	if Game.building_next_currency(index) == "star":
		main.call("toast", Loc.t("Нужно больше звёзд — проходи уровни на 3 звезды!"))
	else:
		main.call("toast", Loc.t("Не хватает монет: %d. Их дают за уровни и задания!") % (Game.building_next_cost(index) - Game.coins))
