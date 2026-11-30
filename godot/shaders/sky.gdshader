shader_type canvas_item;
// Анимированный фон «небо»: вертикальный градиент + мягкие всплывающие пузыри + мерцающие искры.
// Вешать на ColorRect (размер = экран). Все параметры опциональны.

uniform vec4 top_color : source_color = vec4(0.373, 0.827, 1.0, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.722, 0.969, 0.627, 1.0);
uniform vec4 bubble_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float bubble_amount : hint_range(0.0, 1.0) = 0.55;   // плотность/яркость пузырей
uniform float sparkle_amount : hint_range(0.0, 1.0) = 0.6;   // яркость искр
uniform float speed : hint_range(0.0, 4.0) = 1.0;            // скорость анимации
uniform float aspect = 0.5625;                                // ширина/высота прямоугольника (720/1280)

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Слой пузырей: сетка ячеек, в каждой — пузырь со своим размером/фазой, всплывает вверх.
float bubbles(vec2 uv, float scale, float t, float seed) {
	vec2 p = uv * scale;
	p.y += t;
	vec2 id = floor(p);
	vec2 f = fract(p) - 0.5;
	float acc = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 cid = id + o;
			float h = hash21(cid + seed);
			if (h > 0.55) {
				continue;
			}
			float h2 = hash21(cid * 1.7 + seed + 3.1);
			vec2 c = o + vec2(h2 - 0.5, hash21(cid + 9.3) - 0.5) * 0.6;
			c.x += sin(t * 1.3 + h * 20.0) * 0.12;
			float r = 0.12 + 0.22 * h2;
			float d = length(f - c);
			float body = smoothstep(r, r * 0.55, d) * 0.35;           // мягкое тело
			float rim = smoothstep(r * 0.08, 0.0, abs(d - r * 0.9)) * 0.5; // светлый ободок
			float hl = smoothstep(r * 0.28, 0.0, length(f - c - vec2(-r * 0.35, -r * 0.35))) * 0.9;
			acc += (body + rim + hl) * (0.5 + 0.5 * h);
		}
	}
	return acc;
}

float sparkles(vec2 uv, float scale, float t) {
	vec2 p = uv * scale;
	vec2 id = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash21(id + 17.0);
	if (h > 0.25) {
		return 0.0;
	}
	vec2 c = vec2(hash21(id + 1.3), hash21(id + 7.7)) - 0.5;
	c *= 0.6;
	vec2 d = abs(f - c);
	float tw = pow(max(0.0, sin(t * (1.5 + h * 3.0) + h * 40.0)), 6.0);
	float star = max(0.0, 1.0 - (d.x * d.y) * 900.0) * smoothstep(0.18, 0.0, max(d.x, d.y));
	float core = smoothstep(0.05, 0.0, length(f - c));
	return (star * 0.8 + core) * tw;
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.0, 1.0, uv.y));
	// лёгкий радиальный свет сверху
	col += vec3(0.10) * smoothstep(0.9, 0.0, length((uv - vec2(0.5, 0.05)) * vec2(1.0, 1.6)));
	vec2 auv = vec2(uv.x * aspect, uv.y);
	float t = TIME * speed;
	float b = bubbles(auv, 4.0, t * 0.10, 1.0) * 0.6 + bubbles(auv, 7.0, t * 0.16, 5.0) * 0.4;
	col = mix(col, bubble_color.rgb, clamp(b * bubble_amount * 0.55, 0.0, 0.7));
	float s = sparkles(auv, 9.0, t);
	col += vec3(s * sparkle_amount);
	COLOR = vec4(col, top_color.a);
}
