class_name BuildingView
extends Control
## Постройка, вписанная в прямоугольник (окна фермы и планов). stage_override < 0 — текущая ступень.

var index := 0
var stage_override := -1
var style_override := -1
var tint := Color.WHITE
var _b: FarmBuilding


func _init(i: int = 0) -> void:
	index = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	_b = FarmBuilding.new()
	add_child(_b)
	resized.connect(refresh)
	refresh()


func refresh() -> void:
	if _b == null or size.x <= 2.0:
		return
	var st := stage_override if stage_override >= 0 else Game.building_stage(index)
	_b.setup(String(Game.BUILDINGS[index]["id"]), FarmBuilding.version_for(st), style_override if style_override >= 0 else Game.building_style(index))
	var r := _b.bounds()
	if FarmBuilding.HUBS.has(_b.id):
		r = r.merge(Rect2(-130, -310, 260, 300))
	var k := minf(size.x / r.size.x, size.y / r.size.y)
	_b.scale = Vector2(k, k)
	_b.position = size * 0.5 - r.get_center() * k
	_b.modulate = tint
