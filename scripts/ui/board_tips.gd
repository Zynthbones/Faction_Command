class_name BoardTips
extends Node
## Tooltips for the board itself. Rest the pointer on a piece, a highlighted square or a resource
## space (or touch and hold it) to see what it means: offense and defense, moves and attacks,
## and what an attack there would do.

const HOVER_TIME := 0.55
const HOLD_TIME := 0.45

var board: Board3D
var main: Control
var _cell := Vector2i(-1, -1)
var _still := 0.0
var _shown := false
var _last_mouse := Vector2.ZERO
var _holding := false


func _init(p_main: Control, p_board: Board3D) -> void:
	main = p_main
	board = p_board


func _ready() -> void:
	board.gui_input.connect(_on_board_input)
	board.mouse_exited.connect(func(): _reset())


func _on_board_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_holding = e.pressed
		_still = 0.0
		if not e.pressed and OS.has_feature("mobile"):
			_shown = false


func _process(d: float) -> void:
	if board == null or not board.is_visible_in_tree():
		return
	var mouse := board.get_local_mouse_position()
	var c := board.cell_at(mouse) if Rect2(Vector2.ZERO, board.size).has_point(mouse) else Vector2i(-1, -1)
	if c != _cell or mouse.distance_to(_last_mouse) > 6.0:
		if c != _cell and _shown:
			Tips.hide_tip()
			_shown = false
		_cell = c
		_still = 0.0
		_last_mouse = mouse
		return
	_still += d
	var wait := HOLD_TIME if (OS.has_feature("mobile") or _holding) else HOVER_TIME
	if OS.has_feature("mobile") and not _holding:
		return
	if not _shown and _still >= wait and GameState.in_bounds(_cell):
		var text := text_for(_cell)
		if text != "":
			Tips.show_text(board, text, board.get_global_rect().position + mouse)
			_shown = true


func _reset() -> void:
	_cell = Vector2i(-1, -1)
	_still = 0.0
	if _shown:
		Tips.hide_tip()
		_shown = false


## What to say about this square right now.
func text_for(c: Vector2i) -> String:
	var g: GameState = board.game
	var lines: Array[String] = []
	var src := board.selected
	var mark := ""
	if board.attacks.has(c) and board.moves.has(c):
		mark = "Six-point star: this unit can move here or attack here."
	elif board.attacks.has(c):
		mark = "Triangle: attack here."
	elif board.moves.has(c):
		mark = "Hexagon: move here."
	elif board.places.has(c):
		mark = "Grey hexagon: you can place the selected card here."
	elif board.choices.has(c):
		mark = "Glowing: a choice for the current effect. Tap it, then tap again to confirm."
	if mark != "":
		if board.armed == c:
			mark += " Tap again (or right click) to confirm."
		lines.append(mark)
	var p := g.piece_at(c)
	if board.attacks.has(c) and GameState.in_bounds(src) and not g.piece_at(src).is_empty():
		lines.append(_attack_outcome(src, c))
	if not p.is_empty():
		lines.append(_piece_text(c, p))
	elif GameState.RESOURCE_SPACES.has(c):
		lines.append(HelpText.tip("resource space"))
	if lines.is_empty():
		return ""
	return "\n\n".join(lines)


func _piece_text(c: Vector2i, p: Dictionary) -> String:
	var g: GameState = board.game
	var card := g.card_of(p)
	var who := "Your" if p.owner == board.acting else ("White's" if p.owner == 0 else "Black's")
	var s := "[b]%s %s[/b]" % [who, card.name]
	if card.type == "building":
		s += " (building)\nNo base and no defense: any attack destroys it unless its text says otherwise."
	else:
		var d := g.effective_def(c)
		s += "\nOffense %d: %s.\nDefense %d: its base has %d sides (defense + 2)%s." % [card.off, _dots_word(card.off), d, card.def + 2,
			"" if d == card.def else "; the base shows its printed %d" % card.def]
		if p.get("wounded", false):
			s += "\nWounded: any attack kills it."
		if card.type == "unit" and not GameState.in_bounds(board.selected):
			s += "\nIts move pattern is projected on the board: hexagons move, triangles attack, stars both. Lines are slides."
	if p.get("token", false):
		s += "\nDotted border: a created piece. It does not count for winning."
	if GameState.RESOURCE_SPACES.has(c):
		s += "\nStands on a resource space."
	return s


func _dots_word(off: int) -> String:
	match off:
		0: return "its shading is tiny points"
		1: return "its shading dots are plain dots"
		2: return "its shading dots are short lines"
		3: return "its shading dots are triangles"
		_: return "its shading dots are %d-point stars" % off


func _attack_outcome(src: Vector2i, target: Vector2i) -> String:
	var g: GameState = board.game
	var a := g.piece_at(src)
	var t := g.piece_at(target)
	if t.is_empty():
		return "Shells this empty square: every unit next to it (not diagonally) is hit at 3."
	var off: int = g.card_of(a).off + g._ammo_bonus(src, a.owner)
	if g.card_of(t).type == "building":
		return "Buildings have no defense, so this attack usually destroys it."
	if t.get("wounded", false):
		return "It is already wounded, so this attack kills it."
	var d := g.effective_def(target)
	if off > d:
		return "Offense %d is higher than defense %d: this attack kills it." % [off, d]
	return "Offense %d is not higher than defense %d: this attack only wounds it." % [off, d]
