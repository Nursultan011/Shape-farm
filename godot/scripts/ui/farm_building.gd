class_name FarmBuilding
extends Node2D
## Постройка фермы: картинка нужного вида (ступени 1–3 — обычная, 4–5 — большая) и, у мельницы
## и ветряка, вращающиеся крылья. Крылья нарисованы анфас и наклонены в плоскость стены.

## Ступица крыльев в клетках и высоте: [gy, z] для обычной и большой постройки.
const HUBS := {"mill": [[1.88, 3.95], [2.03, 4.55]], "windmill": [[0.86, 4.7], [0.86, 5.3]]}
const ROTORS := {"mill": "sails", "windmill": "blades"}

var id := ""
var version := 0
var style := -1
var _rotor: Sprite2D
var _body: Sprite2D
var speed := 0.6


static func version_for(stage: int) -> int:
	return 2 if stage >= 4 else 1


static func _sprite(tex: Texture2D, key: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	var a: Array = FarmLayout.BUILDINGS.get(key, [0, 0])
	s.offset = -Vector2(a[0], a[1]) * FarmLayout.SPRITE_SCALE
	s.scale = Vector2.ONE / FarmLayout.SPRITE_SCALE
	return s


func setup(building: String, ver: int, st: int) -> void:
	if id == building and version == ver and style == st:
		return
	id = building
	version = ver
	style = st
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rotor = null
	_body = _sprite(FarmArt.building_tex(id, ver, st), "b_%s_%d_%d" % [id, ver, st])
	add_child(_body)
	if HUBS.has(id):
		var h: Array = HUBS[id][ver - 1]
		var plane := Node2D.new()
		plane.transform = Transform2D(FarmArt.AX / FarmArt.UNIT, Vector2(0, FarmArt.UP / FarmArt.UNIT), FarmArt.grid(0, h[0]) - Vector2(0, float(h[1]) * FarmArt.UP))
		var key := "%s_%d" % [ROTORS[id], st]
		var spin := Node2D.new()
		_rotor = _sprite(load(FarmArt.DIR + "buildings/" + key + ".png"), key)
		spin.add_child(_rotor)
		plane.add_child(spin)
		add_child(plane)
		speed = 0.5 if id == "mill" else 1.1
	set_process(_rotor != null)


func _process(delta: float) -> void:
	(_rotor.get_parent() as Node2D).rotation += delta * speed


## Прямоугольник картинки вокруг точки «земли».
func bounds() -> Rect2:
	var k := 1.0 / FarmLayout.SPRITE_SCALE
	return Rect2(_body.offset * k, _body.texture.get_size() * k)
