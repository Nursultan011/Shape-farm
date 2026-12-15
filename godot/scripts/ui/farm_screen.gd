class_name FarmScreen
extends Control
## Экран фермы: 8 построек (по одной на зону), у каждой 3 стадии, улучшаются за звёзды.

signal back_pressed

var _grid: GridContainer
var _stars_pill: PanelContainer
var _cards: Array[Dictionary] = []
var _scroll: ScrollContainer


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UiKit.vbox(10)
	add_child(v)
	UiKit.full_rect(v)
	v.offset_top = 18
	v.offset_left = 12
	v.offset_right = -12
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	# шапка
	var head := UiKit.hbox(14)
	var back := UiKit.button("", "blue", 26, "map", Vector2(92, 88))
	back.pressed.connect(func() -> void: back_pressed.emit())
	head.add_child(back)
	var title := Ribbon.new(Loc.t("Моя ферма"), Color("#35d05c"), 40)
	title.custom_minimum_size = Vector2(360, 84)
	head.add_child(title)
	_stars_pill = UiKit.counter_pill("star", "0", 32)
	head.add_child(_stars_pill)
	v.add_child(head)
	var sub := UiKit.label(Loc.t("Трать звёзды за уровни, чтобы отстроить ферму!"), 22)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(_grid)
	for i in Game.BUILDINGS.size():
		_grid.add_child(_card(i))
	resized.connect(_on_resized)
	_on_resized()
	refresh()


func _on_resized() -> void:
	var cols := 2 if size.x < 1000 else 4
	_grid.columns = cols


func _card(i: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.panel_style())
	p.custom_minimum_size = Vector2(330, 0)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := UiKit.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(v)
	var name_l := UiKit.label(Loc.t(String(Game.BUILDINGS[i]["name"])), 28)
	v.add_child(name_l)
	var bv := BuildingView.new(i)
	bv.custom_minimum_size = Vector2(0, 200)
	v.add_child(bv)
	var stars := UiKit.hbox(4)
	v.add_child(stars)
	var btn := UiKit.button(Loc.t("Улучшить"), "gold", 26, "star", Vector2(0, 80))
	btn.name = "Upgrade_%d" % i
	btn.pressed.connect(_on_upgrade.bind(i))
	v.add_child(btn)
	_cards.append({"panel": p, "view": bv, "stars": stars, "button": btn, "index": i})
	return p


func refresh() -> void:
	UiKit.set_pill_text(_stars_pill, str(Game.stars_available()))
	for c in _cards:
		var i: int = c["index"]
		var st := Game.building_stage(i)
		var stars: HBoxContainer = c["stars"]
		for ch in stars.get_children():
			ch.queue_free()
		for k in Game.BUILDING_STAGES:
			stars.add_child(UiKit.icon("star" if k < st else "star_empty", 36))
		var b: ChunkyButton = c["button"]
		var view: BuildingView = c["view"]
		if not Game.building_unlocked(i):
			b.set_text_value(Loc.t("Зона %d") % (i + 1))
			b.set_color("grey")
			b.icon_node.icon_id = "lock"
			view.tint = Color(0.75, 0.72, 0.85, 0.75)
		elif st >= Game.BUILDING_STAGES:
			b.set_text_value(Loc.t("Готово!"))
			b.set_color("green")
			b.icon_node.icon_id = "check"
			view.tint = Color.WHITE
		else:
			var cost := Game.building_next_cost(i)
			b.set_text_value((Loc.t("Построить") if st == 0 else Loc.t("Улучшить")) + "  %d" % cost)
			b.set_color("gold" if Game.stars_available() >= cost else "grey")
			b.icon_node.icon_id = "star"
			view.tint = Color.WHITE
		b.set_badge("")


func _on_upgrade(i: int) -> void:
	var c: Dictionary = _cards[i]
	var b: ChunkyButton = c["button"]
	if not Game.building_unlocked(i):
		_toast(Loc.t("Откроется, когда дойдёшь до зоны %d") % (i + 1))
		return
	if Game.building_stage(i) >= Game.BUILDING_STAGES:
		return
	if not Game.upgrade_building(i):
		_toast(Loc.t("Нужно больше звёзд — проходи уровни на 3 звезды!"))
		UiKit.bounce(b, 1.08, 0.2)
		return
	Sfx.play("unlock")
	Sfx.play("sparkle")
	var p: Control = c["panel"]
	UiKit.bounce(p, 1.08, 0.4)
	UiFx.confetti(self, Rect2(p.global_position - global_position, Vector2(p.size.x, 10)), 40)
	refresh()


func _toast(t: String) -> void:
	var main := get_parent()
	while main != null and not main.has_method("toast"):
		main = main.get_parent()
	if main != null:
		main.call("toast", t)
