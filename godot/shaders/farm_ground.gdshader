shader_type canvas_item;
// Земля фермы: бесшовная трава и грунт, смешанные по маске (R — дороги, G — утоптанные дворы,
// B — светлые/тёмные пятна луга) и маске снега. Края дорог неровные за счёт рисунка травы.
uniform vec2 world_size = vec2(2600.0, 4420.0);
uniform sampler2D mask : filter_linear;
uniform sampler2D snow_mask : filter_linear;
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 p = UV * world_size;
	vec3 m = texture(mask, UV).rgb;
	vec3 g = texture(grass, p / 460.0).rgb;
	float n = g.g - 0.784;
	vec3 lawn = g * mix(vec3(0.80, 0.90, 0.78), vec3(1.10, 1.06, 1.12), m.b);
	vec3 soil = texture(dirt, p / 430.0).rgb;
	float s = texture(snow_mask, UV).r;
	float sn = smoothstep(0.35, 0.6, s + n * 1.2);
	lawn = mix(lawn, vec3(0.90, 0.955, 1.0) + n * 0.35, sn);
	vec3 yard = mix(soil, vec3(0.86, 0.90, 0.95), sn * 0.55);
	vec3 col = mix(lawn, yard, smoothstep(0.20, 0.36, m.g + n * 0.9) * 0.5);
	float road = m.r + n * 1.1;
	// тень и сочная кромка травы вдоль дороги
	col *= 1.0 - 0.20 * smoothstep(0.24, 0.44, road);
	float edge = smoothstep(0.44, 0.50, road);
	vec3 way = yard * (0.90 + 0.14 * smoothstep(0.5, 0.95, m.r));
	col = mix(col, way, edge);
	COLOR = vec4(col, 1.0);
}
