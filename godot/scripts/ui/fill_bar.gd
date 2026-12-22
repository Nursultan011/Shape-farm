class_name FillBar
extends Control
## Скруглённая полоса прогресса с подписью «value / goal».

var value := 0.0
var goal := 10.0
var fill_color := Color("#35d05c")
var show_text := true
var text_override := ""
var _shown := -1.0


func _init(v: float = 0.0, g: float = 10.0, c: Color = Color("#35d05c")) -> void:
	value = v
	goal = g
	fill_color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(260, 38)


func set_value(v: float, animate: bool = true) -> void:
	if not animate:
		_shown = v
	value = v
	queue_redraw()


func _process(delta: float) -> void:
	if _shown < 0.0:
		_shown = value
		queue_redraw()
	if absf(_shown - value) > 0.001:
		_shown = move_toward(_shown, value, maxf(goal, 1.0) * delta * 1.2)
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
	var rad := r.size.y * 0.5
	UiKit.draw_round_rect(self, r.grow(3), rad + 3, Icons.OL)
	UiKit.draw_round_rect(self, r, rad, Color("#cbb8ea"))
	var k := clampf(maxf(_shown, 0.0) / maxf(goal, 1.0), 0.0, 1.0)
	if k > 0.0:
		var fr := Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * k), r.size.y))
		UiKit.draw_round_rect(self, fr, rad, fill_color)
		UiKit.draw_round_rect(self, Rect2(fr.position + Vector2(8, 4), Vector2(fr.size.x - 16, r.size.y * 0.28)), 4, Color(1, 1, 1, 0.45))
	if show_text:
		var t := text_override if text_override != "" else "%d / %d" % [int(round(maxf(_shown, 0.0))), int(goal)]
		var f := UiKit.font(900)
		var fs := int(r.size.y * 0.66)
		var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := Vector2(size.x * 0.5 - ts.x * 0.5, size.y * 0.5 + fs * 0.36)
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Icons.OL)
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
