class_name SettingsPanel
extends Control
## Full-screen settings page (main menu and in game). Choices save at once (see Settings).

var _speed_btns: Array[Button] = []
var _volume: HSlider
var _shake: HSlider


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

	_volume = _slider(v, "Sound volume", Settings.volume, func(x: float):
		Settings.volume = x
		Settings.apply_volume()
		Settings.save()
		Sfx.play_note(2))
	Tips.attach(_volume, "How loud the game's sounds are. All the way left is silent.")
	_shake = _slider(v, "Screen shake", Settings.shake, func(x: float):
		Settings.shake = x
		Settings.save())
	Tips.attach(_shake, "How hard the board jolts on kills, how much wounded pieces shake, and how much threatened pieces quiver.")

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
	_volume.set_value_no_signal(Settings.volume * 100.0)
	_shake.set_value_no_signal(Settings.shake * 100.0)


## A labelled 0-100 slider with a straight track and a square grabber (no curves).
## on_change gets 0..1 when the player lets go or steps it with keys.
func _slider(parent: Control, title: String, value: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", 30)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = value * 100.0
	s.custom_minimum_size = Vector2(420, 60)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.25, 0.25, 0.26)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var filled := StyleBoxFlat.new()
	filled.bg_color = Session.accent(0)
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", filled)
	s.add_theme_stylebox_override("grabber_area_highlight", filled)
	var knob := _square_icon(30, UiTheme.SOFT_WHITE)
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", _square_icon(30, Color.WHITE))
	row.add_child(s)
	var num := Label.new()
	num.custom_minimum_size = Vector2(70, 0)
	num.text = str(int(s.value))
	row.add_child(num)
	s.value_changed.connect(func(x: float): num.text = str(int(x)))
	s.drag_ended.connect(func(_changed: bool): on_change.call(s.value / 100.0))
	s.value_changed.connect(func(x: float):
		if not s.has_meta("dragging"):
			on_change.call(x / 100.0))
	s.drag_started.connect(func(): s.set_meta("dragging", true))
	s.drag_ended.connect(func(_c: bool): s.remove_meta("dragging"))
	return s


## A filled square with a black outline, for slider grabbers.
static func _square_icon(px: int, col: Color) -> Texture2D:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	img.fill_rect(Rect2i(3, 3, px - 6, px - 6), col)
	return ImageTexture.create_from_image(img)
