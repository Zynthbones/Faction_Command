class_name SettingsPanel
extends Control
## Full-screen settings page (main menu and in game). Choices save at once (see Settings).

var _speed_btns: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.07, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HexStyleBox.new(Color(0.06, 0.06, 0.07), Color.WHITE, 3.0, 24.0, 32.0))
	c.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	panel.add_child(v)
	var t := Label.new()
	t.text = "Settings"
	t.add_theme_font_size_override("font_size", 52)
	v.add_child(t)

	var l := Label.new()
	l.text = "Animation speed"
	l.add_theme_font_size_override("font_size", 30)
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var group := ButtonGroup.new()
	for i in Settings.ANIM_SPEEDS.size():
		var b := Button.new()
		b.text = Settings.ANIM_SPEEDS[i][0]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(170, 76)
		b.pressed.connect(_pick_speed.bind(i))
		row.add_child(b)
		_speed_btns.append(b)
	Tips.attach(row, "How long moves, attacks, draws and discards take to animate. Off shows each change at once.")

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(0, 76)
	close.pressed.connect(func(): visible = false; Tips.hide_tip())
	v.add_child(close)
	_sync()


func open() -> void:
	visible = true
	_sync()


func _pick_speed(i: int) -> void:
	Settings.anim_speed = i
	Settings.save()
	_sync()


func _sync() -> void:
	Settings.load_once()
	for i in _speed_btns.size():
		_speed_btns[i].button_pressed = i == Settings.anim_speed
