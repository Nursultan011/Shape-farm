class_name ChunkyButton
extends Button
## Объёмная мультяшная кнопка: скругление, тень, «3D»-низ, глянцевый блик, нажатие scale 0.94.
## Содержимое (иконка + текст) — дочерние узлы, поэтому текст рисуется поверх блика.

var color_key := "green"
var label_node: Label
var icon_node: IconView
var badge_text := ""          # красный кружок-бейдж в правом верхнем углу (если не пусто)
var badge_color := Color("#ff3b5c")
var round_button := false     # круглая кнопка (иконочная)
var click_sound := "click"
var _content: BoxContainer
var _press_tween: Tween
var _base_min := Vector2.ZERO


func setup(text_value: String, key: String = "green", font_size: int = 34, icon_id: String = "", min_size: Vector2 = Vector2(0, 92), vertical: bool = false) -> void:
	color_key = key
	custom_minimum_size = min_size
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_content = VBoxContainer.new() if vertical else HBoxContainer.new()
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 2 if vertical else 10)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	if icon_id != "":
		icon_node = UiKit.icon(icon_id, font_size * (1.9 if text_value == "" else 1.35))
		_content.add_child(icon_node)
	if text_value != "":
		label_node = UiKit.label(text_value, font_size)
		_content.add_child(label_node)
	_base_min = min_size
	material = Baked.material()
	Baked.watch(self)
	_update_min()
	_apply_styles()
	resized.connect(_on_resized)
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	pressed.connect(_on_pressed)
	_on_resized()


func set_text_value(t: String) -> void:
	if label_node != null:
		label_node.text = t
		_update_min()


func _update_min() -> void:
	if _content == null:
		return
	var m := _content.get_combined_minimum_size()
	custom_minimum_size = Vector2(maxf(_base_min.x, m.x + 48.0), maxf(_base_min.y, m.y + 24.0))


func set_color(key: String) -> void:
	if key == color_key and has_theme_stylebox_override("normal"):
		return
	color_key = key
	_apply_styles()


func set_badge(t: String, c: Color = Color("#ff3b5c")) -> void:
	if t == badge_text and c == badge_color:
		return
	badge_text = t
	badge_color = c
	queue_redraw()


## Стили кнопок одного цвета общие (создание StyleBoxFlat × 6 на каждую кнопку заметно
## удорожало открытие попапов со списками).
static var _styles: Dictionary = {}


static func _styles_for(key: String) -> Array:
	if _styles.has(key):
		return _styles[key]
	var cols: Array = UiKit.BTN_COLORS.get(key, UiKit.BTN_COLORS["green"])
	var base: Color = cols[0]
	var dark: Color = cols[1]
	var radius := 30
	var normal := UiKit.box(base, radius, 9, dark, 6)
	normal.border_width_left = 0
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base.lightened(0.08)
	var pressed_sb := normal.duplicate() as StyleBoxFlat
	pressed_sb.border_width_bottom = 3
	pressed_sb.expand_margin_top = -6
	pressed_sb.bg_color = base.darkened(0.05)
	var disabled := UiKit.box(Color("#c9c3d6"), radius, 9, Color("#8f88a3"), 4)
	var st := [normal, hover, pressed_sb, disabled, StyleBoxEmpty.new()]
	_styles[key] = st
	return st


func _apply_styles() -> void:
	var st := _styles_for(color_key)
	add_theme_stylebox_override("normal", st[0])
	add_theme_stylebox_override("hover", st[1])
	add_theme_stylebox_override("pressed", st[2])
	add_theme_stylebox_override("hover_pressed", st[2])
	add_theme_stylebox_override("disabled", st[3])
	add_theme_stylebox_override("focus", st[4])
	queue_redraw()


func _on_resized() -> void:
	pivot_offset = size * 0.5
	if _content != null:
		_content.position = Vector2(0, -4)
		_content.size = size


func _on_down() -> void:
	if _press_tween != null:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_property(self, "scale", Vector2.ONE * 0.94, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _content != null:
		_content.position.y = 2


func _on_up() -> void:
	if _press_tween != null:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _content != null:
		_content.position.y = -4


func _on_pressed() -> void:
	if click_sound != "":
		Sfx.play(click_sound, 1.0)


func _draw() -> void:
	# Глянцевый блик в верхней половине.
	var r := Rect2(Vector2(10, 7), Vector2(size.x - 20, maxf(8.0, size.y * 0.32)))
	if is_pressed() and not disabled:
		r.position.y += 5
	UiKit.draw_round_rect(self, r, minf(22.0, r.size.y * 0.5), Color(1, 1, 1, 0.28 if not disabled else 0.18))
	if badge_text != "":
		# бейдж (кружки + число) запекается в текстуру: 1 draw call вместо 4–5
		var c := Vector2(size.x - 8, 8)
		var bt := badge_text
		var bc := badge_color
		Baked.draw_baked(self, "btn_badge:%s:%s" % [bt, bc.to_html()], Rect2(c - Vector2(22, 22), Vector2(44, 46)), func(ci: CanvasItem) -> void:
			_draw_badge(ci, Vector2(22, 22), bt, bc))


static func _draw_badge(ci: CanvasItem, c: Vector2, t: String, col: Color) -> void:
	var rad := 19.0
	ci.draw_circle(c + Vector2(0, 2), rad, Color(0.2, 0.05, 0.2, 0.35))
	ci.draw_circle(c, rad, Color.WHITE)
	ci.draw_circle(c, rad - 3.5, col)
	var f := UiKit.font(900)
	var fs := 22
	var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	ci.draw_string(f, c + Vector2(-ts.x * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
