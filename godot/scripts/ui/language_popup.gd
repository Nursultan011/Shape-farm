extends GamePopup
## Окно первого запуска: логотип игры и выбор языка (русский / английский / испанский).
## Подписи не зависят от текущего языка: каждый язык назван сам на себе.
## Язык устройства подсвечен зелёным. Закрыть окно можно только выбором.

signal chosen(code: String)

const LOGO_PATH := "res://art/logo.png"


func _init() -> void:
	title = "Shape Farm"
	ribbon_color = Color("#35d05c")
	closable = false
	panel_width = 560.0


func _build() -> void:
	var logo := logo_view(300.0)
	if logo != null:
		logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(logo)
	add_text("Язык · Language · Idioma", 24, Palette.INK_SOFT)
	var device := Loc.device_lang()
	for code in Loc.LANGS:
		var b := add_button(String(Loc.NAMES[code]), "green" if code == device else "blue", func() -> void:
			chosen.emit(code)
			close(code), "", 34, 92)
		b.name = "Lang_" + code


## Логотип со скруглёнными углами (null, если картинка ещё не импортирована).
static func logo_view(side: float) -> Control:
	if not ResourceLoader.exists(LOGO_PATH):
		return null
	var tex := load(LOGO_PATH) as Texture2D
	if tex == null:
		return null
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(side, side)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, int(side * 0.18)))
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tr)
	UiKit.full_rect(tr)
	return frame
