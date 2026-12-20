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
	test_alternating_setup()
	test_decks()
	test_effects()
	test_actions()
	test_landing()
	test_balance_pass()
	test_threats()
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

func resolve_pending(g: GameState, rng: RandomNumberGenerator) -> void:
	var guard := 0
	while not g.pending.is_empty() and guard < 200:
		guard += 1
		var req := g.current_request()
		check(not req.is_empty(), "pending effect has a request")
		if req.is_empty():
			g.pending.clear()
			return
		var r := rng.randf()
		var ok := false
		if req.can_finish and r < 0.25:
			ok = g.finish()
		elif req.can_skip and r < 0.35:
			ok = g.skip()
		elif req.kind == "cell":
			ok = g.answer_cell(req.options[rng.randi_range(0, req.options.size() - 1)])
		else:
			ok = g.answer_option(rng.randi_range(0, req.options.size() - 1))
		check(ok, "answer accepted for %s" % req.title)


func mixed_deck(rng: RandomNumberGenerator) -> Array:
	var pool := DeckRules.pool()
	var counts := {}
	var deck := []
	while deck.size() < 30:
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		if counts.get(id, 0) < 3:
			counts[id] = counts.get(id, 0) + 1
			deck.append(id)
	return deck


func test_full_random_games() -> void:
	# Play random legal actions (abilities and activations included) to make sure nothing crashes and games end.
	var ended := 0
	for s in range(1, 81):
		var g := GameState.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		g.new_game(mixed_deck(rng), mixed_deck(rng), s)
		# Alternate placing until both are done (sometimes stopping early).
		var guard := 0
		while g.phase == GameState.Phase.SETUP and guard < 50:
			guard += 1
			resolve_pending(g, rng)
			if g.mulligan_size(g.current) > 0 and rng.randf() < 0.2:
				check(g.mulligan(), "mulligan allowed before the first card")
				check(g.has_unit_in_hand(g.current), "a hand after a mulligan has a unit")
				continue
			var idx := -1
			var want_unit := not g.has_placed_unit(g.current)
			for h in g.hands[g.current].size():
				var t: String = CardDB.get_card(g.hands[g.current][h]).type
				if t != "action" and (t == "unit" or not want_unit):
					idx = h
					break
			if idx >= 0 and (want_unit or rng.randf() < 0.8):
				var cells := g.setup_cells(g.current)
				g.setup_place(idx, cells[rng.randi_range(0, cells.size() - 1)])
			else:
				g.setup_done()
		check(g.phase != GameState.Phase.SETUP, "setup ends (seed %d)" % s)
		resolve_pending(g, rng)
		var steps := 0
		while g.phase == GameState.Phase.PLAY and steps < 3000:
			steps += 1
			resolve_pending(g, rng)
			if g.phase != GameState.Phase.PLAY:
				break
			var options := []
			for c in g.board:
				if g.board[c].owner == g.current:
					for t in g.legal_attacks(c):
						options.append(["a", c, t])
					for t in g.legal_moves(c):
						options.append(["m", c, t])
					for ab in g.abilities_at(c):
						options.append(["ab", c, ab[0]])
			for i in g.hands[g.current].size():
				var t: String = CardDB.get_card(g.hands[g.current][i]).type
				if t == "action":
					if g.action_playable(g.hands[g.current][i], g.current):
						options.append(["p", i, Vector2i(-1, -1)])
				elif g.under_limit(g.current, t):
					for c in g.playable_cells(g.current):
						options.append(["p", i, c])
			if g.has_actives(g.current):
				options.append(["act"])
			options.append(["d"])
			var o: Array = options[rng.randi_range(0, options.size() - 1)]
			var attacks := options.filter(func(x): return x[0] == "a")
			if not attacks.is_empty() and rng.randf() < 0.5:
				o = attacks[rng.randi_range(0, attacks.size() - 1)]
			var ok := false
			match o[0]:
				"a": ok = g.do_attack(o[1], o[2])
				"m": ok = g.do_move(o[1], o[2])
				"p": ok = g.do_play(o[1], o[2])
				"ab": ok = g.do_ability(o[1], o[2])
				"act": ok = g.do_activate()
				"d": ok = g.do_draw()
			check(ok, "random legal action %s accepted (seed %d)" % [str(o), s])
			if not ok:
				break
		if g.phase == GameState.Phase.OVER:
			ended += 1
	check(ended >= 70, "most random games end (%d of 80)" % ended)


func test_alternating_setup() -> void:
	var g := GameState.new()
	var deck := []
	for i in 30:
		deck.append("bulwark")
	g.new_game(deck.duplicate(), deck.duplicate(), 3, 1)
	check(g.current == 1, "setup: coin-flip winner places first")
	check(g.setup_place(0, Vector2i(0, 6)), "setup: P2 places")
	check(g.current == 0, "setup: then P1")
	check(not g.setup_place(0, Vector2i(0, 5)), "setup: P1 cannot use P2's rows")
	check(g.setup_place(0, Vector2i(0, 0)), "setup: P1 places")
	check(g.current == 1, "setup: back to P2")
	check(g.setup_done(), "setup: P2 done after one card")
	check(g.current == 0 and g.phase == GameState.Phase.SETUP, "setup: P1 places alone")
	check(g.setup_place(0, Vector2i(1, 0)), "setup: P1 second card")
	check(g.current == 0, "setup: still P1 while P2 is done")
	check(g.setup_place(0, Vector2i(2, 0)), "setup: P1 third card")
	check(g.phase == GameState.Phase.PLAY and g.current == 1, "setup: 3 cards ends it; first player starts")
	var h := GameState.new()
	h.new_game(deck.duplicate(), deck.duplicate(), 3, 0)
	check(not h.setup_done(), "setup: cannot be done with nothing placed")
	h.hands[0] = ["smite"]
	check(h.setup_done(), "setup: done allowed with no unit in hand")

	# A unit is required: a building alone does not let you finish, and the third card must be a unit.
	var mixed := []
	for i in 15:
		mixed.append_array(["library", "bulwark"])
	var m := GameState.new()
	m.new_game(mixed.duplicate(), mixed.duplicate(), 4, 0)
	m.hands[0] = ["library", "camp", "nest", "bulwark", "smite"]
	m.setup_finished[1] = true
	check(m.setup_place(0, Vector2i(0, 0)), "setup: a building first is fine")
	check(not m.setup_done(), "setup: not done without a unit")
	check(m.setup_place(0, Vector2i(1, 0)), "setup: second building")
	check(not m.setup_place(0, Vector2i(2, 0)), "setup: third card cannot be a building with no unit placed")
	check(m.setup_place(1, Vector2i(2, 0)), "setup: third card a unit")

	# Mulligans: first free (5), then 4, 3; not after placing; auto-mulligan when no unit.
	var u := GameState.new()
	u.new_game(mixed.duplicate(), mixed.duplicate(), 5, 0)
	check(u.has_unit_in_hand(0) and u.has_unit_in_hand(1), "opening hands always hold a unit")
	check(u.mulligan_size(0) == 5 and u.mulligan() and u.hands[0].size() == 5, "first mulligan is free")
	check(u.mulligan_size(0) == 4 and u.mulligan() and u.hands[0].size() == 4, "second mulligan draws 4")
	check(u.hands[0].size() + u.decks[0].size() == 30, "mulligan keeps every card")
	var idx := -1
	for i in u.hands[0].size():
		if u.hands[0][i] == "bulwark":
			idx = i
	check(u.setup_place(idx, Vector2i(0, 0)), "place after mulligans")
	check(u.current == 1 and u.mulligan(), "the other player can still mulligan")
	u.current = 0
	check(not u.mulligan(), "no mulligan after placing a card")
	var one_unit := ["bulwark"]
	for i in 29:
		one_unit.append("smite")
	var w := GameState.new()
	w.new_game(one_unit.duplicate(), one_unit.duplicate(), 9, 0)
	check(w.hands[0].has("bulwark") and w.hands[1].has("bulwark"), "auto-mulligan finds the only unit")
	check(w.hands[0].size() == 5, "auto-mulligan keeps the hand size")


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


# ---------------------------------------------------------------- effects

func board_game() -> GameState:
	var g := fresh()
	g.decks = [["templar", "templar", "templar", "bulwark", "bulwark", "demon", "demon", "smite", "farm"], ["templar", "templar", "templar", "templar", "templar"]]
	g.hands = [["smite", "camp"], ["smite"]]
	return g

func V(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)

func test_effects() -> void:
	# Templar: kill gains an action.
	var g := board_game()
	g._place("templar", 0, V(3, 3)); g._place("saint", 1, V(4, 4)); g._place("templar", 1, V(6, 6))
	g.board[V(4, 4)].wounded = true
	g.do_attack(V(3, 3), V(4, 4))
	check(g.current == 0 and g.actions_left == 1, "templar kill gains an action")

	# Mercenary: kill within 2 does not move.
	g = board_game()
	g._place("mercenary", 0, V(1, 1)); g._place("saint", 1, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(1, 1), V(3, 3))
	check(g.piece_at(V(1, 1)).card == "mercenary" and not g.board.has(V(3, 3)), "mercenary stays on kill within 2")

	# Hornet: kill spawns a bug in the target's square.
	g = board_game()
	g._place("hornet", 0, V(3, 3)); g._place("saint", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).card == "bug" and g.piece_at(V(3, 4)).owner == 0, "hornet spawns a bug")

	# Anomaly: wound swaps places.
	g = board_game()
	g._place("anomaly", 0, V(3, 3)); g._place("bulwark", 1, V(4, 5)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 3), V(4, 5))
	check(g.piece_at(V(4, 5)).card == "anomaly" and g.piece_at(V(3, 3)).card == "bulwark", "anomaly swaps on wound")

	# Actives fire in board order; a piece killed by an earlier Active loses its own.
	g = board_game()
	g._place("dark_altar", 0, V(2, 3)); g._place("anomaly", 0, V(3, 3)); g._place("templar", 0, V(0, 0))
	g._place("templar", 1, V(6, 6))
	g.do_activate()
	g.answer_cell(V(3, 3))
	check(not g.board.has(V(3, 3)) and g.pending.is_empty(), "anomaly sacrificed mid-activation does not shift")

	# Bombardier: shells an empty square and hits the units beside it, without moving.
	g = board_game()
	g._place("bombardier", 0, V(1, 1)); g._place("saint", 1, V(3, 4)); g._place("saint", 1, V(4, 3)); g._place("templar", 1, V(6, 6))
	check(g.legal_attacks(V(1, 1), true).has(V(3, 3)), "bombardier can target empty squares")
	g.do_attack(V(1, 1), V(3, 3))
	check(g.piece_at(V(3, 4)).wounded and g.piece_at(V(4, 3)).wounded and g.piece_at(V(1, 1)).card == "bombardier", "bombardier splash wounds at 1")

	# Cursed: adjacent units die instead of being wounded, and cannot heal.
	g = board_game()
	g._place("demon", 0, V(3, 3)); g._place("bulwark", 1, V(3, 4)); g._place("cursed", 1, V(3, 5)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).get("card", "") != "bulwark", "cursed: would-be wound kills")

	# Stronghold: ignores 1-2 offense, +1 defense to adjacent friendly units.
	g = board_game()
	g._place("stronghold", 1, V(3, 4)); g._place("templar", 1, V(4, 4)); g._place("demon", 0, V(3, 3))
	check(g.effective_def(V(4, 4)) == 4, "stronghold +1 defense")
	g._place("imperator", 0, V(2, 3))
	g.do_attack(V(2, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).card == "stronghold", "stronghold ignores offense 2")
	g.current = 0; g.actions_left = 1
	g.do_attack(V(3, 3), V(3, 4))
	check(not g.board.has(V(3, 4)) or g.piece_at(V(3, 4)).card == "demon", "stronghold falls to offense 3")

	# Bricks and Roads: ignores the first attack each turn. Architect protects adjacent buildings.
	g = board_game()
	g._place("bricks_roads", 1, V(3, 4)); g._place("templar", 1, V(6, 6)); g._place("demon", 0, V(3, 3)); g._place("demon", 0, V(2, 3))
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).card == "bricks_roads", "bricks ignores first attack")
	g = board_game()
	g._place("farm", 1, V(3, 4)); g._place("architect", 1, V(3, 5)); g._place("demon", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).card == "farm", "architect protects adjacent building")

	# Ammo: +1 offense nearby; explodes when destroyed.
	g = board_game()
	g._place("ammo", 0, V(2, 2)); g._place("saint", 0, V(3, 3)); g._place("bulwark", 1, V(4, 4)); g._place("templar", 1, V(6, 6))
	g._place("demon", 1, V(1, 3))
	g.board[V(4, 4)].wounded = false
	g.do_attack(V(3, 3), V(4, 4))   # saint 1 off +1 ammo = 2 vs bulwark 4: wounded
	check(g.piece_at(V(4, 4)).wounded or g.piece_at(V(3, 4)).is_empty() == false, "ammo attack resolves")
	g = board_game()
	g._place("ammo", 1, V(3, 4)); g._place("saint", 1, V(4, 5)); g._place("templar", 1, V(6, 6)); g._place("demon", 0, V(3, 3))
	g.do_attack(V(3, 3), V(3, 4))
	check(not g.board.has(V(4, 5)), "ammo explosion hits adjacent")

	# Corrupted: rebirth by discarding a card.
	g = board_game()
	g._place("corrupted", 1, V(3, 4)); g._place("templar", 1, V(6, 6)); g._place("demon", 0, V(3, 3))
	g.do_attack(V(3, 3), V(3, 4))
	var req := g.current_request()
	check(req.get("player", -1) == 1 and req.kind == "option", "corrupted asks its owner")
	g.answer_option(0)
	g.answer_cell(V(0, 6))
	check(g.piece_at(V(0, 6)).get("card", "") == "corrupted" and g.discards[1].has("smite"), "corrupted reborn on first rank")

	# Charge Gun fires at the end of the opponent's next turn.
	g = board_game()
	g._place("machine", 0, V(3, 0)); g._place("templar", 1, V(3, 5)); g._place("templar", 1, V(6, 6))
	g.do_ability(V(3, 0), "charge_gun")
	g.answer_cell(V(3, 1))
	check(g.current == 1 and g.board.has(V(3, 5)), "charge gun waits")
	g.end_turn()
	check(not g.board.has(V(3, 5)), "charge gun fires after opponent's turn")

	# Iterator: adjacent friendly units gain knight moves.
	g = board_game()
	g._place("saint", 0, V(3, 3)); g._place("iterator", 0, V(4, 3)); g._place("templar", 1, V(6, 6))
	check(g.legal_moves(V(3, 3)).has(V(4, 5)), "iterator grants knight moves")

	# Camp: units next to it act as on a resource space.
	g = board_game()
	g._place("camp", 0, V(3, 3)); g._place("saint", 0, V(3, 4)); g._place("templar", 1, V(6, 6))
	check(g.playable_cells(0).has(V(2, 5)), "camp makes a resource anchor")

	# Library + Archivist: archive gets two cards; archive cards are playable.
	g = board_game()
	g._place("library", 0, V(0, 0)); g._place("archivist", 0, V(1, 1)); g._place("templar", 1, V(6, 6))
	g.do_activate()
	check(g.archives[0].size() == 2, "librarian doubles archive adds")
	g.current = 0; g.actions_left = 1
	var played := g.do_play(0, V(2, 2), true)
	check(played and g.archives[0].size() == 1, "play from archive")

	# Gambler names a type.
	g = board_game()
	g._place("gambler", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.decks[0].append("templar")
	g.do_activate()
	g.answer_option(0)
	check(g.current == 0 and g.actions_left == 1 and g.hands[0].has("templar"), "gambler right guess gains action")

	# Forward March moves the front unit first.
	g = board_game()
	g._place("imperator", 0, V(3, 3)); g._place("saint", 0, V(3, 2)); g._place("templar", 1, V(6, 6))
	g.do_ability(V(3, 3), "forward_march")
	g.answer_cell(V(3, 3)); g.answer_cell(V(3, 2)); g.finish()
	check(g.piece_at(V(3, 4)).card == "imperator" and g.piece_at(V(3, 3)).card == "saint", "forward march column")

	# Warrior: warband tokens on play; tokens do not count for winning.
	g = board_game()
	g._place("templar", 0, V(1, 1)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["warrior"]
	g.do_play(0, V(2, 2))
	g.answer_cell(V(0, 0)); g.answer_cell(V(6, 0))
	check(g.piece_at(V(0, 0)).card == "warrior" and g.piece_at(V(0, 0)).token, "warband creates warriors")

	# Bulwark: reposition sets defense to 1 until next turn.
	g = board_game()
	g._place("bulwark", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.do_ability(V(3, 3), "clumsy_reposition")
	g.answer_cell(V(4, 3))
	check(g.effective_def(V(4, 3)) == 1, "bulwark defense 1")
	g.end_turn()
	g.end_turn()
	check(g.effective_def(V(4, 3)) == 4, "bulwark defense back on own turn")

	# Hellish Scream hits the first piece in line; Ballista skips friendlies.
	g = board_game()
	g._place("demon", 0, V(3, 0)); g._place("saint", 0, V(3, 2)); g._place("saint", 1, V(3, 5)); g._place("templar", 1, V(6, 6))
	var opts: Array = g._first_in_lines(V(3, 0), -1)
	check(opts.has(V(3, 2)) and not opts.has(V(3, 5)), "scream hits first piece")
	check(g._first_in_lines(V(3, 0), 1).has(V(3, 5)), "ballista finds first enemy")

	# Making Waves pushes chosen units.
	g = board_game()
	g._place("mariner", 0, V(0, 0)); g._place("saint", 1, V(1, 2)); g._place("templar", 1, V(6, 6))
	g.do_move(V(0, 0), V(0, 4))
	check(g.piece_at(V(2, 2)).get("card", "") == "saint", "making waves pushes every adjacent unit")

	# Dark Altar sacrifice draws for its owner; Temple heals on discard; Farm draws.
	g = board_game()
	g._place("dark_altar", 0, V(3, 3)); g._place("saint", 0, V(3, 4)); g._place("templar", 0, V(0, 0)); g._place("templar", 1, V(6, 6))
	g.actions_left = 2
	var hand_before: int = g.hands[0].size()
	g.do_activate()
	check(g.current_request().get("can_skip", false), "dark altar is optional (may)")
	g.answer_cell(V(3, 4))
	check(not g.board.has(V(3, 4)) and g.hands[0].size() == hand_before + 1, "dark altar sacrifice draws")
	g = board_game()
	g._place("temple", 0, V(0, 0)); g._place("saint", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.board[V(3, 3)].wounded = true
	g.do_discard_for_action(0)
	g.answer_cell(V(3, 3))
	check(not g.piece_at(V(3, 3)).wounded, "temple heals on discard")


func test_actions() -> void:
	# Cancel returns the card and the action.
	var g := board_game()
	g._place("templar", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["smite"]
	g.do_play(0)
	g.cancel()
	check(g.hands[0] == ["smite"] and g.actions_left == 1, "cancel returns action card")
	# Smite wounds.
	g.do_play(0)
	g.answer_cell(V(6, 6))
	check(g.piece_at(V(6, 6)).wounded and g.discards[0].has("smite"), "smite wounds and is discarded")

	# Swap rotates units.
	g = board_game()
	g._place("templar", 0, V(0, 0)); g._place("saint", 1, V(6, 6))
	g.hands[0] = ["swap"]
	g.do_play(0); g.answer_cell(V(0, 0)); g.answer_cell(V(6, 6)); g.finish()
	check(g.piece_at(V(6, 6)).card == "templar" and g.piece_at(V(0, 0)).card == "saint", "swap")

	# Slide moves as far as possible.
	g = board_game()
	g._place("templar", 0, V(0, 0)); g._place("saint", 0, V(0, 1)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["slide"]
	g.do_play(0); g.answer_cell(V(0, 0)); g.answer_cell(V(0, 1)); g.finish(); g.answer_option(0)
	check(g.piece_at(V(0, 6)).card == "saint" and g.piece_at(V(0, 5)).card == "templar", "slide up stacks")

	# Mugging only after a unit died this turn.
	g = board_game()
	g._place("demon", 0, V(3, 3)); g._place("saint", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["mugging"]
	check(not g.action_playable("mugging", 0), "mugging needs a death")
	g.actions_left = 2
	g.do_attack(V(3, 3), V(3, 4))
	check(g.action_playable("mugging", 0), "mugging after a kill")
	var hand: int = g.hands[0].size()
	g.do_play(0)
	g.answer_option(0)
	check(g.hands[0].size() == hand - 1 + 2 and g.hands[1].is_empty(), "mugging: opponent discards, you draw two")

	# Transform swaps a piece for a hand card of the same type.
	g = board_game()
	g._place("saint", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["transform", "demon"]
	g.do_play(0); g.answer_cell(V(3, 3)); g.answer_option(0)
	check(g.piece_at(V(3, 3)).card == "demon" and g.hands[0].has("saint"), "transform")

	# Explode kills your unit and hits around it.
	g = board_game()
	g._place("saint", 0, V(3, 3)); g._place("templar", 0, V(0, 0)); g._place("saint", 1, V(4, 4)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["explode"]
	g.do_play(0); g.answer_cell(V(3, 3)); g.answer_option(0)
	check(not g.board.has(V(3, 3)) and not g.board.has(V(4, 4)), "explode diagonal")

	# Banish returns to hand; Shield blocks attacks.
	g = board_game()
	g._place("saint", 0, V(3, 3)); g._place("templar", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["banish"]
	g.do_play(0); g.answer_cell(V(3, 4)); g.finish()
	check(not g.board.has(V(3, 4)) and g.hands[1].has("templar"), "banish")
	g = board_game()
	g._place("demon", 0, V(3, 3)); g._place("saint", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.current = 1; g.actions_left = 1
	g.hands[1] = ["shield"]
	g.do_play(0); g.answer_cell(V(3, 4)); g.finish()
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 4)).card == "saint" and not g.piece_at(V(3, 4)).wounded, "shield blocks")

	# Quake respects the Architect; Arson after a building falls; Hermit gains an action.
	g = board_game()
	g._place("farm", 1, V(3, 4)); g._place("architect", 1, V(3, 5)); g._place("mine", 1, V(0, 6)); g._place("templar", 0, V(0, 0))
	g.hands[0] = ["quake", "arson"]
	g.actions_left = 2
	g.do_play(0); g.answer_cell(V(3, 4)); g.answer_cell(V(0, 6)); g.finish()
	check(g.board.has(V(3, 4)) and not g.board.has(V(0, 6)), "quake")
	check(g.action_playable("arson", 0), "arson after a building is destroyed")
	g.do_play(0); g.answer_cell(V(0, 6))
	check(g.piece_at(V(0, 6)).card == "fire", "arson fire")
	g = board_game()
	g._place("hermit", 0, V(3, 3)); g._place("saint", 1, V(4, 4)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["smite"]
	g.do_play(0); g.answer_cell(V(4, 4))
	check(g.current == 0 and g.actions_left == 1, "hermit gains an action")


func test_landing() -> void:
	# Line attack that only wounds: land on the last square passed through, not beside it.
	var g := board_game()
	g._place("mariner", 0, V(3, 1)); g._place("bulwark", 1, V(3, 5)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 1), V(3, 5))
	check(g.piece_at(V(3, 4)).card == "mariner", "line attack lands on the path (D5)")
	# Already adjacent: stay put.
	g = board_game()
	g._place("demon", 0, V(3, 3)); g._place("bulwark", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.do_attack(V(3, 3), V(3, 4))
	check(g.piece_at(V(3, 3)).card == "demon", "adjacent attacker does not move")
	# Turn rules (2026-12-20).
	g = board_game()
	g._place("templar", 0, V(1, 1)); g._place("templar", 1, V(6, 6))   # B2 is a resource space
	g.actions_left = 1
	var h: int = g.hands[0].size()
	g.do_discard_for_action(0)
	check(g.actions_left == 2 and g.can_draw(), "base action can still draw")
	g.do_draw()
	check(g.hands[0].size() == h - 1 + 2, "draw two with a resource space")
	check(not g.can_draw() and g.can_act(), "discard action cannot draw")
	g = board_game()
	g._place("templar", 0, V(1, 1)); g._place("templar", 1, V(6, 6))
	g.discards[0] = ["smite", "heal", "quake"]
	var deck_n: int = g.decks[0].size()
	check(not g.can_recycle(), "recycle needs two resource spaces")
	g._place("templar", 0, V(5, 1))
	g.do_recycle()
	check(g.discards[0] == ["quake"] and g.decks[0].size() == deck_n + 2, "recycle moves bottom two discards")
	g = board_game()
	g._place("templar", 0, V(1, 1)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["bulwark", "smite"]
	g.do_play(0, V(1, 2))
	check(g.current_request().get("kind", "") == "option", "playing a unit asks for a discard")
	g.answer_option(0)
	check(g.hands[0].is_empty() and g.discards[0].has("smite"), "unit play discards")
	# Board limits: 5 played units, created ones do not count.
	g = board_game()
	for x in 5: g._place("templar", 0, V(x, 0))
	g._place("bug", 0, V(6, 1), true)
	check(not g.under_limit(0, "unit") and g.under_limit(0, "building"), "five-unit limit")
	g.board.erase(V(4, 0))
	check(g.under_limit(0, "unit"), "tokens do not count toward the limit")
	# Directions include diagonals.
	g = board_game()
	g._place("demon", 0, V(1, 1)); g._place("saint", 1, V(4, 4)); g._place("templar", 1, V(6, 0))
	check(g._first_in_lines(V(1, 1), -1).has(V(4, 4)), "scream reaches diagonally")
	# Broodlord: one bug, then adjacent bugs act.
	g = board_game()
	g._place("broodlord", 0, V(3, 3)); g._place("bug", 0, V(2, 3), true); g._place("templar", 1, V(6, 6))
	g.actions_left = 1
	g.do_ability(V(3, 3), "go_my_creatures")
	g.answer_cell(V(4, 3))
	var req := g.current_request()
	check(req.get("prompt", "").begins_with("Bug on"), "broodlord commands bugs")
	g.answer_cell(req.options[0])
	req = g.current_request()
	check(req.get("prompt", "").begins_with("Bug on"), "second bug acts")


## Balance pass of 2026-12-20.
func test_balance_pass() -> void:
	# Warrior: one warrior acts per activation, however many there are.
	var g := board_game()
	g._place("warrior", 0, V(1, 1)); g._place("warrior", 0, V(4, 1), true); g._place("templar", 1, V(6, 6))
	g.actions_left = 2
	g.do_activate()
	check(g.pending.size() == 1 and g.current_request().can_skip, "warrior active once, optional")
	g.answer_cell(V(4, 1)); g.answer_cell(V(4, 2))
	check(g.piece_at(V(4, 2)).get("card", "") == "warrior" and g.pending.is_empty(), "warrior active moves a created warrior")
	g = board_game()
	g._place("warrior", 0, V(1, 1)); g._place("saint", 1, V(2, 2)); g._place("templar", 1, V(6, 6))
	g.board[V(2, 2)].wounded = true
	g.actions_left = 2
	g.do_activate(); g.answer_cell(V(1, 1)); g.answer_cell(V(2, 2))
	check(g.piece_at(V(2, 2)).card == "warrior", "warrior active attacks")
	# Cursed: discarding kills one adjacent unit.
	g = board_game()
	g._place("cursed", 0, V(3, 3)); g._place("bulwark", 1, V(3, 4)); g._place("templar", 1, V(6, 6))
	g.do_discard_for_action(0)
	check(g.current_request().get("options", []) == [V(3, 4)], "cursed asks for an adjacent unit")
	g.answer_cell(V(3, 4))
	check(not g.board.has(V(3, 4)), "cursed kills on discard")
	g = board_game()
	g._place("cursed", 0, V(3, 3)); g._place("templar", 1, V(6, 6))
	g.do_discard_for_action(0)
	check(g.pending.is_empty(), "cursed with nobody adjacent does nothing")
	# Nest spawns with Activate; Farm draws for created units.
	g = board_game()
	g._place("nest", 0, V(3, 3)); g._place("farm", 0, V(3, 5)); g._place("templar", 0, V(0, 0)); g._place("templar", 1, V(6, 6))
	g.actions_left = 2
	var hand: int = g.hands[0].size()
	check(g.abilities_at(V(3, 3)).is_empty(), "nest has no ability")
	g.do_activate(); g.answer_cell(V(3, 4)); g.answer_cell(V(3, 2))
	check(g.piece_at(V(3, 4)).get("card", "") == "bug" and g.piece_at(V(3, 2)).get("card", "") == "bug", "nest active spawns 2 bugs")
	check(g.hands[0].size() == hand + 1, "farm draws for the created unit next to it only")
	# Graveyard: two archive cards for one draw, free, no library needed.
	g = board_game()
	g._place("graveyard", 0, V(0, 0)); g._place("templar", 0, V(1, 0)); g._place("templar", 1, V(6, 6))
	g.archives[0] = ["smite"]
	check(g.abilities_at(V(0, 0)).is_empty(), "exhume needs two archive cards")
	g.archives[0] = ["smite", "heal", "quake"]
	hand = g.hands[0].size()
	g.do_ability(V(0, 0), "exhume")
	g.cancel()
	check(g.actions_left == 1 and g.archives[0].size() == 3, "cancelling exhume gives no extra action")
	g.do_ability(V(0, 0), "exhume"); g.answer_option(0); g.answer_option(1)
	check(g.archives[0] == ["heal"] and g.discards[0] == ["smite", "quake"], "exhume discards the two picked")
	check(g.hands[0].size() == hand + 1 and g.actions_left == 1 and g.current == 0, "exhume draws and is free")
	# Observatory: plays an action card from the archive.
	g = board_game()
	g._place("observatory", 0, V(0, 0)); g._place("templar", 0, V(1, 0)); g._place("templar", 1, V(6, 6))
	g.actions_left = 2
	g.archives[0] = ["farm", "smite"]
	g.do_activate()
	check(g.current_request().options == ["Smite"] and g.current_request().can_skip, "observatory offers archive actions")
	g.answer_option(0); g.answer_cell(V(6, 6))
	check(g.piece_at(V(6, 6)).wounded and not g.archives[0].has("smite") and g.actions_left == 1, "observatory plays it")
	# Shield covers buildings, up to 3 pieces.
	g = board_game()
	g._place("templar", 0, V(0, 0)); g._place("farm", 0, V(1, 0)); g._place("saint", 0, V(2, 0)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["shield"]
	g.do_play(0); g.answer_cell(V(0, 0)); g.answer_cell(V(1, 0)); g.answer_cell(V(2, 0))
	check(g._attack(3, V(1, 0), "Test", {"cell": V(6, 6), "owner": 1, "card": "templar", "id": -1}) == "ignored", "shield protects a building")
	# Blast: discards, then hits a plus-shaped area at 1.
	g = board_game()
	g._place("templar", 0, V(0, 0)); g._place("saint", 1, V(3, 3)); g._place("farm", 1, V(3, 4)); g._place("saint", 1, V(4, 4)); g._place("templar", 1, V(6, 6))
	g.hands[0] = ["blast"]
	check(not g.action_playable("blast", 0), "blast needs a card to discard")
	g.hands[0] = ["blast", "heal"]
	g.do_play(0); g.answer_option(0); g.answer_cell(V(3, 3))
	check(g.piece_at(V(3, 3)).wounded and not g.board.has(V(3, 4)) and not g.piece_at(V(4, 4)).wounded, "blast area")
	check(g.hands[0].is_empty() and g.discards[0].has("heal") and g.discards[0].has("blast"), "blast discards")


## threats_from: what the threat quiver uses. Normal attacks plus damaging abilities.
func test_threats() -> void:
	var g := board_game()
	# Demon's Hellish Scream reaches the first piece in a line, past its own attack pattern.
	g._place("demon", 0, V(3, 0)); g._place("saint", 1, V(3, 5)); g._place("saint", 1, V(4, 1))
	var t := g.threats_from(V(3, 0))
	check(t.has(V(3, 5)) and t.has(V(4, 1)), "demon scream and attack threats")
	# Own pieces are never threatened.
	g._place("templar", 0, V(2, 1))
	check(not g.threats_from(V(3, 0)).has(V(2, 1)), "no friendly threats")
	# Canon (a building) threatens the line in front of it and the squares beside it.
	g = board_game()
	g._place("canon", 0, V(3, 0)); g._place("saint", 1, V(4, 4)); g._place("saint", 1, V(0, 4))
	t = g.threats_from(V(3, 0))
	check(t.has(V(4, 4)) and not t.has(V(0, 4)), "canon threat area")
	# A charged Machine shot counts.
	g = board_game()
	g._place("machine", 0, V(0, 0)); g._place("saint", 1, V(6, 6))
	g.delayed.append({"owner": 0, "piece_id": g.piece_at(V(0, 0)).id, "dir": Vector2i(1, 1), "turn": g.turn_number})
	check(g.threats_from(V(0, 0)).has(V(6, 6)), "machine charged shot threat")
