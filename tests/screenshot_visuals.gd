extends SceneTree
## Renders the board with wounded pieces, buildings and a hover preview, for checking piece looks.
## godot --path . --rendering-method gl_compatibility -s res://tests/screenshot_visuals.gd -- out.png [selected_hand_index] [hovered_hand_index] [hovered_cell x,y]

func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var g: GameState = main.game
	main.coin.visible = false
	main.intro = false
	g.new_game(DeckStore.default_decks()[2].cards, DeckStore.default_decks()[0].cards, 7)
	g.hands = [["stronghold", "hero", "library", "mercenary", "smite", "templar", "bulwark", "farm"], ["templar", "bulwark", "demon"]]
	g.setup_place(0, Vector2i(1, 1)); g.setup_place(0, Vector2i(1, 5))
	g.setup_place(0, Vector2i(3, 1)); g.setup_place(0, Vector2i(3, 5))
	g.setup_place(0, Vector2i(5, 0)); g.setup_place(0, Vector2i(5, 6))
	g.board[Vector2i(3, 1)].wounded = true
	g.board[Vector2i(3, 5)].wounded = true
	main._shown_player = 0
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		main._on_hand_pressed(int(args[1]), false)
	main.selected_cell = Vector2i(3, 1)
	main._refresh()
	main.board._hover = Vector2i(1, 1)
	if args.size() > 3:
		var xy := args[3].split(",")
		main.board._hover = Vector2i(int(xy[0]), int(xy[1]))
	main.board._draw_hover()
	if args.size() > 2 and int(args[2]) >= 0:     # pop out a hand card as if hovered
		await process_frame
		main.hand_box.get_child(int(args[2])).hover_t = 1.0
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "/tmp/shot.png")
	quit()
