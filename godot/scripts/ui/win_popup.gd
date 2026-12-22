class_name WinPopup
extends GamePopup
## Окно победы: звёзды появляются по одной с искрами и звуком, счётчик очков, монеты,
## серия побед, прогресс сундуков, «Далее».

signal next_pressed

var result: Dictionary = {}
var _stars: Array[IconView] = []
var _score_label: Label
var _coins_label: Label
var next_button: ChunkyButton
var _fx_parent: Control


func _init(r: Dictionary = {}) -> void:
	result = r
	title = Loc.t("Уровень пройден!")
	ribbon_color = Color("#35d05c")
	closable = false


func _build() -> void:
	var stars_row := Control.new()
	stars_row.custom_minimum_size = Vector2(0, 150)
	stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(stars_row)
	for i in 3:
		var slot := UiKit.icon("star_empty", 118 if i == 1 else 96)
		stars_row.add_child(slot)
		var st := UiKit.icon("star", 118 if i == 1 else 96)
		st.visible = false
		stars_row.add_child(st)
		_stars.append(st)
		var place := func() -> void:
			var w := stars_row.size.x
			var sz := 118.0 if i == 1 else 96.0
			var x := w * 0.5 + (i - 1) * 124.0 - sz * 0.5
			var y := (0.0 if i == 1 else 26.0)
			slot.position = Vector2(x, y)
			slot.size = Vector2(sz, sz)
			st.position = slot.position
			st.size = slot.size
			st.pivot_offset = st.size * 0.5
		stars_row.resized.connect(place)
	_score_label = UiKit.label(Loc.t("Очки: 0"), 34, Color("#ffd23f"))
	content.add_child(_score_label)
	# монеты
	var ch := UiKit.hbox(10)
	ch.add_child(UiKit.icon("coin", 58))
	_coins_label = UiKit.label("+0", 44)
	ch.add_child(_coins_label)
	content.add_child(ch)
	if int(result.get("barn_bonus", 0)) > 0:
		add_text(Loc.t("Амбар добавил: +%d") % int(result["barn_bonus"]), 20, Palette.INK_SOFT)
	if bool(result.get("first", true)) == false:
		add_text(Loc.t("Повторное прохождение"), 20, Palette.INK_SOFT)
	# серия
	var streak := int(result.get("streak", 0))
	var sh := UiKit.hbox(8)
	sh.add_child(UiKit.icon("flame", 48))
	sh.add_child(UiKit.ink_label(Loc.t("Серия побед: %d") % streak, 26))
	for g in Game.streak_gifts(streak):
		sh.add_child(UiKit.icon(String(g), 42))
	content.add_child(sh)
	# сундуки
	var lp := Game.chest_progress("level")
	var spr := Game.chest_progress("star")
	var level_ready := Game.chests_available_count("level") > 0
	var star_ready := Game.chests_available_count("star") > 0
	content.add_child(_chest_row(Loc.t("Сундук уровней"), lp, level_ready, Color("#ff9f1c")))
	content.add_child(_chest_row(Loc.t("Звёздный сундук"), spr, star_ready, Color("#ffc21f")))
	add_spacer(4)
	next_button = add_button(Loc.t("Далее"), "green", func() -> void:
		next_pressed.emit()
		close("next"), "", 44, 108)


func _chest_row(t: String, prog: Dictionary, ready: bool, col: Color) -> Control:
	var h := UiKit.hbox(10)
	h.add_child(UiKit.icon("chest_open" if ready else "chest", 56))
	var v := UiKit.vbox(2)
	var l := UiKit.ink_label(t + (Loc.t(" — готов!") if ready else ""), 20, Palette.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(l)
	var bar := FillBar.new(0, float(prog["goal"]), col)
	bar.custom_minimum_size = Vector2(340, 34)
	if ready:
		bar.text_override = Loc.t("Открой на карте!")
		bar.set_value(float(prog["goal"]))
	else:
		bar.set_value(float(prog["value"]))
	v.add_child(bar)
	h.add_child(v)
	return h


func _on_shown() -> void:
	_fx_parent = self
	UiFx.confetti(self, Rect2(0, 0, size.x, 10), 90)
	Sfx.play("win")
	var stars := int(result.get("stars", 1))
	var t := create_tween()
	t.tween_interval(0.45)
	for i in stars:
		t.tween_callback(_pop_star.bind(i))
		t.tween_interval(0.38)
	var score := int(result.get("score", 0))
	var coins := int(result.get("coins", 0))
	var t2 := create_tween()
	t2.tween_interval(0.3)
	t2.tween_method(func(v: float) -> void: _score_label.text = Loc.t("Очки: ") + UiKit.format_int(int(v)), 0.0, float(score), 1.0)
	t2.tween_method(func(v: float) -> void: _coins_label.text = "+" + UiKit.format_int(int(v)), 0.0, float(coins), 0.6)
	t2.tween_callback(func() -> void:
		Sfx.play("coin")
		UiKit.bounce(_coins_label, 1.3, 0.3))
	UiKit.pulse_forever(next_button, 1.04, 1.0)


func _pop_star(i: int) -> void:
	var st := _stars[i]
	st.visible = true
	st.scale = Vector2.ONE * 2.2
	st.modulate.a = 0.0
	var tw := st.create_tween().set_parallel(true)
	tw.tween_property(st, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(st, "modulate:a", 1.0, 0.12)
	Sfx.play("star", 1.0 + i * 0.15)
	var center := st.global_position - global_position + st.size * 0.5
	UiFx.burst(self, center, 16, [], 1.0)
