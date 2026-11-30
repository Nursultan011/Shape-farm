extends Node2D
## Проверка ArtCache: 8x8 фигурок текстурами против процедурной отрисовки; скриншот + draw calls.
var mode := "tex"
func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	if OS.get_environment("AC_MODE") != "proc":
		material = m
	mode = OS.get_environment("AC_MODE") if OS.get_environment("AC_MODE") != "" else "tex"
	for i in 3:
		await get_tree().process_frame
		queue_redraw()
	for i in 10:
		await get_tree().process_frame
	print("AC mode=%s draw_calls=%d cached=%d" % [mode, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), ArtCache.count()])
	get_viewport().get_texture().get_image().save_png("/tmp/ac/%s.png" % mode)
	get_tree().quit()
func _draw() -> void:
	var sz := 80.0
	for c in 8:
		for r in 8:
			var col := (c + r * 3) % 6
			var sp: int = 0 if (c * r) % 7 != 3 else [1, 2, 3, 4, 5][(c + r) % 5]
			var center := Vector2(40 + c * 85, 200 + r * 85)
			if mode == "tex":
				var tex := ArtCache.get_tex("p:%d:%d" % [col, sp], Vector2(sz, sz), func(ci: CanvasItem, px: float) -> void:
					PieceArt.draw_piece(ci, col, sp, Vector2(sz, sz) * 0.5 * px, sz * px))
				draw_texture_rect(tex, Rect2(center - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)
			else:
				PieceArt.draw_piece(self, col, sp, center, sz)
