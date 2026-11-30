extends Node2D
## Галерея процедурной графики: все фигурки, спец-фигурки, блокеры, иконки целей.
## Запуск со скриншотом: xvfb-run -a -s "-screen 0 720x1280x24" godot --path godot --rendering-driver opengl3 --resolution 720x1280 tests/art_gallery.tscn
## Путь скриншота: env ART_SHOT (по умолчанию user://art_gallery.png).

var _t := 0.0
var _frames := 0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var sky := ColorRect.new()
	sky.size = Vector2(720, 1280)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky.gdshader")
	sky.material = mat
	sky.show_behind_parent = true
	add_child(sky)
	move_child(sky, 0)


func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	queue_redraw()
	if _frames == 30:
		var path := OS.get_environment("ART_SHOT")
		if path == "":
			path = "user://art_gallery.png"
		get_viewport().get_texture().get_image().save_png(path)
		print("ART_GALLERY saved ", path)
		if DisplayServer.get_name() == "headless" or OS.get_environment("ART_QUIT") != "":
			get_tree().quit()


func _label(text: String, pos: Vector2) -> void:
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 110, 15, 5, Color("#2b1450"))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 110, 15, Color.WHITE)


func _panel(r: Rect2) -> void:
	draw_style_box(_sb(), r)


func _sb() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.BOARD_BG
	sb.set_corner_radius_all(24)
	return sb


func _cell(rect: Rect2, i: int) -> void:
	draw_rect(rect.grow(-2), Palette.CELL_A if i % 2 == 0 else Palette.CELL_B)


func _draw() -> void:
	var cs := 100.0
	var ox := 60.0
	# ряд 1: обычные фигурки на клетках
	_panel(Rect2(20, 20, 680, 250))
	for i in 6:
		var c := Vector2(ox + i * cs + 50, 90)
		_cell(Rect2(c - Vector2(50, 50), Vector2(100, 100)), i)
		PieceArt.draw_piece(self, i, 0, c, cs * 0.92, _t)
	# ракеты
	for i in 6:
		var c := Vector2(ox + i * cs + 50, 200)
		_cell(Rect2(c - Vector2(50, 50), Vector2(100, 100)), i + 1)
		PieceArt.draw_piece(self, i, 1 if i < 3 else 2, c, cs * 0.92, _t)
	# спец
	_panel(Rect2(20, 285, 680, 250))
	var specials := [[0, 3], [3, 3], [1, 4], [4, 4], [0, 5], [100, 0]]
	for i in 6:
		var c := Vector2(ox + i * cs + 50, 355)
		_cell(Rect2(c - Vector2(50, 50), Vector2(100, 100)), i)
		PieceArt.draw_piece(self, specials[i][0], specials[i][1], c, cs * 0.92, _t + i)
	# блокеры
	for i in 6:
		var c := Vector2(ox + i * cs + 50, 465)
		var r := Rect2(c - Vector2(50, 50), Vector2(100, 100))
		_cell(r, i + 1)
		match i:
			0, 1, 2:
				PieceArt.draw_hay(self, i + 1, r)
			3, 4:
				PieceArt.draw_piece(self, i, 0, c, cs * 0.92)
				PieceArt.draw_ice(self, 5 - i, r)
			5:
				PieceArt.draw_grass(self, 2, r)
				PieceArt.draw_piece(self, 5, 0, c, cs * 0.92)
	# мини-поле с травой
	_panel(Rect2(20, 550, 680, 330))
	var layout := ["gGgGgG", "-g-G-g", "gg--GG"]
	for r in 3:
		for c in 6:
			var rect := Rect2(ox + c * cs, 565 + r * cs, cs, cs)
			_cell(rect, r + c)
			var ch: String = (layout[r] as String)[c]
			if ch == "g":
				PieceArt.draw_grass(self, 1, rect)
			elif ch == "G":
				PieceArt.draw_grass(self, 2, rect)
			PieceArt.draw_piece(self, (r * 2 + c) % 6, 0, rect.get_center(), cs * 0.92, _t)
	# иконки целей
	_panel(Rect2(20, 895, 680, 360))
	var keys := ["c0", "c1", "c2", "c3", "c4", "c5", "hay", "ice", "grass", "carrot", "score"]
	for i in keys.size():
		var col := i % 6
		var row := i / 6
		var c := Vector2(ox + col * cs + 50, 965 + row * 150)
		PieceArt.draw_goal_icon(self, keys[i], c, 76)
		_label(keys[i], c + Vector2(-55, 62))
