class_name UnlockPopup
extends GamePopup
## «Новый бустер!» — показывается при открытии бустера (уровни 6/9/12/16) и пре-бустеров (7).

var booster_id := "hammer"


func _init(id: String = "hammer") -> void:
	booster_id = id
	title = "Новый бустер!" if id != "pre" else "Бустеры на старт!"
	ribbon_color = Color("#ff9f1c")


func _build() -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 190)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(holder)
	var ids: Array = Game.PRE_BOOSTERS if booster_id == "pre" else [booster_id]
	var glow := Control.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(glow)
	UiKit.full_rect(glow)
	var t0 := Time.get_ticks_msec()
	glow.draw.connect(func() -> void:
		var c := glow.size * 0.5
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.5
			glow.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 140, c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 140]), Color(1, 0.9, 0.4, 0.35))
		glow.draw_circle(c, 70, Color(1, 1, 0.8, 0.5)))
	var anim_tw := glow.create_tween().set_loops()
	anim_tw.tween_callback(glow.queue_redraw).set_delay(0.03)
	var row := UiKit.hbox(10)
	holder.add_child(row)
	UiKit.full_rect(row)
	for id in ids:
		var ic := UiKit.icon(String(id), 150 if ids.size() == 1 else 110)
		row.add_child(ic)
	if booster_id == "pre":
		add_text("Ракета, бомба и радуга появятся на поле в начале уровня. Выбирай их в окне старта!", 26)
	else:
		var info: Dictionary = Game.BOOSTER_INFO[booster_id]
		add_text(String(info["name"]), 40, Palette.INK)
		add_text(String(info["desc"]), 26)
	var gift := PanelContainer.new()
	gift.add_theme_stylebox_override("panel", UiKit.pill_style(Color("#35d05c")))
	gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gift.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gift.add_child(UiKit.label("Дарим по %d штуки!" % Game.UNLOCK_GIFT, 28))
	content.add_child(gift)
	add_button("Отлично!", "green", func() -> void: close("ok"), "", 38, 100)


func _on_shown() -> void:
	Sfx.play("unlock")
