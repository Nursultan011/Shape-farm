class_name LevelStartPopup
extends GamePopup
## Окно старта уровня: номер, сложность, цели, пре-бустеры, подарки серии, помощь фермера, «Играть».

signal play_pressed(selected: Array, use_help: bool)

var level_n := 1
var data: Dictionary = {}
var selected: Array[String] = []
var use_help := true
var play_button: ChunkyButton
var _pre_buttons: Dictionary = {}


func _init(n: int = 1) -> void:
	level_n = n
	data = Game.level_data(n)
	title = Loc.t("Уровень %d") % n
	var bonus := Game.is_bonus_level(data)
	ribbon_color = MapContent.difficulty_color(String(data.get("difficulty", "normal")), bonus).darkened(0.05)
	if String(data.get("difficulty", "")) == "normal" and not bonus:
		ribbon_color = Color("#3fa9ff")


func _build() -> void:
	var diff := String(data.get("difficulty", "normal"))
	var bonus := Game.is_bonus_level(data)
	if bonus or diff != "normal":
		var t := ""
		if bonus:
			t = Loc.t("Бонусный уровень: много монет!")
		elif diff == "hard":
			t = Loc.t("Сложный уровень · награда x2")
		else:
			t = Loc.t("Очень сложный · награда x3")
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", UiKit.pill_style(MapContent.difficulty_color(diff, bonus)))
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(UiKit.label(t, 24))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(badge)
	# Звёзды, уже полученные на уровне
	var stars := Game.stars_of(level_n)
	var sh := UiKit.hbox(4)
	for i in 3:
		sh.add_child(UiKit.icon("star" if i < stars else "star_empty", 52 if i == 1 else 44))
	content.add_child(sh)
	# Цели
	add_text(Loc.t("Собери:"), 26, Palette.INK_SOFT)
	var goals_panel := PanelContainer.new()
	var gp := UiKit.box(Color("#ffe8c2"), 26)
	gp.set_content_margin_all(14)
	goals_panel.add_theme_stylebox_override("panel", gp)
	goals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gh := UiKit.hbox(26)
	goals_panel.add_child(gh)
	var goals: Dictionary = data.get("goals", {})
	for k in goals.keys():
		var v := UiKit.vbox(0)
		v.add_child(UiKit.icon(GoalSlot.goal_icon_id(String(k)), 82))
		v.add_child(UiKit.label(UiKit.format_int(int(goals[k])), 30))
		gh.add_child(v)
	content.add_child(goals_panel)
	var moves_l := add_text(Loc.t("Ходов: %d") % int(data.get("moves", 0)), 26, Palette.INK)
	moves_l.name = "MovesLabel"
	# Пре-бустеры
	if Game.is_booster_unlocked("rocket"):
		add_text(Loc.t("Бустеры на старт:"), 24, Palette.INK_SOFT)
		var ph := UiKit.hbox(18)
		for id in Game.PRE_BOOSTERS:
			var b := ChunkyButton.new()
			b.setup("", "white", 30, id, Vector2(118, 112))
			b.pressed.connect(_toggle_pre.bind(id))
			ph.add_child(b)
			_pre_buttons[id] = b
		content.add_child(ph)
		_refresh_pre()
		Game.boosters_changed.connect(_refresh_pre)
	else:
		add_text(Loc.t("Бустеры на старт откроются на уровне %d") % Game.PRE_BOOSTER_UNLOCK, 22, Palette.INK_SOFT)
	# Серия побед
	var gifts := Game.streak_gifts(Game.streak)
	if not gifts.is_empty():
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", UiKit.pill_style(Color("#ff8a1f")))
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shb := UiKit.hbox(8)
		sp.add_child(shb)
		shb.add_child(UiKit.icon("flame", 46))
		shb.add_child(UiKit.label(Loc.t("Серия побед! Подарок:"), 24))
		for g in gifts:
			shb.add_child(UiKit.icon(String(g), 46))
		sp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(sp)
	# Помощь фермера
	if Game.farmer_help_available(level_n):
		var hb := ChunkyButton.new()
		hb.setup(Loc.t("Помощь фермера: +%d хода") % Game.FARMER_HELP_MOVES, "green", 26, "avatar", Vector2(0, 80))
		hb.pressed.connect(func() -> void:
			use_help = not use_help
			hb.set_color("green" if use_help else "grey")
			_update_moves())
		content.add_child(hb)
		_update_moves()
	add_spacer(4)
	play_button = add_button(Loc.t("Играть"), "green", _on_play, "play", 46, 112)
	play_button.click_sound = "unlock"


func _on_shown() -> void:
	if play_button != null:
		UiKit.pulse_forever(play_button, 1.04, 1.1)


func _update_moves() -> void:
	var l := content.get_node_or_null("MovesLabel") as Label
	if l == null:
		return
	var extra := Game.FARMER_HELP_MOVES if (use_help and Game.farmer_help_available(level_n)) else 0
	l.text = Loc.t("Ходов: %d") % int(data.get("moves", 0)) + ("  (+%d)" % extra if extra > 0 else "")


func _refresh_pre() -> void:
	for id in _pre_buttons.keys():
		var b: ChunkyButton = _pre_buttons[id]
		var cnt := Game.booster_count(String(id))
		b.set_badge(str(cnt) if cnt > 0 else "+", Color("#3fa9ff") if cnt > 0 else Color("#ff9f1c"))
		b.modulate = Color(1, 1, 1, 1.0 if cnt > 0 else 0.65)


func _toggle_pre(id: String) -> void:
	var b: ChunkyButton = _pre_buttons[id]
	if Game.booster_count(id) <= 0:
		if main != null and main.has_method("offer_booster"):
			main.call("offer_booster", id)
		return
	if selected.has(id):
		selected.erase(id)
		b.set_color("white")
	else:
		selected.append(id)
		b.set_color("green")
		UiKit.bounce(b)


func _on_play() -> void:
	play_pressed.emit(selected.duplicate(), use_help)
	close_now("play")
