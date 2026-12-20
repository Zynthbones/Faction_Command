class_name Tutorial
extends Control
## Scripted first game. A fixed board, an opponent that passes while you learn, and a coach box
## that says what to tap next. Everything outside the highlighted spots is blocked until the step
## is done. After the last step the normal AI takes over.
## Presentation only: it reads GameState and lets main.gd send the player's actions as usual.

const MERC_START := Vector2i(3, 1)    # D2
const MERC_STEP := Vector2i(3, 2)     # D3
const TARGET := Vector2i(6, 5)        # G6, enemy Templar
const BULWARK := Vector2i(1, 1)       # B2, a resource space
const P1_DECK := ["imperator", "hero", "warrior", "bulwark", "demon", "templar", "mercenary", "smite", "heal", "shield"]

var main: Control
var coach: Coach
var scripted := true
var step := -1
var _steps: Array = []
var _mark := 0                        # turn number when the current step began


func _init(p_main: Control) -> void:
	main = p_main


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	coach = Coach.new()
	coach.accent = Session.accent(0)
	add_child(coach)
	coach.next_pressed.connect(_on_next)
	coach.quit_pressed.connect(func():
		Session.tutorial = false
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	main.refreshed.connect(_on_refreshed)
	_steps = _build_steps()


## Sets up the board and starts at step 0. Called by main.gd instead of a normal new game.
func start() -> void:
	var g: GameState = main.game
	var deck := []
	for i in 3:
		deck.append_array(P1_DECK)
	deck.append_array(["library", "smite", "templar", "mercenary", "bulwark"])   # drawn first, starting hand
	var deck2: Array = DeckStore.default_decks()[0].cards.duplicate()
	g.new_game(deck, deck2, 11, 0)
	g.hands[0] = ["bulwark", "mercenary", "templar", "smite", "library"]
	g.hands[1] = ["templar", "bulwark", "hero", "smite", "heal"]
	# Players alternate placing: white, black, white, black, then both done.
	g.setup_place(0, BULWARK)
	g.setup_place(0, TARGET)
	g.setup_place(0, MERC_START)
	g.setup_place(0, Vector2i(1, 6))
	g.setup_done()
	g.setup_done()
	main.ai = [false, true]
	main.paused = true
	main.intro = false
	main.coin.visible = false
	scripted = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	step = -1
	_go(0)


# ---------------------------------------------------------------- steps

## Each step: text, whether it has a Next button, what may be tapped, and when it is done.
func _build_steps() -> Array:
	var g: GameState = main.game
	return [
		{"text": "Welcome to Faction Command. You are white, at the bottom. You win when the other player has no units left on the board.\n\nWhile you learn, black will not fight back.", "next": true},
		{"text": "Tap your [b]Mercenary[/b], the dagger shape in the glowing square.",
			"cells": [MERC_START], "done": func(): return main.selected_cell == MERC_START},
		{"text": "The sword shows its offense (3) and the shield its defense (2).\n\nYou can read them on the piece too: its shading dots are little triangles (offense 3), and its base has 4 sides (defense 2, since a base has defense + 2 sides). The card on the left shows every move it has.", "next": true},
		{"text": "Each turn you get [b]1 action[/b]. Hexagons are moves. Tap the glowing hexagon in front of the Mercenary, then tap it again to confirm.",
			"cells": [MERC_STEP], "done": func(): return g.piece_at(MERC_STEP).get("card", "") == "mercenary"},
		{"text": "That used your action, so your turn ended. Black passed.\n\nTriangles are attacks. The Mercenary attacks along its diagonals, as far as the first piece.", "next": true},
		{"text": "Tap the Mercenary, then tap the triangle on the black Templar (tap it twice to confirm).",
			"cells": [MERC_STEP, TARGET], "done": func(): return g.piece_at(TARGET).get("wounded", false)},
		{"text": "An attack kills only when the offense is [b]higher[/b] than the target's defense. 3 against 3 only wounds it, and the Mercenary moved as close as it could.\n\nA wounded unit dies to any attack.", "next": true},
		{"text": "You can discard up to 2 cards a turn for 1 extra action each. Tap [b]Smite[/b] in your hand, then [b]Discard selected[/b].",
			"hand": "smite", "buttons": ["btn_discard"], "done": func(): return g.discards_this_turn >= 1},
		{"text": "You have 2 actions now. Finish the wounded Templar: tap the Mercenary, then the triangle.",
			"cells": [Vector2i(5, 4), TARGET], "done": func(): return g.piece_at(TARGET).get("owner", 0) != 1},
		{"text": "Your Bulwark stands on a [b]resource space[/b] (a raised square), so drawing gives you 2 cards. Tap [b]Draw 2[/b].",
			"buttons": ["btn_draw"], "done": func(): return g.turn_number > _mark},
		{"text": "To play a unit or building you need a unit on a resource space. Tap [b]Templar[/b] in your hand, then a grey hexagon next to your Bulwark.",
			"hand": "templar", "places": true, "done": func(): return not g.pending.is_empty() or g.turn_number > _mark},
		{"text": "After playing a unit you discard a card. Pick one.",
			"buttons": ["prompt_panel"], "done": func(): return g.pending.is_empty()},
		{"text": "Some cards have an [b]Ability[/b] (1 action each) or an [b]Active[/b] (all of yours fire at once with Activate). Select a piece and its ability buttons appear on the right.", "next": true},
		{"text": "That's the basics. Touch and hold anything to see what it does, tap underlined words, and open [b]Rules[/b] any time.\n\nBlack fights back from now on. Win by removing all its units.", "next": true, "next_text": "Play on"},
	]


func _go(i: int) -> void:
	step = i
	_mark = main.game.turn_number
	if step >= _steps.size():
		_finish()
		return
	_show_step()


func _show_step() -> void:
	var s: Dictionary = _steps[step]
	coach.say("Tutorial  %d of %d" % [step + 1, _steps.size()], s.text, s.get("next", false), _coach_pos(), s.get("next_text", "Next"))
	coach.visible = true
	_highlight()


func _on_next() -> void:
	if step >= 0 and step < _steps.size() and _steps[step].get("next", false):
		_go(step + 1)


func _finish() -> void:
	scripted = false
	coach.visible = false
	coach.frames = []
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.paused = false
	Session.tutorial = false
	main._refresh()


func _on_refreshed() -> void:
	if not scripted or step < 0:
		return
	var g: GameState = main.game
	# Black passes while you learn.
	if g.phase == GameState.Phase.PLAY and g.current == 1 and g.pending.is_empty():
		_pass_black.call_deferred()
		return
	var s: Dictionary = _steps[step]
	if s.has("done") and s.done.call():
		_go.call_deferred(step + 1)
		return
	_highlight()


func _pass_black() -> void:
	var g: GameState = main.game
	if g.current == 1 and g.pending.is_empty() and g.phase == GameState.Phase.PLAY:
		g.end_turn()
		main._refresh()


func _highlight() -> void:
	if step < 0 or step >= _steps.size():
		return
	var s: Dictionary = _steps[step]
	var cells: Array = s.get("cells", []).duplicate()
	if s.get("places", false) and main.selected_hand >= 0:
		cells.append_array(main.game.playable_cells(0))
	main.board.choices = cells.duplicate()
	main.board.refresh()
	coach.frames = _holes()


## Screen rects the player may tap in this step.
func _holes() -> Array:
	var out := []
	if step < 0 or step >= _steps.size():
		return out
	var s: Dictionary = _steps[step]
	for c in s.get("cells", []):
		out.append(_cell_rect(c))
	if s.get("places", false) and main.selected_hand >= 0:
		for c in main.game.playable_cells(0):
			out.append(_cell_rect(c))
	if s.has("hand"):
		var b := _hand_button(s.hand)
		if b != null:
			out.append(b.get_global_rect())
	for n in s.get("buttons", []):
		var ctl: Control = main.get(n)
		if ctl != null and ctl.is_visible_in_tree():
			out.append(ctl.get_global_rect())
	return out


func _hand_button(id: String) -> Control:
	var idx: int = main.game.hands[0].find(id)
	if idx < 0 or idx >= main.hand_box.get_child_count():
		return null
	return main.hand_box.get_child(idx)


func _cell_rect(c: Vector2i) -> Rect2:
	var b: Board3D = main.board
	var cam: Camera3D = b._cam
	var center := cam.unproject_position(Board3D.cell_pos(c) + Vector3(0, b.top_y(c), 0))
	var edge := cam.unproject_position(Board3D.cell_pos(c) + Vector3(0.5, b.top_y(c), 0))
	var half := maxf(30.0, absf(edge.x - center.x))
	var scale := b.get_global_rect().size / Vector2(b._vp.size)
	var p := b.get_global_rect().position + center * scale
	return Rect2(p - Vector2(half, half) * scale.x, Vector2(half, half) * 2.0 * scale.x)


## Top of the board unless something to tap is up there; then the bottom.
func _coach_pos() -> Vector2:
	var vp := get_viewport_rect().size
	var x := clampf(vp.x / 2.0 - 400.0, 8.0, vp.x - 808.0)
	var h := coach.panel_height()
	var top := Rect2(x, 0, 800, h + 24)
	for r in _holes():
		if top.intersects(r):
			return Vector2(x, vp.y - h - 12.0)
	return Vector2(x, 12.0)


# ---------------------------------------------------------------- input blocking

func _has_point(p: Vector2) -> bool:
	if not scripted:
		return false
	var gp := p + get_global_rect().position
	for r in _holes():
		if r.has_point(gp):
			return false
	return true


func _process(_d: float) -> void:
	if scripted and step >= 0:
		coach.frames = _holes()


func _gui_input(e: InputEvent) -> void:
	# Taps outside the highlighted spots are swallowed.
	if e is InputEventMouseButton:
		accept_event()
