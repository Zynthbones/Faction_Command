extends SceneTree
## Renders the main screen mid-game (with a choice prompt open) to a PNG. Needs a display (e.g. xvfb-run):
## godot --path . --rendering-method gl_compatibility -s res://tests/screenshot.gd -- out.png

func _init() -> void:
	Settings.force_off = true   # still frames, no animations mid-flight
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var g: GameState = main.game
	main.coin.visible = false
	main.intro = false
	g.new_game(DeckStore.default_decks()[2].cards, DeckStore.default_decks()[0].cards, 7)
	g.hands = [["broodlord", "hornet", "library"], ["templar", "bulwark", "demon"]]
	g.setup_place(0, Vector2i(1, 1)); g.setup_place(0, Vector2i(1, 5))
	g.setup_place(0, Vector2i(3, 1)); g.setup_place(0, Vector2i(3, 5))
	g.setup_done(); g.setup_place(0, Vector2i(5, 6))
	main._shown_player = 0
	g.do_ability(Vector2i(1, 1), "go_my_creatures")
	g.answer_cell(Vector2i(2, 2))
	main.selected_cell = Vector2i(1, 1)
	main._show_piece(Vector2i(1, 1))
	main._refresh()
	main.board._hover = Vector2i(3, 1)
	main.board._draw_hover()
	await create_timer(1.0).timeout
	var args := OS.get_cmdline_user_args()
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "/tmp/shot.png")
	quit()
