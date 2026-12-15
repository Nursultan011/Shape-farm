class_name DailyPopup
extends GamePopup
## Ежедневный календарь на 7 дней. Пропуск дня ничего не сбрасывает — просто продолжаешь.

signal claimed(rewards: Dictionary)

var _tiles: Array[PanelContainer] = []
var claim_button: ChunkyButton
var today_override := ""   # для тестов
var _pulse_tw: Tween


func _init() -> void:
	title = Loc.t("Награды")
	ribbon_color = Color("#ff5c9a")
	close_on_dim = true
	panel_width = 660.0


static func reward_row(rewards: Dictionary, icon_size: float = 40.0, font_size: int = 22) -> HBoxContainer:
	var h := UiKit.hbox(4)
	for k in rewards.keys():
		var id := String(k)
		h.add_child(UiKit.icon("coin" if id == "coins" else id, icon_size))
		var amount := int(rewards[k])
		h.add_child(UiKit.label(UiKit.format_int(amount) if id == "coins" else "x%d" % amount, font_size))
	return h


func _build() -> void:
	add_text(Loc.t("Заходи каждый день за подарками! Пропустил день — не беда, прогресс сохраняется."), 22, Palette.INK_SOFT)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(grid)
	for d in Game.DAILY_REWARDS.size():
		var tile := PanelContainer.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.custom_minimum_size = Vector2(136, 150)
		var v := UiKit.vbox(4)
		tile.add_child(v)
		v.add_child(UiKit.label(Loc.t("День %d") % (d + 1), 22))
		var rw: Dictionary = Game.DAILY_REWARDS[d]
		var icons := UiKit.hbox(2)
		for k in rw.keys():
			icons.add_child(UiKit.icon("coin" if String(k) == "coins" else String(k), 52 if rw.size() == 1 else 40))
		v.add_child(icons)
		var amount_t := ""
		for k in rw.keys():
			if amount_t != "":
				amount_t += " "
			amount_t += UiKit.format_int(int(rw[k])) if String(k) == "coins" else "x%d" % int(rw[k])
		v.add_child(UiKit.label(amount_t, 22))
		var chk := UiKit.icon("check", 44)
		chk.name = "Check"
		v.add_child(chk)
		grid.add_child(tile)
		_tiles.append(tile)
	claim_button = add_button(Loc.t("Забрать"), "green", _on_claim, "gift", 38, 104)
	_refresh()


func _today() -> String:
	return today_override if today_override != "" else Game.today_string()


func _refresh() -> void:
	var day := Game.daily_day()
	var can := Game.can_claim_daily(_today())
	var claims := int(Game.daily.get("claims", 0))
	if _pulse_tw != null:
		_pulse_tw.kill()
		_pulse_tw = null
	for d in _tiles.size():
		var tile := _tiles[d]
		var done := d < day or (claims > 0 and day == 0 and not can)
		var is_today := d == day and can
		var col := Color("#fff7e8")
		var edge := Color("#ffb347")
		if done:
			col = Color("#8ee59f")
			edge = Color("#1e9a3f")
		elif is_today:
			col = Color("#ffd23f")
			edge = Color("#e08a00")
		var sb := UiKit.box(col, 22, 7, edge, 4)
		sb.set_content_margin_all(8)
		tile.add_theme_stylebox_override("panel", sb)
		(tile.find_child("Check", true, false) as Control).modulate.a = 1.0 if done else 0.0
		if is_today:
			tile.pivot_offset = tile.custom_minimum_size * 0.5
			_pulse_tw = UiKit.pulse_forever(tile, 1.05, 0.9)
		else:
			tile.scale = Vector2.ONE
	if can:
		claim_button.set_text_value(Loc.t("Забрать"))
		claim_button.set_color("green")
		claim_button.disabled = false
	else:
		claim_button.set_text_value(Loc.t("Приходи завтра!"))
		claim_button.set_color("grey")
		claim_button.disabled = true


func _on_claim() -> void:
	var day := Game.daily_day()
	var rewards := Game.claim_daily(_today())
	if rewards.is_empty():
		return
	Sfx.play("coin")
	Sfx.play("sparkle")
	var tile := _tiles[day]
	UiFx.burst(self, tile.global_position - global_position + tile.size * 0.5, 22)
	claimed.emit(rewards)
	_refresh()
	UiKit.bounce(tile, 1.2, 0.4)
