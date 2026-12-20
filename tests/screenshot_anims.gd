extends SceneTree
## Plays each animation in slow motion on a fixed board and saves frames of it. Needs a display:
## xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_anims.gd -- /tmp/anims

var main
var g: GameState
var out := "/tmp/anims"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.load_once()
	Settings.anim_speed = 1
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
	g._place("demon", 0, Vector2i(2, 2))
	g._place("gambler", 1, Vector2i(2, 3))
	g._place("mercenary", 0, Vector2i(4, 2))
	# Somewhere the Mercenary can hit the Bulwark from range, so the strike flies.
	var spot := Vector2i(4, 4)
	for y in GameState.SIZE:
		for x in GameState.SIZE:
			var c := Vector2i(x, y)
			if g.board.has(c) or GameState._dist(c, Vector2i(4, 2)) < 2:
				continue
			g._place("bulwark", 1, c)
			var ok := g.legal_attacks(Vector2i(4, 2)).has(c)
			g.board.erase(c)
			if ok:
				spot = c
	g._place("bulwark", 1, spot)
	g._place("templar", 0, Vector2i(5, 1))
	g._place("saint", 1, Vector2i(6, 2))
	g.hands[0] = ["hornet", "explode", "library", "saint"]
	main._shown_player = 0
	main._refresh()
	await create_timer(1.0).timeout

	# 1. Attack that kills: the attacker slides in and the target shatters.
	var atk := g.legal_attacks(Vector2i(2, 2))
	print("demon attacks ", atk)
	await _act("kill", {"t": "attack", "from": Vector2i(2, 2), "to": Vector2i(2, 3)})
	# 2. Attack that only wounds: strike, shake, attacker moves next to it.
	print("mercenary attacks ", g.legal_attacks(Vector2i(4, 2)))
	await _act("wound", {"t": "attack", "from": Vector2i(4, 2), "to": spot})
	# 3. Play a unit from the hand: flight, polygon ball, piece.
	print("playable ", g.playable_cells(0))
	await _act("play", {"t": "play", "i": 0, "c": g.playable_cells(0)[0]})
	if not g.pending.is_empty():
		g.submit({"t": "cell", "c": Vector2i(0, 0)})
		g.submit({"t": "opt", "i": 0})
	main._refresh()
	await create_timer(1.0).timeout
	# 4. Discard and draw.
	g.pending.clear()
	await _act("discard", {"t": "discard", "i": 0})
	g.actions_left = 3
	g.discard_bonus = 0
	await _act("draw", {"t": "draw"})
	# 5. Death some other way: the piece folds back into a card and tucks under the board.
	g.board.erase(Vector2i(6, 2))
	main._refresh()
	await _frames("tuck")
	print("pieces ", g.board.size(), " fx ", g.fx.size())
	quit()


func _act(name: String, cmd: Dictionary) -> void:
	var ok: bool = g.submit(cmd)
	print(name, ": ", ok, "  ", g.fx.slice(maxi(0, g.fx.size() - 3)))
	main._clear_selection()
	main._refresh()
	await _frames(name)


func _frames(name: String) -> void:
	Engine.time_scale = 0.15
	for i in 8:
		await create_timer(0.3, true, false, true).timeout
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [out, name, i])
	Engine.time_scale = 1.0
	await create_timer(0.6).timeout
