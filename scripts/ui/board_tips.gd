class_name BoardTips
extends Node
## Tooltips for the board itself. Rest the pointer on (or touch and hold) an empty highlighted
## square or resource space to see what it means. Pieces have no tips: select one to see its card.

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
	if not g.piece_at(c).is_empty():
		return ""   # no tips on pieces (Eric, 2026-12-20): select one to see its card instead
	if board.attacks.has(c):
		lines.append("Shells this empty square: every unit next to it (not diagonally) is hit at 3.")
	elif GameState.RESOURCE_SPACES.has(c):
		lines.append(HelpText.tip("resource space"))
	if lines.is_empty():
		return ""
	return "\n\n".join(lines)
