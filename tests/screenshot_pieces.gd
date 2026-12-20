extends SceneTree
## Close-up sheet of piece looks: top row healthy, bottom row wounded. White and black alternate.
## godot --path . --rendering-method gl_compatibility -s res://tests/screenshot_pieces.gd -- out.png

const CARDS := ["stronghold", "library", "hero", "demon", "bulwark", "templar"]

func _init() -> void:
	var cam := Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.78, 0.78)
	root.add_child(env)
	await process_frame
	cam.look_at_from_position(Vector3(2.5, 5.5, 8.5), Vector3(2.5, 0.4, 0.7))
	for r in 2:
		for i in CARDS.size():
			var owner := i % 2
			var node := PieceModels.build(CARDS[i], owner, Color(0.0, 0.94, 1.0) if owner == 0 else Color(1.0, 0.1, 0.8))
			node.scale = Vector3.ONE * 1.3
			node.position = Vector3(i * 1.0, 0, r * 1.4)
			node.rotation_degrees.y = 180 if owner == 0 else 0
			PieceModels.set_wounded(node, r == 1)
			root.add_child(node)
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
