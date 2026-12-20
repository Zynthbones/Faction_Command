extends SceneTree
## Renders menu pages to PNGs: godot ... -s res://tests/screenshot_menu.gd -- /tmp/prefix

func _init() -> void:
	var menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var prefix: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/menu"
	for page in ["home", "play", "decks"]:
		menu._show(page)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s-%s.png" % [prefix, page])
	menu._open_editor("Vanguard copy", DeckStore.default_decks()[0].cards)
	menu._select_card("mercenary")
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s-edit.png" % prefix)
	quit()
