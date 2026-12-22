class_name FarmScreen
extends Control
## Экран фермы: большая живая сцена (FarmWorld) с зонами. Её можно таскать, приближать двумя
## пальцами или колесом, а кнопкой «Обзор» — увидеть целиком. Тап по участку — окно улучшения, по пузырю — забрать подарок дня, по «+» — магазин украшений.

signal back_pressed
signal building_pressed(index: int)
signal shop_pressed(tab: String)
signal quests_pressed
signal plans_pressed

var world: FarmWorld
var bottom_buttons: Dictionary = {}
var _stars_pill: PanelContainer
var _coins_pill: PanelContainer
var _hint: Label
var _zoom := 1.0
var _touches := {}                ## индекс пальца -> позиция (щипок)
var _pinch_dist := 0.0
var _cam := Vector2.ZERO          ## левый верхний угол экрана в координатах мира
var _vel := Vector2.ZERO
var _dragging := false
var _last_pos := Vector2.ZERO
var _moved := 0.0
var _last_us := 0
var _cam_tween: Tween
var _placed := false


func _ready() -> void:
	UiKit.full_rect(self)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	world = FarmWorld.new()
	add_child(world)
	_build_top()
	_build_bottom()
	resized.connect(_on_resized)
	Game.profile_changed.connect(refresh)
	_on_resized()
	refresh()


func _build_top() -> void:
	var shade := GradientBand.new()
	shade.colors = [Color(0.16, 0.05, 0.35, 0.4), Color(0.16, 0.05, 0.35, 0.0)]
	add_child(shade)
	shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	shade.offset_left = 0
	shade.offset_right = 0
	shade.offset_bottom = 130
	var h := UiKit.hbox(14)
	add_child(h)
	h.set_anchors_preset(Control.PRESET_TOP_WIDE)
	h.offset_top = 22
	h.offset_bottom = 90
	h.offset_left = 16
	h.offset_right = -16
	_coins_pill = UiKit.counter_pill("coin", "0")
	_stars_pill = UiKit.counter_pill("star", "0")
	h.add_child(_coins_pill)
	h.add_child(_stars_pill)
	_hint = UiKit.label(Loc.t("Трать звёзды за уровни, чтобы отстроить ферму!"), 24)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 100
	_hint.offset_bottom = 170
	_hint.offset_left = 40
	_hint.offset_right = -40


func _build_bottom() -> void:
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 0
	bar.offset_right = 0
	bar.offset_bottom = 0
	bar.offset_top = -170
	var shade := GradientBand.new()
	shade.colors = [Color(0.16, 0.05, 0.35, 0.0), Color(0.16, 0.05, 0.35, 0.5)]
	bar.add_child(shade)
	UiKit.full_rect(shade)
	var h := UiKit.hbox(14)
	bar.add_child(h)
	UiKit.full_rect(h)
	h.offset_bottom = -14
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [["map", "map", Loc.t("Карта"), "blue"], ["plans", "hammer", Loc.t("Планы"), "orange"], ["view", "zoom", Loc.t("Обзор"), "pink"], ["shop", "shop", Loc.t("Магазин"), "green"], ["quests", "quest", Loc.t("Задания"), "purple"]]:
		var col := UiKit.vbox(0)
		col.alignment = BoxContainer.ALIGNMENT_END
		var b := ChunkyButton.new()
		b.setup("", String(d[3]), 32, String(d[1]), Vector2(112, 100))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.name = "Farm_" + String(d[0])
		col.add_child(b)
		col.add_child(UiKit.label(String(d[2]), 22))
		h.add_child(col)
		bottom_buttons[String(d[0])] = b
	(bottom_buttons["map"] as ChunkyButton).pressed.connect(func() -> void: back_pressed.emit())
	(bottom_buttons["plans"] as ChunkyButton).pressed.connect(func() -> void: plans_pressed.emit())
	(bottom_buttons["view"] as ChunkyButton).pressed.connect(toggle_overview)
	(bottom_buttons["shop"] as ChunkyButton).pressed.connect(func() -> void: shop_pressed.emit("decor"))
	(bottom_buttons["quests"] as ChunkyButton).pressed.connect(func() -> void: quests_pressed.emit())


func refresh() -> void:
	if not is_inside_tree():
		return
	UiKit.set_pill_text(_stars_pill, str(Game.stars_available()))
	UiKit.set_pill_text(_coins_pill, UiKit.format_int(Game.coins))
	_hint.visible = Game.farm_upgrades_total() == 0
	var n := Game.quests_to_claim()
	(bottom_buttons["quests"] as ChunkyButton).set_badge(str(n) if n > 0 else "")
	var ready := 0
	for i in Game.BUILDINGS.size():
		if Game.can_upgrade_building(i):
			ready += 1
	(bottom_buttons["plans"] as ChunkyButton).set_badge(str(ready) if ready > 0 else "", Color("#35d05c"))
	world.refresh()


# ---------------------------------------------------------------------
# Камера
# ---------------------------------------------------------------------

func _on_resized() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = near_zoom() if not _placed else clampf(_zoom, min_zoom(), max_zoom())
	if not _placed:
		_placed = true
		_cam = _cam_for(_start_point())
	_apply()


## Самый дальний вид: ферма занимает весь экран, без пустых краёв.
func min_zoom() -> float:
	return maxf(size.x / FarmWorld.SIZE.x, size.y / FarmWorld.SIZE.y)


## Обычный вид: зона помещается по ширине телефона.
func near_zoom() -> float:
	return maxf(min_zoom(), clampf(size.x / 900.0, 0.6, 1.1))


func max_zoom() -> float:
	return maxf(1.5, min_zoom())


func is_overview() -> bool:
	return _zoom < near_zoom() * 0.8


## Масштаб z, при котором точка экрана at остаётся на месте.
func _zoom_at(z: float, at: Vector2) -> void:
	var p := (at - world.position) / _zoom
	_zoom = clampf(z, min_zoom(), max_zoom())
	_cam = p - at / _zoom
	_apply()


func toggle_overview() -> void:
	var mid := _cam + size / _zoom * 0.5
	fly_to(mid, near_zoom() if is_overview() else min_zoom())


## Куда смотреть при входе: готовый подарок → доступное улучшение → амбар.
func _start_point() -> Vector2:
	for i in Game.BUILDINGS.size():
		if Game.income_ready(i):
			return world.building_center(i)
	for i in Game.BUILDINGS.size():
		if Game.can_upgrade_building(i):
			return world.building_center(i)
	return world.building_center(0) + Vector2(0, 40)


func _cam_for(p: Vector2) -> Vector2:
	return _clamped(p - size / _zoom * 0.5)


func _clamped(c: Vector2) -> Vector2:
	var m := (FarmWorld.SIZE - size / _zoom).max(Vector2.ZERO)
	return c.clamp(Vector2.ZERO, m)


func _apply() -> void:
	_cam = _clamped(_cam)
	world.scale = Vector2(_zoom, _zoom)
	var px := maxf(1.0, get_viewport().get_final_transform().get_scale().y)
	world.position = (-_cam * _zoom * px).round() / px


func focus_on(p: Vector2, animate: bool = true) -> void:
	fly_to(p, near_zoom(), animate)


## Плавно перелететь: точка мира p окажется в центре экрана при масштабе z.
func fly_to(p: Vector2, z: float, animate: bool = true) -> void:
	_vel = Vector2.ZERO
	if _cam_tween != null:
		_cam_tween.kill()
	var z0 := _zoom
	var c0 := _cam + size / _zoom * 0.5
	z = clampf(z, min_zoom(), max_zoom())
	var step := func(k: float) -> void:
		_zoom = lerpf(z0, z, k)
		_cam = c0.lerp(p, k) - size / _zoom * 0.5
		_apply()
	if not animate:
		step.call(1.0)
		return
	_cam_tween = create_tween()
	_cam_tween.tween_method(step, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Экранная точка мира (для эффектов и тестов).
func world_to_screen(p: Vector2) -> Vector2:
	return world.position + p * _zoom


# ---------------------------------------------------------------------
# Праздник улучшения и покупки
# ---------------------------------------------------------------------

func celebrate_building(i: int) -> void:
	focus_on(world.step_center(i, Game.building_stage(i)))
	world.bounce_building(i)
	Sfx.play("unlock")
	Sfx.play("sparkle")
	_confetti_later()


func celebrate_decor(id: String) -> void:
	world.refresh()
	focus_on(world.decor_center(id))
	world.pop_decor(id)
	Sfx.play("unlock")
	_confetti_later()


func _confetti_later() -> void:
	get_tree().create_timer(0.35, false).timeout.connect(func() -> void:
		if is_inside_tree():
			UiFx.confetti(self, Rect2(Vector2(size.x * 0.25, size.y * 0.32), Vector2(size.x * 0.5, 10)), 40))


func collect(i: int) -> void:
	var rewards := Game.collect_income(i)
	if rewards.is_empty():
		return
	Sfx.play("coin")
	world.bounce_building(i)
	var at := world_to_screen(FarmWorld.ground_pos(i) + Vector2(0, -320))
	UiFx.burst(self, at, 18)
	var row := DailyPopup.reward_row(rewards, 56, 36)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.position = at - Vector2(70, 30)
	var tw := row.create_tween()
	tw.tween_property(row, "position:y", row.position.y - 110, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(row, "modulate:a", 0.0, 0.5).set_delay(0.7)
	tw.tween_callback(row.queue_free)


# ---------------------------------------------------------------------
# Ввод
# ---------------------------------------------------------------------

func _gui_input(ev: InputEvent) -> void:
	if _pinch(ev):
		accept_event()
		return
	if ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if not _dragging:
			return
		var d: Vector2 = ev.position - _last_pos
		_last_pos = ev.position
		_moved += d.length()
		_cam -= d / _zoom
		_apply()
		var now := Time.get_ticks_usec()
		var dt := clampf((now - _last_us) / 1000000.0, 0.004, 0.1)
		_last_us = now
		_vel = _vel.lerp(-d / _zoom / dt, 0.4)
		accept_event()
		return
	var pressed := false
	var pos := Vector2.ZERO
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				_zoom_at(_zoom * (1.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.08), mb.position)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pressed = mb.pressed
		pos = mb.position
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.index != 0:
			return
		pressed = st.pressed
		pos = st.position
	else:
		return
	if pressed and not _dragging:
		_dragging = true
		_last_pos = pos
		_moved = 0.0
		_vel = Vector2.ZERO
		_last_us = Time.get_ticks_usec()
		if _cam_tween != null:
			_cam_tween.kill()
	elif not pressed and _dragging:
		_dragging = false
		if Time.get_ticks_usec() - _last_us > 120000:
			_vel = Vector2.ZERO
		if _moved < 16.0:
			_vel = Vector2.ZERO
			_tap((pos - world.position) / _zoom)
	accept_event()


## Щипок двумя пальцами (и жест трекпада). true — событие обработано.
func _pinch(ev: InputEvent) -> bool:
	if ev is InputEventMagnifyGesture:
		_zoom_at(_zoom * (ev as InputEventMagnifyGesture).factor, (ev as InputEventMagnifyGesture).position)
		return true
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() == 2:
			var v: Array = _touches.values()
			_pinch_dist = (v[0] as Vector2).distance_to(v[1])
			_moved = 1000.0     # это уже не тап
			_vel = Vector2.ZERO
			return true
		if _touches.size() == 1:
			_last_pos = _touches.values()[0]
		return st.index != 0
	if _touches.size() < 2:
		return false
	if ev is InputEventScreenDrag:
		var before: Vector2 = ((_touches.values()[0] as Vector2) + (_touches.values()[1] as Vector2)) * 0.5
		_touches[(ev as InputEventScreenDrag).index] = ev.position
		var v: Array = _touches.values()
		var mid := ((v[0] as Vector2) + (v[1] as Vector2)) * 0.5
		var d := (v[0] as Vector2).distance_to(v[1])
		_cam -= (mid - before) / _zoom
		_apply()
		if _pinch_dist > 10.0 and d > 10.0:
			_zoom_at(_zoom * d / _pinch_dist, mid)
		_pinch_dist = d
	return ev is InputEventScreenDrag or ev is InputEventMouseMotion


func _process(delta: float) -> void:
	if _dragging or _vel.length() < 5.0:
		return
	_cam += _vel * delta
	_vel *= exp(-delta * 4.0)
	_apply()


func _tap(pt: Vector2) -> void:
	if is_overview():
		focus_on(pt)      # с высоты сначала подлетаем к выбранному месту
		return
	var b := world.bubble_at(pt)
	if b >= 0:
		collect(b)
		return
	if world.mark_at(pt) != "":
		Sfx.play("click")
		shop_pressed.emit("decor")
		return
	var p := world.prop_at(pt)
	if p != null:
		p.jump = 0.8
		Sfx.play("pop", 1.2)
		return
	b = world.building_at(pt)
	if b < 0:
		return
	if Game.income_ready(b):
		collect(b)
		return
	Sfx.play("click")
	building_pressed.emit(b)
