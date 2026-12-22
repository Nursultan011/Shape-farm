class_name MapScreen
extends Control
## Экран карты: вертикальная прокрутка (перетаскивание с инерцией), уровни, верхняя панель
## (монеты, звёзды, серия) и нижняя панель (Ферма, Награды, Сундуки, Достижения, Настройки).

signal level_pressed(n: int)
signal farm_pressed
signal daily_pressed
signal chests_pressed
signal achievements_pressed
signal settings_pressed
signal shop_pressed
signal quests_pressed

var content: MapContent
var marker: MapMarker
var scroll_y := 0.0
var _vel := 0.0
var _dragging := false
var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _moved := 0.0
var _scroll_tween: Tween
var _last_move_us := 0

var coins_pill: PanelContainer
var stars_pill: PanelContainer
var streak_pill: PanelContainer
var play_button: ChunkyButton
var bottom_buttons: Dictionary = {}
var side_buttons: Dictionary = {}      ## магазин и задания (справа под верхней панелью)
var _top_bar: Control
var _bottom_bar: Control
var _current_zone := -1
var _bottom_v: VBoxContainer
var _bottom_h: HBoxContainer
var _landscape := false


func _ready() -> void:
	UiKit.full_rect(self)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	content = MapContent.new()
	add_child(content)
	marker = MapMarker.new()
	content.add_child(marker)
	_build_top_bar()
	_build_bottom_bar()
	_build_side_bar()
	resized.connect(_on_resized)
	Game.profile_changed.connect(refresh)
	_on_resized()
	refresh()
	focus_level(Game.current_level(), false)


func _on_resized() -> void:
	if size.x <= 0:
		return
	_apply_orientation()
	content.rebuild(size.x)
	_place_marker()
	_clamp_scroll()
	_apply_scroll()


func refresh() -> void:
	if not is_inside_tree():
		return
	UiKit.set_pill_text(coins_pill, UiKit.format_int(Game.coins))
	UiKit.set_pill_text(stars_pill, str(Game.total_stars()))
	UiKit.set_pill_text(streak_pill, "x%d" % Game.streak_tier(Game.streak) if Game.streak > 0 else "0")
	streak_pill.modulate = Color.WHITE if Game.streak > 0 else Color(1, 1, 1, 0.75)
	var cur := Game.current_level()
	play_button.set_text_value(Loc.t("Уровень %d") % cur)
	var daily_btn: ChunkyButton = bottom_buttons["daily"]
	daily_btn.set_badge("!" if Game.can_claim_daily() else "")
	var chest_btn: ChunkyButton = bottom_buttons["chests"]
	var ready_cnt := Game.chests_available_count("level") + Game.chests_available_count("star")
	chest_btn.set_badge(str(ready_cnt) if ready_cnt > 0 else "")
	var ach_btn: ChunkyButton = bottom_buttons["achievements"]
	var to_claim := Game.achievements_to_claim()
	ach_btn.set_badge(str(to_claim) if to_claim > 0 else "")
	var farm_btn: ChunkyButton = bottom_buttons["farm"]
	var can_build := false
	for i in Game.BUILDINGS.size():
		if Game.can_upgrade_building(i):
			can_build = true
	var gifts := Game.income_ready_count()
	if gifts > 0:
		farm_btn.set_badge(str(gifts))
	else:
		farm_btn.set_badge("+" if can_build else "", Color("#35d05c"))
	var q := Game.quests_to_claim()
	(side_buttons["quests"] as ChunkyButton).set_badge(str(q) if q > 0 else "")
	content.refresh()
	_place_marker()


func _place_marker() -> void:
	var cur := Game.current_level()
	marker.position = content.level_pos(cur)
	marker.visible = not Game.is_completed(cur)


# ---------------------------------------------------------------------
# Верх / низ
# ---------------------------------------------------------------------

func _build_top_bar() -> void:
	_top_bar = Control.new()
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 0
	_top_bar.offset_right = 0
	_top_bar.offset_top = 0
	_top_bar.offset_bottom = 120
	var shade := GradientBand.new()
	shade.colors = [Color(0.16, 0.05, 0.35, 0.45), Color(0.16, 0.05, 0.35, 0.0)]
	_top_bar.add_child(shade)
	UiKit.full_rect(shade)
	var h := UiKit.hbox(14)
	_top_bar.add_child(h)
	h.set_anchors_preset(Control.PRESET_TOP_WIDE)
	h.offset_top = 22
	h.offset_bottom = 90
	h.offset_left = 16
	h.offset_right = -16
	coins_pill = UiKit.counter_pill("coin", "0")
	stars_pill = UiKit.counter_pill("star", "0")
	streak_pill = UiKit.counter_pill("flame", "0")
	h.add_child(coins_pill)
	h.add_child(stars_pill)
	h.add_child(streak_pill)


func _build_bottom_bar() -> void:
	_bottom_bar = Control.new()
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_bar)
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.offset_left = 0
	_bottom_bar.offset_right = 0
	_bottom_bar.offset_bottom = 0
	_bottom_bar.offset_top = -290
	var shade := GradientBand.new()
	shade.colors = [Color(0.16, 0.05, 0.35, 0.0), Color(0.16, 0.05, 0.35, 0.5)]
	_bottom_bar.add_child(shade)
	UiKit.full_rect(shade)
	var v := UiKit.vbox(16)
	_bottom_bar.add_child(v)
	UiKit.full_rect(v)
	v.offset_bottom = -14
	v.alignment = BoxContainer.ALIGNMENT_END
	play_button = UiKit.button(Loc.t("Уровень 1"), "green", 44, "play", Vector2(400, 112))
	play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_button.pressed.connect(func() -> void: level_pressed.emit(Game.current_level()))
	v.add_child(play_button)
	var h := UiKit.hbox(12)
	v.add_child(h)
	_bottom_v = v
	_bottom_h = h
	var defs := [["farm", "barn", Loc.t("Ферма"), "orange"], ["daily", "calendar", Loc.t("Награды"), "pink"], ["chests", "chest", Loc.t("Сундуки"), "purple"],
		["achievements", "trophy", Loc.t("Успехи"), "blue"], ["settings", "gear", Loc.t("Опции"), "grey"]]
	for d in defs:
		var col := UiKit.vbox(0)
		var b := ChunkyButton.new()
		b.setup("", String(d[3]), 30, String(d[1]), Vector2(104, 98))
		col.add_child(b)
		var l := UiKit.label(String(d[2]), 20)
		col.add_child(l)
		h.add_child(col)
		bottom_buttons[String(d[0])] = b
		var id := String(d[0])
		b.pressed.connect(func() -> void: _on_bottom(id))
	await get_tree().process_frame
	if is_instance_valid(play_button):
		UiKit.pulse_forever(play_button, 1.05, 1.2)


func _build_side_bar() -> void:
	var v := UiKit.vbox(10)
	add_child(v)
	v.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	v.offset_left = -128
	v.offset_right = -8
	v.offset_top = 112
	for d in [["quests", "quest", Loc.t("Задания"), "purple"], ["shop", "shop", Loc.t("Магазин"), "green"]]:
		var col := UiKit.vbox(0)
		var b := ChunkyButton.new()
		b.setup("", String(d[3]), 28, String(d[1]), Vector2(96, 90))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(b)
		col.add_child(UiKit.label(String(d[2]), 20))
		v.add_child(col)
		side_buttons[String(d[0])] = b
	(side_buttons["quests"] as ChunkyButton).pressed.connect(func() -> void: quests_pressed.emit())
	(side_buttons["shop"] as ChunkyButton).pressed.connect(func() -> void: shop_pressed.emit())


## В альбомной ориентации кнопка «Уровень N» встаёт в один ряд с иконками — низ карты вдвое ниже.
func _apply_orientation() -> void:
	if _bottom_v == null or play_button == null:
		return
	var land := size.x > size.y * 1.15
	if land == _landscape and play_button.get_parent() != null:
		return
	_landscape = land
	play_button.get_parent().remove_child(play_button)
	if land:
		_bottom_h.add_child(play_button)
		_bottom_h.move_child(play_button, 0)
		_bottom_bar.offset_top = -170
	else:
		_bottom_v.add_child(play_button)
		_bottom_v.move_child(play_button, 0)
		_bottom_bar.offset_top = -290


func _on_bottom(id: String) -> void:
	match id:
		"farm": farm_pressed.emit()
		"daily": daily_pressed.emit()
		"chests": chests_pressed.emit()
		"achievements": achievements_pressed.emit()
		"settings": settings_pressed.emit()


# ---------------------------------------------------------------------
# Прокрутка
# ---------------------------------------------------------------------

func max_scroll() -> float:
	return maxf(0.0, content.size.y - size.y)


func _clamp_scroll() -> void:
	scroll_y = clampf(scroll_y, 0.0, max_scroll())


func _apply_scroll() -> void:
	# Привязка к физическим пикселям: запечённые куски карты не «плывут» и не мылятся.
	var px := maxf(1.0, get_viewport().get_final_transform().get_scale().y)
	content.position = Vector2(0, -roundf(scroll_y * px) / px)
	content.set_view(scroll_y, size.y)
	var mid_zone := content.zone_at_y(scroll_y + size.y * 0.5)
	if mid_zone != _current_zone:
		_current_zone = mid_zone
		var main := get_parent()
		while main != null and not main.has_method("set_sky_zone"):
			main = main.get_parent()
		if main != null:
			main.call("set_sky_zone", mid_zone)


## Прокрутить так, чтобы уровень n оказался чуть ниже середины экрана.
func focus_level(n: int, animate: bool = true) -> void:
	var target := content.level_pos(n).y - size.y * 0.55
	target = clampf(target, 0.0, max_scroll())
	if _scroll_tween != null:
		_scroll_tween.kill()
	if not animate:
		scroll_y = target
		_apply_scroll()
		return
	_scroll_tween = create_tween()
	_scroll_tween.tween_method(func(v: float) -> void:
		scroll_y = v
		_apply_scroll(), scroll_y, target, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _gui_input(ev: InputEvent) -> void:
	var pressed := false
	var released := false
	var pos := Vector2.ZERO
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				scroll_y += -90.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 90.0
				_clamp_scroll()
				_apply_scroll()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pressed = mb.pressed
		released = not mb.pressed
		pos = mb.position
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.index != 0:
			return
		pressed = st.pressed
		released = not st.pressed
		pos = st.position
	elif ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if not _dragging:
			return
		var p: Vector2 = ev.position
		var dy := p.y - _last_pos.y
		_moved += absf(dy) + absf(p.x - _last_pos.x)
		_last_pos = p
		scroll_y -= dy
		_clamp_scroll()
		_apply_scroll()
		# скорость по реальному времени между событиями, сглаженная (без рывков инерции)
		var now := Time.get_ticks_usec()
		var dt := clampf((now - _last_move_us) / 1000000.0, 0.004, 0.1)
		_last_move_us = now
		_vel = lerpf(_vel, -dy / dt, 0.4)
		accept_event()
		return
	if pressed and not _dragging:
		_dragging = true
		_press_pos = pos
		_last_pos = pos
		_moved = 0.0
		_vel = 0.0
		_last_move_us = Time.get_ticks_usec()
		if _scroll_tween != null:
			_scroll_tween.kill()
		accept_event()
	elif released and _dragging:
		_dragging = false
		# палец остановился перед отпусканием — без инерции
		if Time.get_ticks_usec() - _last_move_us > 120000:
			_vel = 0.0
		if _moved < 16.0:
			_vel = 0.0
			_tap(pos)
		accept_event()


func _process(delta: float) -> void:
	if _dragging or absf(_vel) < 5.0:
		return
	scroll_y += _vel * delta
	_vel *= exp(-delta * 4.0)   # не зависит от частоты кадров
	var before := scroll_y
	_clamp_scroll()
	if before != scroll_y:
		_vel = 0.0
	_apply_scroll()


func _tap(pos: Vector2) -> void:
	var pt := pos + Vector2(0, scroll_y)
	var n := content.level_at(pt)
	if n > 0:
		level_pressed.emit(n)
		return
	var b := content.building_at(pt)
	if b >= 0:
		farm_pressed.emit()
