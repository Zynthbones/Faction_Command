extends Control
## Main menu: Play (pick a deck for each player) and the deck builder.

var pages: Dictionary = {}

# Play page
var deck_pickers: Array[OptionButton] = []
var who_pickers: Array[OptionButton] = []
var play_error: Label

# Online page
var online_deck: OptionButton
var online_accent: OptionButton
var online_code: LineEdit
var online_status: Label
var online_my_code: Label

# Deck list page
var deck_list: ItemList
var list_info: Label

# Deck editor page
var edit_name: LineEdit
var edit_count: Label
var edit_error: Label
var edit_detail: CardDetail
var pool_grid: GridContainer
var deck_items: ItemList
var edit_cards: Array = []
var edit_selected := ""
var edit_original_name := ""
var filter := "all"

var _decks: Array = []
var _gallery_btn: Button      # debug button, home page only
var _rulebook: Rulebook
var _settings: SettingsPanel


func _ready() -> void:
	theme = UiTheme.make()
	UiTheme.add_press_feedback(get_tree())
	add_child(Backdrop.new())
	pages.home = _build_home()
	pages.play = _build_play()
	pages.decks = _build_deck_list()
	pages.edit = _build_editor()
	pages.online = _build_online()
	var mp := get_tree().get_multiplayer() as SceneMultiplayer
	mp.peer_connected.connect(_on_peer_connected)
	mp.peer_disconnected.connect(func(_id): online_status.text = "The other player left.")
	mp.connected_to_server.connect(_on_connected)
	mp.connection_failed.connect(func(): online_status.text = "Could not connect. Check the code, and that the host is still waiting.")
	mp.peer_packet.connect(_on_packet)
	Net.close(get_tree())
	_rulebook = Rulebook.new()
	_rulebook.visible = false
	add_child(_rulebook)
	_settings = SettingsPanel.new()
	_settings.visible = false
	add_child(_settings)
	_show("home")


func _page() -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	add_child(m)
	return m


func _button(parent: Control, text: String, cb: Callable, min_w := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 80)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _title(parent: Control, text: String, size := 44) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func _show(name: String) -> void:
	_decks = DeckStore.all_decks()
	for k in pages:
		pages[k].visible = k == name
	if _gallery_btn:
		_gallery_btn.visible = name == "home"
	match name:
		"play": _refresh_play()
		"online": _refresh_online()
		"decks": _refresh_deck_list()


# ---------------------------------------------------------------- home

func _build_home() -> Control:
	var page := _page()
	var c := CenterContainer.new()
	page.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	c.add_child(v)
	var t := _title(v, "Card Board Game", 72)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(v, "Play", func(): _show("play"), 520)
	_button(v, "Play online", func(): _show("online"), 520)
	_button(v, "How to play (tutorial)", _start_tutorial, 520)
	_button(v, "Rulebook", func(): _rulebook.open(), 520)
	_button(v, "Deck builder", func(): _show("decks"), 520)
	_button(v, "Settings", func(): _settings.open(), 520)
	# Debug: small gallery button at the right edge for looking at every piece model.
	var gallery := Button.new()
	gallery.text = "Model gallery"
	gallery.add_theme_font_size_override("font_size", 20)
	gallery.custom_minimum_size = Vector2(200, 56)
	gallery.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	gallery.offset_left = -224
	gallery.offset_right = -24
	gallery.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/gallery.tscn"))
	add_child(gallery)
	_gallery_btn = gallery
	return page


func _start_tutorial() -> void:
	Session.tutorial = true
	Session.online = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# ---------------------------------------------------------------- play

func _build_play() -> Control:
	var page := _page()
	var c := CenterContainer.new()
	page.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	c.add_child(v)
	_title(v, "Choose players and decks")
	for p in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		v.add_child(row)
		var l := Label.new()
		l.text = "Player %d (%s)" % [p + 1, "white" if p == 0 else "black"]
		l.custom_minimum_size = Vector2(280, 0)
		row.add_child(l)
		var who := OptionButton.new()
		who.custom_minimum_size = Vector2(200, 80)
		who.add_item("Human")
		who.add_item("AI")
		who.select(1 if Session.ai[p] else 0)
		row.add_child(who)
		who_pickers.append(who)
		var acc := OptionButton.new()
		acc.custom_minimum_size = Vector2(220, 80)
		for i in Session.ACCENTS.size():
			var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
			img.fill(Session.ACCENTS[i][1])
			acc.add_icon_item(ImageTexture.create_from_image(img), Session.ACCENTS[i][0])
		acc.select(Session.accents[p])
		acc.item_selected.connect(func(i): Session.accents[p] = i)
		row.add_child(acc)
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(520, 80)
		row.add_child(ob)
		deck_pickers.append(ob)
	play_error = Label.new()
	play_error.add_theme_color_override("font_color", Color("ff2b4e"))
	play_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	play_error.custom_minimum_size = Vector2(800, 0)
	v.add_child(play_error)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 20)
	v.add_child(row2)
	_button(row2, "Back", func(): _show("home"), 240)
	_button(row2, "Start game", _start_game, 360)
	return page


func _refresh_play() -> void:
	play_error.text = ""
	for p in 2:
		var ob := deck_pickers[p]
		var prev := ob.get_item_text(ob.selected) if ob.selected >= 0 else ""
		ob.clear()
		var pick := -1
		for i in _decks.size():
			var d: Dictionary = _decks[i]
			var tag := "" if DeckRules.validate(d.cards) == "" else "  (not legal)"
			ob.add_item(d.name + tag, i)
			if d.name + tag == prev or (prev == "" and pick < 0 and i == p):
				pick = ob.item_count - 1
		ob.select(maxi(pick, 0))


func _start_game() -> void:
	for p in 2:
		var d: Dictionary = _decks[deck_pickers[p].get_selected_id()]
		var err := DeckRules.validate(d.cards)
		if err != "":
			play_error.text = "Player %d's deck \"%s\": %s" % [p + 1, d.name, err]
			return
		Session.decks[p] = d.cards.duplicate()
		Session.ai[p] = who_pickers[p].selected == 1
		Session.deck_names[p] = d.name
	Session.online = false
	Session.tutorial = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# ---------------------------------------------------------------- online

func _build_online() -> Control:
	var page := _page()
	var c := CenterContainer.new()
	page.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	c.add_child(v)
	_title(v, "Play online")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var l := Label.new()
	l.text = "Your deck"
	l.custom_minimum_size = Vector2(200, 0)
	row.add_child(l)
	online_accent = OptionButton.new()
	online_accent.custom_minimum_size = Vector2(220, 80)
	for i in Session.ACCENTS.size():
		var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
		img.fill(Session.ACCENTS[i][1])
		online_accent.add_icon_item(ImageTexture.create_from_image(img), Session.ACCENTS[i][0])
	online_accent.select(Session.accents[0])
	row.add_child(online_accent)
	online_deck = OptionButton.new()
	online_deck.custom_minimum_size = Vector2(520, 80)
	row.add_child(online_deck)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 20)
	v.add_child(host_row)
	_button(host_row, "Host a game", _host_online, 360)
	online_my_code = Label.new()
	online_my_code.add_theme_font_size_override("font_size", 44)
	host_row.add_child(online_my_code)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 20)
	v.add_child(join_row)
	online_code = LineEdit.new()
	online_code.placeholder_text = "Join code"
	online_code.custom_minimum_size = Vector2(360, 80)
	online_code.max_length = 9
	online_code.text_submitted.connect(func(_t): _join_online())
	join_row.add_child(online_code)
	_button(join_row, "Join", _join_online, 200)

	online_status = Label.new()
	online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	online_status.custom_minimum_size = Vector2(900, 0)
	v.add_child(online_status)
	_button(v, "Back", func(): Net.close(get_tree()); _show("home"), 240)
	return page


func _refresh_online() -> void:
	online_deck.clear()
	for i in _decks.size():
		var d: Dictionary = _decks[i]
		online_deck.add_item(d.name + ("" if DeckRules.validate(d.cards) == "" else "  (not legal)"), i)
	online_deck.select(0)
	online_my_code.text = ""
	online_status.text = "Host a game and send the code to a friend, or type the code a friend sent you."


## The chosen deck, or {} (with an error shown) if it cannot be played.
func _online_deck() -> Dictionary:
	var d: Dictionary = _decks[online_deck.get_selected_id()]
	var err := DeckRules.validate(d.cards)
	if err != "":
		online_status.text = "Deck \"%s\": %s" % [d.name, err]
		return {}
	return d


func _host_online() -> void:
	if _online_deck().is_empty():
		return
	var code := Net.host(get_tree())
	if code == "":
		online_status.text = "Could not host: another game may already be using port %d." % Net.PORT
		return
	online_my_code.text = "Code: " + code
	online_status.text = "Waiting for your friend to join. On the same computer or home network they can use this code now. Over the internet, port %d must be forwarded to this computer for now." % Net.PORT


func _join_online() -> void:
	if _online_deck().is_empty():
		return
	var err := Net.join(get_tree(), online_code.text)
	online_my_code.text = ""
	online_status.text = err if err != "" else "Connecting..."


func _on_peer_connected(_id: int) -> void:
	if Net.is_host:
		online_status.text = "Your friend connected. Starting..."


func _on_connected() -> void:
	var d := _online_deck()
	Net.send(get_tree(), {"t": "hello", "protocol": Net.PROTOCOL, "deck_size": d.get("cards", []).size(),
		"accent": online_accent.selected})


func _on_packet(_id: int, bytes: PackedByteArray) -> void:
	var msg := Net.decode(bytes)
	match msg.get("t", ""):
		"hello":
			if not Net.is_host:
				return
			if msg.get("protocol", -1) != Net.PROTOCOL:
				Net.send(get_tree(), {"t": "bad_version", "protocol": Net.PROTOCOL})
				online_status.text = "Your friend has a different version of the game. Both of you need the latest one."
				return
			var d := _online_deck()
			if d.is_empty():
				return
			var first := randi() % 2
			Net.send(get_tree(), {"t": "start", "first": first, "deck_size": d.cards.size(), "accent": online_accent.selected})
			_start_online(0, d, first, int(msg.get("deck_size", 30)), int(msg.get("accent", 1)))
		"start":
			if Net.is_host:
				return
			var d := _online_deck()
			if d.is_empty():
				return
			_start_online(1, d, int(msg.first), int(msg.get("deck_size", 30)), int(msg.get("accent", 0)))
		"bad_version":
			online_status.text = "The host has a different version of the game. Both of you need the latest one."
			Net.close(get_tree())


func _start_online(seat: int, d: Dictionary, first: int, opp_size: int, opp_accent: int) -> void:
	Session.online = true
	Net.online = true
	Session.seat = seat
	Session.first = first
	Session.opp_deck_size = opp_size
	Session.decks = [[], []]
	Session.decks[seat] = d.cards.duplicate()
	Session.deck_names[seat] = d.name
	Session.ai = [false, false]
	Session.accents[seat] = online_accent.selected
	Session.accents[1 - seat] = clampi(opp_accent, 0, Session.ACCENTS.size() - 1)
	Session.tutorial = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# ---------------------------------------------------------------- deck list

func _build_deck_list() -> Control:
	var page := _page()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	page.add_child(v)
	_title(v, "Decks")
	deck_list = ItemList.new()
	deck_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_list.add_theme_font_size_override("font_size", 30)
	deck_list.item_selected.connect(func(_i): _update_list_info())
	v.add_child(deck_list)
	list_info = Label.new()
	v.add_child(list_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	_button(row, "Back", func(): _show("home"), 200)
	_button(row, "New deck", func(): _open_editor("", []), 260)
	_button(row, "Edit / copy", _edit_selected, 260)
	_button(row, "Delete", _delete_selected, 200)
	return page


func _refresh_deck_list() -> void:
	deck_list.clear()
	for d in _decks:
		var err := DeckRules.validate(d.cards)
		var tag := "built-in" if d.builtin else "yours"
		deck_list.add_item("%s   [%s, %d cards%s]" % [d.name, tag, d.cards.size(), "" if err == "" else ", not legal"])
	list_info.text = "Tap a deck, then Edit. Built-in decks open as a copy you can save under a new name."


func _selected_deck() -> Dictionary:
	var sel := deck_list.get_selected_items()
	return _decks[sel[0]] if sel.size() > 0 else {}


func _update_list_info() -> void:
	var d := _selected_deck()
	if d.is_empty():
		return
	var err := DeckRules.validate(d.cards)
	list_info.text = "Ready to play." if err == "" else err


func _edit_selected() -> void:
	var d := _selected_deck()
	if d.is_empty():
		list_info.text = "Tap a deck first."
		return
	_open_editor(d.name + (" copy" if d.builtin else ""), d.cards, "" if d.builtin else d.name)


func _delete_selected() -> void:
	var d := _selected_deck()
	if d.is_empty():
		list_info.text = "Tap a deck first."
		return
	if d.builtin:
		list_info.text = "Built-in decks cannot be deleted."
		return
	DeckStore.delete_deck(d.name)
	_show("decks")


# ---------------------------------------------------------------- deck editor

func _build_editor() -> Control:
	var page := _page()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	page.add_child(h)

	# Left: the card pool.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	h.add_child(left)
	var filters := HBoxContainer.new()
	left.add_child(filters)
	for f in ["all", "unit", "building", "action"]:
		var b := _button(filters, f.capitalize() + ("s" if f != "all" else ""), _set_filter.bind(f))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 64
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	pool_grid = GridContainer.new()
	pool_grid.columns = 4
	pool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_grid.add_theme_constant_override("h_separation", 8)
	pool_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(pool_grid)

	# Middle: selected card.
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(420, 0)
	h.add_child(mid)
	edit_detail = CardDetail.new()
	edit_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(edit_detail)
	var addrow := HBoxContainer.new()
	mid.add_child(addrow)
	var ba := _button(addrow, "+ Add", _add_selected)
	ba.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var br := _button(addrow, "- Remove", _remove_selected)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Right: the deck.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(440, 0)
	h.add_child(right)
	edit_name = LineEdit.new()
	edit_name.placeholder_text = "Deck name"
	edit_name.custom_minimum_size.y = 70
	right.add_child(edit_name)
	edit_count = Label.new()
	right.add_child(edit_count)
	deck_items = ItemList.new()
	deck_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_items.item_selected.connect(_on_deck_item)
	right.add_child(deck_items)
	edit_error = Label.new()
	edit_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(edit_error)
	var row := HBoxContainer.new()
	right.add_child(row)
	var bb := _button(row, "Back", func(): _show("decks"))
	bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bs := _button(row, "Save", _save_deck)
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return page


func _open_editor(name: String, cards: Array, original := "") -> void:
	edit_name.text = name
	edit_original_name = original
	edit_cards = cards.duplicate()
	edit_selected = ""
	edit_detail.clear()
	edit_error.text = ""
	_show("edit")
	_refresh_pool()
	_refresh_deck()


func _set_filter(f: String) -> void:
	filter = f
	_refresh_pool()


func _refresh_pool() -> void:
	for ch in pool_grid.get_children():
		ch.queue_free()
	var counts := DeckRules.count(edit_cards)
	for id in DeckRules.pool():
		var card := CardDB.get_card(id)
		if filter != "all" and card.type != filter:
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 130)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = id == edit_selected
		var stats: String = "Off %d / Def %d" % [card.off, card.def] if card.type == "unit" else card.type.capitalize()
		var n: int = counts.get(id, 0)
		b.text = "%s\n%s%s" % [card.name, stats, ("\nIn deck: %d" % n) if n > 0 else ""]
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_select_card.bind(id))
		pool_grid.add_child(b)


func _refresh_deck() -> void:
	deck_items.clear()
	var counts := DeckRules.count(edit_cards)
	var ids := counts.keys()
	ids.sort_custom(func(a, b):
		var ca := CardDB.get_card(a)
		var cb := CardDB.get_card(b)
		return ca.type + ca.name < cb.type + cb.name)
	for id in ids:
		deck_items.add_item("%dx  %s" % [counts[id], CardDB.get_card(id).name])
		deck_items.set_item_metadata(deck_items.item_count - 1, id)
	edit_count.text = "%d / %d cards" % [edit_cards.size(), DeckRules.DECK_SIZE]
	var err := DeckRules.validate(edit_cards)
	edit_count.add_theme_color_override("font_color", Color("a6ff00") if err == "" else Color("ff7a00"))


func _select_card(id: String) -> void:
	edit_selected = id
	edit_detail.show_card(CardDB.get_card(id))
	_refresh_pool()


func _on_deck_item(i: int) -> void:
	_select_card(deck_items.get_item_metadata(i))


func _add_selected() -> void:
	if edit_selected == "":
		edit_error.text = "Tap a card first."
		return
	if DeckRules.count(edit_cards).get(edit_selected, 0) >= DeckRules.MAX_COPIES:
		edit_error.text = "At most %d copies of a card." % DeckRules.MAX_COPIES
		return
	if edit_cards.size() >= DeckRules.DECK_SIZE:
		edit_error.text = "The deck already has %d cards." % DeckRules.DECK_SIZE
		return
	edit_error.text = ""
	edit_cards.append(edit_selected)
	_refresh_pool()
	_refresh_deck()


func _remove_selected() -> void:
	if edit_selected == "" or not edit_cards.has(edit_selected):
		return
	edit_error.text = ""
	edit_cards.erase(edit_selected)
	_refresh_pool()
	_refresh_deck()


func _save_deck() -> void:
	var name := edit_name.text.strip_edges()
	var err := DeckStore.save_deck(name, edit_cards)
	if err != "":
		edit_error.text = err
		return
	if edit_original_name != "" and name.to_lower() != edit_original_name.to_lower():
		DeckStore.delete_deck(edit_original_name)
	edit_original_name = name
	var legal := DeckRules.validate(edit_cards)
	edit_error.text = "Saved." if legal == "" else "Saved, but not playable yet: " + legal
