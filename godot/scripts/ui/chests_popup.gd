class_name ChestsPopup
extends GamePopup
## Прогресс сундуков: сундук за каждые 10 уровней и за каждые 30 звёзд.

signal open_requested(kind: String)


func _init() -> void:
	title = Loc.t("Сундуки")
	ribbon_color = Color("#a65bff")
	close_on_dim = true


func _build() -> void:
	add_text(Loc.t("Проходи уровни и собирай звёзды — сундуки полны монет и бустеров!"), 22, Palette.INK_SOFT)
	content.add_child(_row("level", Loc.t("Сундук уровней"), Loc.t("за каждые 10 пройденных уровней"), Color("#ff9f1c")))
	content.add_child(_row("star", Loc.t("Звёздный сундук"), Loc.t("за каждые 30 звёзд"), Color("#ffc21f")))


func _row(kind: String, t: String, sub: String, col: Color) -> Control:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color("#ffe8c2"), 26)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiKit.hbox(14)
	p.add_child(h)
	var ready := Game.chests_available_count(kind)
	var ic := UiKit.icon("chest_open" if ready > 0 else "chest", 96)
	h.add_child(ic)
	if ready > 0:
		UiKit.pulse_forever(ic, 1.08, 0.8)
	var v := UiKit.vbox(4)
	var l := UiKit.ink_label(t, 28, Palette.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(l)
	var l2 := UiKit.ink_label(sub, 18, Palette.INK_SOFT)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(l2)
	var prog := Game.chest_progress(kind)
	var bar := FillBar.new(float(prog["value"]), float(prog["goal"]), col)
	bar.custom_minimum_size = Vector2(300, 36)
	v.add_child(bar)
	if ready > 0:
		bar.text_override = Loc.t("Готов: %d") % ready
		bar.set_value(float(prog["goal"]), false)
		var b := UiKit.button(Loc.t("Открыть"), "green", 28, "", Vector2(0, 76))
		b.name = "Open_" + kind
		b.pressed.connect(func() -> void:
			open_requested.emit(kind)
			close_now("open"))
		v.add_child(b)
	h.add_child(v)
	return p
