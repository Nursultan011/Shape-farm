class_name SkyBackground
extends Control
## Анимированное небо: вертикальный градиент цветов зоны, мягкое солнце, плывущие облака,
## мерцающие искорки и всплывающие пузырьки-кружочки. Собственный шейдер (не зависит от BOARD).

const SHADER_CODE := """
shader_type canvas_item;
uniform vec4 top_color : source_color = vec4(0.37, 0.83, 1.0, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.72, 0.97, 0.63, 1.0);
uniform vec2 rect_size = vec2(720.0, 1280.0);
uniform float cloud_alpha = 0.55;
uniform float sparkle_alpha = 0.8;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 px = UV * rect_size;
	float t = smoothstep(0.0, 1.0, UV.y);
	vec3 col = mix(top_color.rgb, bottom_color.rgb, t);
	// солнце-сияние
	vec2 sun = vec2(rect_size.x * 0.82, rect_size.y * 0.06);
	float d = length(px - sun) / rect_size.x;
	col += vec3(1.0, 0.95, 0.75) * 0.35 * exp(-d * 5.0);
	// лучи
	float ang = atan(px.y - sun.y, px.x - sun.x);
	col += vec3(1.0, 0.97, 0.85) * 0.06 * smoothstep(0.4, 1.0, sin(ang * 10.0 + TIME * 0.15)) * exp(-d * 2.2);
	// облака
	vec2 cp = px / 260.0 + vec2(TIME * 0.025, 0.0);
	float c = fbm(cp * vec2(1.0, 2.2));
	float band = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.55, 0.9, UV.y));
	float cl = smoothstep(0.55, 0.78, c) * band;
	col = mix(col, vec3(1.0), cl * cloud_alpha);
	// искорки
	vec2 g = px / 64.0 + vec2(0.0, -TIME * 0.12);
	vec2 cell = floor(g);
	vec2 fr = fract(g) - 0.5;
	float h = hash(cell);
	vec2 off = vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5;
	float tw = 0.5 + 0.5 * sin(TIME * (1.5 + h * 2.0) + h * 30.0);
	float dd = length(fr - off * 0.6);
	float sp = step(0.82, h) * smoothstep(0.09, 0.0, dd) * tw;
	float cross = step(0.82, h) * tw * (smoothstep(0.02, 0.0, abs(fr.x - off.x * 0.6)) + smoothstep(0.02, 0.0, abs(fr.y - off.y * 0.6))) * smoothstep(0.22, 0.0, dd);
	col += vec3(1.0, 1.0, 0.92) * (sp + cross * 0.6) * sparkle_alpha;
	COLOR = vec4(col, 1.0);
}
"""

const BOARD_SHADER := "res://shaders/sky.gdshader"
static var _shader: Shader = null
static var _board_shader := false

var _mat: ShaderMaterial
var _rect: ColorRect
var _bubbles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var bubbles_enabled := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		if ResourceLoader.exists(BOARD_SHADER):
			_shader = load(BOARD_SHADER) as Shader
			_board_shader = _shader != null
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SHADER_CODE
	bubbles_enabled = not _board_shader
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_rect = ColorRect.new()
	_rect.color = Color.WHITE
	_rect.material = _mat
	_rect.show_behind_parent = true
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.full_rect(_rect)
	resized.connect(_on_resized)
	_on_resized()
	_rng.seed = 99
	# С шейдером sky.gdshader пузыри/искры рисует GPU — CPU-пузыри и покадровый redraw не нужны.
	set_process(bubbles_enabled)
	if not bubbles_enabled:
		return
	for i in 14:
		_bubbles.append(_new_bubble(true))


func set_colors(top: Color, bottom: Color, animate: bool = true) -> void:
	if not animate:
		_mat.set_shader_parameter("top_color", top)
		_mat.set_shader_parameter("bottom_color", bottom)
		return
	var from_top: Color = _mat.get_shader_parameter("top_color") if _mat.get_shader_parameter("top_color") != null else top
	var from_bottom: Color = _mat.get_shader_parameter("bottom_color") if _mat.get_shader_parameter("bottom_color") != null else bottom
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_mat.set_shader_parameter("top_color", from_top.lerp(top, k))
		_mat.set_shader_parameter("bottom_color", from_bottom.lerp(bottom, k)), 0.0, 1.0, 0.6)


func set_zone(index: int, animate: bool = true) -> void:
	var z := Palette.zone(index)
	set_colors(z["sky_top"], z["sky_bottom"], animate)


func _on_resized() -> void:
	_mat.set_shader_parameter("rect_size", size)
	if size.y > 0:
		_mat.set_shader_parameter("aspect", size.x / size.y)


func _new_bubble(anywhere: bool) -> Dictionary:
	var s := size if size.x > 0 else Vector2(720, 1280)
	return {
		"pos": Vector2(_rng.randf_range(0, s.x), _rng.randf_range(0, s.y) if anywhere else s.y + 40),
		"r": _rng.randf_range(6, 22),
		"speed": _rng.randf_range(18, 46),
		"phase": _rng.randf_range(0, TAU),
		"a": _rng.randf_range(0.12, 0.3),
	}


func _process(delta: float) -> void:
	if not bubbles_enabled or not is_visible_in_tree():
		return
	for i in _bubbles.size():
		var b := _bubbles[i]
		var p: Vector2 = b["pos"]
		p.y -= float(b["speed"]) * delta
		b["phase"] = float(b["phase"]) + delta
		p.x += sin(float(b["phase"]) * 1.3) * 12.0 * delta
		b["pos"] = p
		if p.y < -40:
			_bubbles[i] = _new_bubble(false)
	queue_redraw()


func _draw() -> void:
	for b in _bubbles:
		var p: Vector2 = b["pos"]
		var r: float = b["r"]
		var a: float = b["a"]
		draw_circle(p, r, Color(1, 1, 1, a * 0.5))
		draw_arc(p, r, 0, TAU, 24, Color(1, 1, 1, a * 1.6), 2.0, true)
		draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.25, Color(1, 1, 1, a * 2.2))
