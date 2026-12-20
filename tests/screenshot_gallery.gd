extends SceneTree
## Renders the model gallery. godot --path . --rendering-method gl_compatibility -s res://tests/screenshot_gallery.gd -- out.png [wounded]

func _init() -> void:
	var g = load("res://scenes/gallery.tscn").instantiate()
	root.add_child(g)
	await process_frame
	if OS.get_cmdline_user_args().size() > 1:
		g._wounded = true
		g._build()
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
