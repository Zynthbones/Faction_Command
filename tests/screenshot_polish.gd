extends SceneTree
## Frames of the audiovisual polish: attack triangles over pieces, a tilted hand card, the
## threat quiver, the winning kill's flash and the win screen, and the settings sliders.
## xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_polish.gd -- /tmp/polish

var main
var g: GameState
var out := "/tmp/polish"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.load_once()
	Settings.anim_speed = 0      # Slow, so the frames catch the flash
	Session.ai = [false, false]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	g = main.game
	main.coin.visible = false
	main.intro = false
	g.new_game(DeckStore.default_decks()[0].cards, DeckStore.default_decks()[2].cards, 3)
	g.phase = GameState.Phase.PLAY
	g.current = 0
	g.actions_left = 9
	g.board.clear()
	g._place("demon", 0, Vector2i(3, 2))
	g._place("gambler", 1, Vector2i(3, 3))
	g._place("bulwark", 1, Vector2i(4, 3))
	g._place("saint", 1, Vector2i(3, 6))
	g._place("templar", 0, Vector2i(1, 1))
	g.hands[0] = ["hornet", "smite", "library", "saint"]
	main._shown_player = 0
	main.selected_cell = Vector2i(3, 2)
	main._refresh()
	await create_timer(0.8).timeout

	# Attack triangles over the Gambler and Bulwark; a hovered action card tilted to the right.
	var cards: Array = main.hand_box.get_children().filter(func(c): return c is CardFace)
	var smite: CardFace = cards[1]
	smite.pop_now()
	smite.tilt = 1.0
	set_process_hover(smite)
	await create_timer(0.4).timeout
	_save("select")

	# Threat quiver: hover the enemy Bulwark; the Demon it can hit quivers.
	main.selected_cell = Vector2i(-1, -1)
	main._refresh()
	main.board._hover = Vector2i(3, 6)
	main.board._draw_hover()
	print("saint threatens ", g.threats_from(Vector2i(3, 6)))
	main.board._hover = Vector2i(3, 2)
	main.board._draw_hover()
	print("demon threatens ", g.threats_from(Vector2i(3, 2)), " quivering ", main.board._quiver.size())
	await create_timer(0.6).timeout
	print("quiver after fade ", main.board._quiver.size())
	main.board._hover = Vector2i(-1, -1)
	main.board._draw_hover()

	# Winning kill: leave player 2 one unit and kill it.
	g.board.erase(Vector2i(4, 3))
	g.board.erase(Vector2i(3, 6))
	main._refresh()
	await create_timer(0.5).timeout
	main._send({"t": "attack", "from": Vector2i(3, 2), "to": Vector2i(3, 3)})
	main._after_action()
	for i in 12:
		await create_timer(0.12).timeout
		_save("win_%02d" % i)
	await create_timer(1.2).timeout
	_save("win_end")

	main.win_fx.hide_win()
	main.settings.open()
	await create_timer(0.3).timeout
	_save("settings")
	quit()


func set_process_hover(c: CardFace) -> void:
	c._on = true


func _save(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
