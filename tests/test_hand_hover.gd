extends SceneTree
## Sweeps a simulated mouse up through a hand card and across its neighbours, counting hover changes.
## A flickering card changes dozens of times. Needs xvfb:
## xvfb-run godot --path . --rendering-method gl_compatibility -s res://tests/test_hand_hover.gd
func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.coin.visible = false
	main.intro = false
	var g: GameState = main.game
	g.new_game(DeckStore.default_decks()[2].cards, DeckStore.default_decks()[0].cards, 7)
	g.hands = [["stronghold", "hero", "library", "mercenary", "smite"], ["templar", "bulwark", "demon"]]
	main._refresh()
	await create_timer(0.5).timeout
	var cards: Array = main.hand_box.get_children()
	var c2: Control = cards[2]
	var r := c2.get_global_rect()
	var log := []
	# Move up through the card's middle from below to well above, then sideways over neighbours.
	var path := []
	for y in range(int(r.end.y) - 2, int(r.position.y) - 330, -6):
		path.append(Vector2(r.get_center().x, y))
	for x in range(int(r.get_center().x), int(r.get_center().x) + 260, 8):
		path.append(Vector2(x, r.get_center().y + 30))
	var last := ""
	var flips := 0
	for p in path:
		var ev := InputEventMouseMotion.new()
		ev.position = p
		ev.global_position = p
		Input.parse_input_event(ev)
		await process_frame
		await process_frame
		cards = main.hand_box.get_children()
		var on := ""
		for i in cards.size():
			if cards[i].hover_t > 0.5: on += str(i)
		if on != last:
			log.append("%s @ %s" % [on, p])
			flips += 1
			last = on
	print("\n".join(log))
	var verdict := "all passed"
	if flips == 0:
		verdict = "FAILED, no card popped out (run it under xvfb, not --headless)"
	elif flips > 6:
		verdict = "FAILED, cards flicker"
	print("Hand hover: %s (%d changes)" % [verdict, flips])
	quit()
