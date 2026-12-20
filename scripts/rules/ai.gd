class_name AI
extends RefCounted
## Computer player. Pure logic: it reads a GameState and returns one command at a time,
## so the screen can show each step with a delay.
##
## How it decides: for every legal action it copies the game, tries the action (and any
## choices it triggers), and scores the resulting board. It takes the best score.
## It only looks one action ahead, and it can see its own deck order when trying moves.

const MAX_OPTIONS := 24

## Recent actions per player, so the AI does not repeat the same action forever
## (for example, a Canon wounding a unit that a Camp heals every turn).
static var _recent := [[], []]


## The next command for player `me`, or {} if it is not this player's move.
static func next_command(g: GameState, me: int) -> Dictionary:
	if g.phase == GameState.Phase.OVER:
		return {}
	var req := g.current_request()
	if not req.is_empty():
		return choose_answer(g, me, req, true) if req.player == me else {}
	if g.current != me:
		return {}
	if g.phase == GameState.Phase.SETUP:
		return _setup_command(g, me)
	if g.can_act():
		return _best_action(g, me)
	return {}


static func apply(g: GameState, cmd: Dictionary) -> bool:
	match cmd.get("t", ""):
		"cell": return g.answer_cell(cmd.c)
		"opt": return g.answer_option(cmd.i)
		"finish": return g.finish()
		"skip": return g.skip()
		"place": return g.setup_place(cmd.i, cmd.c)
		"setup_done": return g.setup_done()
		"move": return g.do_move(cmd.from, cmd.to)
		"attack": return g.do_attack(cmd.from, cmd.to)
		"ability": return g.do_ability(cmd.c, cmd.id)
		"play": return g.do_play(cmd.i, cmd.c, cmd.get("arch", false))
		"activate": return g.do_activate()
		"draw": return g.do_draw()
		"recycle": return g.do_recycle()
		"discard": return g.do_discard_for_action(cmd.i)
		"end":
			g.end_turn()
			return true
	return false


## Plays a whole game between two AIs (for tests and balance runs). Returns the winner, or -1.
static func play_out(g: GameState, max_steps := 4000) -> int:
	var steps := 0
	while g.phase != GameState.Phase.OVER and steps < max_steps:
		steps += 1
		var who: int = g.current
		var req := g.current_request()
		if not req.is_empty():
			who = req.player
		var cmd := next_command(g, who)
		if cmd.is_empty() or not apply(g, cmd):
			if g.phase == GameState.Phase.PLAY and g.pending.is_empty():
				g.end_turn()
			elif g.phase == GameState.Phase.SETUP and g.pending.is_empty():
				if not g.setup_done():
					return -1
			else:
				return -1
	return g.winner


# ---------------------------------------------------------------- setup

static func _setup_command(g: GameState, me: int) -> Dictionary:
	if g.setup_placed[me] >= GameState.SETUP_PIECES:
		return {"t": "setup_done"}
	var best_i := -1
	var best_v := -1.0
	var units_on_board := 0
	for c in g.board:
		if g.board[c].owner == me and g.card_of(g.board[c]).type == "unit":
			units_on_board += 1
	for i in g.hands[me].size():
		var card := CardDB.get_card(g.hands[me][i])
		if card.type == "action":
			continue
		var v: float = card.off * 1.6 + card.def + card.effects.size()
		if card.type == "building":
			v = 2.0 if units_on_board > 0 else -1.0
		if v > best_v:
			best_v = v
			best_i = i
	if best_i < 0 or (best_v < 0 and g.setup_placed[me] > 0):
		return {"t": "setup_done"} if g.setup_placed[me] > 0 else {}
	var cells := g.setup_cells(me)
	var front := 1 if me == 0 else GameState.SIZE - 2
	var card := CardDB.get_card(g.hands[me][best_i])
	var best_c: Vector2i = cells[0]
	var best_s := -999.0
	for c in cells:
		var s := 0.0
		if card.type == "unit" and card.id != "warrior" and GameState.RESOURCE_SPACES.has(c):
			s += 10
		if c.y == front:
			s += 2
		s -= absf(c.x - 3) * 0.5
		if s > best_s:
			best_s = s
			best_c = c
	return {"t": "place", "i": best_i, "c": best_c}


# ---------------------------------------------------------------- actions

static func _candidates(g: GameState, me: int) -> Array:
	var out := []
	for c in g.board:
		var p: Dictionary = g.board[c]
		if p.owner != me:
			continue
		if g.card_of(p).type == "unit":
			for t in g.legal_attacks(c):
				out.append({"t": "attack", "from": c, "to": t})
			if p.card == "bombardier":
				for t in g.legal_attacks(c, true):
					out.append({"t": "attack", "from": c, "to": t})
			for t in g.legal_moves(c):
				out.append({"t": "move", "from": c, "to": t})
		for a in g.abilities_at(c):
			out.append({"t": "ability", "c": c, "id": a[0]})
	var cells := g.playable_cells(me)
	var seen := {}
	for i in g.hands[me].size():
		var id: String = g.hands[me][i]
		if seen.has(id):
			continue
		seen[id] = true
		if CardDB.get_card(id).type == "action":
			if g.action_playable(id, me):
				out.append({"t": "play", "i": i, "c": Vector2i(-1, -1)})
		elif g.under_limit(me, CardDB.get_card(id).type):
			for c in cells:
				out.append({"t": "play", "i": i, "c": c})
	if g.has_library(me):
		for i in g.archives[me].size():
			var id: String = g.archives[me][i]
			if CardDB.get_card(id).type == "action":
				if g.action_playable(id, me):
					out.append({"t": "play", "i": i, "c": Vector2i(-1, -1), "arch": true})
			elif g.under_limit(me, CardDB.get_card(id).type):
				for c in cells:
					out.append({"t": "play", "i": i, "c": c, "arch": true})
	if g.has_actives(me):
		out.append({"t": "activate"})
	if g.can_draw() and g.decks[me].size() > 2:
		out.append({"t": "draw"})
	if g.can_recycle():
		out.append({"t": "recycle"})
	return out


static func _best_action(g: GameState, me: int) -> Dictionary:
	# Discard a spare card for an extra action when the hand is big.
	if g.discards_this_turn < GameState.MAX_DISCARDS_PER_TURN and g.hands[me].size() >= 6:
		var worst_i := 0
		var worst_v := 999.0
		for i in g.hands[me].size():
			var card := CardDB.get_card(g.hands[me][i])
			var v: float = card.off * 1.6 + card.def + card.effects.size() if card.type == "unit" else 3.0
			if v < worst_v:
				worst_v = v
				worst_i = i
		return {"t": "discard", "i": worst_i}
	var best := {"t": "end"}
	var best_s := -INF
	for cmd in _candidates(g, me):
		var sim := g.clone()
		if not apply(sim, cmd):
			continue
		_settle(sim, me)
		var s := evaluate(sim, me)
		if cmd.t == "draw":
			s -= 0.3     # prefer doing something on the board when it is just as good
		var key := str(cmd)
		s -= 1.5 * _recent[me].count(key)   # break loops
		if s > best_s:
			best_s = s
			best = cmd
	_recent[me].append(str(best))
	if _recent[me].size() > 8:
		_recent[me].pop_front()
	return best


## Resolves pending choices on a copy with quick greedy answers.
static func _settle(g: GameState, me: int) -> void:
	var guard := 0
	while not g.pending.is_empty() and guard < 30 and g.phase != GameState.Phase.OVER:
		guard += 1
		var req := g.current_request()
		if req.is_empty():
			break
		var cmd := choose_answer(g, req.player, req, false)
		if cmd.is_empty() or not apply(g, cmd):
			g.pending.pop_front()


## Picks an answer to a choice. Deep: tries each answer and settles the rest before scoring.
static func choose_answer(g: GameState, me: int, req: Dictionary, deep: bool) -> Dictionary:
	var cands := []
	if req.kind == "cell":
		for c in req.options:
			cands.append({"t": "cell", "c": c})
	else:
		for i in req.options.size():
			cands.append({"t": "opt", "i": i})
	if req.title.contains("Roll the Dice"):
		return {"t": "opt", "i": _likely_type(g, me)}
	if cands.size() > MAX_OPTIONS:
		cands.shuffle()
		cands = cands.slice(0, MAX_OPTIONS)
	if req.can_finish:
		cands.append({"t": "finish"})
	if req.can_skip:
		cands.append({"t": "skip"})
	if cands.is_empty():
		return {}
	var best: Dictionary = cands[0]
	var best_s := -INF
	for cmd in cands:
		var sim := g.clone()
		if not apply(sim, cmd):
			continue
		if deep:
			_settle(sim, me)
		var s := evaluate(sim, me)
		if s > best_s:
			best_s = s
			best = cmd
	return best


static func _likely_type(g: GameState, me: int) -> int:
	var counts := {"unit": 0, "building": 0, "action": 0}
	for id in g.decks[me]:
		counts[CardDB.get_card(id).type] += 1
	var types := ["unit", "building", "action"]
	var best := 0
	for i in 3:
		if counts[types[i]] > counts[types[best]]:
			best = i
	return best


# ---------------------------------------------------------------- scoring

static func piece_value(g: GameState, c: Vector2i) -> float:
	var p: Dictionary = g.board[c]
	var card := g.card_of(p)
	var v := 0.0
	if card.type == "unit":
		v = card.off * 1.6 + card.def + 2.0 + card.effects.size() * 0.8
		if not p.get("token", false):
			v += 4.0
		if p.wounded:
			v *= 0.55
	else:
		v = 3.5 + card.effects.size() * 0.5
	if p.get("token", false):
		v *= 0.6
	if p.get("shield_by", -1) >= 0:
		v += 1.0
	return v


## Board score from `me`'s point of view. Higher is better.
static func evaluate(g: GameState, me: int) -> float:
	if g.phase == GameState.Phase.OVER:
		return 10000.0 if g.winner == me else -10000.0
	var opp := 1 - me
	var s := 0.0
	var values := {}
	var threatened := [{}, {}]   # cells of player X's pieces that the other side can attack
	var pieces := [[], []]
	for c in g.board:
		var v := piece_value(g, c)
		values[c] = v
		var owner: int = g.board[c].owner
		pieces[owner].append(c)
		s += v if owner == me else -v
	for side in 2:
		for c in pieces[side]:
			if g.card_of(g.board[c]).type == "unit":
				for t in g.legal_attacks(c):
					threatened[1 - side][t] = true
	var opp_next := g.current != me or g.actions_left <= 0
	var my_risk := 0.0
	var max_risk := 0.0
	for c in threatened[me]:
		my_risk += values[c]
		max_risk = maxf(max_risk, values[c])
	var their_risk := 0.0
	for c in threatened[opp]:
		their_risk += values[c]
	if opp_next:
		s -= my_risk * 0.25 + max_risk * 0.35
		s += their_risk * 0.1
	else:
		s += their_risk * 0.3
	# Engage: units close in on the enemy.
	for side in 2:
		var sign := 1.0 if side == me else -1.0
		for c in pieces[side]:
			if g.card_of(g.board[c]).type != "unit" or pieces[1 - side].is_empty():
				continue
			var nearest := 99
			for e in pieces[1 - side]:
				nearest = mini(nearest, GameState._dist(c, e))
			s -= sign * nearest * 0.15
	# Resource spaces and cards.
	s += 2.5 * mini(g._anchors(me).size(), 2) - 2.5 * mini(g._anchors(opp).size(), 2)
	s += 0.7 * g.hands[me].size() - 0.4 * g.hands[opp].size()
	if g.has_library(me):
		s += 0.5 * g.archives[me].size()
	if g.decks[me].size() < 3:
		s -= 5.0 * (3 - g.decks[me].size())
	if g.current == me:
		s += 0.8 * g.actions_left
	return s
