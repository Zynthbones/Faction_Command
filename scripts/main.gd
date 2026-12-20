extends Control
## Pass-and-play screen. Presentation and input only: every rule lives in GameState.

var game := GameState.new()
var board: BoardView
var pattern_view: PatternView
var status_label: Label
var detail_label: RichTextLabel
var log_label: RichTextLabel
var hand_box: HBoxContainer
var btn_done: Button
var btn_draw: Button
var btn_discard: Button
var btn_play_action: Button
var btn_end: Button
var overlay: ColorRect
var overlay_label: Label
var overlay_button: Button

var selected_hand := -1
var selected_cell := Vector2i(-1, -1)
var _shown_player := -1


func _ready() -> void:
	var t := Theme.new()
	t.default_font_size = 26
	theme = t
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_new_game()


func _new_game() -> void:
	game.new_game(GameState.random_deck(randi()), GameState.random_deck(randi()))
	selected_hand = -1
	selected_cell = Vector2i(-1, -1)
	_shown_player = -1
	_refresh()


# ---------------------------------------------------------------- layout

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("23262e")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	# Left: selected card details.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	top.add_child(left)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 30)
	left.add_child(status_label)
	pattern_view = PatternView.new()
	pattern_view.custom_minimum_size = Vector2(260, 260)
	left.add_child(pattern_view)
	detail_label = RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_label.add_theme_font_size_override("normal_font_size", 22)
	detail_label.add_theme_font_size_override("bold_font_size", 26)
	left.add_child(detail_label)

	# Center: the board.
	board = BoardView.new()
	board.game = game
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.cell_tapped.connect(_on_cell_tapped)
	top.add_child(board)

	# Right: buttons and log.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(380, 0)
	right.add_theme_constant_override("separation", 10)
	top.add_child(right)
	btn_done = _button(right, "Done placing", _on_done)
	btn_draw = _button(right, "Draw a card (1 action)", _on_draw)
	btn_discard = _button(right, "Discard selected (+1 action)", _on_discard)
	btn_play_action = _button(right, "Play selected action", _on_play_action)
	btn_end = _button(right, "End turn", _on_end_turn)
	_button(right, "New game", _new_game)
	log_label = RichTextLabel.new()
	log_label.scroll_following = true
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("normal_font_size", 18)
	right.add_child(log_label)

	# Bottom: the hand.
	var hand_scroll := ScrollContainer.new()
	hand_scroll.custom_minimum_size = Vector2(0, 190)
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(hand_scroll)
	hand_box = HBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 10)
	hand_scroll.add_child(hand_box)

	# Pass-the-device and game-over overlay.
	overlay = ColorRect.new()
	overlay.color = Color(0.08, 0.09, 0.11, 0.97)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var ov := VBoxContainer.new()
	ov.set_anchors_preset(Control.PRESET_CENTER)
	ov.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ov.grow_vertical = Control.GROW_DIRECTION_BOTH
	ov.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(ov)
	overlay_label = Label.new()
	overlay_label.add_theme_font_size_override("font_size", 48)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(overlay_label)
	overlay_button = Button.new()
	overlay_button.custom_minimum_size = Vector2(420, 100)
	overlay_button.pressed.connect(_on_overlay_pressed)
	ov.add_child(overlay_button)


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 72)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- input

func _on_cell_tapped(c: Vector2i) -> void:
	if game.phase == GameState.Phase.SETUP:
		if selected_hand >= 0 and game.setup_place(selected_hand, c):
			_clear_selection()
		else:
			_show_piece(c)
		_refresh()
		return
	if game.phase != GameState.Phase.PLAY:
		return
	if GameState.in_bounds(selected_cell):
		if game.legal_attacks(selected_cell).has(c):
			game.do_attack(selected_cell, c)
			_clear_selection()
			_refresh()
			return
		if game.legal_moves(selected_cell).has(c):
			game.do_move(selected_cell, c)
			_clear_selection()
			_refresh()
			return
	if selected_hand >= 0 and game.playable_cells(game.current).has(c):
		game.do_play(selected_hand, c)
		_clear_selection()
		_refresh()
		return
	var p := game.piece_at(c)
	_clear_selection()
	if not p.is_empty() and p.owner == game.current and game.card_of(p).type == "unit":
		selected_cell = c
	_show_piece(c)
	_refresh()


func _on_hand_pressed(i: int) -> void:
	selected_cell = Vector2i(-1, -1)
	selected_hand = -1 if selected_hand == i else i
	if selected_hand >= 0:
		_show_card(CardDB.get_card(game.hands[game.current][i]), false)
	_refresh()


func _on_done() -> void:
	if game.setup_done():
		_clear_selection()
	_refresh()


func _on_draw() -> void:
	game.do_draw()
	_clear_selection()
	_refresh()


func _on_end_turn() -> void:
	game.end_turn()
	_clear_selection()
	_refresh()


func _on_discard() -> void:
	if selected_hand >= 0 and game.do_discard_for_action(selected_hand):
		_clear_selection()
	_refresh()


func _on_play_action() -> void:
	if selected_hand >= 0 and game.do_play(selected_hand):
		_clear_selection()
	_refresh()


func _on_overlay_pressed() -> void:
	if game.phase == GameState.Phase.OVER:
		_new_game()
		return
	_shown_player = game.current
	_refresh()


func _clear_selection() -> void:
	selected_hand = -1
	selected_cell = Vector2i(-1, -1)


# ---------------------------------------------------------------- display

func _show_piece(c: Vector2i) -> void:
	var p := game.piece_at(c)
	if p.is_empty():
		return
	_show_card(game.card_of(p), p.wounded, p.owner)


func _show_card(card: Dictionary, wounded: bool, owner: int = -1) -> void:
	var s := "[b]%s[/b]  (%s)\n" % [card.name, card.title]
	if owner >= 0:
		s += "Player %d%s\n" % [owner + 1, "  (wounded)" if wounded else ""]
	if card.type == "unit":
		s += "Offense %d   Defense %d\n" % [card.off, card.def]
	else:
		s += card.type.capitalize() + "\n"
	s += "\n" + card.text
	if card.type != "action" and card.type != "unit":
		s += "\n\n[i]Effects are not built yet.[/i]"
	elif card.type == "unit" and card.id != "bug":
		s += "\n\n[i]Abilities are not built yet; movement works.[/i]"
	if card.notes != "":
		s += "\n\n[color=#e0a800]Note: %s[/color]" % card.notes
	detail_label.text = s
	pattern_view.pattern = card.pattern
	pattern_view.queue_redraw()


func _refresh() -> void:
	var cur := game.current
	# Overlay: hide the next player's hand until they tap.
	if game.phase == GameState.Phase.OVER:
		overlay.visible = true
		overlay_label.text = "Player %d wins!" % (game.winner + 1)
		overlay_button.text = "New game"
	elif _shown_player != cur:
		overlay.visible = true
		overlay_label.text = "Pass to Player %d" % (cur + 1)
		overlay_button.text = "Player %d: tap to start" % (cur + 1)
	else:
		overlay.visible = false

	var setup := game.phase == GameState.Phase.SETUP
	var playing := game.phase == GameState.Phase.PLAY
	if setup:
		status_label.text = "Player %d: place starting cards (%d of %d). Tap a card, then a highlighted square in your first two rows." % [cur + 1, game.setup_placed[cur], GameState.SETUP_PIECES]
	elif playing:
		status_label.text = "Player %d (%s)   Actions: %d   Deck: %d   Discard: %d" % [cur + 1, "blue" if cur == 0 else "red", game.actions_left, game.decks[cur].size(), game.discards[cur].size()]

	var sel_card: Dictionary = CardDB.get_card(game.hands[cur][selected_hand]) if selected_hand >= 0 and selected_hand < game.hands[cur].size() else {}
	btn_done.visible = setup
	btn_done.disabled = game.setup_placed[cur] == 0
	btn_draw.visible = playing
	btn_discard.visible = playing
	btn_discard.disabled = sel_card.is_empty() or game.discards_this_turn >= GameState.MAX_DISCARDS_PER_TURN
	btn_play_action.visible = playing
	btn_play_action.disabled = sel_card.is_empty() or sel_card.type != "action"
	btn_end.visible = playing

	# Hand
	for ch in hand_box.get_children():
		ch.queue_free()
	for i in game.hands[cur].size():
		var card := CardDB.get_card(game.hands[cur][i])
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 170)
		b.toggle_mode = true
		b.button_pressed = i == selected_hand
		var stats: String = "Off %d / Def %d" % [card.off, card.def] if card.type == "unit" else card.type
		b.text = "%s\n%s\n%s" % [card.name, card.title, stats]
		b.pressed.connect(_on_hand_pressed.bind(i))
		hand_box.add_child(b)

	# Board highlights
	board.selected = selected_cell
	board.moves = []
	board.attacks = []
	board.places = []
	if GameState.in_bounds(selected_cell) and playing:
		board.moves = game.legal_moves(selected_cell)
		board.attacks = game.legal_attacks(selected_cell)
	if not sel_card.is_empty():
		if setup and sel_card.type != "action":
			board.places = game.setup_cells(cur)
		elif playing and sel_card.type != "action":
			board.places = game.playable_cells(cur)
	board.queue_redraw()

	log_label.text = "\n".join(game.log_lines.slice(maxi(0, game.log_lines.size() - 40)))
