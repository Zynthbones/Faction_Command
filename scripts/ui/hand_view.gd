class_name HandView
extends Control
## The player's hand as a group of octagon cards centred under the board (see CardFace),
## plus face-down card backs above the board showing how many cards the opponent holds.
## Children are CardFace nodes in hand order, then archive cards.

signal card_pressed(index: int, archive: bool)

const SPACING := 128.0     # card centres when there is room; cards overlap when there is not

var board: Control         # the hand centres under this
var opp_backs: OppHand
var hide_new := 0          # newest hand cards hidden while their draw animation flies in


func _init() -> void:
	custom_minimum_size = Vector2(0, 190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Rebuilds the cards. hand and archive are card id lists; who picks icon and stat colours.
func show_cards(hand: Array, archive: Array, sel_hand: int, sel_archive: int, who: int, icons: PieceIcons, tip_of: Callable) -> void:
	var hovered := ""
	for ch in get_children():
		if ch is CardFace and ch.hover_t > 0.5:
			hovered = "%s:%d:%s" % [ch.card_id, ch.index, ch.archive]
		ch.queue_free()
		remove_child(ch)
	var all := []
	for i in hand.size():
		all.append([hand[i], i, false, i == sel_hand])
	for i in archive.size():
		all.append([archive[i], i, true, i == sel_archive])
	for e in all:
		var f := CardFace.new()
		f.card_id = e[0]
		f.index = e[1]
		f.archive = e[2]
		f.selected = e[3]
		f.player = who
		f.icon = icons.icon(e[0], who)
		f.pressed.connect(func(): card_pressed.emit(f.index, f.archive))
		add_child(f)
		if "%s:%d:%s" % [f.card_id, f.index, f.archive] == hovered:
			f.pop_now()      # keep a card popped out across refreshes
		if tip_of.is_valid():
			Tips.attach(f, tip_of.call(CardDB.get_card(e[0])))
	_layout()


func _process(_delta: float) -> void:
	_layout()


func hand_size() -> int:
	return get_children().filter(func(c): return c is CardFace and not c.archive and not c.is_queued_for_deletion()).size()


## Screen centre of hand card i at rest, or fallback if there is no such card.
func slot_point(i: int, fallback: Vector2) -> Vector2:
	_layout()
	for c in get_children():
		if c is CardFace and not c.archive and c.index == i and not c.is_queued_for_deletion():
			return c.get_global_rect().get_center()
	return fallback


func _layout() -> void:
	var cards := get_children().filter(func(c): return c is CardFace)
	var n := cards.size()
	if n == 0:
		return
	var centre := size.x / 2.0
	if board:
		centre = board.get_global_rect().get_center().x - get_global_rect().position.x
	var room := size.x - CardFace.REST * 2.0
	var step := SPACING if n < 2 else minf(SPACING, room / float(n - 1))
	var in_hand := cards.filter(func(c): return not c.archive).size()
	for i in n:
		var f: CardFace = cards[i]
		f.modulate.a = 0.0 if (not f.archive and f.index >= in_hand - hide_new) else 1.0
		var x := centre + (i - (n - 1) / 2.0) * step - CardFace.REST / 2.0
		f.position = Vector2(x, size.y - CardFace.REST - 10.0)
		f.size = Vector2(CardFace.REST, CardFace.REST)
		f.pull_x = centre - (x + CardFace.REST / 2.0)


## Face-down backs for the opponent's hand, laid over the top edge of the board.
class OppHand:
	extends Control
	var count := 0
	var in_flight := 0       # cards still flying in from a draw
	var player := 1
	const R := 28.0

	var _shadow: ShadowEdge

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		_shadow = ShadowEdge.new()
		_shadow.player = player
		_shadow.shape_fn = _shapes
		add_child(_shadow)

	func _shapes() -> Array:
		var out := []
		var n := count - in_flight
		if n <= 0:
			return out
		var step := minf(R * 1.5, (size.x - R * 2.0) / maxf(1.0, n - 1))
		for i in n:
			var c := Vector2(size.x / 2.0 + (i - (n - 1) / 2.0) * step, size.y / 2.0)
			out.append(CardFace.octagon(c, R * 2.0, R * 2.0))
		return out

	func _draw() -> void:
		if _shadow != null:
			_shadow.player = player
		var fill := Board3D._team(player)
		var edge := Board3D._team(1 - player)
		for pts: PackedVector2Array in _shapes():
			draw_colored_polygon(pts, fill)
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, edge, 2.0)
