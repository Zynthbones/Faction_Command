extends SceneTree
## Card balance data: AI vs AI games between random legal decks.
## Writes one JSON line per game, with each side's deck and what each card did.
## godot --headless --path . -s res://tests/balance_run.gd -- <games> <seed> <out.jsonl> [variant]
## Analyse with: python3 tests/balance_report.py out*.jsonl

const MAX_STEPS := 6000


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 20
	var seed_base := int(args[1]) if args.size() > 1 else 1
	var out_path: String = args[2] if args.size() > 2 else "/tmp/balance.jsonl"
	GameState.variant = args[3] if args.size() > 3 else ""
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	var t0 := Time.get_ticks_msec()
	for i in games:
		var decks := [random_deck(rng), random_deck(rng)]
		var g := GameState.new()
		g.quiet = true
		var first := rng.randi() % 2
		g.new_game(decks[0], decks[1], seed_base * 100000 + i, first)
		var stats := [{}, {}]
		var steps := _play(g, stats)
		var rec := {"decks": decks, "first": g.first_player, "winner": g.winner,
			"turns": g.turn_number, "steps": steps, "stats": stats}
		f.store_line(JSON.stringify(rec))
		if (i + 1) % 50 == 0:
			print("%d games, %.2f s per game" % [i + 1, (Time.get_ticks_msec() - t0) / 1000.0 / (i + 1)])
	f.close()
	quit()


## A random legal deck: 10 to 20 units, 2 to 9 buildings, the rest actions, 1 to 3 copies each.
static func random_deck(rng: RandomNumberGenerator) -> Array:
	var by_type := {"unit": [], "building": [], "action": []}
	for id in DeckRules.pool():
		by_type[CardDB.get_card(id).type].append(id)
	var n_units := rng.randi_range(10, 20)
	var n_build := rng.randi_range(2, 9)
	var want := {"unit": n_units, "building": n_build, "action": DeckRules.DECK_SIZE - n_units - n_build}
	var cards := []
	for t in want:
		var ids: Array = by_type[t].duplicate()
		var left: int = want[t]
		while left > 0:
			var id: String = ids[rng.randi() % ids.size()]
			var have := cards.count(id)
			if have >= DeckRules.MAX_COPIES:
				continue
			var n := mini(mini(rng.randi_range(1, 3), DeckRules.MAX_COPIES - have), left)
			for k in n:
				cards.append(id)
			left -= n
	return cards


static func _bump(stats: Array, who: int, id: String, key: String, n := 1) -> void:
	if id == "" or id == CardDB.HIDDEN:
		return
	var s: Dictionary = stats[who]
	if not s.has(id):
		s[id] = {}
	s[id][key] = s[id].get(key, 0) + n


## Non-token pieces on the board: piece id -> [card, owner]
static func _roster(g: GameState) -> Dictionary:
	var r := {}
	for c in g.board:
		var p: Dictionary = g.board[c]
		r[p.id] = [p.card, p.owner, p.get("token", false)]
	return r


## AI.play_out with bookkeeping: which card each command came from, and what died.
static func _play(g: GameState, stats: Array) -> int:
	var steps := 0
	var source := ["", ""]    # card behind the current top-level action, per player
	while g.phase != GameState.Phase.OVER and steps < MAX_STEPS:
		steps += 1
		var who: int = g.current
		var req := g.current_request()
		if not req.is_empty():
			who = req.player
		var cmd := AI.next_command(g, who)
		var src := ""
		match cmd.get("t", ""):
			"attack", "move":
				src = g.board[cmd.from].card if g.board.has(cmd.from) else ""
				_bump(stats, who, src, cmd.t)
			"ability":
				src = g.board[cmd.c].card if g.board.has(cmd.c) else ""
				_bump(stats, who, src, "ability")
			"play":
				var pile: Array = g.archives[who] if cmd.get("arch", false) else g.hands[who]
				src = pile[cmd.i]
				_bump(stats, who, src, "play")
			"place":
				src = g.hands[who][cmd.i]
				_bump(stats, who, src, "setup")
			"discard":
				_bump(stats, who, g.hands[who][cmd.i], "discarded")
			"activate":
				src = "activate"
		if src != "":
			source[who] = src
		var before := _roster(g)
		if cmd.is_empty() or not AI.apply(g, cmd):
			if g.phase == GameState.Phase.PLAY and g.pending.is_empty():
				g.end_turn()
			elif g.phase == GameState.Phase.SETUP and g.pending.is_empty():
				if not g.setup_done():
					break
			else:
				break
		var after := _roster(g)
		for pid in before:
			if after.has(pid):
				continue
			var dead: Array = before[pid]
			if dead[2]:
				continue
			_bump(stats, dead[1], dead[0], "lost")
			# Credit the kill to whatever the other side last did (or "turn end" effects).
			var killer: int = 1 - dead[1]
			if who == killer:
				_bump(stats, killer, source[killer], "kills")
				if CardDB.get_card(dead[0]).type == "building":
					_bump(stats, killer, source[killer], "building_kills")
	return steps
