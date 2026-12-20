extends Control
## Game screen for pass-and-play, AI and online games. Presentation and input only: every
## rule lives in GameState, and every player input goes through _send().

signal refreshed   # after every _refresh (the tutorial listens)

var game := GameState.new()
var board: Board3D
var detail: CardDetail
var status_label: Label
var log_label: RichTextLabel
var hand_box: HandView
var icons: PieceIcons

var prompt_panel: PanelContainer
var prompt_title: Label
var prompt_label: Label
var prompt_options: HFlowContainer
var btn_finish: Button
var btn_skip: Button
var btn_cancel: Button

var btn_done: Button
var btn_mulligan: Button
var btn_draw: Button
var btn_recycle: Button
var btn_activate: Button
var ability_box: VBoxContainer
var btn_bombard: Button
var btn_discard: Button
var btn_play_action: Button
var btn_end: Button
var overlay: ColorRect
var overlay_label: Label
var overlay_button: Button

var selected_hand := -1          # index into hand
var selected_archive := -1       # index into archive
var selected_cell := Vector2i(-1, -1)
var armed_cell := Vector2i(-1, -1)    # target tapped once; a second tap or right click confirms
var bombard_mode := false
var _shown_player := -1
var cursor: CursorOverlay
var coin: CoinFlip
var intro := false               # coin flip playing; nothing acts yet
var opponent_left := false       # online: the other computer disconnected

# AI
var ai: Array = [false, false]
var paused := false
var ai_timer: Timer
var ai_bar: HBoxContainer
var btn_pause: Button
var btn_speed: Button
const SPEEDS := [[1.6, "Slow"], [0.8, "Normal"], [0.25, "Fast"]]
var speed_i := 1

# Help
var rulebook: Rulebook
var tutorial: Tutorial
var settings: SettingsPanel
var fx_cards: FxCards
var win_fx: WinFx
var _win_shown := false


func _ready() -> void:
	theme = UiTheme.make()
	UiTheme.add_press_feedback(get_tree())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ai = Session.ai.duplicate()
	ai_timer = Timer.new()
	ai_timer.one_shot = true
	ai_timer.timeout.connect(_ai_step)
	add_child(ai_timer)
	icons = PieceIcons.new()
	add_child(icons)
	icons.icons_ready.connect(_fill_hand)
	_build_ui()
	if Session.online:
		var mp := get_tree().get_multiplayer() as SceneMultiplayer
		mp.peer_packet.connect(_on_packet)
		mp.peer_disconnected.connect(_on_opponent_left)
		mp.server_disconnected.connect(func(): _on_opponent_left(1))
	if Session.tutorial:
		tutorial = Tutorial.new(self)
		add_child(tutorial)
	_new_game()


func _new_game() -> void:
	_win_shown = false
	if win_fx:
		win_fx.hide_win()
	if Session.online:
		game.new_online_game(Session.seat, Session.decks[Session.seat], Session.opp_deck_size, Session.first)
		intro = true
		coin.play(Session.first)
		_clear_selection()
		detail.clear()
		_refresh()
		if not Net.is_host:
			Net.send(get_tree(), {"t": "ready"})   # the host answers with its latest game
		return
	if tutorial != null and tutorial.scripted:
		tutorial.start()
		detail.clear()
		_clear_selection()
		_shown_player = 0
		_refresh()
		return
	var d1: Array = Session.decks[0] if not Session.decks[0].is_empty() else GameState.random_deck(randi())
	var d2: Array = Session.decks[1] if not Session.decks[1].is_empty() else GameState.random_deck(randi())
	var first := randi() % 2
	game.new_game(d1, d2, 0, first)
	intro = true
	coin.play(first)
	_clear_selection()
	_shown_player = -1
	paused = false
	detail.clear()
	_refresh()


# ---------------------------------------------------------------- layout

func _build_ui() -> void:
	var bd := Backdrop.new()
	bd.z_index = -2      # below cards tucking under the board (FxCards, z -1)
	add_child(bd)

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

	# Left: status, choice prompt, card details.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	top.add_child(left)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 28)
	left.add_child(status_label)

	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", HexStyleBox.new(Color(0.06, 0.06, 0.07), Color.WHITE, 3.0, 16.0, 16.0))
	left.add_child(prompt_panel)
	var pv := VBoxContainer.new()
	prompt_panel.add_child(pv)
	prompt_title = Label.new()
	prompt_title.add_theme_font_size_override("font_size", 26)
	prompt_title.add_theme_color_override("font_color", Color.WHITE)
	prompt_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(prompt_title)
	prompt_label = Label.new()
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.add_theme_font_size_override("font_size", 22)
	pv.add_child(prompt_label)
	prompt_options = HFlowContainer.new()
	pv.add_child(prompt_options)
	var prow := HBoxContainer.new()
	pv.add_child(prow)
	btn_finish = _button(prow, "Done", func(): _send({"t": "finish"}); _after_action())
	btn_skip = _button(prow, "Skip", func(): _send({"t": "skip"}); _after_action())
	btn_cancel = _button(prow, "Cancel", func(): _send({"t": "cancel"}); _after_action())
	for b in [btn_finish, btn_skip, btn_cancel]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	detail = CardDetail.new()
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(detail)

	# Center: the board.
	board = Board3D.new()
	board.game = game
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.cell_tapped.connect(_on_cell_tapped.bind(false))
	board.cell_confirmed.connect(_on_cell_tapped.bind(true))
	top.add_child(board)

	# Right: buttons and log.
	var right_scroll := ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(400, 0)
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top.add_child(right_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	right_scroll.add_child(right)
	ai_bar = HBoxContainer.new()
	right.add_child(ai_bar)
	btn_pause = _button(ai_bar, "Pause AI", func(): paused = not paused; _refresh())
	btn_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_speed = _button(ai_bar, "Speed: Normal", _cycle_speed)
	btn_speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_done = _button(right, "Done placing", _on_done)
	btn_mulligan = _button(right, "Mulligan", func(): _send({"t": "mulligan"}); _clear_selection(); _refresh())
	ability_box = VBoxContainer.new()
	right.add_child(ability_box)
	btn_bombard = _button(right, "Shell an empty square", func(): bombard_mode = not bombard_mode; _refresh())
	btn_activate = _button(right, "Activate all Actives (1 action)", func(): _send({"t": "activate"}); _after_action())
	btn_draw = _button(right, "Draw (1 action)", func(): _send({"t": "draw"}); _after_action())
	btn_recycle = _button(right, "Shuffle 2 discards into deck (needs 2 resource spaces)", func(): _send({"t": "recycle"}); _after_action())
	btn_discard = _button(right, "Discard selected (+1 action)", _on_discard)
	btn_play_action = _button(right, "Play selected action", _on_play_action)
	btn_end = _button(right, "End turn", func(): _send({"t": "end"}); _after_action())
	var row := HBoxContainer.new()
	right.add_child(row)
	var b_new := _button(row, "Restart", _new_game)
	b_new.visible = not Session.online   # a restart would need both players to agree
	b_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_menu := _button(row, "Menu", func(): Session.tutorial = false; get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	b_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row2 := HBoxContainer.new()
	right.add_child(row2)
	var b_rules := _button(row2, "Rules", func(): rulebook.open())
	b_rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_settings := _button(row2, "Settings", func(): settings.open())
	b_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tips.attach(b_settings, "Animation speed, sound volume and screen shake.")
	_attach_tips({b_new: "Start this game again from the beginning.", b_menu: "Leave this game and go back to the main menu.",
		b_rules: "Open the rulebook."})
	log_label = RichTextLabel.new()
	log_label.scroll_following = true
	log_label.custom_minimum_size = Vector2(0, 260)
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("normal_font_size", 18)
	right.add_child(log_label)

	# Bottom: the hand (and archive).
	hand_box = HandView.new()
	hand_box.board = board
	hand_box.card_pressed.connect(_on_hand_pressed)
	root.add_child(hand_box)
	hand_box.opp_backs = HandView.OppHand.new()
	add_child(hand_box.opp_backs)

	# Pass-the-device and game-over overlay.
	overlay = ColorRect.new()
	overlay.color = Color(0.08, 0.08, 0.08, 0.97)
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

	_attach_tips({
		btn_pause: "Stop or restart the computer players.",
		btn_speed: "How fast the computer players move.",
		btn_done: "Stop placing starting cards. You need at least one unit on the board. The other player keeps placing until they are done.",
		btn_mulligan: "Shuffle your hand into your deck and draw a new one. Only before you place your first card. The first mulligan is free; each later one draws 1 card fewer.",
		btn_bombard: "Bombardier only: switch between normal attacks and shelling an empty square on its diagonals. Every unit next to that square (not diagonally) is hit at 1.",
		btn_activate: HelpText.tip("active"),
		btn_draw: "Draw a card, or 2 if one of your units stands on a resource space. Costs 1 action. Actions gained by discarding cannot draw.",
		btn_recycle: "Only while you hold 2 or more resource spaces: put the bottom 2 cards of your discard pile into your deck and shuffle. Costs 1 action.",
		btn_discard: "Discard the selected card for 1 extra action. Up to 2 a turn.",
		btn_play_action: "Play the selected action card. Costs 1 action; it goes to your discard pile afterwards.",
		btn_end: "End your turn now, giving up any actions you have left.",
		btn_finish: "Stop picking and use what you have picked so far.",
		btn_skip: "Decline this effect (only effects that say \"may\").",
		btn_cancel: "Take this back. You get the action back.",
	})
	var bt := BoardTips.new(self, board)
	add_child(bt)

	fx_cards = FxCards.new()
	fx_cards.board = board
	fx_cards.hand = hand_box
	fx_cards.icons = icons
	add_child(fx_cards)
	board.cards = fx_cards

	rulebook = Rulebook.new()
	rulebook.visible = false
	add_child(rulebook)
	settings = SettingsPanel.new()
	settings.visible = false
	add_child(settings)

	win_fx = WinFx.new()
	add_child(win_fx)
	win_fx.button_pressed.connect(_on_overlay_pressed)
	board.winning_kill.connect(func(at: Vector2, delay: float):
		win_fx.flash(at, Session.accent(game.winner), delay))

	coin = CoinFlip.new()
	add_child(coin)
	coin.finished.connect(func(): intro = false; _refresh())
	if not OS.has_feature("mobile"):
		cursor = CursorOverlay.new()
		add_child(cursor)


func _attach_tips(tips: Dictionary) -> void:
	for c in tips:
		Tips.attach(c, tips[c])


## Tooltip for a card: name, type, stats and text.
static func card_tip(card: Dictionary) -> String:
	var s := "[b]%s[/b]  (%s)" % [card.name, card.type.capitalize()]
	if card.type == "unit":
		s += "\nOffense %d   Defense %d" % [card.off, card.def]
	return s + "\n" + card.text


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 68)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- input

## Every player input goes through here. Online, a successful command sends the game
## (without our hidden cards) to the other computer.
func _send(cmd: Dictionary) -> bool:
	var ok := game.submit(cmd)
	if ok and Session.online:
		Net.send(get_tree(), {"t": "snap", "s": game.snapshot()})
	return ok


func _on_packet(_id: int, bytes: PackedByteArray) -> void:
	var msg := Net.decode(bytes)
	match msg.get("t", ""):
		"snap":
			if msg.get("s") is Dictionary and game.apply_snapshot(msg.s):
				if game.resume():
					Net.send(get_tree(), {"t": "snap", "s": game.snapshot()})
				_clear_selection()
				_refresh()
		"ready":
			Net.send(get_tree(), {"t": "snap", "s": game.snapshot()})


func _on_opponent_left(_id: int) -> void:
	if game.phase == GameState.Phase.OVER:
		return
	opponent_left = true
	_refresh()


## Online: the other player is choosing or taking their turn.
func _waiting() -> bool:
	return Session.online and game.phase != GameState.Phase.OVER and game.controller() != Session.seat


func _after_action() -> void:
	_clear_selection()
	_refresh()


## Is tapping this cell going to do something (rather than just select or inspect)?
func _is_target(c: Vector2i) -> bool:
	var req := game.current_request()
	if not req.is_empty():
		return req.kind == "cell" and req.options.has(c)
	if game.phase == GameState.Phase.SETUP:
		return selected_hand >= 0 and game.setup_cells(game.current).has(c)
	if game.phase != GameState.Phase.PLAY:
		return false
	if GameState.in_bounds(selected_cell):
		if game.legal_attacks(selected_cell, bombard_mode).has(c):
			return true
		if not bombard_mode and game.legal_moves(selected_cell).has(c):
			return true
	return (selected_hand >= 0 or selected_archive >= 0) and game.playable_cells(game.current).has(c)


## Left click / tap arms a target; a second tap on it, or a right click, confirms.
func _on_cell_tapped(c: Vector2i, confirm: bool) -> void:
	if _ai_turn() or _waiting():
		_show_piece(c)
		return
	if _is_target(c) and not confirm and armed_cell != c:
		armed_cell = c
		_show_piece(c)
		_refresh()
		return
	if not _is_target(c) and confirm:
		return
	armed_cell = Vector2i(-1, -1)
	var req := game.current_request()
	if not req.is_empty():
		if req.kind == "cell" and req.options.has(c):
			_send({"t": "cell", "c": c})
		else:
			_show_piece(c)
		_refresh()
		return
	if game.phase == GameState.Phase.SETUP:
		if selected_hand >= 0 and _send({"t": "place", "i": selected_hand, "c": c}):
			_clear_selection()
		else:
			_show_piece(c)
		_refresh()
		return
	if game.phase != GameState.Phase.PLAY:
		return
	if GameState.in_bounds(selected_cell):
		if game.legal_attacks(selected_cell, bombard_mode).has(c):
			_send({"t": "attack", "from": selected_cell, "to": c})
			_after_action()
			return
		if not bombard_mode and game.legal_moves(selected_cell).has(c):
			_send({"t": "move", "from": selected_cell, "to": c})
			_after_action()
			return
	if selected_hand >= 0 and game.playable_cells(game.current).has(c):
		_send({"t": "play", "i": selected_hand, "c": c})
		_after_action()
		return
	if selected_archive >= 0 and game.playable_cells(game.current).has(c):
		_send({"t": "play", "i": selected_archive, "c": c, "arch": true})
		_after_action()
		return
	var p := game.piece_at(c)
	_clear_selection()
	if not p.is_empty() and p.owner == game.current and (not Session.online or p.owner == Session.seat):
		selected_cell = c
	_show_piece(c)
	_refresh()


func _on_hand_pressed(i: int, archive: bool) -> void:
	if _ai_turn():
		return
	var cur := _viewer()
	selected_cell = Vector2i(-1, -1)
	bombard_mode = false
	if archive:
		selected_hand = -1
		selected_archive = -1 if selected_archive == i else i
		if selected_archive >= 0:
			detail.show_card(CardDB.get_card(game.archives[cur][i]))
	else:
		selected_archive = -1
		selected_hand = -1 if selected_hand == i else i
		if selected_hand >= 0:
			detail.show_card(CardDB.get_card(game.hands[cur][i]))
	_refresh()


func _on_done() -> void:
	if _send({"t": "setup_done"}):
		_clear_selection()
	_refresh()


func _on_discard() -> void:
	if selected_hand >= 0 and _send({"t": "discard", "i": selected_hand}):
		_clear_selection()
	_refresh()


func _on_play_action() -> void:
	if selected_hand >= 0:
		_send({"t": "play", "i": selected_hand, "c": Vector2i(-1, -1)})
	elif selected_archive >= 0:
		_send({"t": "play", "i": selected_archive, "c": Vector2i(-1, -1), "arch": true})
	_after_action()


func _on_ability(c: Vector2i, effect_id: String) -> void:
	_send({"t": "ability", "c": c, "id": effect_id})
	_after_action()


func _on_overlay_pressed() -> void:
	if game.phase == GameState.Phase.OVER or opponent_left:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	_shown_player = game.current
	_refresh()


func _clear_selection() -> void:
	selected_hand = -1
	selected_archive = -1
	selected_cell = Vector2i(-1, -1)
	armed_cell = Vector2i(-1, -1)
	bombard_mode = false


# ---------------------------------------------------------------- display

func _show_piece(c: Vector2i) -> void:
	var p := game.piece_at(c)
	if p.is_empty():
		return
	detail.show_card(game.card_of(p), p.wounded, p.owner)


func _refresh() -> void:
	var req := game.current_request()
	var cur := _viewer()
	var ai_turn := _ai_turn() or _waiting()   # either way, this screen only watches
	# Overlay: in pass-and-play, hide the next player's hand until they tap.
	if game.phase == GameState.Phase.OVER:
		overlay.visible = false
		_show_win()
	elif opponent_left:
		overlay.visible = true
		overlay_label.text = "Your opponent left the game."
		overlay_button.text = "Back to menu"
	elif Session.online:
		overlay.visible = false
	elif not ai[0] and not ai[1] and _shown_player != cur:
		overlay.visible = true
		overlay_label.text = "Pass to Player %d" % (cur + 1)
		overlay_button.text = "Player %d: tap to start" % (cur + 1)
	else:
		overlay.visible = false

	var setup := game.phase == GameState.Phase.SETUP
	var playing := game.phase == GameState.Phase.PLAY
	var choosing := not req.is_empty()
	ai_bar.visible = ai[0] or ai[1]
	btn_pause.text = "Resume AI" if paused else "Pause AI"
	btn_speed.text = "Speed: " + SPEEDS[speed_i][1]
	if _waiting():
		status_label.text = "Waiting for your opponent (Player %d) to %s." % [game.controller() + 1, "choose" if not req.is_empty() else "play"]
	elif ai_turn:
		var acting: int = req.player if not req.is_empty() else game.current
		status_label.text = "AI (Player %d) is %s.   Actions: %d" % [acting + 1, "paused" if paused else "thinking", game.actions_left]
	elif setup:
		status_label.text = "Player %d: place a starting card (%d of %d placed, at least one unit). Tap a card, then a grey hexagon in your first two rows (tap again to confirm). Players take turns; press Done placing to stop." % [cur + 1, game.setup_placed[cur], GameState.SETUP_PIECES]
	elif playing:
		status_label.text = "Player %d (%s)   Actions: %d\nDeck %d   Discard %d   Archive %d" % [cur + 1, "white" if cur == 0 else "black", game.actions_left, game.decks[cur].size(), game.discards[cur].size(), game.archives[cur].size()]

	# Choice prompt
	prompt_panel.visible = choosing and not ai_turn
	for ch in prompt_options.get_children():
		ch.queue_free()
	if choosing:
		var who := "" if req.player == cur else "  (Player %d decides)" % (req.player + 1)
		prompt_title.text = req.title + who
		prompt_label.text = req.prompt
		if req.kind == "option":
			for i in req.options.size():
				var b := Button.new()
				b.text = req.options[i]
				b.custom_minimum_size = Vector2(0, 64)
				b.pressed.connect(func(): _send({"t": "opt", "i": i}); _refresh())
				prompt_options.add_child(b)
		btn_finish.visible = req.can_finish
		btn_skip.visible = req.can_skip
		btn_cancel.visible = req.can_cancel

	var sel_card: Dictionary = {}
	if selected_hand >= 0 and selected_hand < game.hands[cur].size():
		sel_card = CardDB.get_card(game.hands[cur][selected_hand])
	elif selected_archive >= 0 and selected_archive < game.archives[cur].size():
		sel_card = CardDB.get_card(game.archives[cur][selected_archive])
	var can_act := game.can_act()
	if ai_turn:
		choosing = true   # hides the action buttons below while the AI plays
	btn_done.visible = setup and not choosing
	btn_done.disabled = not game.has_placed_unit(cur) and game.has_unit_in_hand(cur)
	btn_mulligan.visible = setup and not choosing and game.mulligan_size(cur) > 0
	btn_mulligan.disabled = game.current != cur or not game.can_mulligan()
	btn_mulligan.text = "Mulligan (%s %d)" % ["free, redraw" if game.mulligans[cur] == 0 else "redraw", game.mulligan_size(cur)]
	for b in [btn_draw, btn_recycle, btn_end, btn_discard, btn_play_action, btn_activate]:
		b.visible = playing and not choosing
	btn_draw.disabled = not game.can_draw()
	btn_draw.text = "Draw %d (1 action)" % (2 if not game._anchors(cur).is_empty() else 1)
	if can_act and not game.can_draw():
		btn_draw.text = "Draw (not with discard actions)"
	btn_recycle.disabled = not game.can_recycle()
	btn_activate.disabled = not can_act or not game.has_actives(cur)
	btn_discard.disabled = selected_hand < 0 or game.discards_this_turn >= GameState.MAX_DISCARDS_PER_TURN
	btn_play_action.disabled = not can_act or sel_card.is_empty() or sel_card.type != "action"

	# Abilities of the selected piece
	for ch in ability_box.get_children():
		ch.queue_free()
	btn_bombard.visible = false
	if playing and not choosing and GameState.in_bounds(selected_cell) and game.board.has(selected_cell):
		for a in game.abilities_at(selected_cell):
			var b := _button(ability_box, ("Use %s (free)" if GameState.FREE_ABILITIES.has(a[0]) else "Use %s (1 action)") % a[1], _on_ability.bind(selected_cell, a[0]))
			b.disabled = not can_act
			Tips.attach(b, HelpText.tip("ability") + "\n\n" + game.card_of(game.piece_at(selected_cell)).text)
		if game.piece_at(selected_cell).card == "bombardier":
			btn_bombard.visible = true
			btn_bombard.text = "Back to normal moves" if bombard_mode else "Shell an empty square"

	detail.default_owner = cur
	_fill_hand()

	# Board highlights
	board.selected = selected_cell
	board.armed = armed_cell
	board.viewer = Session.seat if Session.online else (0 if (ai[0] and ai[1]) else cur)
	board.acting = _acting_player()
	board.moves = []
	board.attacks = []
	board.places = []
	board.choices = []
	board.picked = []
	board.source = Vector2i(-1, -1)
	if not req.is_empty():
		board.picked = req.get("picked", [])
		board.source = req.get("src", Vector2i(-1, -1))
		if req.kind == "cell" and not ai_turn:
			board.choices = req.options
	else:
		var p := game.piece_at(selected_cell)
		if GameState.in_bounds(selected_cell) and playing and not p.is_empty() and game.card_of(p).type == "unit":
			if bombard_mode:
				board.attacks = game.legal_attacks(selected_cell, true)
			else:
				board.moves = game.legal_moves(selected_cell)
				board.attacks = game.legal_attacks(selected_cell)
		if not sel_card.is_empty() and sel_card.type != "action":
			if setup:
				board.places = game.setup_cells(cur)
			elif playing and (selected_hand >= 0 or game.has_library(cur)) and game.under_limit(cur, sel_card.type):
				board.places = game.playable_cells(cur)
	board._place_camera()
	board.refresh()
	if cursor:
		cursor.team = board.viewer
		cursor.selected = GameState.in_bounds(selected_cell) or GameState.in_bounds(armed_cell) or selected_hand >= 0 or selected_archive >= 0

	log_label.text = "\n".join(game.log_lines.slice(maxi(0, game.log_lines.size() - 60)))
	if tutorial != null:
		ai_bar.visible = false
	_schedule_ai()
	refreshed.emit()


## The win screen plays once the board's last animations (the winning kill) have finished.
func _show_win() -> void:
	if _win_shown:
		return
	_win_shown = true
	var title := "Player %d wins!" % (game.winner + 1)
	if Session.online:
		title = "You win!" if game.winner == Session.seat else "Player %d wins!" % (game.winner + 1)
	var wait := board.busy_left() + 0.25 if Settings.anim_scale() > 0.0 else 0.0
	var show := func():
		if game.phase == GameState.Phase.OVER:
			win_fx.show_win(title, "Back to menu", game.winner, Session.accent(game.winner))
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(show)
	else:
		show.call()


# ---------------------------------------------------------------- AI

## Whose hand to show: the human's when one player is human, otherwise whoever is acting.
func _viewer() -> int:
	if Session.online:
		return Session.seat
	if ai[0] != ai[1]:
		return 0 if not ai[0] else 1
	return game.current


func _acting_player() -> int:
	var req := game.current_request()
	return req.player if not req.is_empty() else game.current


func _ai_turn() -> bool:
	return game.phase != GameState.Phase.OVER and ai[_acting_player()]


func _schedule_ai() -> void:
	if _ai_turn() and not paused and not intro and ai_timer.is_stopped():
		# Let the last move's animations finish first.
		ai_timer.start(maxf(SPEEDS[speed_i][0], board.busy_left() + 0.15))


func _ai_step() -> void:
	if not _ai_turn() or paused:
		return
	var who := _acting_player()
	var cmd := AI.next_command(game, who)
	if cmd.is_empty() or not _send(cmd):
		# Nothing sensible to do: end the turn so play continues.
		if game.phase == GameState.Phase.PLAY and game.pending.is_empty():
			_send({"t": "end"})
		elif game.phase == GameState.Phase.SETUP and game.pending.is_empty():
			_send({"t": "setup_done"})
		elif not game.pending.is_empty():
			_send({"t": "skip"})
	_clear_selection()
	_refresh()


func _cycle_speed() -> void:
	speed_i = (speed_i + 1) % SPEEDS.size()
	_refresh()


## Hand and archive cards of the player whose hand is shown, and the opponent's card count.
func _fill_hand() -> void:
	var cur := _viewer()
	if fx_cards:
		fx_cards.hand_owner = cur
	hand_box.show_cards(game.hands[cur], game.archives[cur], selected_hand, selected_archive, cur, icons, card_tip)
	var opp := hand_box.opp_backs
	opp.player = 1 - cur
	opp.count = game.hands[1 - cur].size()
	opp.queue_redraw()


func _process(_delta: float) -> void:
	# Opponent's face-down hand sits over the top edge of the board.
	if hand_box and hand_box.opp_backs and board:
		var r := board.get_global_rect()
		hand_box.opp_backs.position = Vector2(r.position.x + r.size.x * 0.2, r.position.y)
		hand_box.opp_backs.size = Vector2(r.size.x * 0.6, 64)
