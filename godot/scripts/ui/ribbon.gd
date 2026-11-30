class_name Ribbon
extends Control
## Лента-заголовок с загнутыми хвостиками (для попапов и баннеров зон).

var text := "":
	set(v):
		text = v
		if _label != null:
			_label.text = v
var color := Color("#ff5c9a")
var font_size := 38
var _label: Label


func _init(t: String = "", c: Color = Color("#ff5c9a"), fs: int = 38) -> void:
	text = t
	color = c
	font_size = fs
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, fs * 2.0)
	material = Baked.material()


func _ready() -> void:
	_label = UiKit.label(text, font_size, Color.WHITE, color.darkened(0.55))
	add_child(_label)
	UiKit.full_rect(_label)
	_label.offset_top = -6
	resized.connect(queue_redraw)
	Baked.watch(self)


static func draw_ribbon(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var dark := col.darkened(0.35)
	var tail := r.size.y * 0.55
	var drop := r.size.y * 0.28
	# хвостики
	for side in [-1.0, 1.0]:
		var x_in: float = r.position.x + 18.0 if side < 0.0 else r.end.x - 18.0
		var x_out: float = x_in + side * tail * 1.4
		var y0 := r.position.y + drop
		var y1 := r.end.y + drop
		var pts := PackedVector2Array([Vector2(x_in, y0), Vector2(x_out, y0), Vector2(x_out - side * tail * 0.45, (y0 + y1) * 0.5), Vector2(x_out, y1), Vector2(x_in, y1)])
		ci.draw_polyline(Icons.closed(pts), Icons.OL, 8.0, true)
		ci.draw_colored_polygon(pts, dark)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x_in, r.end.y), Vector2(x_in, y1), Vector2(x_in - side * 18.0, r.end.y)]), dark.darkened(0.4))
	# основная лента
	var body := Rect2(r.position + Vector2(-4, 0), r.size + Vector2(8, 0))
	UiKit.draw_round_rect(ci, body.grow(4), 14, Icons.OL)
	UiKit.draw_round_rect(ci, body, 12, col)
	UiKit.draw_round_rect(ci, Rect2(body.position + Vector2(10, 6), Vector2(body.size.x - 20, body.size.y * 0.3)), 8, Color(1, 1, 1, 0.3))


## Лента запекается (≈10 полигонов → 1 текстура); текст — дочерний Label.
func _draw() -> void:
	if size.x <= 56.0 or size.y <= 0.0:
		return
	var pad := ceilf(maxf(24.0, size.y * 0.36 + 8.0))   # хвостики и обводка выходят за прямоугольник
	var r := Rect2(Vector2(28, 0), Vector2(size.x - 56, size.y))
	var sz := size + Vector2(pad, pad) * 2.0
	var col := color
	Baked.draw_baked(self, "ribbon:%.1f:%.1f:%s" % [size.x, size.y, col.to_html()], Rect2(-Vector2(pad, pad), sz), func(ci: CanvasItem) -> void:
		draw_ribbon(ci, Rect2(r.position + Vector2(pad, pad), r.size), col))
