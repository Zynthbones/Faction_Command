extends SceneTree
## AI vs AI games for balance checks.
## godot --headless --path . -s res://tests/ai_match.gd -- [games] [deckA] [deckB]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 4
	var decks := {}
	for d in DeckStore.all_decks():
		decks[d.name] = d.cards
	var names: Array = decks.keys()
	var a: String = args[1] if args.size() > 1 else names[0]
	var b: String = args[2] if args.size() > 2 else names[1 % names.size()]
	var wins := [0, 0, 0]
	var total_turns := 0
	var t0 := Time.get_ticks_msec()
	for i in games:
		var g := GameState.new()
		var first_is_a := i % 2 == 0
		g.new_game(decks[a] if first_is_a else decks[b], decks[b] if first_is_a else decks[a], 1000 + i)
		var w := AI.play_out(g)
		total_turns += g.turn_number
		var winner_name := "none"
		if w >= 0:
			winner_name = (a if (w == 0) == first_is_a else b)
		if winner_name == a: wins[0] += 1
		elif winner_name == b: wins[1] += 1
		else: wins[2] += 1
		print("Game %d: %s (P1) vs %s (P2): winner %s in %d turns" % [i + 1, a if first_is_a else b, b if first_is_a else a, winner_name, g.turn_number])
	print("%s %d - %d %s (%d unfinished). Avg %.1f turns. %.1f s per game." % [a, wins[0], wins[1], b, wins[2], float(total_turns) / games, (Time.get_ticks_msec() - t0) / 1000.0 / games])
	quit()
