class_name GamePopup
extends Control
## Базовый попап: затемнение + кремовая панель с лентой-заголовком, «пружинное» появление.
## Наследники переопределяют _build(), наполняя content.

signal closed(result: Variant)

var title := ""
var ribbon_color := Color("#ff5c9a")
var panel_width := 620.0
var dim_alpha := 0.55
var closable := true          # крестик и тап по затемнению закрывают попап
var close_on_dim := false
var main: Node = null         # ссылка на main.gd (для навигации)

var dim: ColorRect
var panel: PanelContainer
var content: VBoxContainer
var ribbon: Ribbon
var _closing := false
var _center: CenterContainer


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	dim = ColorRect.new()
	dim.color = Color(0.12, 0.03, 0.25, dim_alpha)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	UiKit.full_rect(dim)
	dim.gui_input.connect(_on_dim_input)
	_center = CenterContainer.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	UiKit.full_rect(_center)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_center.add_child(panel)
	content = UiKit.vbox(18)
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(content)
	if title != "":
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(0, 40)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(holder)
		ribbon = Ribbon.new(title, ribbon_color, 38)
		holder.add_child(ribbon)
		ribbon.set_anchors_preset(Control.PRESET_TOP_WIDE)
		ribbon.offset_left = 40
		ribbon.offset_right = -40
		ribbon.offset_top = -78
		ribbon.offset_bottom = -2
	_build()
	_fit_width()
	get_viewport().size_changed.connect(_fit_width)
	if closable:
		var x := ChunkyButton.new()
		x.setup("", "red", 22, "close", Vector2(76, 76))
		x.pressed.connect(func() -> void: close(null))
		# PanelContainer растягивает детей — крестик кладём на отдельный слой поверх содержимого
		var layer := Control.new()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(layer)
		layer.add_child(x)
		layer.resized.connect(func() -> void: x.position = Vector2(layer.size.x - 34, -74))
	_animate_in()


func _fit_width() -> void:
	var vw := get_viewport_rect().size.x
	panel.custom_minimum_size.x = minf(panel_width, vw - 36.0)


## Переопределяется наследниками.
func _build() -> void:
	pass


func _animate_in() -> void:
	dim.modulate.a = 0.0
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(dim, "modulate:a", 1.0, 0.2)
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.6
	var t2 := create_tween().set_parallel(true)
	t2.tween_property(panel, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(panel, "modulate:a", 1.0, 0.16)
	Sfx.play("popup", 1.0, -6.0)
	_on_shown()


## Вызывается после начала анимации появления (размер панели уже известен).
func _on_shown() -> void:
	pass


func close(result: Variant = null) -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE * 0.8, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "modulate:a", 0.0, 0.16)
	tw.tween_property(dim, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		closed.emit(result)
		queue_free())


## Мгновенное закрытие (для тестов и переходов).
func close_now(result: Variant = null) -> void:
	if _closing:
		return
	_closing = true
	closed.emit(result)
	queue_free()


func is_closing() -> bool:
	return _closing


func _on_dim_input(ev: InputEvent) -> void:
	if not (closable and close_on_dim):
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		close(null)


# ---------- хелперы для наследников ----------

func add_text(t: String, size: int = 28, color: Color = Palette.INK) -> Label:
	var l := UiKit.ink_label(t, size, color, true)
	content.add_child(l)
	return l


func add_button(t: String, key: String, cb: Callable, icon_id: String = "", fs: int = 36, h: float = 96.0) -> ChunkyButton:
	var b := UiKit.button(t, key, fs, icon_id, Vector2(0, h))
	b.pressed.connect(cb)
	content.add_child(b)
	return b


func add_spacer(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(c)
