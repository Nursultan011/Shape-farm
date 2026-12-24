class_name SettingsPopup
extends GamePopup
## Настройки: звук, музыка, тряска, скорость анимаций, язык, документы на сайте, сброс прогресса (с подтверждением).

signal reset_confirmed
signal language_picked(code: String)

const SITE := "https://dezn.group/shape-farm/"
## Страницы сайта: [имя кнопки, подпись, адрес].
const LINKS := [
	["SupportButton", "Поддержка", SITE],
	["PrivacyButton", "Конфиденциальность", SITE + "privacy/"],
	["TermsButton", "Условия", SITE + "terms/"],
	["DeleteDataButton", "Удаление данных", SITE + "delete-data/"],
]

var _speed_buttons: Dictionary = {}


func _init() -> void:
	title = Loc.t("Настройки")
	ribbon_color = Color("#a65bff")
	close_on_dim = true


## Круглая кнопка-переключатель настройки (вкл — зелёная, выкл — серая).
static func toggle_button(key: String, icon_on: String, icon_off: String) -> ChunkyButton:
	var b := ChunkyButton.new()
	var on := bool(Game.setting(key))
	b.setup("", "green" if on else "grey", 30, icon_on if on else icon_off, Vector2(104, 98))
	b.pressed.connect(func() -> void:
		var v := not bool(Game.setting(key))
		Game.set_setting(key, v)
		b.set_color("green" if v else "grey")
		b.icon_node.icon_id = icon_on if v else icon_off)
	return b


func _row(icon_id: String, t: String, right: Control) -> HBoxContainer:
	var h := UiKit.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.add_child(UiKit.icon(icon_id, 56))
	var l := UiKit.ink_label(t, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(right)
	return h


func _onoff(key: String) -> ChunkyButton:
	var on := bool(Game.setting(key))
	var b := UiKit.button(Loc.t("Вкл") if on else Loc.t("Выкл"), "green" if on else "grey", 26, "", Vector2(130, 72))
	b.name = "Toggle_" + key
	b.pressed.connect(func() -> void:
		var v := not bool(Game.setting(key))
		Game.set_setting(key, v)
		b.set_color("green" if v else "grey")
		b.set_text_value(Loc.t("Вкл") if v else Loc.t("Выкл")))
	return b


func _build() -> void:
	content.add_child(_row("sound_on", Loc.t("Звуки"), _onoff("sound")))
	content.add_child(_row("music", Loc.t("Музыка"), _onoff("music")))
	content.add_child(_row("shake", Loc.t("Тряска экрана"), _onoff("shake")))
	add_text(Loc.t("Скорость анимаций"), 26, Palette.INK)
	var sh := UiKit.hbox(12)
	for sp in [1.0, 1.5, 2.0]:
		var label := "x1" if sp == 1.0 else ("x1.5" if sp == 1.5 else "x2")
		var b := UiKit.button(label, "blue" if is_equal_approx(Game.anim_speed(), sp) else "grey", 28, "", Vector2(130, 76))
		b.pressed.connect(_set_speed.bind(sp))
		sh.add_child(b)
		_speed_buttons[sp] = b
	content.add_child(sh)
	add_text(Loc.t("Язык"), 26, Palette.INK)
	var lh := UiKit.hbox(12)
	for code in Loc.LANGS:
		var lb := UiKit.button(String(Loc.NAMES[code]), "blue" if code == Loc.lang else "grey", 24, "", Vector2(150, 76))
		lb.name = "Lang_" + code
		lb.pressed.connect(func() -> void: language_picked.emit(code))
		lh.add_child(lb)
	content.add_child(lh)
	add_spacer(6)
	var reset := add_button(Loc.t("Сбросить прогресс"), "red", _ask_reset, "restart", 26, 80)
	reset.name = "ResetButton"
	add_text(Loc.t("Помощь и документы"), 26, Palette.INK)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	for l in LINKS:
		var b := UiKit.button(Loc.t(String(l[1])), "blue", 21, "", Vector2(0, 66))
		b.name = String(l[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var url := String(l[2])
		b.pressed.connect(func() -> void: Bridge.open_url(url))
		grid.add_child(b)
	content.add_child(grid)
	add_text(Loc.t("Shape Farm: Match Party · жизни бесконечны"), 18, Palette.INK_SOFT)


func _set_speed(sp: float) -> void:
	Game.set_setting("anim_speed", sp)
	for k in _speed_buttons.keys():
		(_speed_buttons[k] as ChunkyButton).set_color("blue" if is_equal_approx(float(k), sp) else "grey")


func _ask_reset() -> void:
	var c := ConfirmPopup.new(Loc.t("Точно сбросить весь прогресс? Звёзды, монеты и ферма пропадут."), Loc.t("Сбросить"))
	c.confirmed.connect(func() -> void:
		reset_confirmed.emit()
		close("reset"))
	get_parent().add_child(c)
