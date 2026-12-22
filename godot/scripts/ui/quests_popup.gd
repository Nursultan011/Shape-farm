class_name QuestsPopup
extends GamePopup
## Три задания на сегодня и сундук за все три. Пропуск дня ничего не отнимает.

signal chest_opened(rewards: Dictionary)

var _box: VBoxContainer


func _init() -> void:
	title = Loc.t("Задания дня")
	ribbon_color = Color("#a65bff")
	close_on_dim = true
	panel_width = 660.0


func _build() -> void:
	Game.ensure_quests()
	add_text(Loc.t("Каждый день — три новых задания. Не успел — ничего страшного, завтра будут другие!"), 21, Palette.INK_SOFT)
	_box = UiKit.vbox(12)
	content.add_child(_box)
	_fill()


func _fill() -> void:
	for ch in _box.get_children():
		_box.remove_child(ch)
		ch.queue_free()
	for i in (Game.quests["list"] as Array).size():
		_box.add_child(_row(i))
	_box.add_child(_chest_row())


func _panel(col: Color) -> Array:
	var p := PanelContainer.new()
	var sb := UiKit.box(col, 24)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiKit.hbox(12)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	p.add_child(h)
	return [p, h]


func _row(i: int) -> Control:
	var q: Dictionary = Game.quests["list"][i]
	var def := Game.quest_def(String(q["id"]))
	var done := Game.quest_done(i)
	var claimed := bool(q["claimed"])
	var pr := _panel(Color("#e3f8e6") if claimed else (Color("#fff1c9") if done else Color("#ffe8c2")))
	var h: HBoxContainer = pr[1]
	h.add_child(UiKit.icon(String(def["icon"]), 70))
	var v := UiKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UiKit.ink_label(Loc.t(String(def["text"])) % int(q["goal"]), 22, Palette.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(l)
	var bar := FillBar.new(float(q["progress"]), float(q["goal"]), Color("#a65bff"))
	bar.custom_minimum_size = Vector2(220, 32)
	v.add_child(bar)
	h.add_child(v)
	if claimed:
		h.add_child(UiKit.icon("check", 60))
	elif done:
		var b := UiKit.button("+%d" % Game.quest_reward(i), "green", 26, "coin", Vector2(150, 78))
		b.name = "ClaimQuest_%d" % i
		b.pressed.connect(func() -> void:
			var at := b.global_position - global_position + b.size * 0.5
			if Game.claim_quest(i) > 0:
				Sfx.play("coin")
				UiFx.burst(self, at, 18)
				_fill())
		h.add_child(b)
	else:
		var rw := UiKit.hbox(2)
		rw.add_child(UiKit.icon("coin", 34))
		rw.add_child(UiKit.label(str(Game.quest_reward(i)), 24))
		h.add_child(rw)
	return pr[0]


func _chest_row() -> Control:
	var taken := bool(Game.quests.get("chest", false))
	var ready := Game.quest_chest_ready()
	var pr := _panel(Color("#e3f8e6") if taken else Color("#e9d8ff"))
	var h: HBoxContainer = pr[1]
	h.add_child(UiKit.icon("chest_open" if taken or ready else "chest", 86))
	var v := UiKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UiKit.ink_label(Loc.t("Сундук за все три задания"), 24, Palette.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(l)
	var n := 0
	for i in (Game.quests["list"] as Array).size():
		if Game.quest_done(i):
			n += 1
	if not taken:
		var row := DailyPopup.reward_row(Game.quest_chest_rewards(), 36, 22)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		v.add_child(row)
	h.add_child(v)
	if taken:
		h.add_child(UiKit.icon("check", 60))
	elif ready:
		var b := UiKit.button(Loc.t("Открыть"), "green", 26, "", Vector2(150, 78))
		b.name = "OpenQuestChest"
		b.pressed.connect(func() -> void:
			var rewards := Game.claim_quest_chest()
			if not rewards.is_empty():
				chest_opened.emit(rewards)
				close_now("chest"))
		h.add_child(b)
	else:
		h.add_child(UiKit.label("%d / %d" % [n, Game.QUESTS_PER_DAY], 28))
	return pr[0]
