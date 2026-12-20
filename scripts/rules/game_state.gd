class_name GameState
extends RefCounted
## The whole game, as pure data and rules. No nodes, no drawing.
## The UI (and later online play and a computer opponent) only call the public
## methods below and read the public fields.

const SIZE := 7
const RESOURCE_SPACES := [Vector2i(1, 1), Vector2i(1, 5), Vector2i(5, 1), Vector2i(5, 5)] # B2, B6, F2, F6
const STARTING_HAND := 5
const SETUP_PIECES := 3
const MAX_DISCARDS_PER_TURN := 2

enum Phase { SETUP, PLAY, OVER }

var phase: Phase = Phase.SETUP
var current: int = 0                # 0 = player 1 (bottom), 1 = player 2 (top)
var actions_left: int = 0
var discards_this_turn: int = 0
var winner: int = -1
var turn_number: int = 0
var setup_placed: Array[int] = [0, 0]

var decks: Array = [[], []]         # card ids; draw from the back
var hands: Array = [[], []]
var discards: Array = [[], []]
var board: Dictionary = {}          # Vector2i -> piece Dictionary
var log_lines: Array[String] = []

var _next_piece_id := 1
var _rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- setup

func new_game(deck_p1: Array, deck_p2: Array, rng_seed: int = 0) -> void:
	_rng.seed = rng_seed if rng_seed != 0 else randi()
	decks = [deck_p1.duplicate(), deck_p2.duplicate()]
	for d in decks:
		_shuffle(d)
	hands = [[], []]
	discards = [[], []]
	board = {}
	log_lines = []
	winner = -1
	turn_number = 0
	setup_placed = [0, 0]
	phase = Phase.SETUP
	current = 0
	for p in 2:
		for i in STARTING_HAND:
			hands[p].append(decks[p].pop_back())
	_log("Game start. Player 1 places up to %d starting cards." % SETUP_PIECES)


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
	var rows := [0, 1] if player == 0 else [SIZE - 1, SIZE - 2]
	var out := []
	for y in rows:
		for x in SIZE:
			var c := Vector2i(x, y)
			if not board.has(c):
				out.append(c)
	return out


func setup_place(hand_index: int, cell: Vector2i) -> bool:
	if phase != Phase.SETUP or setup_placed[current] >= SETUP_PIECES:
		return false
	if hand_index < 0 or hand_index >= hands[current].size():
		return false
	if not setup_cells(current).has(cell):
		return false
	var id: String = hands[current][hand_index]
	if CardDB.get_card(id).type == "action":
		return false
	hands[current].remove_at(hand_index)
	_place(id, current, cell)
	setup_placed[current] += 1
	_log("P%d places %s on %s." % [current + 1, CardDB.get_card(id).name, cell_name(cell)])
	return true


func setup_done() -> bool:
	if phase != Phase.SETUP or setup_placed[current] == 0:
		return false
	if current == 0:
		current = 1
		_log("Player 2 places up to %d starting cards." % SETUP_PIECES)
	else:
		phase = Phase.PLAY
		current = 0
		_start_turn()
	return true


# ---------------------------------------------------------------- queries

static func cell_name(c: Vector2i) -> String:
	return "%s%d" % [char(65 + c.x), c.y + 1]


static func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE and c.y < SIZE


func piece_at(c: Vector2i) -> Dictionary:
	return board.get(c, {})


func card_of(piece: Dictionary) -> Dictionary:
	return CardDB.get_card(piece.card)


## Squares this piece can move to.
func legal_moves(from: Vector2i) -> Array:
	return _targets(from)[0]


## Squares with enemy pieces this piece can attack.
func legal_attacks(from: Vector2i) -> Array:
	return _targets(from)[1]


func _targets(from: Vector2i) -> Array:
	var moves := []
	var attacks := []
	var piece := piece_at(from)
	if piece.is_empty():
		return [moves, attacks]
	var card := card_of(piece)
	var flip := 1 if piece.owner == 0 else -1
	for e in card.pattern:
		var use: String = e[0]
		var dir := Vector2i(e[2], e[3] * flip)
		var can_move: bool = use != "a"
		var can_attack: bool = use != "m" and card.off > 0
		if e[1] == "j":
			var c := from + dir
			if not in_bounds(c):
				continue
			var other := piece_at(c)
			if other.is_empty():
				if can_move and not moves.has(c):
					moves.append(c)
			elif other.owner != piece.owner and can_attack and not attacks.has(c):
				attacks.append(c)
		else:
			var c := from + dir
			while in_bounds(c):
				var other := piece_at(c)
				if other.is_empty():
					if can_move and not moves.has(c):
						moves.append(c)
				else:
					if other.owner != piece.owner and can_attack and not attacks.has(c):
						attacks.append(c)
					break
				c += dir
	return [moves, attacks]


## Empty squares where the current player may put a unit or building now.
func playable_cells(player: int) -> Array:
	var out := []
	for r in RESOURCE_SPACES:
		var p := piece_at(r)
		if p.is_empty() or p.owner != player or card_of(p).type != "unit":
			continue
		for d in CardDB.KING:
			var c: Vector2i = r + Vector2i(d[0], d[1])
			if in_bounds(c) and not board.has(c) and not out.has(c):
				out.append(c)
	return out


func can_act() -> bool:
	return phase == Phase.PLAY and actions_left > 0


# ---------------------------------------------------------------- actions

func do_move(from: Vector2i, to: Vector2i) -> bool:
	if not _own_piece_ready(from) or not legal_moves(from).has(to):
		return false
	var piece: Dictionary = board[from]
	board.erase(from)
	board[to] = piece
	_log("P%d moves %s %s -> %s." % [current + 1, card_of(piece).name, cell_name(from), cell_name(to)])
	_spend_action()
	return true


func do_attack(from: Vector2i, target: Vector2i) -> bool:
	if not _own_piece_ready(from) or not legal_attacks(from).has(target):
		return false
	var attacker: Dictionary = board[from]
	var killed := _resolve_attack(card_of(attacker).off, target, card_of(attacker).name)
	board.erase(from)
	if killed:
		board[target] = attacker
	else:
		board[_closest_empty_toward(from, target)] = attacker
	_spend_action()
	return true


func do_draw() -> bool:
	if not can_act():
		return false
	_log("P%d draws a card as an action." % (current + 1))
	if not _draw(current):
		return true
	_spend_action()
	return true


func do_play(hand_index: int, cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if not can_act() or hand_index < 0 or hand_index >= hands[current].size():
		return false
	var id: String = hands[current][hand_index]
	var card := CardDB.get_card(id)
	if card.type == "action":
		hands[current].remove_at(hand_index)
		discards[current].append(id)
		_log("P%d plays %s. (Action effects are not built yet.)" % [current + 1, card.name])
	else:
		if not playable_cells(current).has(cell):
			return false
		hands[current].remove_at(hand_index)
		_place(id, current, cell)
		_log("P%d plays %s on %s." % [current + 1, card.name, cell_name(cell)])
	_spend_action()
	return true


## Discard a card from hand to gain an extra action (up to 2 per turn).
func do_discard_for_action(hand_index: int) -> bool:
	if phase != Phase.PLAY or discards_this_turn >= MAX_DISCARDS_PER_TURN:
		return false
	if hand_index < 0 or hand_index >= hands[current].size():
		return false
	var id: String = hands[current][hand_index]
	hands[current].remove_at(hand_index)
	discards[current].append(id)
	discards_this_turn += 1
	actions_left += 1
	_log("P%d discards %s for an extra action." % [current + 1, CardDB.get_card(id).name])
	return true


## Give up any remaining actions.
func end_turn() -> void:
	if phase != Phase.PLAY:
		return
	actions_left = 0
	_next_turn()


# ---------------------------------------------------------------- internals

func _own_piece_ready(from: Vector2i) -> bool:
	if not can_act():
		return false
	var p := piece_at(from)
	return not p.is_empty() and p.owner == current and card_of(p).type == "unit"


## Returns true if the target died.
func _resolve_attack(offense: int, target: Vector2i, source: String) -> bool:
	var t: Dictionary = board[target]
	var tc := card_of(t)
	if t.wounded or offense > tc.def:
		board.erase(target)
		if t.card != "bug":
			discards[t.owner].append(t.card)
		_log("%s attacks %s at %s (%d off vs %d def): killed." % [source, tc.name, cell_name(target), offense, tc.def])
		return true
	t.wounded = true
	_log("%s attacks %s at %s (%d off vs %d def): wounded." % [source, tc.name, cell_name(target), offense, tc.def])
	return false


## After an attack that does not kill, the attacker ends as close to the target as it can.
func _closest_empty_toward(from: Vector2i, target: Vector2i) -> Vector2i:
	var best := from
	var best_d := _dist(from, target)
	var best_back := 0
	for y in SIZE:
		for x in SIZE:
			var c := Vector2i(x, y)
			if board.has(c) and c != from:
				continue
			var d := _dist(c, target)
			var back := _dist(c, from)
			if d < best_d or (d == best_d and back < best_back):
				best = c
				best_d = d
				best_back = back
	return best


static func _dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _place(id: String, owner: int, cell: Vector2i) -> void:
	board[cell] = {"id": _next_piece_id, "card": id, "owner": owner, "wounded": false}
	_next_piece_id += 1


## Returns false if the player could not draw and lost.
func _draw(player: int) -> bool:
	if decks[player].is_empty():
		_log("P%d has no cards left to draw." % (player + 1))
		_finish(1 - player)
		return false
	hands[player].append(decks[player].pop_back())
	return true


func _spend_action() -> void:
	actions_left -= 1
	_check_win()
	if phase == Phase.PLAY and actions_left <= 0:
		_next_turn()


func _next_turn() -> void:
	current = 1 - current
	_start_turn()


func _start_turn() -> void:
	turn_number += 1
	actions_left = 1
	discards_this_turn = 0
	_log("--- Turn %d: Player %d ---" % [turn_number, current + 1])
	_draw(current)


func _check_win() -> void:
	if phase != Phase.PLAY:
		return
	for p in 2:
		var has_unit := false
		for c in board:
			var piece: Dictionary = board[c]
			if piece.owner == p and piece.card != "bug" and card_of(piece).type == "unit":
				has_unit = true
				break
		if not has_unit:
			_log("P%d has no units left on the board." % (p + 1))
			_finish(1 - p)
			return


func _finish(win: int) -> void:
	phase = Phase.OVER
	winner = win
	actions_left = 0
	_log("Player %d wins!" % (win + 1))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _log(s: String) -> void:
	log_lines.append(s)
