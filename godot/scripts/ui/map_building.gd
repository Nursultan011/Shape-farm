class_name MapBuilding
extends Control
## Постройка фермы на карте (в конце зоны) с табличкой и стадиями.
## Постройка — BuildingSprite (запечённые слои, анимация через transform), табличка со звёздами —
## одна запечённая текстура, пульсирующий «+» — запечённый значок, масштаб через transform.

var index := 0
var _sprite: BuildingSprite
var _view: BuildingView          ## готовая постройка — тот же рисунок, что на ферме
var _plate: Control
var _plus: Node2D
var _t := 0.0
var _state := ""


class _Plus extends Node2D:
	func _draw() -> void:
		var t := Baked.tex("map_bld_plus", Vector2(46, 46), func(ci: CanvasItem) -> void:
			_draw_plus(ci, Vector2(23, 23)), self)
		if t != null:
			draw_texture_rect(t, Rect2(-23, -23, 46, 46), false)
		else:
			_draw_plus(self, Vector2.ZERO)

	static func _draw_plus(ci: CanvasItem, c: Vector2) -> void:
		ci.draw_circle(c, 19, Icons.OL)
		ci.draw_circle(c, 16, Color("#35d05c"))
		Icons.draw(ci, "plus", c, 22)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sprite = BuildingSprite.new()
	add_child(_sprite)
	UiKit.full_rect(_sprite)
	_view = BuildingView.new(index)
	add_child(_view)
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.material = Baked.material()
	add_child(_plate)
	UiKit.full_rect(_plate)
	_plate.draw.connect(_draw_plate)
	Baked.watch(_plate)
	_plus = _Plus.new()
	_plus.material = Baked.material()
	add_child(_plus)
	resized.connect(refresh)
	set_process(false)
	refresh()


## Пересобрать по текущему состоянию (стадия/доступность улучшения).
func refresh() -> void:
	if _sprite == null:
		return
	var stage := Game.building_stage(index)
	var can_up := stage < Game.BUILDING_STAGES and Game.can_upgrade_building(index)
	var st := "%d:%s:%s" % [stage, can_up, size]
	_sprite.configure(index, stage, Vector2(size.x * 0.5, size.y * 0.5 - 10), minf(size.x, size.y) * 0.82)
	_sprite.visible = stage <= 0
	_view.visible = stage > 0
	_view.position = Vector2(0, -6)
	_view.size = Vector2(size.x, size.y - 56)
	_view.index = index
	if stage > 0:
		_view.refresh()
	if st != _state:
		_state = st
		_plate.queue_redraw()
	_plus.visible = can_up
	if can_up:
		var ts := _name_size()
		_plus.position = Vector2(size.x * 0.5 + ts.x * 0.5 + 22, size.y - 60)
	set_process(can_up)


func _name_size() -> Vector2:
	return UiKit.font(800).get_string_size(Loc.t(String(Game.BUILDINGS[index]["name"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 22)


func _process(delta: float) -> void:
	_t += delta
	if not get_global_rect().intersects(get_viewport_rect()):
		return
	var pulse := 1.0 + 0.12 * sin(_t * 5.0)
	_plus.scale = Vector2(pulse, pulse)


func _draw_plate() -> void:
	var stage := Game.building_stage(index)
	var sz := size
	var key := "map_bld_plate:%d:%d:%d:%d" % [index, stage, int(sz.x), int(sz.y)]
	Baked.draw_baked(_plate, key, Rect2(Vector2.ZERO, sz + Vector2(0, 16)), func(ci: CanvasItem) -> void:
		_plate_art(ci, sz, stage))


func _plate_art(ci: CanvasItem, sz: Vector2, stage: int) -> void:
	var name_t := Loc.t(String(Game.BUILDINGS[index]["name"]))
	var f := UiKit.font(800)
	var fs := 22
	var ts := f.get_string_size(name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(sz.x * 0.5 - ts.x * 0.5 - 16, sz.y - 58, ts.x + 32, 36)
	UiKit.draw_round_rect(ci, r.grow(4), 14, Icons.OL)
	UiKit.draw_round_rect(ci, r, 12, Color("#fff7e8"))
	ci.draw_string(f, Vector2(r.position.x + 16, r.position.y + 26), name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK)
	for i in Game.BUILDING_STAGES:
		var p := Vector2(sz.x * 0.5 + (i - (Game.BUILDING_STAGES - 1) * 0.5) * 23, sz.y - 10)
		Icons.draw(ci, "star" if i < stage else "star_empty", p, 24)
