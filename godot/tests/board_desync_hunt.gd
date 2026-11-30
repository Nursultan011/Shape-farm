extends Node
## Регрессия рассинхрона вью/логики (исходно — харнесс ревьюера).
## Гоняет Board на уровнях с ускоренным временем, после каждого хода сверяет узлы с логикой
## (цвет, спец., позиции, слои) и считает принудительные ресинки. Часть ходов — бустер shuffle.
##   godot --headless --path godot tests/board_desync_hunt.tscn
## env: HUNT_TS (Engine.time_scale, по умолчанию 3), HUNT_MOVES (по умолчанию 18).
var found := 0
var resyncs := 0


var _frame := 0


## Искусственные «лаги»: длинные кадры, в которых таймеры срабатывают раньше твинов.
func _process(_delta: float) -> void:
	_frame += 1
	if _frame % 9 == 0:
		OS.delay_msec(60 + (_frame * 37) % 120)


func _ready() -> void:
	Engine.time_scale = float(OS.get_environment("HUNT_TS")) if OS.get_environment("HUNT_TS") != "" else 3.0
	var max_moves := int(OS.get_environment("HUNT_MOVES")) if OS.get_environment("HUNT_MOVES") != "" else 18
	var levels := [16, 15, 13, 19, 18, 21]
	for lvl in levels:
		for sd in 2:
			var b := Board.new()
			b.seed_value = 500 + sd
			add_child(b)
			b.fit_to_rect(Rect2(0, 200, 720, 800))
			b.anim_speed = 1.5 + sd * 0.5
			b.start_level(Levels.get_level(lvl), ["rainbow"] if sd == 1 else [])
			var log_types := []
			for mv in max_moves:
				var t0 := Time.get_ticks_msec()
				while b.busy and Time.get_ticks_msec() - t0 < 20000:
					await get_tree().process_frame
				if b._game_over or b.busy:
					break
				var errs := b.verify_view()
				if not errs.is_empty():
					found += 1
					print("POST L%d seed %d after move %d %s: %s" % [lvl, sd, mv, str(log_types), str(errs.slice(0, 4))])
				if mv % 6 == 5:
					var r := b.logic.use_booster("shuffle", Vector2i.ZERO)
					if r["ok"]:
						log_types = ["BOOSTER shuffle"]
						b._play_move(r["steps"], false)
						continue
				var h := b.logic.find_hint()
				if h.is_empty():
					break
				var res: Dictionary = b.logic.try_swap(h[0], h[1]) if h.size() == 2 else b.logic.activate(h[0])
				log_types = (res["steps"] as Array).map(func(s: Dictionary) -> String: return String(s["type"]) + ("/diag" if s.get("diagonal", false) else ""))
				b._play_move(res["steps"], true)
			resyncs += b.resync_count
			print("L%d seed %d done, resyncs=%d" % [lvl, sd, b.resync_count])
			b.queue_free()
			await get_tree().process_frame
	print("HUNT desyncs=%d resyncs=%d" % [found, resyncs])
	print("HUNT " + ("PASS" if found == 0 and resyncs == 0 else "FAIL"))
	get_tree().quit(0 if found == 0 and resyncs == 0 else 1)
