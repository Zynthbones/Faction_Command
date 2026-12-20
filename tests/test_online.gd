extends SceneTree
## Online play without a network: two copies of the game, each seeing only its own cards,
## pass snapshots back and forth while two AIs play. Checks that the copies always agree on
## everything public, that neither copy ever sees the other's hidden cards, and that no card
## is lost. Run: godot --headless --path . -s res://tests/test_online.gd -- [games]

var failures := 0

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		if failures <= 20:
			print("FAIL: ", what)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 6
	var decks := []
	for d in DeckStore.all_decks():
		decks.append(d.cards)
	# Mixed decks with buildings and actions too, so hand, deck and archive effects get used.
	for k in 4:
		decks.append(mixed_deck(77 + k))
	var finished := 0
	for i in games:
		var a_deck: Array = decks[i % decks.size()]
		var b_deck: Array = decks[(i + 1) % decks.size()]
		if play_one(a_deck, b_deck, i % 2, 500 + i):
			finished += 1
	check(finished == games, "%d of %d online games finished" % [finished, games])
	test_banish_merge()
	print("Online tests (%d games): %s" % [games, "all passed" if failures == 0 else "%d failed" % failures])
	quit(1 if failures > 0 else 0)


## Plays one AI vs AI game over two half-blind copies. Returns true if it finished.
func play_one(deck0: Array, deck1: Array, first: int, rng_seed: int) -> bool:
	var copies := [GameState.new(), GameState.new()]
	copies[0].new_online_game(0, deck0, deck1.size(), first, rng_seed)
	copies[1].new_online_game(1, deck1, deck0.size(), first, rng_seed + 7)
	check(public_view(copies[0]) == public_view(copies[1]), "copies agree at start")
	var steps := 0
	while copies[0].phase != GameState.Phase.OVER and steps < 6000:
		steps += 1
		var who: int = copies[0].controller()
		check(who == copies[1].controller(), "copies agree on who acts")
		var g: GameState = copies[who]
		var cmd := AI.next_command(g, who)
		if cmd.is_empty() or not g.submit(cmd):
			# Same fallbacks as AI.play_out.
			if g.phase == GameState.Phase.PLAY and g.pending.is_empty():
				g.submit({"t": "end"})
			elif g.phase == GameState.Phase.SETUP and g.pending.is_empty():
				if not g.submit({"t": "setup_done"}):
					print("  game %d: P%d has nothing to place in setup (hand: %s); skipped" % [rng_seed, who + 1, str(g.hands[who])])
					return true
			else:
				check(false, "stuck on a choice: %s" % str(g.current_request()))
				return false
		send(g, copies[1 - who])
		check_copies(copies, [deck0.size(), deck1.size()])
	if copies[0].phase != GameState.Phase.OVER:
		print("  game %d unfinished after %d steps, turn %d" % [rng_seed, steps, copies[0].turn_number])
	return copies[0].phase == GameState.Phase.OVER


func mixed_deck(rng_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ids := []
	for id in CardDB.all():
		if not CardDB.get_card(id).token:
			ids.append(id)
	var deck := []
	var counts := {}
	while deck.size() < 30:
		var id: String = ids[rng.randi_range(0, ids.size() - 1)]
		if counts.get(id, 0) < 3:
			counts[id] = counts.get(id, 0) + 1
			deck.append(id)
	if not deck.any(func(x): return CardDB.get_card(x).type == "unit" and not CardDB.get_card(x).pattern.is_empty()):
		deck[0] = "templar"
	return deck


## Sends a snapshot; the receiver resumes and answers while it has work to do.
func send(from: GameState, to: GameState) -> void:
	var guard := 0
	var src := from
	var dst := to
	while guard < 20:
		guard += 1
		dst.apply_snapshot(src.snapshot())
		if not dst.resume():
			return
		var t := src
		src = dst
		dst = t
	check(false, "snapshots kept bouncing")


func check_copies(copies: Array, deck_sizes: Array) -> void:
	check(public_view(copies[0]) == public_view(copies[1]), "copies agree on the public game")
	for me in 2:
		var g: GameState = copies[me]
		var opp := 1 - me
		for f in ["decks", "hands", "archives"]:
			check(not g.get(f)[me].has(CardDB.HIDDEN), "own %s fully known (P%d)" % [f, me + 1])
		for id in g.decks[opp]:
			check(id == CardDB.HIDDEN, "opponent deck stays hidden")
		check(copies[opp].hands[opp].size() == g.hands[opp].size(), "hand sizes agree")
		if g.pending.is_empty() and g.phase == GameState.Phase.PLAY:
			check(card_total(g, me) == deck_sizes[me], "P%d keeps all %d cards (has %d)" % [me + 1, deck_sizes[me], card_total(g, me)])


## Everything both players may see, with both players' private cards reduced to counts.
func public_view(g: GameState) -> Dictionary:
	var s := g.snapshot()
	for f in ["decks", "hands", "archives"]:
		s[f] = [s[f][0].size(), s[f][1].size()]
	return s


func card_total(g: GameState, p: int) -> int:
	var n: int = g.decks[p].size() + g.hands[p].size() + g.archives[p].size() + g.discards[p].size()
	for c in g.board:
		if g.board[c].owner == p and not g.board[c].get("token", false):
			n += 1
	return n


## Banish returns an opponent's piece to their hand: the owner's copy must keep its own
## hidden cards and add the returned one.
func test_banish_merge() -> void:
	var deck := GameState.random_deck(3)
	var a := GameState.new()
	var b := GameState.new()
	a.new_online_game(0, deck, 30, 0, 1)
	b.new_online_game(1, GameState.random_deck(4), 30, 0, 2)
	var real_hand: Array = b.hands[1].duplicate()
	a.hands[1].append("templar")   # what Banish does on P1's copy
	b.apply_snapshot(a.snapshot())
	check(b.hands[1].slice(0, real_hand.size()) == real_hand, "own hand kept after merge")
	check(b.hands[1].back() == "templar", "returned card added after merge")
	check(not a.snapshot().hands[0].has(deck[0]) or a.snapshot().hands[0].all(func(x): return x == CardDB.HIDDEN), "snapshot hides own hand")
