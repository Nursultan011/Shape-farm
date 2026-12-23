extends Node
## Autoload «Bridge»: мост к React Native через singleton «ReactNative» (react-native-godot).
## Если игра запущена отдельно (без RN), мост молчит и всё работает как обычно.
##
## Godot -> RN: ready/state (профиль Game.to_public_dict()), level_start {level},
##   level_end {level, won, stars, score, coins}, cascade {level}, special {kind},
##   booster {id}, reward {kind, amount}, open_url {url}.
## RN -> Godot: get_state, set_hud {visible}, reset, toast {text}, open_level {level}.
## Все входящие сообщения (кроме get_state) пересылаются сигналом message_received — их обрабатывает main.gd.

signal message_received(msg: Dictionary)

var _rn: Object = null
var hud_visible := true
## Для тестов: последние отправленные сообщения (пишутся всегда, даже без RN).
var sent_log: Array[Dictionary] = []
const LOG_LIMIT := 64

var _state_queued := false


func _ready() -> void:
	if Engine.has_singleton("ReactNative"):
		_rn = Engine.get_singleton("ReactNative")
		_rn.call("on_message", _on_message)
		print("[Bridge] ReactNative singleton подключён")
	Game.profile_changed.connect(_queue_state)
	Game.coins_changed.connect(func(_c: int) -> void: _queue_state())
	Game.reward_granted.connect(func(kind: String, amount: int) -> void: send("reward", {"kind": kind, "amount": amount}))
	send("ready", Game.to_public_dict())


func is_embedded() -> bool:
	return _rn != null


func send(type: String, data: Dictionary = {}) -> void:
	var payload := data.duplicate()
	payload["type"] = type
	sent_log.append(payload)
	if sent_log.size() > LOG_LIMIT:
		sent_log.pop_front()
	if _rn == null:
		return
	_rn.call("emit_message", payload)


## Открыть страницу в браузере: в приложении это делает оболочка, отдельно — сама система.
func open_url(url: String) -> void:
	send("open_url", {"url": url})
	if _rn == null and DisplayServer.get_name() != "headless":
		OS.shell_open(url)


func send_state() -> void:
	_state_queued = false
	send("state", Game.to_public_dict())


func _queue_state() -> void:
	if _state_queued:
		return
	_state_queued = true
	call_deferred("send_state")


## Точка входа для сообщений из RN (и для тестов).
func handle_message(msg: Variant) -> void:
	_on_message(msg)


func _on_message(msg: Variant) -> void:
	var d: Dictionary = msg if msg is Dictionary else {}
	var type := String(d.get("type", ""))
	match type:
		"get_state":
			send_state()
		"set_hud":
			hud_visible = bool(d.get("visible", true))
			message_received.emit(d)
		"reset":
			Game.reset()
			message_received.emit(d)
			send_state()
		_:
			message_received.emit(d)
