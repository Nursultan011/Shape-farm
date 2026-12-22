class_name FarmWorld
extends Node2D
## Большая изометрическая ферма: общий двор с украшениями из магазина и 8 участков — по одному на
## зону карты. Закрытый участок зарос лесом, открытый — запущен (доски, камни, сорняки). Каждая
## ступень приводит его в порядок: постройка, грядка, загон с животными, домик, праздничный уголок.
## Что и где стоит — FarmLayout (генерируется), спрайты — FarmArt. Порядок перекрытия — y-сортировка.

const SIZE := FarmLayout.SIZE
## Пятно участка: тап в него открывает окно постройки.
const ZONE_BOX := Rect2(-400, -270, 860, 610)

## Места украшений на общем дворе (точка «земли»). К первому подъезжает камера после покупки.
const SPOTS := {
	"flowers": [Vector2(1010, 1380), Vector2(1590, 1390), Vector2(1020, 1610), Vector2(1580, 1610)],
	"fence": [],      # вокруг пруда, см. spots()
	"bench": [Vector2(1165, 1330), Vector2(1440, 1610)],
	"trees": [Vector2(180, 1330), Vector2(230, 1650), Vector2(2420, 1240), Vector2(1790, 1270), Vector2(1600, 1800)],
	"scarecrow": [Vector2(430, 1480)],
	"sheep": [Vector2(850, 1500), Vector2(900, 1560), Vector2(820, 1550)],
	"lanterns": [Vector2(1190, 1270), Vector2(1425, 1280), Vector2(1170, 1680), Vector2(1440, 1690)],
	"pig": [Vector2(330, 1620)],
	"well": [Vector2(800, 1330)],
	"cow": [Vector2(1720, 1660)],
	"dog": [Vector2(1620, 1270)],
	"pond": [Vector2(2070, 1520)],
	"tractor": [Vector2(660, 1610)],
	"balloon": [Vector2(960, 1780)],
	"rainbow_arc": [Vector2(2110, 1390)],
	"statue": [Vector2(1300, 1480)],
}
const WALKS := {"sheep": Vector2(2.4, 1.6), "pig": Vector2(3.0, 1.2), "cow": Vector2(3.2, 1.0), "dog": Vector2(1.6, 1.6)}

var _props: Node2D
var _over: Node2D
var _zones: Array[Dictionary] = []       ## {"state": ключ, "nodes": {группа: [узлы]}, "building": FarmBuilding}
var _bubbles: Array[FarmBubble] = []
var _plates: Array[PanelContainer] = []
var _marks: Array[Control] = []
var _decor_nodes := {}
var _moving: Array[FarmProp] = []
var _ready_done := false
var _time := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	_add_ground()
	_props = Node2D.new()
	_props.y_sort_enabled = true
	add_child(_props)
	_over = Node2D.new()
	add_child(_over)
	for t in FarmLayout.TREES + FarmLayout.SMALL:
		_add_prop(String(t[0]), Vector2(t[1], t[2]))
	_add_prop("crop_carrot", Vector2(420, 1470))
	for i in Game.BUILDINGS.size():
		_zones.append({"state": "", "nodes": {}, "building": null})
		var b := FarmBubble.new()
		b.position = ground_pos(i) + Vector2(-52, -330)
		_over.add_child(b)
		_bubbles.append(b)
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.add_child(p)
		_plates.append(p)
	refresh()
	_ready_done = true


func _add_ground() -> void:
	var g := ColorRect.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size = SIZE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/farm_ground.gdshader")
	m.set_shader_parameter("world_size", SIZE)
	for d in [["mask", "ground_mask"], ["snow_mask", "ground_snow"], ["grass", "grass"], ["dirt", "dirt"]]:
		m.set_shader_parameter(d[0], load(FarmArt.DIR + String(d[1]) + ".png"))
	g.material = m
	add_child(g)


# ---------------------------------------------------------------------
# Состояние
# ---------------------------------------------------------------------

func refresh() -> void:
	for i in _zones.size():
		_refresh_zone(i)
		_bubbles[i].visible = Game.income_ready(i)
		if _bubbles[i].visible:
			var rewards := Game.income_of(i)
			_bubbles[i].icon.icon_id = "coin" if rewards.has("coins") else String(rewards.keys()[0])
	for it in Game.DECOR:
		var id := String(it["id"])
		if Game.has_decor(id) and not _decor_nodes.has(id):
			_add_decor(id)
	_refresh_marks()


## Группы предметов участка: "wild" — заросли, "ruin" — запустение, 1..5 — ступени.
func _refresh_zone(i: int) -> void:
	var z := _zones[i]
	var st := Game.building_stage(i)
	var want: Array = []
	if not Game.building_unlocked(i):
		want.append("wild")
	elif st == 0:
		want.append("ruin")
	for k in range(1, st + 1):
		want.append(str(k))
	var nodes: Dictionary = z["nodes"]
	for g in nodes.keys():
		if not want.has(g):
			for n: Node2D in nodes[g]:
				_vanish(n)
			nodes.erase(g)
	for g: String in want:
		if not nodes.has(g):
			nodes[g] = _build_group(i, g)
	if st > 0:
		var b: FarmBuilding = z["building"]
		if b == null:
			b = FarmBuilding.new()
			b.position = ground_pos(i)
			_props.add_child(b)
			z["building"] = b
		b.setup(String(Game.BUILDINGS[i]["id"]), FarmBuilding.version_for(st), Game.building_style(i))
	var key := "%d:%s:%s" % [st, Game.building_unlocked(i), Game.can_upgrade_building(i)]
	if key != z["state"]:
		z["state"] = key
		_fill_plate(i)


func _build_group(i: int, g: String) -> Array:
	var out: Array = []
	var list: Array = []
	match g:
		"wild": list = FarmLayout.WILD[i]
		"ruin": list = FarmLayout.RUINS[i]
		_: list = FarmLayout.STEPS[i][int(g) - 1]
	var k := 0
	for d in list:
		var p := _add_prop(String(d[0]), Vector2(d[1], d[2]))
		out.append(p)
		if _ready_done:
			_appear(p, 0.35 + 0.05 * k)
		k += 1
	if g.is_valid_int():
		for a in (FarmLayout.ANIMALS[i] as Dictionary).get(str(int(g) - 1), []):
			var p := _add_prop(String(a[0]), ground_pos(i))
			p.walk(ground_pos(i), Rect2(a[1], a[2], float(a[3]) - float(a[1]), float(a[4]) - float(a[2])))
			_moving.append(p)
			out.append(p)
			if _ready_done:
				_appear(p, 0.9)
	return out


func _appear(p: Node2D, delay: float) -> void:
	p.scale = Vector2(0.01, 0.01)
	var tw := p.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(p, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _vanish(n: Node2D) -> void:
	_moving.erase(n)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2(0.01, 0.01), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


## Табличка участка: название и ступени; зелёная — можно улучшать, серая с замком — ещё закрыто.
func _fill_plate(i: int) -> void:
	var p := _plates[i]
	for c in p.get_children():
		p.remove_child(c)
		c.queue_free()
	var st := Game.building_stage(i)
	var open := Game.building_unlocked(i)
	var can := Game.can_upgrade_building(i)
	var sb := UiKit.box(Color("#3fbf55") if can else (Color("#fff7e8") if open else Color("#5b4a78")), 22, 5, Color("#1e7a35") if can else (Color("#c98a4b") if open else Color("#33254d")), 3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	var h := UiKit.hbox(6)
	p.add_child(h)
	if not open:
		h.add_child(UiKit.icon("lock", 34))
		h.add_child(UiKit.label(Loc.t("Зона %d") % (i + 1), 26))
	else:
		var v := UiKit.vbox(0)
		var t := Loc.t(String(Game.BUILDINGS[i]["name"]))
		v.add_child(UiKit.label(t, 24) if can else UiKit.ink_label(t, 24))
		var s := UiKit.hbox(1)
		for k in Game.BUILDING_STAGES:
			s.add_child(UiKit.icon("star" if k < st else "star_empty", 21))
		v.add_child(s)
		h.add_child(v)
		if can:
			h.add_child(UiKit.icon("plus", 32))
	p.reset_size()
	p.position = ground_pos(i) + Vector2(-40 - p.size.x * 0.5, 92)


## Купленное украшение: предметы «вырастают» один за другим.
func pop_decor(id: String) -> void:
	var k := 0
	for p: FarmProp in _decor_nodes.get(id, []):
		_appear(p, 0.35 + 0.07 * k)
		k += 1


func bounce_building(i: int) -> void:
	var b: FarmBuilding = _zones[i]["building"]
	if b == null:
		return
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.12, 0.86), 0.1)
	tw.tween_property(b, "scale", Vector2(0.92, 1.14), 0.12)
	tw.tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


static func ground_pos(i: int) -> Vector2:
	return FarmLayout.ZONES[i]


func building_center(i: int) -> Vector2:
	return ground_pos(i) + Vector2(0, 10)


## Середина того, что появляется на ступени (камера показывает новинку).
func step_center(i: int, stage: int) -> Vector2:
	var list: Array = FarmLayout.STEPS[i][clampi(stage, 1, 5) - 1]
	var c := Vector2.ZERO
	for d in list:
		c += (Vector2(d[1], d[2]) - ground_pos(i)) / list.size()
	return ground_pos(i) + c * 0.55


func decor_center(id: String) -> Vector2:
	var s := spots(id)
	return s[0] + Vector2(0, -40) if not s.is_empty() else SIZE * 0.5


static func spots(id: String) -> Array:
	if id != "fence":
		return SPOTS.get(id, [])
	var out: Array = []
	var c: Vector2 = SPOTS["pond"][0]
	for k in 4:
		out.append(c + FarmArt.grid(-3.0 + k * 2.0, -3.8))
		out.append(c + FarmArt.grid(-3.0 + k * 2.0, 3.8))
	for k in 4:
		out.append(c + FarmArt.grid(4.0, -2.8 + k * 1.86))
		if k != 2:
			out.append(c + FarmArt.grid(-4.0, -2.8 + k * 1.86))
	return out


# ---------------------------------------------------------------------
# Тап
# ---------------------------------------------------------------------

func building_at(pt: Vector2) -> int:
	for i in _zones.size():
		if Rect2(ground_pos(i) + ZONE_BOX.position, ZONE_BOX.size).has_point(pt):
			return i
	return -1


func bubble_at(pt: Vector2) -> int:
	for i in _bubbles.size():
		if _bubbles[i].visible and Rect2(_bubbles[i].position, _bubbles[i].size).grow(14).has_point(pt):
			return i
	return -1


## Незанятое место украшения под пальцем → id.
func mark_at(pt: Vector2) -> String:
	for m in _marks:
		if Rect2(m.position, m.size).grow(12).has_point(pt):
			return String(m.get_meta("id"))
	return ""


## Ближайшее к зрителю животное или украшение под пальцем.
func prop_at(pt: Vector2) -> FarmProp:
	var best: FarmProp = null
	for p in _moving:
		if p.hit(pt) and (best == null or p.position.y > best.position.y):
			best = p
	return best


# ---------------------------------------------------------------------
# Сборка
# ---------------------------------------------------------------------

func _add_prop(art: String, pos: Vector2) -> FarmProp:
	var p := FarmProp.new(art)
	p.position = pos
	_props.add_child(p)
	return p


func _add_decor(id: String) -> void:
	var nodes: Array = []
	var k := 0
	for pos: Vector2 in spots(id):
		var art := String(FarmArt.DECOR_ICON[id])
		if id == "fence" and k >= 8:
			art = "picket_y"
		var p := _add_prop(art, pos)
		if WALKS.has(id):
			var w: Vector2 = WALKS[id]
			p.walk(pos, Rect2(-w * 0.5, w))
			_moving.append(p)
		elif id == "balloon":
			p.origin = pos
			p.lift = 120.0
			_moving.append(p)
		elif id == "pond":
			p.position.y -= 90.0      # вода лежит на земле: всё, что на берегу и на воде, рисуется поверх
			p.lift = -90.0
		nodes.append(p)
		k += 1
	if id == "dog":
		nodes.append(_add_prop("doghouse", SPOTS["dog"][0] + Vector2(70, -50)))
	elif id == "pond":
		for d in 3:
			var duck := _add_prop("duck", SPOTS["pond"][0])
			duck.speed = 0.4
			duck.walk(SPOTS["pond"][0], Rect2(-1.7, -0.9, 3.0, 1.8))
			_moving.append(duck)
			nodes.append(duck)
	for p: FarmProp in nodes:
		p.decor_id = id
	_decor_nodes[id] = nodes


## Значки «+» на местах трёх самых дешёвых ещё не купленных украшений — что можно добавить дальше.
func _refresh_marks() -> void:
	for m in _marks:
		m.queue_free()
	_marks.clear()
	for it in Game.DECOR:
		var id := String(it["id"])
		if Game.has_decor(id) or spots(id).is_empty():
			continue
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", UiKit.pill_style(Color(0.17, 0.08, 0.35, 0.6)))
		var h := UiKit.hbox(4)
		h.add_child(UiKit.icon("plus", 26))
		h.add_child(UiKit.icon("coin", 32))
		h.add_child(UiKit.label(UiKit.format_int(Game.shop_price(int(it["price"]))), 24))
		p.add_child(h)
		p.set_meta("id", id)
		_over.add_child(p)
		p.reset_size()
		p.position = (spots(id)[0] as Vector2) - Vector2(p.size.x * 0.5, 44)
		_marks.append(p)
		if _marks.size() >= 3:
			break


func _process(delta: float) -> void:
	_time += delta
	for p in _moving:
		p.animate(delta)
	for i in _bubbles.size():
		if _bubbles[i].visible:
			_bubbles[i].position.y = ground_pos(i).y - 330.0 + sin(_time * 3.0 + i) * 8.0
