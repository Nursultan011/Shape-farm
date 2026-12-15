class_name PausePopup
extends GamePopup
## Пауза: продолжить / заново / карта + быстрые переключатели звука и музыки.

signal resume_pressed
signal restart_pressed
signal map_pressed

var level_n := 1


func _init(n: int = 1) -> void:
	level_n = n
	title = Loc.t("Пауза")
	ribbon_color = Color("#3fa9ff")
	close_on_dim = true


func _build() -> void:
	add_text(Loc.t("Уровень %d") % level_n, 30, Palette.INK)
	var row := UiKit.hbox(16)
	row.add_child(SettingsPopup.toggle_button("sound", "sound_on", "sound_off"))
	row.add_child(SettingsPopup.toggle_button("music", "music", "music"))
	content.add_child(row)
	add_button(Loc.t("Продолжить"), "green", func() -> void: close("resume"), "play", 38, 104)
	add_button(Loc.t("Заново"), "orange", func() -> void:
		restart_pressed.emit()
		close_now("restart"), "restart", 34, 96)
	add_button(Loc.t("На карту"), "blue", func() -> void:
		map_pressed.emit()
		close("map"), "map", 34, 96)
	closed.connect(func(r: Variant) -> void:
		if r == null or String(r) == "resume":
			resume_pressed.emit())
