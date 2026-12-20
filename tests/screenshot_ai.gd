extends SceneTree
## Watches AI vs AI for a few seconds on the real screen, then saves a PNG. Needs xvfb.

func _init() -> void:
	Settings.force_off = true   # still frames, no animations mid-flight
	Session.ai = [true, true]
	Session.decks = [DeckStore.default_decks()[0].cards, DeckStore.default_decks()[2].cards]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.speed_i = 2
	main._refresh()
	var secs := float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 12.0
	await create_timer(secs).timeout
	main.paused = true
	main._refresh()
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("turn ", main.game.turn_number, " phase ", main.game.phase)
	quit()
