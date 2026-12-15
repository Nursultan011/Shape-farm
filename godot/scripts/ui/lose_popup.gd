class_name LosePopup
extends GamePopup
## Окно «ходы закончились»: что осталось собрать, «+5 ходов» (первый раз бесплатно, потом за
## монеты 300/600/…), «Заново» (мгновенный рестарт) и «Карта». Серия побед падает только на ступень.

signal extra_moves(cost: int)
signal restart_pressed
signal map_pressed

var goals_left: Dictionary = {}
var times_bought := 0
var extra_button: ChunkyButton


func _init(left: Dictionary = {}, bought: int = 0) -> void:
	goals_left = left
	times_bought = bought
	title = Loc.t("Ходы закончились!")
	ribbon_color = Color("#ff4d5e")
	closable = false


func _build() -> void:
	add_text(Loc.t("Осталось совсем чуть-чуть:"), 26, Palette.INK_SOFT)
	var gh := UiKit.hbox(22)
	for k in goals_left.keys():
		if int(goals_left[k]) <= 0:
			continue
		var v := UiKit.vbox(0)
		v.add_child(UiKit.icon(GoalSlot.goal_icon_id(String(k)), 78))
		v.add_child(UiKit.label(UiKit.format_int(int(goals_left[k])), 30))
		gh.add_child(v)
	content.add_child(gh)
	var cost := Game.extra_moves_cost(times_bought)
	var t := Loc.t("+%d ходов") % Game.EXTRA_MOVES
	extra_button = UiKit.button(t, "green", 40, "", Vector2(0, 112))
	var sub := UiKit.label(Loc.t("Бесплатно!") if cost == 0 else UiKit.format_int(cost), 26, Color("#fff09a"))
	if cost > 0:
		var ic := UiKit.icon("coin", 40)
		extra_button._content.add_child(ic)
	extra_button._content.add_child(sub)
	extra_button._update_min()
	extra_button.pressed.connect(func() -> void:
		if cost > 0 and Game.coins < cost:
			UiKit.bounce(extra_button, 1.08, 0.2)
			var m := main
			if m != null:
				m.call("toast", Loc.t("Не хватает монет — попробуй ещё раз, это бесплатно!"))
			return
		extra_moves.emit(cost)
		close("extra"))
	content.add_child(extra_button)
	if cost > 0 and Game.coins < cost:
		extra_button.set_color("grey")
	if Game.streak > 0:
		var after := Game.streak_after_loss(Game.streak)
		var sh := UiKit.hbox(8)
		sh.add_child(UiKit.icon("flame", 40))
		sh.add_child(UiKit.ink_label(Loc.t("Серия: x%d → x%d (не сгорит целиком)") % [Game.streak_tier(Game.streak), after], 22))
		content.add_child(sh)
	var row := UiKit.hbox(16)
	var r := UiKit.button(Loc.t("Заново"), "orange", 32, "restart", Vector2(250, 96))
	r.pressed.connect(func() -> void:
		restart_pressed.emit()
		close_now("restart"))
	row.add_child(r)
	var mp := UiKit.button(Loc.t("Карта"), "blue", 32, "map", Vector2(230, 96))
	mp.pressed.connect(func() -> void:
		map_pressed.emit()
		close("map"))
	row.add_child(mp)
	content.add_child(row)


func _on_shown() -> void:
	Sfx.play("lose")
	UiKit.pulse_forever(extra_button, 1.05, 0.9)
