class_name UiKit
extends RefCounted
## Общий UI-набор: шрифты, метки с толстой обводкой, стили панелей/кнопок, анимации-хелперы.

const FONT_PATH := "res://fonts/Montserrat.ttf"

static var _fonts: Dictionary = {}
static var _theme: Theme = null

const BTN_COLORS := {
	"green": [Color("#3ddc62"), Color("#1e9a3f"), Color("#8af5a2")],
	"blue": [Color("#3fa9ff"), Color("#1f6fd1"), Color("#a8d8ff")],
	"orange": [Color("#ffa51f"), Color("#d06b00"), Color("#ffd28f")],
	"pink": [Color("#ff5c9a"), Color("#c42a68"), Color("#ffb0cf")],
	"purple": [Color("#a65bff"), Color("#6324c4"), Color("#d6b3ff")],
	"red": [Color("#ff4d5e"), Color("#b8192f"), Color("#ffa3ab")],
	"gold": [Color("#ffd23f"), Color("#e08a00"), Color("#fff2a8")],
	"grey": [Color("#c3bdd3"), Color("#857d99"), Color("#ebe7f3")],
	"white": [Color("#ffffff"), Color("#c9b9e6"), Color("#ffffff")],
}


## Жирный шрифт (Montserrat variable, wght 600..900).
static func font(weight: int = 800) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var base: Font = null
	if ResourceLoader.exists(FONT_PATH):
		base = load(FONT_PATH) as Font
	if base == null:
		base = ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	fv.variation_opentype = {tag: weight}
	if base == ThemeDB.fallback_font:
		fv.variation_embolden = 0.7
	_fonts[weight] = fv
	return fv


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font(800)
	t.default_font_size = 28
	_theme = t
	return t


static func label_settings(size: int, color: Color = Palette.WHITE, outline: Color = Palette.OUTLINE, outline_size: int = -1, shadow: bool = true) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = font(900 if size >= 40 else 800)
	ls.font_size = size
	ls.font_color = color
	if outline_size < 0:
		outline_size = maxi(4, int(size * 0.22))
	ls.outline_size = outline_size
	ls.outline_color = outline
	if shadow and outline_size > 0:
		ls.shadow_color = Color(outline, 0.55)
		ls.shadow_offset = Vector2(0, maxf(2.0, size * 0.08))
		ls.shadow_size = 1
	return ls


## Мультяшная метка: крупный жирный шрифт с толстой тёмной обводкой.
static func label(text: String, size: int = 32, color: Color = Palette.WHITE, outline: Color = Palette.OUTLINE, outline_size: int = -1) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = label_settings(size, color, outline, outline_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Тёмная метка без обводки (для текста на светлых панелях).
static func ink_label(text: String, size: int = 26, color: Color = Palette.INK, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font(700)
	ls.font_size = size
	ls.font_color = color
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func box(bg: Color, radius: int = 24, border_bottom: int = 0, border_color: Color = Color.TRANSPARENT, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if border_bottom > 0:
		sb.border_width_bottom = border_bottom
		sb.border_color = border_color
	if shadow > 0:
		sb.shadow_color = Color(0.17, 0.05, 0.3, 0.35)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.6)
	return sb


## Кремовая панель попапа с оранжевым кантом.
static func panel_style(color: Color = Palette.PANEL, edge: Color = Palette.PANEL_EDGE) -> StyleBoxFlat:
	var sb := box(color, 36, 0, Color.TRANSPARENT, 18)
	sb.set_border_width_all(6)
	sb.border_width_bottom = 12
	sb.border_color = edge
	sb.set_content_margin_all(28)
	return sb


static func pill_style(bg: Color = Color(0.17, 0.08, 0.35, 0.55)) -> StyleBoxFlat:
	var sb := box(bg, 40)
	sb.set_border_width_all(3)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.content_margin_left = 14
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


static func draw_round_rect(ci: CanvasItem, rect: Rect2, radius: float, color: Color, border: float = 0.0, border_color: Color = Color.TRANSPARENT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.corner_detail = 8
	if border > 0.0:
		sb.set_border_width_all(int(border))
		sb.border_color = border_color
	sb.draw(ci.get_canvas_item(), rect)


## Кнопка в мультяшном стиле.
static func button(text: String, color_key: String = "green", font_size: int = 34, icon_id: String = "", min_size: Vector2 = Vector2(0, 92)) -> ChunkyButton:
	var b := ChunkyButton.new()
	b.setup(text, color_key, font_size, icon_id, min_size)
	return b


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func vbox(sep: int = 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func icon(id: String, size: float = 48.0) -> IconView:
	var iv := IconView.new()
	iv.icon_id = id
	iv.custom_minimum_size = Vector2(size, size)
	return iv


## Плашка «иконка + число» (монеты, звёзды…).
static func counter_pill(icon_id: String, text: String, font_size: int = 30) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := hbox(8)
	p.add_child(h)
	h.add_child(icon(icon_id, font_size * 1.45))
	var l := label(text, font_size)
	l.name = "Value"
	h.add_child(l)
	return p


static func set_pill_text(p: Control, text: String) -> void:
	var l := p.find_child("Value", true, false) as Label
	if l != null:
		l.text = text


# ---------- анимации ----------

static func pop_in(node: CanvasItem, delay: float = 0.0, from_scale: float = 0.4) -> Tween:
	if node is Control:
		var c := node as Control
		c.pivot_offset = c.size * 0.5
	node.scale = Vector2.ONE * from_scale
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, 0.2)
	return tw


static func bounce(node: CanvasItem, amount: float = 1.18, dur: float = 0.32) -> Tween:
	if node is Control:
		var c := node as Control
		c.pivot_offset = c.size * 0.5
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2.ONE * amount, dur * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, dur * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


static func pulse_forever(node: CanvasItem, amount: float = 1.08, period: float = 0.9) -> Tween:
	if node is Control:
		var c := node as Control
		c.pivot_offset = c.size * 0.5
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "scale", Vector2.ONE * amount, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


static func full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


static func format_int(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
