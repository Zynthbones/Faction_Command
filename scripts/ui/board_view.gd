class_name BoardView
extends Control
## Draws the 7x7 board and its pieces, and reports taps on cells.

signal cell_tapped(cell: Vector2i)

const LIGHT := Color("e9dfc9")
const DARK := Color("b69e7a")
const P_COLORS := [Color("2f6fd6"), Color("d0453a")]
const MOVE_COLOR := Color(0.2, 0.45, 1.0, 0.45)
const ATTACK_COLOR := Color(1.0, 0.2, 0.15, 0.5)
const PLACE_COLOR := Color(0.2, 0.8, 0.3, 0.45)

var game: GameState
var selected := Vector2i(-1, -1)
var moves: Array = []
var attacks: Array = []
var places: Array = []
var choices: Array = []
var picked: Array = []          # squares already chosen for the current effect
var source := Vector2i(-1, -1)  # the piece whose effect is being resolved
const CHOICE_COLOR := Color(0.8, 0.35, 1.0, 0.55)

func cell_size() -> float:
	return minf(size.x, size.y) / GameState.SIZE

func origin() -> Vector2:
	var s := cell_size() * GameState.SIZE
	return (size - Vector2(s, s)) / 2.0

## Board row 0 is drawn at the bottom (player 1's side).
func cell_rect(c: Vector2i) -> Rect2:
	var cs := cell_size()
	return Rect2(origin() + Vector2(c.x * cs, (GameState.SIZE - 1 - c.y) * cs), Vector2(cs, cs))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position - origin()
		var cs := cell_size()
		var c := Vector2i(floori(p.x / cs), GameState.SIZE - 1 - floori(p.y / cs))
		if GameState.in_bounds(c):
			cell_tapped.emit(c)
			accept_event()

func _draw() -> void:
	if game == null:
		return
	var font := get_theme_default_font()
	var cs := cell_size()
	for y in GameState.SIZE:
		for x in GameState.SIZE:
			var c := Vector2i(x, y)
			var r := cell_rect(c)
			draw_rect(r, LIGHT if (x + y) % 2 == 1 else DARK)
			if GameState.RESOURCE_SPACES.has(c):
				draw_rect(r.grow(-4), Color("e0a800"), false, 5.0)
			draw_string(font, r.position + Vector2(4, 16), GameState.cell_name(c), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.45))
	for c in places:
		draw_rect(cell_rect(c), PLACE_COLOR)
	for c in moves:
		draw_rect(cell_rect(c), MOVE_COLOR)
	for c in attacks:
		draw_rect(cell_rect(c), ATTACK_COLOR)
	for c in choices:
		draw_rect(cell_rect(c), CHOICE_COLOR)
		draw_rect(cell_rect(c).grow(-3), Color("d68cff"), false, 4.0)
	for c in game.board:
		_draw_piece(c, game.board[c], font, cs)
	if GameState.in_bounds(source):
		draw_rect(cell_rect(source).grow(-2), Color("d68cff"), false, 6.0)
	for i in picked.size():
		var r := cell_rect(picked[i])
		draw_rect(r.grow(-2), Color("00e5ff"), false, 6.0)
		var dot := r.position + Vector2(r.size.x - cs * 0.16, cs * 0.16)
		draw_circle(dot, cs * 0.13, Color("00e5ff"))
		draw_string(font, dot + Vector2(-cs * 0.05, cs * 0.06), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(cs * 0.16), Color.BLACK)
	if GameState.in_bounds(selected):
		draw_rect(cell_rect(selected).grow(-2), Color("ffd400"), false, 6.0)

func _draw_piece(c: Vector2i, piece: Dictionary, font: Font, cs: float) -> void:
	var card := CardDB.get_card(piece.card)
	var r := cell_rect(c).grow(-cs * 0.1)
	var col: Color = P_COLORS[piece.owner]
	var token: bool = piece.get("token", false)
	var edge := Color(1, 1, 1, 0.9)
	if card.type == "building":
		draw_rect(r, col)
		if token:
			for i in 4:
				var a: Vector2 = r.position + [Vector2.ZERO, Vector2(r.size.x, 0), r.size, Vector2(0, r.size.y)][i]
				var b: Vector2 = r.position + [Vector2(r.size.x, 0), r.size, Vector2(0, r.size.y), Vector2.ZERO][i]
				draw_dashed_line(a, b, edge, 3.0, 10.0)
		else:
			draw_rect(r, edge, false, 3.0)
	else:
		var rad := r.size.x / 2.0
		draw_circle(r.get_center(), rad, col)
		if token:
			var n := 16
			for i in n:
				var a0 := TAU * i / n
				draw_arc(r.get_center(), rad - 2, a0, a0 + TAU / n * 0.55, 6, edge, 3.0)
		else:
			draw_arc(r.get_center(), rad - 2, 0, TAU, 48, edge, 3.0)
	if piece.wounded:
		draw_line(r.position, r.end, Color.BLACK, 6.0)
	var name_size := int(cs * 0.16)
	draw_string(font, Vector2(r.position.x, r.get_center().y), card.name.left(10), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, name_size, Color.WHITE)
	if card.type == "unit":
		draw_string(font, Vector2(r.position.x, r.get_center().y + name_size * 1.2), "%d/%d" % [card.off, card.def], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, name_size, Color.WHITE)
	var arrow := "^" if piece.owner == 0 else "v"
	draw_string(font, Vector2(r.position.x, r.position.y + name_size), arrow, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, name_size, Color(1, 1, 1, 0.8))
