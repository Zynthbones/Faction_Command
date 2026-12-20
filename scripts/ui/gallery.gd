extends Control
## Debug model gallery: every unit and building on one big board.
## Mouse: left-drag turns, right- or middle-drag pans, wheel zooms.
## Touch / trackpad: one-finger drag turns, two-finger drag pans, pinch zooms.

const COLS := 8
const SPACING := 1.25
const BOARD_SHADER := preload("res://shaders/board.gdshader")

var _vp: SubViewport
var _cam: Camera3D
var _pieces: Node3D
var _light: DirectionalLight3D
var _owner := 0
var _wounded := false
var _accent := Color("00f0ff")

var _yaw := 0.0
var _pitch := -48.0
var _dist := 13.0
var _target := Vector3.ZERO
var _touches := {}           # index -> position, for one- and two-finger gestures
var _pinch_start := 0.0


func _ready() -> void:
	theme = UiTheme.make()
	UiTheme.add_press_feedback(get_tree())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_accent = Session.accent(0)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.gui_input.connect(_on_view_input)
	add_child(view)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	view.add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = UiTheme.BG
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.BLACK
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_vp.add_child(env)
	_light = DirectionalLight3D.new()
	_light.shadow_enabled = true
	_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_light.directional_shadow_max_distance = 40.0
	_light.rotation_degrees = Vector3(-40, 35, 0)
	_vp.add_child(_light)
	RenderingServer.global_shader_parameter_set("piece_light_dir", _light.transform.basis.z)
	_cam = Camera3D.new()
	_cam.fov = 40
	_vp.add_child(_cam)
	_pieces = Node3D.new()
	_vp.add_child(_pieces)
	_build_ui()
	_build()
	_place_camera()


func _ids() -> Array:
	var ids := []
	for id in CardDB.all().keys():
		var t: String = CardDB.get_card(id).type
		if t == "unit" or t == "building":
			ids.append(id)
	return ids


func _build() -> void:
	for ch in _pieces.get_children():
		ch.queue_free()
	var ids := _ids()
	var rows := ceili(float(ids.size()) / COLS)
	var origin := Vector3(-(COLS - 1) * SPACING / 2.0, 0, -(rows - 1) * SPACING / 2.0)
	for i in ids.size():
		var at := origin + Vector3((i % COLS) * SPACING, 0, (i / COLS) * SPACING)
		var tile := MeshInstance3D.new()
		tile.mesh = PieceModels.box(Vector3(SPACING, 0.14, SPACING))
		tile.position = at - Vector3(0, 0.07, 0)
		var m := ShaderMaterial.new()
		m.shader = BOARD_SHADER
		m.set_shader_parameter("base_color", Board3D.TILE_LIGHT if (i % COLS + i / COLS) % 2 == 0 else Board3D.TILE_GREY)
		tile.material_override = m
		_pieces.add_child(tile)
		var card := CardDB.get_card(ids[i])
		var piece := PieceModels.build(ids[i], _owner, _accent, card.get("token", false))
		piece.scale = Vector3.ONE * Board3D.PIECE_SCALE
		piece.position = at
		piece.rotation_degrees.y = 180
		PieceModels.set_wounded(piece, _wounded and card.type == "unit")
		_pieces.add_child(piece)
		var l := Label3D.new()
		l.text = card.name
		l.font = load("res://fonts/Outfit.ttf")
		l.font_size = 40
		l.pixel_size = 0.004
		l.outline_size = 8
		l.modulate = Color.WHITE
		l.outline_modulate = Color.BLACK
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.no_depth_test = true
		l.position = at + Vector3(0, 0.05, SPACING * 0.4)
		_pieces.add_child(l)


func _build_ui() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(24, 24)
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 70)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	bar.add_child(back)
	var side := Button.new()
	side.text = "Show black"
	side.custom_minimum_size = Vector2(220, 70)
	side.pressed.connect(func():
		_owner = 1 - _owner
		side.text = "Show white" if _owner == 1 else "Show black"
		_build())
	bar.add_child(side)
	var hurt := Button.new()
	hurt.text = "Wounded"
	hurt.toggle_mode = true
	hurt.custom_minimum_size = Vector2(200, 70)
	hurt.toggled.connect(func(on: bool):
		_wounded = on
		_build())
	bar.add_child(hurt)
	var reset := Button.new()
	reset.text = "Reset view"
	reset.custom_minimum_size = Vector2(220, 70)
	reset.pressed.connect(func():
		_yaw = 0.0; _pitch = -48.0; _dist = 13.0; _target = Vector3.ZERO
		_place_camera())
	bar.add_child(reset)
	var help := Label.new()
	help.text = "Drag to turn, right-drag or two fingers to move, wheel or pinch to zoom"
	help.add_theme_font_size_override("font_size", 20)
	help.position = Vector2(24, 104)
	add_child(help)


func _place_camera() -> void:
	_pitch = clampf(_pitch, -88.0, -8.0)
	_dist = clampf(_dist, 2.0, 30.0)
	var b := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0), EULER_ORDER_YXZ)
	_cam.position = _target + b * Vector3(0, 0, _dist)
	_cam.look_at(_target, Vector3.UP)


func _turn(rel: Vector2) -> void:
	_yaw -= rel.x * 0.3
	_pitch -= rel.y * 0.3
	_place_camera()


func _pan(rel: Vector2) -> void:
	var right := _cam.global_transform.basis.x
	var fwd := Vector3(-right.z, 0, right.x)
	_target += (-right * rel.x + fwd * rel.y) * _dist * 0.0015
	_place_camera()


func _zoom(factor: float) -> void:
	_dist *= factor
	_place_camera()


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not DisplayServer.is_touchscreen_available():
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn(event.relative)
		elif event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_pan(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.1)
	elif event is InputEventMagnifyGesture:     # trackpad pinch
		_zoom(1.0 / event.factor)
	elif event is InputEventPanGesture:         # trackpad two-finger scroll
		_pan(-event.delta * 8.0)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() == 2:
			_pinch_start = _touches.values()[0].distance_to(_touches.values()[1])
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_turn(event.relative)
		elif _touches.size() == 2:
			var d: float = _touches.values()[0].distance_to(_touches.values()[1])
			if _pinch_start > 0.0 and d > 0.0:
				_zoom(_pinch_start / d)
			_pinch_start = d
			_pan(event.relative * 0.5)
