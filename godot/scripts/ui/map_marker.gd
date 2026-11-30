class_name MapMarker
extends Control
## Маркер текущего уровня на карте: пульсирующие кольца и подпрыгивающий аватар фермера.
## Без перерисовок: кольца — шейдер (TIME), булавка с аватаром — запечённая текстура,
## подпрыгивание и тень — через position/scale дочерних узлов.

const RING_SHADER := """
shader_type canvas_item;
// Два расходящихся кольца, как draw_arc в прежней версии: r = 54 + ph*40, ширина 7*(1-ph)+1.
uniform float half_size = 100.0;
void fragment() {
	float d = length((UV - 0.5) * 2.0 * half_size);
	float a = 0.0;
	for (int k = 0; k < 2; k++) {
		float ph = fract(TIME * 0.8 + float(k) * 0.5);
		float r = 54.0 + ph * 40.0;
		float w = 7.0 * (1.0 - ph) + 1.0;
		float ring = clamp(w * 0.5 + 0.5 - abs(d - r), 0.0, 1.0);
		a = max(a, ring * (1.0 - ph) * 0.85);
	}
	COLOR = vec4(1.0, 1.0, 1.0, a);
}
"""
static var _ring_shader: Shader

var _t := 0.0
var _ring: ColorRect
var _shadow: Node2D
var _pin: Node2D


class _Shadow extends Node2D:
	func _draw() -> void:
		draw_colored_polygon(Icons.ellipse_pts(Vector2.ZERO, 20, 6, 16), Color(0, 0, 0, 0.18))


class _Pin extends Node2D:
	func _ready() -> void:
		material = Baked.material()
		Baked.watch(self)

	func _draw() -> void:
		# булавка с аватаром; локальные координаты: (0,0) = центр круга булавки
		Baked.draw_baked(self, "map_marker_pin", Rect2(-50, -50, 100, 110), func(ci: CanvasItem) -> void:
			MapMarker.draw_pin(ci, Vector2(50, 50)))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO


func _ready() -> void:
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = RING_SHADER
	_ring = ColorRect.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _ring_shader
	m.set_shader_parameter("half_size", 100.0)
	_ring.material = m
	_ring.position = Vector2(-100, -100)
	_ring.size = Vector2(200, 200)
	add_child(_ring)
	_shadow = _Shadow.new()
	_shadow.position = Vector2(0, -58)
	add_child(_shadow)
	_pin = _Pin.new()
	add_child(_pin)
	_update()


static func draw_pin(ci: CanvasItem, pin: Vector2) -> void:
	ci.draw_colored_polygon(PackedVector2Array([pin + Vector2(-20, 24), pin + Vector2(0, 54), pin + Vector2(20, 24)]), Icons.OL)
	ci.draw_colored_polygon(PackedVector2Array([pin + Vector2(-14, 24), pin + Vector2(0, 46), pin + Vector2(14, 24)]), Color.WHITE)
	ci.draw_circle(pin, 44, Icons.OL)
	ci.draw_circle(pin, 39, Color.WHITE)
	ci.draw_circle(pin, 34, Color("#7fd8ff"))
	Icons.draw(ci, "avatar", pin + Vector2(0, 4), 66)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_update()


func _update() -> void:
	var bob := -absf(sin(_t * 3.2)) * 14.0
	_pin.position = Vector2(0, -112 + bob)
	var sh := 1.0 - absf(bob) / 30.0
	_shadow.scale = Vector2(sh, sh)
