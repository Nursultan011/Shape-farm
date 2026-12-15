class_name GiftPopup
extends GamePopup
## Простое окно подарка (приветственный подарок за старое сохранение и т.п.).

var message := ""
var coins := 0


func _init(t: String = "Подарок!", msg: String = "", c: int = 0) -> void:
	title = Loc.t(t)
	message = msg
	coins = c
	ribbon_color = Color("#ff5c9a")
	closable = false


func _build() -> void:
	var ic := UiKit.icon("gift", 170)
	content.add_child(ic)
	add_text(message, 28)
	if coins > 0:
		var h := UiKit.hbox(10)
		h.add_child(UiKit.icon("coin", 64))
		h.add_child(UiKit.label("+" + UiKit.format_int(coins), 52))
		content.add_child(h)
	add_button(Loc.t("Забрать"), "green", func() -> void: close("take"), "", 40, 104)


func _on_shown() -> void:
	Sfx.play("sparkle")
	UiFx.confetti(self, Rect2(0, 0, size.x, 10), 60)
