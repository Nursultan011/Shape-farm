class_name ConfirmPopup
extends GamePopup
## Подтверждение опасного действия.

signal confirmed

var message := ""
var yes_text := "Да"


func _init(msg: String = "", yes: String = "Да") -> void:
	message = msg
	yes_text = yes
	title = Loc.t("Ты уверен?")
	ribbon_color = Color("#ff4d5e")
	panel_width = 560.0


func _build() -> void:
	add_text(message, 28)
	var row := UiKit.hbox(16)
	var no := UiKit.button(Loc.t("Отмена"), "grey", 30, "", Vector2(210, 92))
	no.pressed.connect(func() -> void: close("no"))
	row.add_child(no)
	var yes := UiKit.button(Loc.t(yes_text), "red", 30, "", Vector2(210, 92))
	yes.name = "YesButton"
	yes.pressed.connect(func() -> void:
		confirmed.emit()
		close("yes"))
	row.add_child(yes)
	content.add_child(row)
