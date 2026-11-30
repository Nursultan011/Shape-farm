class_name BuildingView
extends Control
## Анимированная иллюстрация постройки (для экрана фермы). Запечённые слои (BuildingSprite):
## перерисовка только при смене стадии/размера, анимация — через transform.

var index := 0
var stage_override := -1
## Тонировка постройки (например, «закрыта»): см. BuildingSprite.tint.
var tint := Color.WHITE:
	set(v):
		tint = v
		refresh()
var _sprite: BuildingSprite


func _init(i: int = 0) -> void:
	index = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sprite = BuildingSprite.new()
	add_child(_sprite)
	UiKit.full_rect(_sprite)
	resized.connect(refresh)
	refresh()


func refresh() -> void:
	if _sprite == null or size.x <= 0.0:
		return
	var st := stage_override if stage_override >= 0 else Game.building_stage(index)
	_sprite.configure(index, st, size * 0.5 + Vector2(0, -4), minf(size.x, size.y) * 0.9, tint)
