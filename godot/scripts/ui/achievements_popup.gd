class_name AchievementsPopup
extends GamePopup
## Список достижений с прогрессом и наградами.

var _list: VBoxContainer


func _init() -> void:
	title = Loc.t("Достижения")
	ribbon_color = Color("#3fa9ff")
	close_on_dim = true
	panel_width = 660.0


func _build() -> void:
	var done := 0
	for a in Game.ACHIEVEMENTS:
		if Game.achievement_status(String(a["id"])) != "":
			done += 1
	add_text(Loc.t("Выполнено: %d из %d") % [done, Game.ACHIEVEMENTS.size()], 24, Palette.INK_SOFT)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vh := get_viewport_rect().size.y
	sc.custom_minimum_size = Vector2(0, clampf(vh - 420.0, 300.0, 820.0))
	content.add_child(sc)
	_list = UiKit.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(_list)
	_fill()


func _fill() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	# сначала те, что можно забрать, потом в процессе, потом полученные
	var order: Array = Game.ACHIEVEMENTS.duplicate()
	var rank := func(a: Dictionary) -> int:
		var s := Game.achievement_status(String(a["id"]))
		return 0 if s == "done" else (2 if s == "claimed" else 1)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) < rank.call(b))
	for a in order:
		_list.add_child(_row(a))


func _row(a: Dictionary) -> Control:
	var id := String(a["id"])
	var status := Game.achievement_status(id)
	var p := PanelContainer.new()
	var col := Color("#fff1c9") if status == "done" else (Color("#e3f8e6") if status == "claimed" else Color("#ffe8c2"))
	var sb := UiKit.box(col, 22)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := UiKit.hbox(12)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	var ic := UiKit.icon("trophy", 70)
	if status == "":
		ic.modulate = Color(0.7, 0.68, 0.8, 0.8)
	h.add_child(ic)
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UiKit.ink_label(Loc.t(String(a["name"])), 26, Palette.INK)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(n)
	var d := UiKit.ink_label(Loc.t(String(a["desc"])), 18, Palette.INK_SOFT, true)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(d)
	if status == "":
		var bar := FillBar.new(float(Game.achievement_progress(a)), float(a["goal"]), Color("#3fa9ff"))
		bar.custom_minimum_size = Vector2(240, 30)
		v.add_child(bar)
	h.add_child(v)
	if status == "done":
		var b := UiKit.button("+%d" % int(a["coins"]), "green", 26, "coin", Vector2(140, 76))
		b.name = "Claim_" + id
		b.pressed.connect(func() -> void:
			Game.claim_achievement(id)
			Sfx.play("coin")
			UiFx.burst(self, b.global_position - global_position + b.size * 0.5, 16)
			_fill())
		h.add_child(b)
	elif status == "claimed":
		h.add_child(UiKit.icon("check", 56))
	else:
		var rw := UiKit.hbox(2)
		rw.add_child(UiKit.icon("coin", 32))
		rw.add_child(UiKit.label(str(int(a["coins"])), 22))
		h.add_child(rw)
	return p
