class_name GoalSlot
extends Control
## Ячейка цели на верхней панели: иконка цели + счётчик (→ галочка, когда собрано).

var goal_key := ""
var remaining := 0
var icon_view: IconView
var count_label: Label
var check: IconView
var _done := false


func _init(key: String = "", count: int = 0) -> void:
	goal_key = key
	remaining = count
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(84, 96)


func _ready() -> void:
	icon_view = UiKit.icon(goal_icon_id(goal_key), 66)
	add_child(icon_view)
	icon_view.position = Vector2(9, 2)
	icon_view.size = Vector2(66, 66)
	count_label = UiKit.label(str(remaining), 30)
	add_child(count_label)
	count_label.position = Vector2(0, 58)
	count_label.size = Vector2(84, 38)
	check = UiKit.icon("check", 40)
	add_child(check)
	check.position = Vector2(44, 50)
	check.size = Vector2(40, 40)
	check.visible = false
	set_remaining(remaining, false)


static func goal_icon_id(key: String) -> String:
	if key == "score":
		return "star"
	return "goal:" + key


## Центр иконки в глобальных координатах (цель полёта).
func target_global() -> Vector2:
	return icon_view.global_position + icon_view.size * 0.5


func set_remaining(v: int, animate: bool = true) -> void:
	var changed := v != remaining
	remaining = maxi(0, v)
	if count_label == null:
		return
	count_label.text = UiKit.format_int(remaining)
	var done := remaining <= 0
	if done and not _done:
		_done = true
		count_label.visible = false
		check.visible = true
		if animate:
			UiKit.pop_in(check, 0.0, 0.2)
			Sfx.play("star", 1.2)
	elif not done:
		_done = false
		count_label.visible = true
		check.visible = false
	if animate and changed:
		hit()


func hit() -> void:
	if icon_view != null:
		UiKit.bounce(icon_view, 1.25, 0.25)
