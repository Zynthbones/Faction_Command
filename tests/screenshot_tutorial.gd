extends SceneTree
## Plays through the tutorial by calling the same handlers a tap would, saving a PNG at each step.
## Needs a display: xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_tutorial.gd -- /tmp/tut

var main
var prefix := "/tmp/tut"

func _init() -> void:
	Settings.force_off = true   # still frames, no animations mid-flight
	if OS.get_cmdline_user_args().size() > 0:
		prefix = OS.get_cmdline_user_args()[0]
	Session.tutorial = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(4)
	var t: Tutorial = main.tutorial
	var g: GameState = main.game
	var actions := [
		func(): t._on_next(),
		func(): _tap(Vector2i(3, 1)),
		func(): t._on_next(),
		func(): t._on_next(),
		func(): _tap(Vector2i(3, 3)); _tap(Vector2i(3, 3)),
		func(): t._on_next(),
		func(): _tap(Vector2i(3, 3)); _tap(Vector2i(4, 4)); _tap(Vector2i(4, 4)),
		func(): t._on_next(),
		func(): main._on_hand_pressed(g.hands[0].find("smite"), false); main._on_discard(),
		func(): _tap(Vector2i(3, 3)); _tap(Vector2i(4, 4)); _tap(Vector2i(4, 4)),
		func(): main.btn_draw.pressed.emit(),
		func(): main._on_hand_pressed(g.hands[0].find("imperator"), false); _tap(Vector2i(2, 2)); _tap(Vector2i(2, 2)),
		func(): g.answer_option(0); main._refresh(),
		func(): t._on_next(),
		func(): t._on_next(),
	]
	for i in actions.size():
		await _frames(6)
		root.get_texture().get_image().save_png("%s-%02d.png" % [prefix, i + 1])
		var before: int = t.step
		actions[i].call()
		await _frames(6)
		print("step %d -> %d  turn %d current %d actions %d" % [before + 1, t.step + 1, g.turn_number, g.current, g.actions_left])
	print("scripted: ", t.scripted, "  log: ", g.log_lines.slice(-8))
	quit()

func _tap(c: Vector2i) -> void:
	main._on_cell_tapped(c, false)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
