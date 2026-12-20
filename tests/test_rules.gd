extends SceneTree
## Headless rules tests. Run: godot --headless --path . -s res://tests/test_rules.gd

var failures := 0

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", what)

func _init() -> void:
	test_patterns()
	test_attack_rules()
	test_play_rules()
	test_full_random_games()
	test_decks()
	print("Rules tests: %s" % ("all passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures > 0 else 0)

func fresh() -> GameState:
	var g := GameState.new()
	g.new_game(GameState.random_deck(1), GameState.random_deck(2), 42)
	g.board = {}
	g.phase = GameState.Phase.PLAY
	g.current = 0
	g.actions_left = 1
	return g

func test_patterns() -> void:
	for id in CardDB.all():
		var c: Dictionary = CardDB.get_card(id)
		for e in c.pattern:
			check(e.size() == 4 and e[0] in ["m", "a", "b"] and e[1] in ["j", "s"], "pattern shape for " + id)
	var g := fresh()
	g._place("mariner", 0, Vector2i(3, 3))           # rook-like slider
	g._place("mariner", 0, Vector2i(3, 5))           # own piece blocks
	g._place("templar", 1, Vector2i(5, 3))           # enemy blocks and can be attacked
	var m := g.legal_moves(Vector2i(3, 3))
	check(m.has(Vector2i(3, 4)) and not m.has(Vector2i(3, 5)) and not m.has(Vector2i(3, 6)), "slide stops before own piece")
	check(m.has(Vector2i(4, 3)) and not m.has(Vector2i(6, 3)), "slide stops at enemy")
	check(g.legal_attacks(Vector2i(3, 3)) == [Vector2i(5, 3)], "slider attacks first enemy only")
	# player 2 patterns are flipped: Doc slides forward = downward for P2
	g._place("corrupted", 1, Vector2i(0, 6))
	check(g.legal_moves(Vector2i(0, 6)).has(Vector2i(0, 4)), "P2 forward is down")

func test_attack_rules() -> void:
	var g := fresh()
	g._place("demon", 0, Vector2i(3, 3))   # 3 off
	g._place("bulwark", 1, Vector2i(3, 4))      # 4 def
	g._place("templar", 1, Vector2i(6, 6))      # keeps P2 alive
	check(g.do_attack(Vector2i(3, 3), Vector2i(3, 4)), "attack allowed")
	check(g.piece_at(Vector2i(3, 4)).wounded, "off <= def wounds")
	check(g.piece_at(Vector2i(3, 3)).card == "demon", "non-kill: attacker already adjacent stays")
	g.current = 0
	g.actions_left = 1
	check(g.do_attack(Vector2i(3, 3), Vector2i(3, 4)), "second attack allowed")
	check(g.piece_at(Vector2i(3, 4)).card == "demon", "kill: attacker moves into target space")
	check(g.discards[1].has("bulwark"), "killed card goes to discard")

	var g2 := fresh()
	g2._place("mercenary", 0, Vector2i(0, 0))    # 3 off vs 2 def kills outright
	g2._place("imperator", 1, Vector2i(2, 2))
	g2.do_attack(Vector2i(0, 0), Vector2i(2, 2))
	check(g2.phase == GameState.Phase.OVER and g2.winner == 0, "no units left = loss")

func test_play_rules() -> void:
	var g := fresh()
	g.hands[0] = ["templar"]
	check(g.playable_cells(0).is_empty(), "no unit on resource space = cannot play")
	g._place("mariner", 0, Vector2i(1, 1))      # B2
	var cells := g.playable_cells(0)
	check(cells.size() == 8 and cells.has(Vector2i(0, 0)), "play adjacent to held resource space")
	g._place("mariner", 1, Vector2i(6, 6))
	check(g.do_play(0, Vector2i(2, 2)), "play unit")
	check(g.current == 1, "turn passes when actions run out")
	g.hands[1] = ["smite", "heal", "quake"]
	var before := g.actions_left
	check(g.do_discard_for_action(0) and g.do_discard_for_action(0), "two discards")
	check(not g.do_discard_for_action(0), "third discard refused")
	check(g.actions_left == before + 2, "discards add actions")

func test_full_random_games() -> void:
	# Play random legal actions to make sure nothing crashes and games end.
	for s in range(1, 41):
		var g := GameState.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		g.new_game(GameState.random_deck(s), GameState.random_deck(s + 100), s)
		for p in 2:
			for i in 3:
				var cells := g.setup_cells(g.current)
				g.setup_place(0, cells[rng.randi_range(0, cells.size() - 1)])
			g.setup_done()
		var steps := 0
		while g.phase == GameState.Phase.PLAY and steps < 2000:
			steps += 1
			var options := []
			for c in g.board:
				if g.board[c].owner == g.current:
					for t in g.legal_attacks(c):
						options.append(["a", c, t])
					for t in g.legal_moves(c):
						options.append(["m", c, t])
			for t in g.playable_cells(g.current):
				if not g.hands[g.current].is_empty():
					options.append(["p", 0, t])
			options.append(["d"])
			var o: Array = options[rng.randi_range(0, options.size() - 1)]
			var attacks := options.filter(func(x): return x[0] == "a")
			if not attacks.is_empty() and rng.randf() < 0.6:
				o = attacks[0]
			var ok := false
			match o[0]:
				"a": ok = g.do_attack(o[1], o[2])
				"m": ok = g.do_move(o[1], o[2])
				"p": ok = g.do_play(o[1], o[2])
				"d": ok = g.do_draw()
			check(ok, "random legal action %s accepted (seed %d)" % [o[0], s])
		check(g.phase == GameState.Phase.OVER, "random game %d ended" % s)

func test_decks() -> void:
	for d in DeckStore.default_decks():
		check(DeckRules.validate(d.cards) == "", "default deck %s is legal: %s" % [d.name, DeckRules.validate(d.cards)])
	check(DeckRules.validate(["templar"]) != "", "short deck refused")
	var four: Array = DeckStore.default_decks()[0].cards.duplicate()
	four[0] = "bulwark"
	check(DeckRules.validate(four) != "", "4 copies refused")
	var saved_before := FileAccess.file_exists(DeckStore.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(DeckStore.SAVE_PATH) if saved_before else ""
	check(DeckStore.save_deck("Vanguard", []) != "", "cannot overwrite built-in")
	check(DeckStore.save_deck("Test deck", DeckStore.default_decks()[1].cards) == "", "save works")
	var found := DeckStore.load_user_decks().filter(func(d): return d.name == "Test deck")
	check(found.size() == 1 and found[0].cards.size() == 30, "load works")
	DeckStore.delete_deck("Test deck")
	check(DeckStore.load_user_decks().filter(func(d): return d.name == "Test deck").is_empty(), "delete works")
	if saved_before:
		var f := FileAccess.open(DeckStore.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
