class_name MapBuilding
extends Control
## Постройка фермы на карте (в конце зоны) с табличкой и стадиями. Анимируется, когда видна.

var index := 0
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	var vr := get_viewport_rect()
	if get_global_rect().intersects(vr):
		queue_redraw()


func _draw() -> void:
	var stage := Game.building_stage(index)
	var c := Vector2(size.x * 0.5, size.y * 0.5 - 10)
	BuildingArt.draw(self, index, stage, c, minf(size.x, size.y) * 0.82, _t)
	# табличка
	var name_t := String(Game.BUILDINGS[index]["name"])
	var f := UiKit.font(800)
	var fs := 22
	var ts := f.get_string_size(name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(size.x * 0.5 - ts.x * 0.5 - 16, size.y - 58, ts.x + 32, 36)
	UiKit.draw_round_rect(self, r.grow(4), 14, Icons.OL)
	UiKit.draw_round_rect(self, r, 12, Color("#fff7e8"))
	draw_string(f, Vector2(r.position.x + 16, r.position.y + 26), name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK)
	# стадии
	for i in Game.BUILDING_STAGES:
		var p := Vector2(size.x * 0.5 + (i - 1) * 26, size.y - 10)
		Icons.draw(self, "star" if i < stage else "star_empty", p, 24)
	if stage < Game.BUILDING_STAGES and Game.can_upgrade_building(index):
		var bp := Vector2(size.x * 0.5 + ts.x * 0.5 + 22, size.y - 60)
		var pulse := 1.0 + 0.12 * sin(_t * 5.0)
		draw_circle(bp, 16 * pulse + 3, Icons.OL)
		draw_circle(bp, 16 * pulse, Color("#35d05c"))
		Icons.draw(self, "plus", bp, 22 * pulse)
