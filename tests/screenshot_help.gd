extends SceneTree
## Renders the help features (board tooltip, rulebook, menu) to PNGs. Needs a display (xvfb-run):
## godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_help.gd -- /tmp/help

func _init() -> void:
	Settings.force_off = true   # still frames, no animations mid-flight
	var prefix: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/help"
	Session.tutorial = false
	Session.ai = [false, true]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var g: GameState = main.game
	main.coin.visible = false
	main.intro = false
	main.paused = true
	g.new_game(DeckStore.default_decks()[0].cards, DeckStore.default_decks()[1].cards, 7, 0)
	g.hands = [["mercenary", "bulwark", "templar"], ["templar", "bulwark", "demon"]]
	g.setup_place(0, Vector2i(3, 1)); g.setup_place(0, Vector2i(6, 5))
	g.setup_done(); g.setup_done()
	g.board[Vector2i(3, 2)] = g.board[Vector2i(3, 1)]
	g.board.erase(Vector2i(3, 1))
	g.hands[0] = ["bulwark", "templar", "library", "smite", "hero"]
	main._shown_player = 0
	main.selected_cell = Vector2i(3, 2)
	main._show_piece(Vector2i(3, 2))
	main._refresh()
	main.board._hover = Vector2i(6, 5)
	main.board._draw_hover()
	await _frames(6)
	var bt: BoardTips = null
	for ch in main.get_children():
		if ch is BoardTips:
			bt = ch
	var b: Board3D = main.board
	var at: Vector2 = b.get_global_rect().position + b._cam.unproject_position(Board3D.cell_pos(Vector2i(6, 5)))
	Tips.show_text(main, bt.text_for(Vector2i(6, 5)), at)
	await _frames(6)
	root.get_texture().get_image().save_png(prefix + "-boardtip.png")
	Tips.hide_tip()
	Tips.show_text(main, main.btn_draw.get_meta("tip"), main.btn_draw.get_global_rect().get_center())
	await _frames(6)
	root.get_texture().get_image().save_png(prefix + "-buttontip.png")
	Tips.hide_tip()
	main.rulebook.open(7)
	await _frames(6)
	root.get_texture().get_image().save_png(prefix + "-rulebook.png")
	main.queue_free()
	var menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(6)
	root.get_texture().get_image().save_png(prefix + "-menu.png")
	quit()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
