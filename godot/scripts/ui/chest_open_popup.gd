class_name ChestOpenPopup
extends GamePopup
## Открытие сундука: сундук трясётся, крышка распахивается со вспышкой, награды выпрыгивают.

var kind := "level"
var rewards: Dictionary = {}
var _chest: IconView
var _rewards_box: HBoxContainer
var take_button: ChunkyButton


func _init(k: String = "level", r: Dictionary = {}) -> void:
	kind = k
	rewards = r
	title = Loc.t("Сундук уровней") if k == "level" else (Loc.t("Звёздный сундук") if k == "star" else (Loc.t("Сундук заданий") if k == "quests" else Loc.t("Подарок!")))
	ribbon_color = Color("#ff9f1c")
	closable = false


func _build() -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 230)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(holder)
	_chest = UiKit.icon("chest", 200)
	holder.add_child(_chest)
	holder.resized.connect(func() -> void:
		_chest.size = Vector2(200, 200)
		_chest.position = Vector2(holder.size.x * 0.5 - 100, 10)
		_chest.pivot_offset = Vector2(100, 140))
	_rewards_box = UiKit.hbox(18)
	_rewards_box.custom_minimum_size = Vector2(0, 120)
	content.add_child(_rewards_box)
	take_button = add_button(Loc.t("Забрать"), "green", func() -> void: close("take"), "", 40, 104)
	take_button.modulate.a = 0.0
	take_button.disabled = true


func _on_shown() -> void:
	var tw := create_tween()
	tw.tween_interval(0.35)
	for i in 3:
		tw.tween_property(_chest, "rotation", 0.12, 0.07)
		tw.tween_property(_chest, "rotation", -0.12, 0.09)
		tw.tween_property(_chest, "rotation", 0.0, 0.07)
		tw.tween_callback(func() -> void: Sfx.play("land", 1.0 + i * 0.2))
		tw.tween_interval(0.12)
	tw.tween_callback(_open)


func _open() -> void:
	_chest.icon_id = "chest_open"
	UiKit.bounce(_chest, 1.25, 0.4)
	Sfx.play("chest")
	var c := _chest.global_position - global_position + Vector2(100, 90)
	UiFx.burst(self, c, 26, [Color("#ffd23f"), Color.WHITE, Color("#ff9f1c")], 1.3)
	var i := 0
	for k in rewards.keys():
		var id := String(k)
		var v := UiKit.vbox(2)
		var tile := PanelContainer.new()
		var sb := UiKit.box(Color.WHITE, 24, 6, Color("#ffb347"), 4)
		sb.set_content_margin_all(8)
		tile.add_theme_stylebox_override("panel", sb)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(UiKit.icon("coin" if id == "coins" else id, 70))
		v.add_child(tile)
		v.add_child(UiKit.label(("+" + UiKit.format_int(int(rewards[k]))) if id == "coins" else "x%d" % int(rewards[k]), 28))
		_rewards_box.add_child(v)
		UiKit.pop_in(v, 0.15 + i * 0.15, 0.2)
		i += 1
	var tw := create_tween()
	tw.tween_interval(0.3 + i * 0.15)
	tw.tween_callback(func() -> void:
		Sfx.play("coin")
		take_button.disabled = false)
	tw.tween_property(take_button, "modulate:a", 1.0, 0.25)
