shader_type canvas_item;
// Вывод «запечённых» текстур ArtCache (цвета в них уже умножены на альфу).
// В отличие от CanvasItemMaterial(BLEND_MODE_PREMULT_ALPHA) корректно применяет альфу modulate
// (иначе исчезающая через modulate.a фигурка не тускнеет, а «светлеет»).
// Процедурная отрисовка (вершинные цвета без текстуры) через этот материал тоже корректна.
render_mode blend_premul_alpha;

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * v_mod.rgb * v_mod.a, t.a * v_mod.a);
}
