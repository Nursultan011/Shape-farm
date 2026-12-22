class_name FarmBubble
extends Control
## Белый пузырь-облачко с хвостиком: «здесь можно забрать подарок».

var icon: IconView


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(104, 118)
	pivot_offset = Vector2(52, 118)
	icon = UiKit.icon("coin", 66)
	add_child(icon)
	icon.position = Vector2(19, 17)
	icon.size = Vector2(66, 66)


func _draw() -> void:
	for pass_i in 2:
		var g := 4.0 if pass_i == 0 else 0.0
		var c := Color("#c9a46a") if pass_i == 0 else Color("#fffaf0")
		draw_colored_polygon(PackedVector2Array([Vector2(34 - g, 92), Vector2(70 + g, 92), Vector2(52, 116 + g)]), c)
		UiKit.draw_round_rect(self, Rect2(2, 2, 100, 96).grow(g), 34 + g, c)
