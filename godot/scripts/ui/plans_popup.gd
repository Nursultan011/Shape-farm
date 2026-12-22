class_name PlansPopup
extends GamePopup
## Планы по ферме: следующее дело на каждом открытом участке и сколько оно стоит.

signal step_chosen(index: int)


func _init() -> void:
	title = Loc.t("Планы")
	ribbon_color = Color("#ff9f1c")
	close_on_dim = true
	panel_width = 680.0


func _build() -> void:
	var top := UiKit.hbox(12)
	top.add_child(UiKit.counter_pill("star", str(Game.stars_available())))
	top.add_child(UiKit.counter_pill("coin", UiKit.format_int(Game.coins)))
	content.add_child(top)
	add_text(Loc.t("Проходи уровни, получай звёзды и приводи ферму в порядок!"), 21, Palette.INK_SOFT)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	var list := UiKit.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(list)
	var order: Array = range(Game.BUILDINGS.size()).filter(func(i: int) -> bool: return Game.building_unlocked(i) and Game.building_stage(i) < Game.BUILDING_STAGES)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ca := Game.can_upgrade_building(a)
		var cb := Game.can_upgrade_building(b)
		return a < b if ca == cb else ca)
	for i in order:
		list.add_child(_row(i))
	for i in Game.BUILDINGS.size():
		if not Game.building_unlocked(i):
			list.add_child(_locked_row(i))
			break
	if order.is_empty():
		list.add_child(UiKit.ink_label(Loc.t("Все открытые участки в полном порядке!"), 24, Palette.INK, true))
	var rows := list.get_child_count()
	sc.custom_minimum_size = Vector2(0, minf(rows * 128.0, clampf(get_viewport_rect().size.y - 460.0, 260.0, 760.0)))


func _panel(col: Color) -> Array:
	var p := PanelContainer.new()
	var sb := UiKit.box(col, 24)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := UiKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	return [p, h]


func _row(i: int) -> Control:
	var can := Game.can_upgrade_building(i)
	var pr := _panel(Color("#fff1c9") if can else Color("#ffe8c2"))
	var h: HBoxContainer = pr[1]
	var v := BuildingView.new(i)
	v.custom_minimum_size = Vector2(108, 98)
	v.stage_override = Game.building_stage(i) + 1
	h.add_child(v)
	var t := UiKit.vbox(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := UiKit.ink_label(Loc.t(Game.step_name(i, Game.building_stage(i) + 1)), 24, Palette.INK, true)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.add_child(a)
	var b := UiKit.ink_label(Loc.t(String(Palette.ZONES[i]["name"])), 18, Palette.INK_SOFT)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.add_child(b)
	h.add_child(t)
	var btn := UiKit.button(UiKit.format_int(Game.building_next_cost(i)), "green" if can else "grey", 28, Game.building_next_currency(i), Vector2(150, 80))
	btn.name = "Step_%d" % i
	btn.pressed.connect(func() -> void:
		if not _closing:
			step_chosen.emit(i)
			close("step"))
	h.add_child(btn)
	return pr[0]


func _locked_row(i: int) -> Control:
	var pr := _panel(Color("#e6dff0"))
	var h: HBoxContainer = pr[1]
	h.add_child(UiKit.icon("lock", 64))
	var l := UiKit.ink_label(Loc.t("Откроется, когда дойдёшь до зоны %d") % (i + 1), 22, Palette.INK_SOFT, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(l)
	return pr[0]
