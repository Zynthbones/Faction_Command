extends SceneTree
## Renders the main screen mid-game to a PNG. Needs a display (e.g. xvfb-run):
## godot --path . --rendering-method gl_compatibility -s res://tests/screenshot.gd -- out.png

func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var g: GameState = main.game
	g.new_game(GameState.random_deck(7), GameState.random_deck(8), 7)
	for p in 2:
		for c in [Vector2i(1, 1), Vector2i(3, 1), Vector2i(5, 0)] if p == 0 else [Vector2i(1, 5), Vector2i(3, 5), Vector2i(5, 6)]:
			g.setup_place(0, c)
		g.setup_done()
	main._shown_player = 0
	main.selected_cell = Vector2i(3, 1)
	main._show_piece(Vector2i(3, 1))
	main._refresh()
	for i in 5:
		await process_frame
	var args := OS.get_cmdline_user_args()
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "/tmp/shot.png")
	quit()
