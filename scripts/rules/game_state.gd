class_name GameState
extends RefCounted
## The whole game, as pure data and rules. No nodes, no drawing.
## The UI (and later online play and a computer opponent) only call the public
## methods and read the public fields.
##
## Effects that need a player's choice go on the `pending` queue. While it is not
## empty, the UI asks `current_request()` what to show, and answers with
## `answer_cell`, `answer_option`, `finish`, `skip` or `cancel`.

const SIZE := 7
const RESOURCE_SPACES := [Vector2i(1, 1), Vector2i(1, 5), Vector2i(5, 1), Vector2i(5, 5)] # B2, B6, F2, F6
const CURSED_SPOTS := [Vector2i(3, 3), Vector2i(0, 0), Vector2i(6, 0), Vector2i(0, 6), Vector2i(6, 6),
	Vector2i(3, 0), Vector2i(3, 6), Vector2i(0, 3), Vector2i(6, 3)]
const STARTING_HAND := 5
const SETUP_PIECES := 3
const MAX_DISCARDS_PER_TURN := 2
const ORTHO_DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const ALL_DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const FREE_ABILITIES := ["exhume"]   # abilities that cost no action
const LIBRARIES := ["library", "observatory", "archivist"]

enum Phase { SETUP, PLAY, OVER }

var phase: Phase = Phase.SETUP
var current: int = 0                # 0 = player 1 (bottom), 1 = player 2 (top)
var actions_left: int = 0
var discards_this_turn: int = 0
var discard_bonus: int = 0          # unspent actions gained by discarding (these cannot draw)
var winner: int = -1
var turn_number: int = 0
var first_player: int = 0           # who sets up and plays first (coin flip)
var setup_placed: Array[int] = [0, 0]
var setup_finished: Array[bool] = [false, false]   # pressed Done, or placed the maximum
var setup_pass := false
var mulligans: Array[int] = [0, 0]  # taken this game; the first is free, each later one draws 1 fewer             # hand setup to the other player once pending choices resolve

var decks: Array = [[], []]         # card ids; draw from the back (top)
var hands: Array = [[], []]
var discards: Array = [[], []]      # oldest first (bottom)
var archives: Array = [[], []]
var board: Dictionary = {}          # Vector2i -> piece Dictionary
var pending: Array = []             # effects waiting for a choice
var delayed: Array = []             # Charge Gun shots
var unit_died_turn := -1            # for Mugging
var building_deaths: Array = []     # [{turn, cell}] for Arson
var log_lines: Array[String] = []
## What just happened, for animations only (the rules never read it). Each entry is a small
## Dictionary: {"k": "hit" | "die" | "draw" | "discard" | "play" | "play_action", ...}. Synced online.
var fx: Array = []
var quiet := false                  # clones made by the AI skip logging
## Online play: the seat this copy belongs to (0 or 1). -1 = this copy sees every card
## (pass-and-play, AI, tests). See "Online play" below.
var local_player := -1
var revision := 0                   # online: counts synced changes, so an old snapshot is ignored

var _next_piece_id := 1
var _rng := RandomNumberGenerator.new()
var _pump_work := 0                 # counts rule steps, so resume() can tell if anything happened


# ================================================================ setup

func new_game(deck_p1: Array, deck_p2: Array, rng_seed: int = 0, first: int = 0) -> void:
	first_player = first
	_rng.seed = rng_seed if rng_seed != 0 else randi()
	decks = [deck_p1.duplicate(), deck_p2.duplicate()]
	for d in decks:
		_shuffle(d)
	hands = [[], []]
	discards = [[], []]
	archives = [[], []]
	board = {}
	pending = []
	delayed = []
	unit_died_turn = -1
	building_deaths = []
	log_lines = []
	fx = []
	winner = -1
	turn_number = 0
	setup_placed = [0, 0]
	setup_finished = [false, false]
	setup_pass = false
	mulligans = [0, 0]
	phase = Phase.SETUP
	current = first_player
	for p in 2:
		for i in STARTING_HAND:
			hands[p].append(decks[p].pop_back())
	_log("Game start. Players take turns placing up to %d starting cards, Player %d first." % [SETUP_PIECES, first_player + 1])
	for p in 2:
		_auto_mulligan(p)


static func random_deck(rng_seed: int, size: int = 30, max_copies: int = 3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ids := CardDB.unit_ids_with_patterns()
	ids.erase("bug")
	var counts := {}
	var deck := []
	while deck.size() < size:
		var id: String = ids[rng.randi_range(0, ids.size() - 1)]
		if counts.get(id, 0) < max_copies:
			counts[id] = counts.get(id, 0) + 1
			deck.append(id)
	return deck


func setup_cells(player: int) -> Array:
	var out := []
	for y in _home_rows(player):
		for x in SIZE:
			var c := Vector2i(x, y)
			if not board.has(c):
				out.append(c)
	return out


func setup_place(hand_index: int, cell: Vector2i) -> bool:
	if phase != Phase.SETUP or not pending.is_empty() or setup_finished[current] or setup_placed[current] >= SETUP_PIECES:
		return false
	if hand_index < 0 or hand_index >= hands[current].size():
		return false
	if not setup_cells(current).has(cell):
		return false
	var id: String = hands[current][hand_index]
	if CardDB.get_card(id).type == "action":
		return false
	if setup_placed[current] == SETUP_PIECES - 1 and CardDB.get_card(id).type != "unit" and not has_placed_unit(current):
		return false   # the last starting card must be a unit if none is placed yet
	hands[current].remove_at(hand_index)
	_place(id, current, cell)
	_fx({"k": "play", "p": current, "at": cell, "id": board[cell].id, "card": id})
	setup_placed[current] += 1
	_log("P%d places %s on %s." % [current + 1, CardDB.get_card(id).name, cell_name(cell)])
	if setup_placed[current] >= SETUP_PIECES:
		setup_finished[current] = true
	setup_pass = true
	_on_played(cell)
	_pump()
	return true


## Done placing. Needs at least one unit placed (unless no unit is left in hand, which
## the automatic mulligan and the third-card rule should prevent).
func setup_done() -> bool:
	if phase != Phase.SETUP or not pending.is_empty() or setup_finished[current]:
		return false
	if not has_placed_unit(current) and has_unit_in_hand(current):
		return false
	setup_finished[current] = true
	_log("P%d is done placing." % (current + 1))
	setup_pass = true
	_pump()
	return true


func has_placed_unit(player: int) -> bool:
	for c in board:
		var p: Dictionary = board[c]
		if p.owner == player and not p.get("token", false) and card_of(p).type == "unit":
			return true
	return false


func has_unit_in_hand(player: int) -> bool:
	for id in hands[player]:
		if id != CardDB.HIDDEN and CardDB.get_card(id).type == "unit":
			return true
	return false


## Hand size a mulligan now would draw (0 if it is not allowed).
func mulligan_size(player: int) -> int:
	if phase != Phase.SETUP or setup_placed[player] > 0 or setup_finished[player]:
		return 0
	return maxi(0, STARTING_HAND - mulligans[player])   # 5, then 4, 3, 2, 1


func can_mulligan() -> bool:
	return pending.is_empty() and mulligan_size(current) > 0


## Shuffle the hand into the deck and draw a new one. The first is free; each later one draws 1 fewer.
func mulligan() -> bool:
	if not can_mulligan():
		return false
	var n := mulligan_size(current)
	mulligans[current] += 1
	_redraw(current, n)
	_log("P%d mulligans and draws %d." % [current + 1, n])
	_auto_mulligan(current)
	return true


func _redraw(player: int, n: int) -> void:
	decks[player].append_array(hands[player])
	hands[player] = []
	_shuffle(decks[player])
	for i in mini(n, decks[player].size()):
		hands[player].append(decks[player].pop_back())


## A hand with no unit is redrawn at the same size, for free. Skipped for a hidden (online opponent) hand.
func _auto_mulligan(player: int) -> void:
	if hands[player].has(CardDB.HIDDEN) or hands[player].is_empty():
		return
	var any_unit := false
	for id in hands[player] + decks[player]:
		if CardDB.get_card(id).type == "unit":
			any_unit = true
			break
	if not any_unit:
		return
	var tries := 0
	while not has_unit_in_hand(player) and tries < 100:
		tries += 1
		_redraw(player, hands[player].size())
	if tries > 0:
		_log("P%d had no unit in hand and redrew for free." % (player + 1))


func has_setup_card(player: int) -> bool:
	for id in hands[player]:
		if CardDB.get_card(id).type != "action":
			return true
	return false


## After a placement (and any choices it caused): the other player places next, unless they are
## done. Play starts when both are done.
func _setup_advance() -> void:
	setup_pass = false
	if setup_finished[0] and setup_finished[1]:
		phase = Phase.PLAY
		current = first_player
		_start_turn()
		return
	if not setup_finished[1 - current]:
		current = 1 - current


## A full copy of the game, for an AI to try moves on. The copy does not keep the log.
func clone() -> GameState:
	var g := GameState.new()
	g.phase = phase
	g.current = current
	g.actions_left = actions_left
	g.discards_this_turn = discards_this_turn
	g.discard_bonus = discard_bonus
	g.winner = winner
	g.turn_number = turn_number
	g.first_player = first_player
	g.setup_placed = setup_placed.duplicate()
	g.setup_finished = setup_finished.duplicate()
	g.setup_pass = setup_pass
	g.mulligans = mulligans.duplicate()
	g.decks = decks.duplicate(true)
	g.hands = hands.duplicate(true)
	g.discards = discards.duplicate(true)
	g.archives = archives.duplicate(true)
	g.board = board.duplicate(true)
	g.pending = pending.duplicate(true)
	g.delayed = delayed.duplicate(true)
	g.unit_died_turn = unit_died_turn
	g.building_deaths = building_deaths.duplicate(true)
	g._next_piece_id = _next_piece_id
	g._rng.seed = _rng.seed
	g._rng.state = _rng.state
	g.quiet = true
	return g


# ================================================================ queries

static func cell_name(c: Vector2i) -> String:
	return "%s%d" % [char(65 + c.x), c.y + 1]


static func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE and c.y < SIZE


static func _dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func piece_at(c: Vector2i) -> Dictionary:
	return board.get(c, {})


func card_of(piece: Dictionary) -> Dictionary:
	return CardDB.get_card(piece.card)


func forward(player: int) -> Vector2i:
	return Vector2i(0, 1) if player == 0 else Vector2i(0, -1)


func _home_rows(player: int) -> Array:
	return [0, 1] if player == 0 else [SIZE - 1, SIZE - 2]


func _is_unit(p: Dictionary) -> bool:
	return not p.is_empty() and card_of(p).type == "unit"


func _neighbors(c: Vector2i, dirs: Array = ALL_DIRS) -> Array:
	var out := []
	for d in dirs:
		var n: Vector2i = c + d
		if in_bounds(n):
			out.append(n)
	return out


func _empty_neighbors(c: Vector2i, dirs: Array = ALL_DIRS) -> Array:
	return _neighbors(c, dirs).filter(func(n): return not board.has(n))


func _adjacent_has(c: Vector2i, card_id: String, owner: int = -1) -> bool:
	for n in _neighbors(c):
		var p := piece_at(n)
		if not p.is_empty() and p.card == card_id and (owner < 0 or p.owner == owner):
			return true
	return false


func _count_owned(owner: int, card_id: String) -> int:
	var n := 0
	for c in board:
		if board[c].owner == owner and board[c].card == card_id:
			n += 1
	return n


func cell_of_piece(piece_id: int) -> Vector2i:
	for c in board:
		if board[c].id == piece_id:
			return c
	return Vector2i(-1, -1)


func effective_def(c: Vector2i) -> int:
	var p := piece_at(c)
	var d: int = card_of(p).def
	if p.get("def_override", -1) >= 0:
		d = p.def_override
	if _is_unit(p):
		for n in _neighbors(c):
			var q := piece_at(n)
			if not q.is_empty() and q.card == "stronghold" and q.owner == p.owner:
				d += 1
	return d


func _ammo_bonus(source: Vector2i, owner: int) -> int:
	var bonus := 0
	for c in board:
		var q: Dictionary = board[c]
		if q.card == "ammo" and q.owner == owner and _dist(c, source) <= 1:
			bonus += 1
	return bonus


## Squares this piece can move to.
func legal_moves(from: Vector2i) -> Array:
	return _targets(from, false)[0]


## Squares this piece can attack. With bombard_empty, a Bombardier lists the empty squares it can shell.
func legal_attacks(from: Vector2i, bombard_empty := false) -> Array:
	return _targets(from, bombard_empty)[1]


func _targets(from: Vector2i, bombard_empty: bool) -> Array:
	var moves := []
	var attacks := []
	var piece := piece_at(from)
	if not _is_unit(piece):
		return [moves, attacks]
	var card := card_of(piece)
	var flip := 1 if piece.owner == 0 else -1
	var pattern: Array = card.pattern.duplicate()
	if piece.card != "iterator" and _adjacent_has(from, "iterator", piece.owner):
		for k in CardDB.KNIGHT:
			pattern.append(["b", "j", k[0], k[1]])
	var bombard: bool = piece.card == "bombardier"
	for e in pattern:
		var use: String = e[0]
		var dir := Vector2i(e[2], e[3] * flip)
		var can_move: bool = use != "a"
		var can_attack: bool = use != "m" and card.off > 0
		var c := from + dir
		while in_bounds(c):
			var other := piece_at(c)
			if other.is_empty():
				if bombard_empty:
					if bombard and can_attack and not attacks.has(c):
						attacks.append(c)
				elif can_move and not moves.has(c):
					moves.append(c)
			else:
				if not bombard_empty and other.owner != piece.owner and can_attack and not attacks.has(c):
					attacks.append(c)
				break
			if e[1] == "j":
				break
			c += dir
	return [moves, attacks]


## Resource anchors: friendly units on a resource space (or next to a friendly Camp).
func _anchors(player: int) -> Array:
	var out := []
	for c in board:
		var p: Dictionary = board[c]
		if p.owner != player or not _is_unit(p) or p.card == "warrior" or p.get("token", false):
			continue
		if RESOURCE_SPACES.has(c) or _adjacent_has(c, "camp", player):
			out.append(c)
	return out


## Empty squares where the player may put a unit or building now.
func playable_cells(player: int) -> Array:
	var out := []
	for r in _anchors(player):
		for c in _empty_neighbors(r):
			if not out.has(c):
				out.append(c)
	return out


func has_library(player: int) -> bool:
	for c in board:
		if board[c].owner == player and LIBRARIES.has(board[c].card):
			return true
	return false


func can_act() -> bool:
	return phase == Phase.PLAY and actions_left > 0 and pending.is_empty()


## Abilities this piece can use now: [[effect_id, name], ...]
func abilities_at(c: Vector2i) -> Array:
	var p := piece_at(c)
	if p.is_empty() or p.owner != current or phase != Phase.PLAY:
		return []
	var out := []
	for e in CardDB.effects_of(p.card, "ability"):
		var probe := {"kind": e[1], "player": current, "src": c, "picks": [], "data": {}}
		var req := _request(probe)
		if not req.is_empty() and not req.options.is_empty():
			out.append([e[1], e[2]])
	return out


## Enemy pieces the piece on c could hurt on its owner's next turn: normal attacks plus
## damaging abilities and Actives, and a Machine's charged shot. For the threat quiver.
func threats_from(c: Vector2i) -> Array:
	var p := piece_at(c)
	if p.is_empty():
		return []
	var me: int = p.owner
	var hit := {}       # cells that could take an attack
	if _is_unit(p):
		for t in legal_attacks(c):
			hit[t] = true
	match p.card:
		"bombardier":
			for t in legal_attacks(c) + legal_attacks(c, true):
				hit[t] = true
				for n in _neighbors(t, ORTHO_DIRS):
					hit[n] = true
		"demon", "machine":
			for t in _first_in_lines(c, -1):
				hit[t] = true
		"ballista":
			for t in _first_in_lines(c, 1 - me):
				hit[t] = true
		"archivist", "canon":
			var t: Vector2i = c + forward(me)
			while in_bounds(t):
				hit[t] = true
				for n in _neighbors(t, ORTHO_DIRS):
					hit[n] = true
				t += forward(me)
		"hero", "fire", "cursed":
			for n in _neighbors(c):
				hit[n] = true
		"aviator":
			if c.x == 0 or c.y == 0 or c.x == SIZE - 1 or c.y == SIZE - 1:
				for d in ALL_DIRS:
					var t: Vector2i = c + d
					while in_bounds(t):
						hit[t] = true
						t += d
		"hornet":
			for b in board:
				if board[b].owner == me and board[b].card == "bug":
					for n in _neighbors(b, ORTHO_DIRS):
						hit[n] = true
		"broodlord":
			for b in _neighbors(c):
				if board.has(b) and board[b].owner == me and board[b].card == "bug":
					for t in legal_attacks(b):
						hit[t] = true
	# A charged Machine shot already on its way.
	for s in delayed:
		if s.piece_id == p.id:
			var t: Vector2i = c + s.dir
			while in_bounds(t) and not board.has(t):
				t += s.dir
			if in_bounds(t):
				hit[t] = true
	var out := []
	for t in hit:
		if board.has(t) and board[t].owner != me:
			out.append(t)
	return out


func has_actives(player: int) -> bool:
	for c in board:
		if board[c].owner == player and not CardDB.effects_of(board[c].card, "active").is_empty():
			return true
	return false


# ================================================================ actions

func do_move(from: Vector2i, to: Vector2i) -> bool:
	if not _own_unit_ready(from) or not legal_moves(from).has(to):
		return false
	var piece: Dictionary = board[from]
	_log("P%d moves %s %s -> %s." % [current + 1, card_of(piece).name, cell_name(from), cell_name(to)])
	_move_piece(from, to, true)
	_spend_action()
	return true


func do_attack(from: Vector2i, target: Vector2i) -> bool:
	if not _own_unit_ready(from):
		return false
	var attacker: Dictionary = board[from]
	var card := card_of(attacker)
	var bombard: bool = attacker.card == "bombardier"
	if not legal_attacks(from).has(target) and not (bombard and legal_attacks(from, true).has(target)):
		return false
	_perform_attack(from, target)
	_spend_action()
	return true


## The attack itself, with no action cost (also used by Broodlord's bugs).
func _perform_attack(from: Vector2i, target: Vector2i) -> void:
	var attacker: Dictionary = board[from]
	var card := card_of(attacker)
	var bombard: bool = attacker.card == "bombardier"
	var off: int = card.off + _ammo_bonus(from, attacker.owner)
	var killer := {"cell": from, "owner": attacker.owner, "card": attacker.card, "id": attacker.id}
	if bombard:
		_log("Bombardier shells %s." % cell_name(target))
		if board.has(target):
			_attack(off, target, card.name, killer)
		for n in _neighbors(target, ORTHO_DIRS):
			if n != from and _is_unit(piece_at(n)):
				_attack(off, n, card.name, killer)
		return
	var result := _attack(off, target, card.name, killer)
	if not board.has(from) or board[from].id != attacker.id:
		return
	if result == "killed":
		if attacker.card == "templar":
			actions_left += 1
			_log("Templar: the crusade train gains an action.")
		if attacker.card == "mercenary" and attacker.wounded:
			attacker.wounded = false
			_log("Mercenary: love of the game, no longer wounded.")
		if attacker.card == "hornet" and not board.has(target):
			_place("bug", attacker.owner, target, true)
			_log("Hornet: feed the swarm, a bug spawns on %s." % cell_name(target))
		elif attacker.card == "mercenary" and _dist(from, target) <= 2:
			pass
		elif not board.has(target):
			_move_piece(from, target, false)
	elif result == "wounded" and attacker.card == "anomaly" and board.has(target):
		var other: Dictionary = board[target]
		board[target] = attacker
		board[from] = other
		_log("Anomaly swaps places with its target.")
	else:
		var to := _closest_empty_toward(from, target)
		if to != from:
			_move_piece(from, to, false)


func do_draw() -> bool:
	if not can_draw():
		return false
	var held := _anchors(current).size()
	var n := 2 if held >= 1 else 1
	_log("P%d draws %d card(s) as an action." % [current + 1, n])
	if not _draw(current):
		return true
	if n == 2 and not decks[current].is_empty():
		_draw(current)
	if held >= 2 and not discards[current].is_empty():
		var id: String = discards[current].pop_front()
		decks[current].append(id)
		_shuffle(decks[current])
		_log("P%d shuffles %s (bottom of the discard pile) into the deck." % [current + 1, CardDB.get_card(id).name])
	actions_left -= 1
	_pump()
	return true


## Put the two bottom cards of your discard pile into your deck, then shuffle (costs an action).
func do_recycle() -> bool:
	if not can_recycle():
		return false
	var moved := 0
	while moved < 2 and not discards[current].is_empty():
		decks[current].append(discards[current].pop_front())
		moved += 1
	_shuffle(decks[current])
	_log("P%d shuffles %d card(s) from the discard pile into the deck." % [current + 1, moved])
	_spend_action()
	return true


## Play a card from hand (or from the archive when from_archive is true).
func do_play(index: int, cell: Vector2i = Vector2i(-1, -1), from_archive := false) -> bool:
	if not can_act():
		return false
	if from_archive and not has_library(current):
		return false
	var src: Array = archives[current] if from_archive else hands[current]
	if index < 0 or index >= src.size():
		return false
	var id: String = src[index]
	var card := CardDB.get_card(id)
	if card.type == "action":
		if not action_playable(id, current):
			return false
		src.remove_at(index)
		_use_action()
		_fx({"k": "play_action", "p": current, "card": id})
		_log("P%d plays %s." % [current + 1, card.name])
		pending.append({"kind": "act_" + id, "player": current, "src": Vector2i(-1, -1), "card": id,
			"picks": [], "data": {"card_id": id, "from_archive": from_archive}, "optional": false, "refund": true})
		_pump()
		return true
	else:
		if not playable_cells(current).has(cell) or not under_limit(current, card.type):
			return false
		src.remove_at(index)
		_place(id, current, cell)
		_fx({"k": "play", "p": current, "at": cell, "id": board[cell].id, "card": id})
		_log("P%d plays %s on %s." % [current + 1, card.name, cell_name(cell)])
		_on_played(cell)
		if card.type == "unit" and not hands[current].is_empty():
			pending.append({"kind": "mug_discard", "player": current, "src": cell, "card": id,
				"picks": [], "data": {"prompt": "Discard a card for playing a unit."}, "optional": false})
	_spend_action()
	return true


## Discard a card from hand to gain an extra action (up to 2 per turn).
func do_discard_for_action(hand_index: int) -> bool:
	if phase != Phase.PLAY or not pending.is_empty() or discards_this_turn >= MAX_DISCARDS_PER_TURN:
		return false
	if hand_index < 0 or hand_index >= hands[current].size():
		return false
	var id: String = hands[current][hand_index]
	hands[current].remove_at(hand_index)
	discards_this_turn += 1
	actions_left += 1
	discard_bonus += 1
	_log("P%d discards %s for an extra action." % [current + 1, CardDB.get_card(id).name])
	_discard(current, id)
	_pump()
	return true


## Use one ability (costs an action).
func do_ability(c: Vector2i, effect_id: String) -> bool:
	if not can_act():
		return false
	var ok := false
	for a in abilities_at(c):
		if a[0] == effect_id:
			ok = true
	if not ok:
		return false
	var free := FREE_ABILITIES.has(effect_id)
	if not free:
		_use_action()
	_log("P%d uses %s." % [current + 1, _effect_name(board[c].card, effect_id)])
	pending.append({"kind": effect_id, "player": current, "src": c, "card": board[c].card,
		"picks": [], "data": {"free": true} if free else {}, "optional": false, "refund": true})
	_pump()
	return true


## Activate: every Active effect on your cards fires, one after another (costs one action).
func do_activate() -> bool:
	if not can_act() or not has_actives(current):
		return false
	_use_action()
	_log("P%d activates all Active effects." % (current + 1))
	var once_done := []   # effects that fire once per activation, however many pieces have them
	var cells := board.keys()
	cells.sort_custom(func(a, b): return a.y * SIZE + a.x < b.y * SIZE + b.x)
	for c in cells:
		var p: Dictionary = board[c]
		if p.owner != current:
			continue
		for e in CardDB.effects_of(p.card, "active"):
			if e[1] in ["fire", "warrior_drill"]:
				if once_done.has(e[1]):
					continue
				once_done.append(e[1])
			var entry := {"kind": e[1], "player": current, "src": c, "card": p.card, "pid": p.id,
				"picks": [], "data": {}, "optional": e[1] in ["dark_altar", "warrior_drill", "stargaze"]}   # only "may" effects can be skipped
			if e[1] == "warrior_drill":
				entry.erase("pid")   # it picks any warrior, so it does not depend on this one surviving
			pending.append(entry)
	_pump()
	return true


## Give up any remaining actions.
func end_turn() -> void:
	if phase != Phase.PLAY or not pending.is_empty():
		return
	actions_left = 0
	_pump()


# ================================================================ choices

## What the UI should ask now. Empty when nothing is pending.
## {player, title, prompt, kind ("cell" or "option"), options, can_finish, can_skip, can_cancel}
func current_request() -> Dictionary:
	if pending.is_empty():
		return {}
	var e: Dictionary = pending[0]
	var req := _request(e)
	if req.is_empty():
		return {}
	req.player = e.player
	req.title = _effect_name(e.get("card", ""), e.kind)
	req.picked = e.picks.filter(func(x): return x is Vector2i)
	req.src = e.get("src", Vector2i(-1, -1))
	req.can_skip = e.get("optional", false)
	req.can_cancel = e.get("refund", false) and e.picks.is_empty()
	if not req.has("can_finish"):
		req.can_finish = false
	return req


func answer_cell(c: Vector2i) -> bool:
	var req := current_request()
	if req.is_empty() or req.kind != "cell" or not req.options.has(c):
		return false
	pending[0].picks.append(c)
	_pump()
	return true


func answer_option(i: int) -> bool:
	var req := current_request()
	if req.is_empty() or req.kind != "option" or i < 0 or i >= req.options.size():
		return false
	pending[0].picks.append(i)
	_pump()
	return true


## For "up to N" choices: stop picking and resolve with what has been picked.
func finish() -> bool:
	var req := current_request()
	if req.is_empty() or not req.can_finish:
		return false
	pending[0].data.finished = true
	_pump()
	return true


## Decline an optional effect.
func skip() -> bool:
	var req := current_request()
	if req.is_empty() or not req.can_skip:
		return false
	var e: Dictionary = pending.pop_front()
	_on_skipped(e)
	_pump()
	return true


## Take back an ability before choosing anything (refunds the action).
func cancel() -> bool:
	var req := current_request()
	if req.is_empty() or not req.can_cancel:
		return false
	var e: Dictionary = pending.pop_front()
	if not e.data.get("free", false):
		actions_left += 1
	_return_action_card(e)
	_log("Cancelled.")
	_pump()
	return true


func _effect_name(card_id: String, effect_id: String) -> String:
	if card_id != "" and CardDB.all().has(card_id):
		for e in CardDB.get_card(card_id).effects:
			if e[1] == effect_id:
				return "%s: %s" % [CardDB.get_card(card_id).name, e[2]]
		return CardDB.get_card(card_id).name
	return effect_id.capitalize()


func _cell_req(prompt: String, options: Array, can_finish := false) -> Dictionary:
	return {"prompt": prompt, "kind": "cell", "options": options, "can_finish": can_finish}


func _opt_req(prompt: String, options: Array) -> Dictionary:
	return {"prompt": prompt, "kind": "option", "options": options}


## The next choice an effect needs, or {} when it is ready to resolve.
func _request(e: Dictionary) -> Dictionary:
	if e.kind.begins_with("act_"):
		return _action_request(e)
	var src: Vector2i = e.src
	var picks: Array = e.picks
	var me: int = e.player
	var finished: bool = e.data.get("finished", false)
	match e.kind:
		"sky_charge":
			if picks.size() >= 1: return {}
			var opts := []
			for d in ALL_DIRS:   # "cardinal" includes diagonals (confirmed 2026-12-20)
				var t: Vector2i = src + d * 4
				if in_bounds(t) and not board.has(t):
					opts.append(t)
			return _cell_req("Pick where to land (4 squares away).", opts)
		"clumsy_reposition":
			if picks.size() >= 1: return {}
			return _cell_req("Pick a square to the left or right.", _empty_neighbors(src, [Vector2i(1, 0), Vector2i(-1, 0)]))
		"forward_march":
			if finished: return {}
			var opts := []
			for c in board:
				if board[c].owner == me and _is_unit(board[c]) and in_bounds(c + forward(me)) and not picks.has(c):
					opts.append(c)
			return _cell_req("Pick friendly units to march forward, then Done.", opts, true)
		"hellish_scream":
			if picks.size() >= 1: return {}
			return _cell_req("Pick the target (first piece in a straight line).", _first_in_lines(src, -1))
		"loose":
			if picks.size() >= 1: return {}
			return _cell_req("Pick the target (first enemy in a straight line).", _first_in_lines(src, 1 - me))
		"dark_magic", "fire_canon":
			if picks.size() >= 1: return {}
			var opts := []
			var c: Vector2i = src + forward(me)
			while in_bounds(c):
				opts.append(c)
				c += forward(me)
			return _cell_req("Pick a square in front. It and the squares beside it are attacked.", opts)
		"soothing_snowfall":
			if finished or picks.size() >= 3: return {}
			var opts := []
			for c in board:
				if board[c].owner == me and _is_unit(board[c]) and board[c].wounded and _dist(c, src) <= 2 and not picks.has(c):
					opts.append(c)
			return _cell_req("Pick up to 3 wounded friendly units within 2 squares to heal.", opts, true)
		"go_my_creatures":
			if picks.size() >= 1: return {}
			return _cell_req("Pick a square for the new bug.", _empty_neighbors(src))
		"spawning":
			if picks.size() >= 2: return {}
			var opts := _empty_neighbors(src).filter(func(c): return not picks.has(c))
			if opts.is_empty() and not picks.is_empty(): return {}
			return _cell_req("Pick a square for a bug (%d of 2)." % (picks.size() + 1), opts)
		"sweeping_attack", "save_the_day":
			if finished or picks.size() >= 3: return {}
			var opts := _neighbors(src).filter(func(c): return board.has(c) and board[c].owner != me and not picks.has(c))
			return _cell_req("Pick up to 3 targets next to the Hero (attacks at 1), then Done.", opts, true)
		"charge_gun":
			if picks.size() >= 1: return {}
			return _cell_req("Pick a direction (tap the square next to the Machine).", _neighbors(src, ALL_DIRS))
		"bombing_run":
			if picks.size() >= 1: return {}
			var opts := []
			if src.x == 0 or src.y == 0 or src.x == SIZE - 1 or src.y == SIZE - 1:
				for d in ALL_DIRS:
					var land := _bombing_landing(src, d)
					if land != src:
						opts.append(land)
			return _cell_req("Pick where the bombing run ends.", opts)
		"more_dakka":
			var spots := _all_cells().filter(func(c): return not board.has(c) and _dist(c, src) <= 2)
			if picks.size() == 0:
				return _opt_req("Build which?", ["Canon", "Ballista"] if not spots.is_empty() else [])
			if picks.size() >= 2: return {}
			return _cell_req("Pick a square within 2 for it.", spots)
		"bug_bomb":
			if picks.size() >= 1: return {}
			var opts := board.keys().filter(func(c): return board[c].owner == me and board[c].card == "bug")
			return _cell_req("Pick a friendly bug to explode.", opts)
		"roll_the_dice":
			if picks.size() >= 1: return {}
			return _opt_req("Gambler: name a card type, then draw.", ["Unit", "Building", "Action"])
		"practical_joke":
			if picks.size() == 0:
				var opts := board.keys().filter(func(c): return _is_unit(board[c]) and _dist(c, src) <= 3 and not _empty_neighbors(c).is_empty())
				return _cell_req("Jester: pick a unit within 3 squares to move.", opts)
			if picks.size() >= 2: return {}
			return _cell_req("Pick where it moves (one square).", _empty_neighbors(picks[0]))
		"radiant_vision":
			var bidx := _building_hand_indexes(me)
			if picks.size() == 0:
				if _empty_neighbors(src).is_empty(): return _opt_req("", [])
				return _opt_req("Architect: play which building next to it?", bidx.map(func(i): return CardDB.get_card(hands[me][i]).name))
			if picks.size() >= 2: return {}
			return _cell_req("Pick a square next to the Architect.", _empty_neighbors(src))
		"cursed_step":
			if picks.size() >= 1: return {}
			return _cell_req("Cursed: pick the center, a corner or the middle of an edge.", CURSED_SPOTS.filter(func(c): return not board.has(c)))
		"anomaly_shift":
			if picks.size() >= 1: return {}
			return _cell_req("Anomaly: pick a unit to swap places with.", board.keys().filter(func(c): return c != src and _is_unit(board[c])))
		"warrior_drill":
			if picks.size() == 0:
				return _cell_req("Warrior: pick a warrior to move or attack.", board.keys().filter(func(c):
					return board[c].owner == me and board[c].card == "warrior" and not (legal_moves(c) + legal_attacks(c)).is_empty()))
			if picks.size() >= 2: return {}
			return _cell_req("Pick where it moves or attacks.", legal_moves(picks[0]) + legal_attacks(picks[0]))
		"curse_kill":
			if picks.size() >= 1: return {}
			return _cell_req("Cursed: you discarded a card. Pick an adjacent unit to kill.", _neighbors(src).filter(func(c): return _is_unit(piece_at(c))))
		"exhume":
			if picks.size() >= 2: return {}
			if archives[me].size() < 2: return _opt_req("", [])
			return _opt_req("Graveyard: discard 2 archive cards to draw 1 (%d of 2)." % (picks.size() + 1),
				_unpicked(archives[me].size(), picks).map(func(i): return CardDB.get_card(archives[me][i]).name))
		"stargaze":
			if picks.size() >= 1: return {}
			return _opt_req("Observatory: play an action card from your archive?", _playable_action_ids(me, true).map(func(id): return CardDB.get_card(id).name))
		"library", "camp_heal", "mine", "explosion":
			return {}
		"fire":
			if picks.size() == 0:
				return _opt_req("Fire: choose one.", ["Create a fire next to it", "Attack an adjacent unit at 1"])
			if picks.size() >= 2: return {}
			if picks[0] == 0:
				return _cell_req("Pick a square for the new fire.", _empty_neighbors(src))
			return _cell_req("Pick an adjacent unit to attack.", _neighbors(src).filter(func(c): return _is_unit(piece_at(c))))
		"shadow_rebirth":
			var row := 0 if me == 0 else SIZE - 1
			var opts := []
			for x in SIZE:
				if not board.has(Vector2i(x, row)):
					opts.append(Vector2i(x, row))
			if picks.size() == 0:
				if opts.is_empty(): return _opt_req("", [])
				return _opt_req("Corrupted would die. Discard a card to bring it back on your first rank?", hands[me].map(func(id): return CardDB.get_card(id).name))
			if picks.size() >= 2: return {}
			return _cell_req("Pick a square on your first rank.", opts)
		"making_waves":
			if finished: return {}
			var opts := []
			for c in e.data.pushable:
				if not picks.has(c) and board.has(c):
					opts.append(c)
			return _cell_req("Making Waves: pick units to push away, then Done.", opts, not picks.is_empty())
		"bricks_step":
			if picks.size() >= 1: return {}
			var u := cell_of_piece(e.data.unit_id)
			if not in_bounds(u): return _cell_req("", [])
			return _cell_req("Bricks and Roads: move one more square?", _empty_neighbors(u))
		"warband":
			if finished or picks.size() >= 2: return {}
			return _cell_req("Warband: pick up to 2 squares in your first two rows for extra warriors.", setup_cells(me).filter(func(c): return not picks.has(c)), true)
		"dark_altar":
			if picks.size() >= 1: return {}
			var opts := _neighbors(src).filter(func(c): return board.has(c) and board[c].owner == me and _is_unit(board[c]))
			return _cell_req("Dark Altar: sacrifice an adjacent friendly unit?", opts)
		"temple":
			if picks.size() >= 1: return {}
			var opts := board.keys().filter(func(c): return board[c].owner == me and _is_unit(board[c]) and board[c].wounded and not _cursed_adjacent(c))
			return _cell_req("Temple: pick a wounded friendly unit to heal.", opts)
		"reclaim":
			if picks.size() >= 1: return {}
			return _opt_req("Two resource spaces: pick a discarded card to put back into your deck.", discards[me].map(func(id): return CardDB.get_card(id).name))
		"brood_command":
			if picks.size() >= 1: return {}
			var b := cell_of_piece(e.data.bug_id)
			if not in_bounds(b): return _cell_req("", [])
			return _cell_req("Bug on %s: pick where it moves or attacks." % cell_name(b), legal_moves(b) + legal_attacks(b))
		"mug_discard":
			if picks.size() >= 1: return {}
			return _opt_req(e.data.get("prompt", "Mugging: pick a card to discard."), hands[me].map(func(id): return CardDB.get_card(id).name))
		"guild_hall":
			if picks.size() >= 1: return {}
			var opts := ["Draw a card"]
			for id in _playable_action_ids(me):
				opts.append("Play " + CardDB.get_card(id).name)
			return _opt_req("Guild Hall: draw a card, or play an action card for free.", opts)
	return {}


## Indexes 0..n-1 without the first picked one (for picking two cards from one list).
func _unpicked(n: int, picks: Array) -> Array:
	return range(n).filter(func(i): return picks.is_empty() or i != picks[0])


func _building_hand_indexes(me: int) -> Array:
	var out := []
	for i in hands[me].size():
		if CardDB.get_card(hands[me][i]).type == "building" and under_limit(me, "building"):
			out.append(i)
	return out


## Applies an effect whose choices are complete.
func _resolve(e: Dictionary) -> void:
	if e.kind.begins_with("act_"):
		_resolve_action(e)
		_finish_action_card(e)
		return
	_resolve_effect(e)


func _resolve_effect(e: Dictionary) -> void:
	if e.kind == "hidden_draw":
		_draw(e.player)
		return
	if e.kind == "hidden_archive":
		_archive_add(e.player, e.data.n)
		return
	var src: Vector2i = e.src
	var picks: Array = e.picks
	var me: int = e.player
	var src_piece := piece_at(src)
	var name: String = CardDB.get_card(e.card).name if e.get("card", "") != "" else "Effect"
	var who := {"cell": src, "owner": me, "card": e.get("card", ""), "id": src_piece.get("id", -1)}
	match e.kind:
		"sky_charge", "cursed_step":
			_log("%s jumps to %s." % [name, cell_name(picks[0])])
			_move_piece(src, picks[0], true)
		"clumsy_reposition":
			_move_piece(src, picks[0], true)
			board[picks[0]].def_override = 1
			_log("Bulwark repositions to %s; defense 1 until your next turn." % cell_name(picks[0]))
		"forward_march":
			var order := picks.duplicate()
			order.sort_custom(func(a, b): return a.y > b.y if me == 0 else a.y < b.y)
			var moved := 0
			for c in order:
				var t: Vector2i = c + forward(me)
				if board.has(c) and in_bounds(t) and not board.has(t):
					_move_piece(c, t, true)
					moved += 1
			_log("Forward march! %d unit(s) advance." % moved)
		"hellish_scream":
			_attack(1 + _ammo_bonus(src, me), picks[0], name, who)
		"loose":
			_attack(3 + _ammo_bonus(src, me), picks[0], name, who)
		"dark_magic", "fire_canon":
			var off := (1 if e.kind == "dark_magic" else 2) + _ammo_bonus(src, me)
			var hit: Array = [picks[0]] + _neighbors(picks[0], ORTHO_DIRS)
			for c in hit:
				if board.has(c):
					_attack(off, c, name, who)
		"soothing_snowfall":
			for c in picks:
				_heal(c)
		"go_my_creatures":
			_place("bug", me, picks[0], true)
			_log("Broodlord creates a bug, and its adjacent bugs act.")
			var cmds := []
			for n in _neighbors(src):
				var q := piece_at(n)
				if not q.is_empty() and q.owner == me and q.card == "bug":
					cmds.append({"kind": "brood_command", "player": me, "src": src, "card": "broodlord",
						"picks": [], "data": {"bug_id": q.id}, "optional": false})
			for i in range(cmds.size() - 1, -1, -1):
				pending.push_front(cmds[i])
		"spawning":
			for c in picks:
				if not board.has(c):
					_place("bug", me, c, true)
			_log("%s creates %d bug(s)." % [name, picks.size()])
		"sweeping_attack", "save_the_day":
			for c in picks:
				if board.has(c):
					_attack(1 + _ammo_bonus(src, me), c, "Hero", who)
		"charge_gun":
			delayed.append({"owner": me, "piece_id": src_piece.id, "dir": picks[0] - src, "turn": turn_number})
			_log("Machine charges its gun toward %s." % cell_name(picks[0]))
		"bombing_run":
			var d: Vector2i = (picks[0] - src).sign()
			var c: Vector2i = src + d
			var hits := []
			while c != picks[0]:
				if board.has(c) and board[c].owner != me:
					hits.append(c)
				c += d
			_move_piece(src, picks[0], true)
			who.cell = picks[0]
			for h in hits:
				if board.has(h):
					_attack(1 + _ammo_bonus(picks[0], me), h, "Aviator", who)
		"more_dakka":
			var id := "canon" if picks[0] == 0 else "ballista"
			_place(id, me, picks[1], true)
			_log("Siege Engineer builds a %s on %s." % [CardDB.get_card(id).name, cell_name(picks[1])])
		"bug_bomb":
			_bug_bomb(picks[0], me)
		"roll_the_dice":
			var named: String = ["unit", "building", "action"][picks[0]]
			if decks[me].is_empty():
				_draw(me)
				return
			var id: String = decks[me].pop_back()
			if CardDB.get_card(id).type == named:
				hands[me].append(id)
				actions_left += 1
				_log("Gambler names %s and draws %s: a match, gain an action." % [named, CardDB.get_card(id).name])
			else:
				_log("Gambler names %s and draws %s: wrong, discarded." % [named, CardDB.get_card(id).name])
				_discard(me, id)
		"practical_joke":
			_log("Jester moves the piece on %s to %s." % [cell_name(picks[0]), cell_name(picks[1])])
			_move_piece(picks[0], picks[1], false)
		"radiant_vision":
			var hi: int = _building_hand_indexes(me)[picks[0]]
			var id: String = hands[me][hi]
			hands[me].remove_at(hi)
			_place(id, me, picks[1])
			_fx({"k": "play", "p": me, "at": picks[1], "id": board[picks[1]].id, "card": id})
			_log("Architect plays %s on %s." % [CardDB.get_card(id).name, cell_name(picks[1])])
			_on_played(picks[1])
		"anomaly_shift":
			var other: Dictionary = board[picks[0]]
			board[picks[0]] = board[src]
			board[src] = other
			_log("Anomaly swaps places with the piece on %s." % cell_name(picks[0]))
		"warrior_drill":
			if legal_attacks(picks[0]).has(picks[1]):
				_log("Warrior on %s attacks %s." % [cell_name(picks[0]), cell_name(picks[1])])
				_perform_attack(picks[0], picks[1])
			elif legal_moves(picks[0]).has(picks[1]):
				_log("Warrior moves %s -> %s." % [cell_name(picks[0]), cell_name(picks[1])])
				_move_piece(picks[0], picks[1], true)
		"curse_kill":
			_log("Cursed kills %s on %s." % [card_of(board[picks[0]]).name, cell_name(picks[0])])
			_kill(picks[0], who)
		"exhume":
			var idx := [picks[0], _unpicked(archives[me].size(), picks)[picks[1]]]
			idx.sort()
			var gone := [archives[me][idx[0]], archives[me][idx[1]]]
			archives[me].remove_at(idx[1])
			archives[me].remove_at(idx[0])
			_log("Graveyard: P%d discards %s and %s from the archive to draw a card." % [me + 1, CardDB.get_card(gone[0]).name, CardDB.get_card(gone[1]).name])
			for id in gone:
				_discard(me, id)
			_draw(me)
		"stargaze":
			var id: String = _playable_action_ids(me, true)[picks[0]]
			archives[me].erase(id)
			_fx({"k": "play_action", "p": me, "card": id})
			_log("Observatory: P%d plays %s from the archive." % [me + 1, CardDB.get_card(id).name])
			pending.push_front({"kind": "act_" + id, "player": me, "src": Vector2i(-1, -1), "card": id,
				"picks": [], "data": {"card_id": id, "from_archive": true, "free": true}, "optional": false, "refund": true})
		"library":
			_archive_add(me, 1)
		"camp_heal":
			for n in _neighbors(src):
				var p := piece_at(n)
				if not p.is_empty() and p.owner == me and p.wounded:
					_heal(n)
		"mine":
			var n := mini(3, discards[me].size())
			for i in n:
				decks[me].push_front(discards[me].pop_front())
			_log("Mine returns %d card(s) from the discard pile to the bottom of the deck." % n)
		"fire":
			if picks[0] == 0:
				_place("fire", me, picks[1], true)
				_log("A fire spreads to %s." % cell_name(picks[1]))
			else:
				_attack(1 + _ammo_bonus(src, me), picks[1], "Fire", who)
		"shadow_rebirth":
			var piece: Dictionary = e.data.piece
			var id: String = hands[me][picks[0]]
			hands[me].remove_at(picks[0])
			piece.wounded = false
			board[picks[1]] = piece
			_log("Corrupted is reborn on %s (discarding %s)." % [cell_name(picks[1]), CardDB.get_card(id).name])
			_discard(me, id)
		"making_waves":
			for c in picks:
				if board.has(c):
					var t: Vector2i = c + e.data.push_dir[c]
					if in_bounds(t) and not board.has(t):
						_move_piece(c, t, false)
			if not picks.is_empty():
				_log("Mariner's waves push %d unit(s)." % picks.size())
		"bricks_step":
			var u := cell_of_piece(e.data.unit_id)
			if in_bounds(u):
				_move_piece(u, picks[0], false)
				_log("Bricks and Roads: one more step to %s." % cell_name(picks[0]))
		"warband":
			for c in picks:
				if not board.has(c):
					_place("warrior", me, c, true)
			_log("Warband: %d extra warrior(s)." % picks.size())
		"dark_altar":
			_log("Dark Altar: sacrifice on %s." % cell_name(picks[0]))
			_kill(picks[0], {"cell": src, "owner": me, "card": "dark_altar", "id": -1})
		"temple":
			_heal(picks[0])
		"reclaim":
			var id: String = discards[me][picks[0]]
			discards[me].remove_at(picks[0])
			decks[me].append(id)
			_shuffle(decks[me])
			_log("P%d shuffles %s back into the deck." % [me + 1, CardDB.get_card(id).name])
		"brood_command":
			var b := cell_of_piece(e.data.bug_id)
			if in_bounds(b):
				if legal_attacks(b).has(picks[0]):
					_perform_attack(b, picks[0])
				elif legal_moves(b).has(picks[0]):
					_move_piece(b, picks[0], true)
		"mug_discard":
			var id: String = hands[me][picks[0]]
			hands[me].remove_at(picks[0])
			_log("P%d discards %s." % [me + 1, CardDB.get_card(id).name])
			_discard(me, id)
		"guild_hall":
			if picks[0] == 0:
				_log("Guild Hall: P%d draws a card." % (me + 1))
				_draw(me)
			else:
				var id: String = _playable_action_ids(me)[picks[0] - 1]
				hands[me].erase(id)
				_log("Guild Hall: P%d plays %s for free." % [me + 1, CardDB.get_card(id).name])
				pending.push_front({"kind": "act_" + id, "player": me, "src": Vector2i(-1, -1), "card": id,
					"picks": [], "data": {"card_id": id, "free": true}, "optional": false, "refund": true})
		"explosion":
			for n in _neighbors(src):
				if board.has(n):
					_attack(3, n, "Ammo explosion", {"cell": src, "owner": me, "card": "ammo", "id": -1})


func _on_skipped(e: Dictionary) -> void:
	if e.kind == "shadow_rebirth":
		_log("Corrupted is not reborn.")
		_after_death(e.data.piece, e.data.cell, e.data.killer)


## Resolves every effect that needs no more choices, then ends the turn if out of actions.
func _pump() -> void:
	var guard := 0
	while guard < 1000:
		guard += 1
		while not pending.is_empty():
			if phase == Phase.OVER:
				pending.clear()
				break
			var e: Dictionary = pending[0]
			if local_player >= 0 and e.player != local_player:
				return   # the other player's choice: their copy, which can see their cards, takes over
			if e.has("pid") and e.picks.is_empty():
				# An earlier Active in the same activation may have moved or killed this piece.
				var at := cell_of_piece(e.pid)
				if at == Vector2i(-1, -1):
					_pump_work += 1
					pending.pop_front()
					continue
				e.src = at
			var req := _request(e)
			if req.is_empty():
				_pump_work += 1
				pending.pop_front()
				_resolve(e)
				continue
			if req.options.is_empty():
				# Nothing (more) to pick: resolve with what we have, or drop it.
				_pump_work += 1
				pending.pop_front()
				if req.get("can_finish", false) and not e.picks.is_empty():
					e.data.finished = true
					_resolve(e)
				else:
					_on_skipped(e)
					if e.get("refund", false):
						if not e.data.get("free", false):
							actions_left += 1
						_return_action_card(e)
						_log("Nothing to choose; the action is returned.")
				continue
			return
		_check_win()
		if phase == Phase.SETUP and setup_pass:
			_pump_work += 1
			_setup_advance()
			continue
		if phase == Phase.PLAY and actions_left <= 0:
			_pump_work += 1
			_next_turn()
			continue
		return


# ================================================================ action cards

func _playable_action_ids(me: int, from_archive := false) -> Array:
	var out := []
	for id in (archives[me] if from_archive else hands[me]):
		if CardDB.get_card(id).type == "action" and not out.has(id) and action_playable(id, me):
			out.append(id)
	return out


## Whether an action card has anything to do right now.
func action_playable(id: String, me: int) -> bool:
	if id == "blast" and hands[me].size() - (1 if hands[me].has("blast") else 0) < 1:
		return false   # needs another card to discard
	var probe := {"kind": "act_" + id, "player": me, "src": Vector2i(-1, -1), "card": id, "picks": [], "data": {"card_id": id}}
	var req := _action_request(probe)
	if req.is_empty():
		return id == "mugging" and unit_died_turn == turn_number
	return not req.options.is_empty()


func _units() -> Array:
	return board.keys().filter(func(c): return _is_unit(board[c]))


func _cells_in(picks: Array) -> Array:
	return picks.filter(func(x): return x is Vector2i)


func _action_request(e: Dictionary) -> Dictionary:
	var picks: Array = e.picks
	var me: int = e.player
	var finished: bool = e.data.get("finished", false)
	var cells := _cells_in(picks)
	match e.kind:
		"act_smite":
			if picks.size() >= 1: return {}
			return _cell_req("Smite: pick a unit (attack at 1).", _units())
		"act_blast":
			if picks.size() == 0:
				return _opt_req("Blast: pick a card to discard.", hands[me].map(func(id): return CardDB.get_card(id).name))
			if picks.size() >= 2: return {}
			return _cell_req("Blast: pick a square. It and the squares beside it are attacked at 1.", _all_cells())
		"act_quake":
			if finished or picks.size() >= 2: return {}
			return _cell_req("Quake: pick up to 2 buildings to destroy, then Done.",
				board.keys().filter(func(c): return card_of(board[c]).type == "building" and not picks.has(c)), not picks.is_empty())
		"act_heal":
			if finished or picks.size() >= 3: return {}
			return _cell_req("Heal: pick up to 3 wounded units, then Done.",
				_units().filter(func(c): return board[c].wounded and not picks.has(c) and not _cursed_adjacent(c)), not picks.is_empty())
		"act_swap":
			if finished or picks.size() >= 3: return {}
			var opts := _units().filter(func(c): return not picks.has(c))
			if picks.is_empty() and opts.size() < 2: return _cell_req("", [])
			return _cell_req("Swap: pick 2 or 3 units. Each moves to the next one's square (the last goes to the first's).", opts, picks.size() >= 2)
		"act_mugging":
			if unit_died_turn != turn_number: return _cell_req("", [])
			return {}
		"act_slide":
			if not finished and cells.size() < 3:
				var opts := _units().filter(func(c): return not picks.has(c))
				if not (opts.is_empty() and not cells.is_empty()):
					return _cell_req("Slide: pick up to 3 units, then Done.", opts, not cells.is_empty())
			if picks.size() > cells.size(): return {}
			return _opt_req("Slide them which way?", ["Up", "Down", "Left", "Right", "Up-left", "Up-right", "Down-left", "Down-right"])
		"act_transform":
			if picks.size() == 0:
				var opts := board.keys().filter(func(c):
					var p: Dictionary = board[c]
					if p.owner != me or p.get("token", false): return false
					var t: String = card_of(p).type
					for id in hands[me]:
						if CardDB.get_card(id).type == t: return true
					return false)
				return _cell_req("Transform: pick your unit or building to return to hand.", opts)
			if picks.size() >= 2: return {}
			var t: String = card_of(board[picks[0]]).type
			return _opt_req("Replace it with which card?", _hand_of_type(me, t).map(func(i): return CardDB.get_card(hands[me][i]).name))
		"act_explode":
			if picks.size() == 0:
				return _cell_req("Explode: pick your unit to blow up.", _units().filter(func(c): return board[c].owner == me))
			if picks.size() >= 2: return {}
			return _opt_req("Hit which squares at 3?", ["Diagonally adjacent", "Straight adjacent"])
		"act_arson":
			if picks.size() >= 1: return {}
			var spots := []
			for d in building_deaths:
				if d.turn == turn_number:
					spots.append(d.cell)
			if spots.is_empty(): return _cell_req("", [])
			var best := 99
			var opts := []
			for c in _all_cells():
				if board.has(c): continue
				var dist := 99
				for sp in spots:
					dist = mini(dist, _dist(c, sp))
				if dist < best:
					best = dist
					opts = [c]
				elif dist == best:
					opts.append(c)
			return _cell_req("Arson: draw a card and pick where the fire starts.", opts)
		"act_banish":
			if finished or picks.size() >= 2: return {}
			var opts := board.keys().filter(func(c):
				if picks.has(c): return false
				for n in _neighbors(c):
					var q := piece_at(n)
					if not q.is_empty() and q.owner == me and _is_unit(q): return true
				return false)
			return _cell_req("Banish: pick up to 2 pieces next to your units, then Done.", opts, not picks.is_empty())
		"act_shield":
			if finished or picks.size() >= 3: return {}
			return _cell_req("Shield: pick up to 3 units or buildings, then Done.", board.keys().filter(func(c): return not picks.has(c) and board[c].get("shield_by", -1) < 0), not picks.is_empty())
	return {}


func _hand_of_type(me: int, t: String) -> Array:
	var out := []
	for i in hands[me].size():
		if CardDB.get_card(hands[me][i]).type == t:
			out.append(i)
	return out


func _resolve_action(e: Dictionary) -> void:
	var picks: Array = e.picks
	var me: int = e.player
	var who := {"cell": Vector2i(-1, -1), "owner": me, "card": e.data.card_id, "id": -1}
	match e.kind:
		"act_smite":
			_attack(1, picks[0], "Smite", who)
		"act_blast":
			var id: String = hands[me][picks[0]]
			hands[me].remove_at(picks[0])
			_log("Blast on %s, discarding %s." % [cell_name(picks[1]), CardDB.get_card(id).name])
			for c in [picks[1]] + _neighbors(picks[1], ORTHO_DIRS):
				if board.has(c):
					_attack(1, c, "Blast", who)
			_discard(me, id)
		"act_quake":
			for c in picks:
				if board.has(c):
					if _adjacent_has(c, "architect"):
						_log("Quake: the Architect protects %s." % card_of(board[c]).name)
					else:
						_log("Quake destroys %s." % card_of(board[c]).name)
						_kill(c, who)
		"act_heal":
			for c in picks:
				_heal(c)
		"act_swap":
			var pieces := picks.map(func(c): return board[c])
			for i in picks.size():
				board[picks[(i + 1) % picks.size()]] = pieces[i]
			_log("Swap: %d units trade places." % picks.size())
		"act_mugging":
			var opp := 1 - me
			if not hands[opp].is_empty():
				pending.push_front({"kind": "mug_discard", "player": opp, "src": Vector2i(-1, -1), "card": "mugging", "picks": [], "data": {}, "optional": false})
			_log("Mugging: P%d draws two." % (me + 1))
			_draw(me)
			_draw(me)
		"act_slide":
			var cells := _cells_in(picks)
			var d: Vector2i = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)][picks[picks.size() - 1]]
			cells.sort_custom(func(a, b): return (a.x * d.x + a.y * d.y) > (b.x * d.x + b.y * d.y))
			for c in cells:
				if not board.has(c): continue
				var t: Vector2i = c
				while in_bounds(t + d) and not board.has(t + d):
					t += d
				if t != c:
					_move_piece(c, t, false)
			_log("Slide!")
		"act_transform":
			var c: Vector2i = picks[0]
			var old: Dictionary = board[c]
			var t: String = card_of(old).type
			var hi: int = _hand_of_type(me, t)[picks[1]]
			var id: String = hands[me][hi]
			hands[me].remove_at(hi)
			board.erase(c)
			hands[me].append(old.card)
			_place(id, me, c)
			_log("Transform: %s becomes %s." % [CardDB.get_card(old.card).name, CardDB.get_card(id).name])
			_on_played(c)
		"act_explode":
			var c: Vector2i = picks[0]
			var dirs: Array = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)] if picks[1] == 0 else ORTHO_DIRS
			_log("Explode!")
			_kill(c, who)
			for n in _neighbors(c, dirs):
				if board.has(n):
					_attack(3, n, "Explosion", who)
		"act_arson":
			_draw(me)
			_place("fire", me, picks[0], true)
			_log("Arson: a fire starts on %s." % cell_name(picks[0]))
		"act_banish":
			for c in picks:
				if board.has(c):
					var p: Dictionary = board[c]
					board.erase(c)
					if not p.get("token", false):
						hands[p.owner].append(p.card)
					_log("Banish: %s returns to its owner's hand." % CardDB.get_card(p.card).name)
		"act_shield":
			for c in picks:
				if board.has(c):
					board[c].shield_by = me
			_log("Shield: %d piece(s) ignore attacks until P%d's next turn." % [picks.size(), me + 1])


func _finish_action_card(e: Dictionary) -> void:
	var me: int = e.player
	discards[me].append(e.data.card_id)
	var obs := _count_owned(me, "observatory")
	if obs > 0:
		_archive_add(me, obs)
	# Hermit: an action card targeting within 2 of your Hermit gains an action.
	var targets := _cells_in(e.picks)
	for c in board:
		if board[c].card == "hermit" and board[c].owner == me:
			for t in targets:
				if _dist(c, t) <= 2:
					actions_left += 1
					_log("Hermit: arcane interest gains an action.")
					break


func _return_action_card(e: Dictionary) -> void:
	if not e.kind.begins_with("act_"):
		return
	if e.data.get("from_archive", false):
		archives[e.player].append(e.data.card_id)
	else:
		hands[e.player].append(e.data.card_id)


# ================================================================ effect helpers

func _all_cells() -> Array:
	var out := []
	for y in SIZE:
		for x in SIZE:
			out.append(Vector2i(x, y))
	return out


## First piece in each cardinal direction (owner -1: any piece; else the first piece of that owner).
func _first_in_lines(src: Vector2i, owner: int) -> Array:
	var out := []
	for d in ALL_DIRS:
		var c: Vector2i = src + d
		while in_bounds(c):
			if board.has(c) and (owner < 0 or board[c].owner == owner):
				out.append(c)
				break
			c += d
	return out


func _bombing_landing(src: Vector2i, d: Vector2i) -> Vector2i:
	var c := src
	var last_empty := src
	while in_bounds(c + d):
		c += d
		if not board.has(c):
			last_empty = c
	return last_empty


func _bug_bomb(bug_cell: Vector2i, me: int) -> void:
	_log("Hornet detonates the bug on %s." % cell_name(bug_cell))
	var queue := [bug_cell]
	_kill(bug_cell, {"cell": bug_cell, "owner": me, "card": "hornet", "id": -1})
	var guard := 0
	while not queue.is_empty() and guard < 100:
		guard += 1
		var origin: Vector2i = queue.pop_front()
		for n in _neighbors(origin, ORTHO_DIRS):
			if not board.has(n):
				continue
			var was_bug: bool = board[n].card == "bug"
			var r := _attack(1, n, "Bug bomb", {"cell": origin, "owner": me, "card": "bug", "id": -1})
			if r == "killed" and was_bug:
				queue.append(n)


func _cursed_adjacent(c: Vector2i) -> bool:
	for n in _neighbors(c):
		if piece_at(n).get("card", "") == "cursed":
			return true
	return false


func _heal(c: Vector2i) -> void:
	var p := piece_at(c)
	if p.is_empty() or not p.wounded:
		return
	if _cursed_adjacent(c):
		_log("%s cannot heal next to the Cursed." % card_of(p).name)
		return
	p.wounded = false
	_log("%s on %s is healed." % [card_of(p).name, cell_name(c)])


## Attack a square. Returns "killed", "wounded", "ignored" or "none".
func _attack(offense: int, target: Vector2i, source: String, killer: Dictionary) -> String:
	if not board.has(target):
		return "none"
	var t: Dictionary = board[target]
	var tc := card_of(t)
	var hit := {"k": "hit", "from": killer.get("cell", Vector2i(-1, -1)), "at": target, "by": killer.get("id", -1), "id": t.id, "res": "ignored"}
	_fx(hit)
	var what := "%s attacks %s on %s at %d" % [source, tc.name, cell_name(target), offense]
	if t.get("shield_by", -1) >= 0:
		_log(what + ": shielded.")
		return "ignored"
	if tc.type == "building":
		if _adjacent_has(target, "architect"):
			_log(what + ": protected by the Architect.")
			return "ignored"
		if t.card == "stronghold" and offense <= 2:
			_log(what + ": the Stronghold shrugs it off.")
			return "ignored"
		if t.card == "bricks_roads" and t.get("bricks_turn", -1) != turn_number:
			t.bricks_turn = turn_number
			_log(what + ": Bricks and Roads ignores the first attack this turn.")
			return "ignored"
		_log(what + ": destroyed.")
		hit.res = "killed"
		_kill(target, killer)
		return "killed"
	var def := effective_def(target)
	if t.wounded or offense > def:
		_log(what + " vs defense %d: killed." % def)
		hit.res = "killed"
		_kill(target, killer)
		return "killed"
	if _cursed_adjacent(target) and t.card != "cursed":
		_log(what + " vs defense %d: would be wounded, so it dies next to the Cursed." % def)
		hit.res = "killed"
		_kill(target, killer)
		return "killed"
	t.wounded = true
	hit.res = "wounded"
	_log(what + " vs defense %d: wounded." % def)
	return "wounded"


func _kill(cell: Vector2i, killer: Dictionary) -> void:
	var piece: Dictionary = board[cell]
	board.erase(cell)
	if piece.card == "corrupted" and not hands[piece.owner].is_empty():
		pending.push_front({"kind": "shadow_rebirth", "player": piece.owner, "src": cell, "card": "corrupted",
			"picks": [], "data": {"piece": piece, "cell": cell, "killer": killer}, "optional": true})
		return
	_after_death(piece, cell, killer)


func _after_death(piece: Dictionary, cell: Vector2i, killer: Dictionary) -> void:
	var card := card_of(piece)
	if not piece.get("token", false):
		discards[piece.owner].append(piece.card)
	if card.type == "unit":
		unit_died_turn = turn_number
	else:
		building_deaths.append({"turn": turn_number, "cell": cell})
	if card.type == "unit":
		for n in _neighbors(cell):
			var q := piece_at(n)
			if not q.is_empty() and q.card == "dark_altar":
				_log("Dark Altar: P%d draws a card." % (q.owner + 1))
				_draw(q.owner)
		var graves := _count_owned(piece.owner, "graveyard")
		if graves > 0:
			_archive_add(piece.owner, graves)
		var kc: String = killer.get("card", "")
		if killer.get("owner", -1) >= 0 and killer.owner != piece.owner and kc != "" and CardDB.get_card(kc).type == "unit":
			for c in board:
				if board[c].card == "guild_hall" and board[c].owner == killer.owner:
					pending.append({"kind": "guild_hall", "player": killer.owner, "src": c, "card": "guild_hall", "picks": [], "data": {}, "optional": false})
		if piece.card == "hero":
			pending.append({"kind": "save_the_day", "player": piece.owner, "src": cell, "card": "hero",
				"picks": [], "data": {}, "optional": false})
	if piece.card == "ammo":
		_log("The Ammo Stockpile explodes!")
		pending.append({"kind": "explosion", "player": piece.owner, "src": cell, "card": "ammo", "picks": [], "data": {}})


## Moves a piece and fires movement triggers (Making Waves, Bricks and Roads).
func _move_piece(from: Vector2i, to: Vector2i, own_move: bool) -> void:
	var piece: Dictionary = board[from]
	board.erase(from)
	board[to] = piece
	if piece.card == "mariner" and own_move:
		var pushable := []
		var push_dir := {}
		var path := _path(from, to)
		var steps := []
		for dirs in [ORTHO_DIRS, ALL_DIRS]:   # prefer a straight push over a diagonal one
			for pc in path:
				steps.append([pc, _neighbors(pc, dirs)])
		for st in steps:
			var pc: Vector2i = st[0]
			for n in st[1]:
				if n == to or pushable.has(n) or not _is_unit(piece_at(n)):
					continue
				var dest: Vector2i = n + (n - pc)
				if in_bounds(dest) and not board.has(dest):
					pushable.append(n)
					push_dir[n] = n - pc
		for n in pushable:
			var dest: Vector2i = n + push_dir[n]
			if board.has(n) and in_bounds(dest) and not board.has(dest):
				_move_piece(n, dest, false)
		if not pushable.is_empty():
			_log("Mariner's waves push %d unit(s)." % pushable.size())
	if _is_unit(piece) and own_move and _adjacent_has(to, "bricks_roads", piece.owner):
		pending.append({"kind": "bricks_step", "player": piece.owner, "src": to, "card": "bricks_roads",
			"picks": [], "data": {"unit_id": piece.id}, "optional": true})


## Squares moved through, from the first step to the destination (lines only; a jump gives just the end).
func _path(from: Vector2i, to: Vector2i) -> Array:
	var d := to - from
	var out := []
	if d.x == 0 or d.y == 0 or absi(d.x) == absi(d.y):
		var step := d.sign()
		var c := from + step
		while c != to:
			out.append(c)
			c += step
	out.append(to)
	return out


func _on_played(cell: Vector2i) -> void:
	var p: Dictionary = board[cell]
	if p.card == "hero":
		pending.append({"kind": "save_the_day", "player": p.owner, "src": cell, "card": "hero", "picks": [], "data": {}, "optional": false})
	if p.card == "warrior" and not p.get("token", false):
		pending.append({"kind": "warband", "player": p.owner, "src": cell, "card": "warrior", "picks": [], "data": {}, "optional": true})
	_farm_check(cell)


## Farm: draw when a unit is played or created next to it (not during setup).
func _farm_check(cell: Vector2i) -> void:
	var p: Dictionary = board[cell]
	if not _is_unit(p) or phase != Phase.PLAY:
		return
	for n in _neighbors(cell):
		var q := piece_at(n)
		if not q.is_empty() and q.card == "farm" and q.owner == p.owner:
			_log("Farm: P%d draws a card." % (p.owner + 1))
			_draw(p.owner)


func _discard(player: int, id: String) -> void:
	discards[player].append(id)
	_fx({"k": "discard", "p": player, "card": id})
	for c in board:
		if board[c].owner == player and board[c].card == "temple":
			pending.append({"kind": "temple", "player": player, "src": c, "card": "temple", "picks": [], "data": {}, "optional": false})
		if board[c].owner == player and board[c].card == "cursed":
			pending.append({"kind": "curse_kill", "player": player, "src": c, "card": "cursed", "pid": board[c].id,
				"picks": [], "data": {}, "optional": false})


func _archive_add(player: int, n: int) -> void:
	if _hidden_from_me(player):
		pending.push_front({"kind": "hidden_archive", "player": player, "src": Vector2i(-1, -1), "card": "",
			"picks": [], "data": {"n": n}, "optional": false})
		return
	if _count_owned(player, "archivist") > 0:
		n *= 2
	var added := 0
	for i in n:
		if decks[player].is_empty():
			break
		archives[player].append(decks[player].pop_back())
		added += 1
	if added > 0:
		_log("P%d puts %d card(s) into the archive." % [player + 1, added])


## After an attack that does not kill, the attacker moves as close to the target as it can.
## It stays put if already adjacent. Candidate squares, in priority order: squares passed through
## (line attacks), then squares it could attack, then squares it could move to. Ties go to the
## square nearest the attacker's start.
func _closest_empty_toward(from: Vector2i, target: Vector2i) -> Vector2i:
	if _dist(from, target) <= 1:
		return from
	var path := _path(from, target)
	path.erase(target)
	var tiers := [path, _attack_reach(from), legal_moves(from)]
	for tier in tiers:
		var best := from
		var best_d := _dist(from, target)
		var best_back := 99
		for c in tier:
			if board.has(c):
				continue
			var d := _dist(c, target)
			var back := _dist(c, from)
			if d < best_d or (d == best_d and best != from and back < best_back):
				best = c
				best_d = d
				best_back = back
		if best != from:
			return best
	return from


## Empty squares inside this unit's attack pattern (slides stop at the first piece).
func _attack_reach(from: Vector2i) -> Array:
	var out := []
	var piece := piece_at(from)
	if not _is_unit(piece):
		return out
	var flip := 1 if piece.owner == 0 else -1
	for e in card_of(piece).pattern:
		if e[0] == "m":
			continue
		var dir := Vector2i(e[2], e[3] * flip)
		var c := from + dir
		while in_bounds(c) and not board.has(c):
			if not out.has(c):
				out.append(c)
			if e[1] == "j":
				break
			c += dir
	return out


func _own_unit_ready(from: Vector2i) -> bool:
	if not can_act():
		return false
	var p := piece_at(from)
	return not p.is_empty() and p.owner == current and _is_unit(p)


func _place(id: String, owner: int, cell: Vector2i, token := false) -> void:
	board[cell] = {"id": _next_piece_id, "card": id, "owner": owner, "wounded": false,
		"token": token or CardDB.get_card(id).get("token", false)}
	_next_piece_id += 1
	if token:
		_farm_check(cell)   # created units count for Farm


## Returns false if the player could not draw and lost.
func _draw(player: int) -> bool:
	if _hidden_from_me(player):
		# Online: only the owner's copy can see the deck, so it does the draw.
		pending.push_front({"kind": "hidden_draw", "player": player, "src": Vector2i(-1, -1), "card": "",
			"picks": [], "data": {}, "optional": false})
		return true
	if decks[player].is_empty():
		_log("P%d has no cards left to draw." % (player + 1))
		_finish(1 - player)
		return false
	hands[player].append(decks[player].pop_back())
	_fx({"k": "draw", "p": player})
	return true


func _spend_action() -> void:
	_use_action()
	_pump()


## Spend one action on anything but drawing. Actions gained by discarding are used up first.
func _use_action() -> void:
	actions_left -= 1
	discard_bonus = maxi(0, discard_bonus - 1)


## Drawing needs an action that did not come from discarding.
func can_draw() -> bool:
	return can_act() and actions_left > discard_bonus


## Recycle needs at least one card in the discard pile.
func can_recycle() -> bool:
	return can_act() and not discards[current].is_empty() and _anchors(current).size() >= 2


const MAX_UNITS := 5        # played (non-created) units per player on the board
const MAX_BUILDINGS := 3    # played (non-created) buildings per player on the board

## Whether the player may put another non-created card of this type ("unit" or "building") on the board.
func under_limit(player: int, type: String) -> bool:
	var n := 0
	for c in board:
		var p: Dictionary = board[c]
		if p.owner == player and not p.get("token", false) and card_of(p).type == type:
			n += 1
	return n < (MAX_UNITS if type == "unit" else MAX_BUILDINGS)


func _next_turn() -> void:
	# Charge Guns fire at the end of the opponent's turn after they were charged.
	var keep := []
	for s in delayed:
		if s.owner != current and turn_number > s.turn:
			var c := cell_of_piece(s.piece_id)
			if in_bounds(c):
				var t: Vector2i = c + s.dir
				while in_bounds(t) and not board.has(t):
					t += s.dir
				_log("The Machine's charged shot fires.")
				if in_bounds(t):
					_attack(4 + _ammo_bonus(c, s.owner), t, "Machine", {"cell": c, "owner": s.owner, "card": "machine", "id": s.piece_id})
			else:
				_log("The charged shot fizzles: the Machine is gone.")
		else:
			keep.append(s)
	delayed = keep
	_check_win()
	if phase != Phase.PLAY:
		return
	current = 1 - current
	_start_turn()


func _start_turn() -> void:
	turn_number += 1
	actions_left = 1
	discards_this_turn = 0
	for c in board:
		if board[c].owner == current:
			board[c].erase("def_override")
		if board[c].get("shield_by", -1) == current:
			board[c].erase("shield_by")
	_log("--- Turn %d: Player %d ---" % [turn_number, current + 1])
	discard_bonus = 0


func _check_win() -> void:
	if phase != Phase.PLAY:
		return
	for p in 2:
		var has_unit := false
		for c in board:
			var piece: Dictionary = board[c]
			if piece.owner == p and not piece.get("token", false) and _is_unit(piece):
				has_unit = true
				break
		if not has_unit:
			_log("P%d has no units left on the board." % (p + 1))
			_finish(1 - p)
			return


func _finish(win: int) -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	winner = win
	actions_left = 0
	pending.clear()
	_log("Player %d wins!" % (win + 1))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _log(s: String) -> void:
	if not quiet:
		log_lines.append(s)


## Records an event for the animations. AI trial copies (quiet) skip it.
func _fx(e: Dictionary) -> void:
	if not quiet:
		fx.append(e)


# ================================================================ commands and online play
#
# Every player input is a command Dictionary ({"t": "move", "from": .., "to": ..} and so on),
# applied with submit(). Pass-and-play, the AI and online play all use it.
#
# Online, each player's computer runs its own copy of this game. A copy knows its own
# player's hand, deck and archive; the opponent's show as CardDB.HIDDEN ("?").
# Only one copy is "in control" at a time (controller()): the player whose turn it is, or
# whose choice is pending. That copy applies the command, runs the rules until the other
# player has to choose something, and sends snapshot() to the other copy, which calls
# apply_snapshot() and then resume(). If resume() returns true, it sends its own snapshot back.

const _SYNCED := ["phase", "current", "actions_left", "discards_this_turn", "discard_bonus", "winner",
	"turn_number", "first_player", "setup_placed", "setup_finished", "setup_pass", "mulligans", "discards", "board", "pending", "delayed",
	"unit_died_turn", "building_deaths", "log_lines", "fx", "_next_piece_id", "revision"]
const _PRIVATE := ["decks", "hands", "archives"]


## Starts an online game on this computer. Only my_deck is known; the opponent's deck is
## opp_deck_size hidden cards. Both computers must use the same `first`.
func new_online_game(seat: int, my_deck: Array, opp_deck_size: int, first: int, rng_seed: int = 0) -> void:
	var hidden := []
	hidden.resize(opp_deck_size)
	hidden.fill(CardDB.HIDDEN)
	if seat == 0:
		new_game(my_deck, hidden, rng_seed, first)
	else:
		new_game(hidden, my_deck, rng_seed, first)
	local_player = seat


## The player who must act now (their turn, or their pending choice). -1 when the game is over.
func controller() -> int:
	if phase == Phase.OVER:
		return -1
	if not pending.is_empty():
		return pending[0].player
	return current


## Applies one player command. Returns false if it is not allowed right now.
func submit(cmd: Dictionary) -> bool:
	if local_player >= 0 and controller() != local_player:
		return false
	var ok := _apply_command(cmd)
	if ok:
		revision += 1
	return ok


func _apply_command(cmd: Dictionary) -> bool:
	match cmd.get("t", ""):
		"cell": return answer_cell(cmd.c)
		"opt": return answer_option(cmd.i)
		"finish": return finish()
		"skip": return skip()
		"cancel": return cancel()
		"place": return setup_place(cmd.i, cmd.c)
		"setup_done": return setup_done()
		"mulligan": return mulligan()
		"move": return do_move(cmd.from, cmd.to)
		"attack": return do_attack(cmd.from, cmd.to)
		"ability": return do_ability(cmd.c, cmd.id)
		"play": return do_play(cmd.i, cmd.c, cmd.get("arch", false))
		"activate": return do_activate()
		"draw": return do_draw()
		"recycle": return do_recycle()
		"discard": return do_discard_for_action(cmd.i)
		"end":
			if phase != Phase.PLAY or not pending.is_empty():
				return false
			end_turn()
			return true
	return false


## The whole game for the other computer, with this player's private cards hidden.
func snapshot() -> Dictionary:
	var s := {}
	for f in _SYNCED + _PRIVATE:
		s[f] = get(f).duplicate(true) if get(f) is Array or get(f) is Dictionary else get(f)
	if local_player >= 0:
		for f in _PRIVATE:
			s[f][local_player] = _masked(s[f][local_player].size())
	return s


## Takes the other computer's snapshot. Our own private cards are kept: the sender only
## saw them as hidden, though it may have added known cards (Banish returns a card to hand).
## Returns false (and changes nothing) for a snapshot older than what this copy has.
func apply_snapshot(s: Dictionary) -> bool:
	if not s.has_all(_SYNCED + _PRIVATE) or int(s.revision) < revision:
		return false
	for f in _SYNCED:
		var v = s[f]
		if f == "setup_placed":
			setup_placed.assign(v)
		elif f == "setup_finished":
			setup_finished.assign(v)
		elif f == "mulligans":
			mulligans.assign(v)
		elif f == "log_lines":
			log_lines.assign(v)
		else:
			set(f, v.duplicate(true) if v is Array or v is Dictionary else v)
	for f in _PRIVATE:
		var mine: Array = get(f)
		var merged: Array = s[f].duplicate(true)
		if local_player >= 0:
			var own: Array = merged[local_player]
			for i in own.size():
				if own[i] == CardDB.HIDDEN and i < mine[local_player].size():
					own[i] = mine[local_player][i]
		set(f, merged)
	return true


## Runs any rule steps that were waiting for this copy (after apply_snapshot).
## Returns true if something changed, so a snapshot should be sent back.
func resume() -> bool:
	var before := _pump_work
	_pump()
	if _pump_work == before:
		return false
	revision += 1
	return true


## Online: true when this copy cannot see `player`'s deck (draws and archives for them are
## handed to their copy as a pending step).
func _hidden_from_me(player: int) -> bool:
	return local_player >= 0 and player != local_player


static func _masked(n: int) -> Array:
	var out := []
	out.resize(n)
	out.fill(CardDB.HIDDEN)
	return out
