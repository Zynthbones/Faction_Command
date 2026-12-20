class_name WinFx
extends Control
## The winning kill and the win screen (see visual-design.md, Animations).
## flash(): an accent halftone ring bursts from the kill and fades.
## show_win(): the winner's accent dots flood out and settle, then a cut-corner banner in the
## winner's colour slides in with the title and the button.

signal button_pressed

const SHADER := preload("res://shaders/halftone_burst.gdshader")

var _flash: ColorRect
var _screen: ColorRect
var _banner: PanelContainer
var _title: Label
var _button: Button
var _origin := Vector2(-1, -1)      # last flash point, where the win screen floods from


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	_flash = _burst_rect()
	_screen = _burst_rect()
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(c)
	_banner = PanelContainer.new()
	c.add_child(_banner)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	_banner.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 72)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_button = Button.new()
	_button.custom_minimum_size = Vector2(420, 100)
	_button.pressed.connect(func(): button_pressed.emit())
	v.add_child(_button)


func _burst_rect() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	r.material = m
	r.visible = false
	add_child(r)
	return r


func _diag() -> float:
	return get_viewport_rect().size.length()


## Accent halftone ring from a screen point, after delay seconds.
func flash(at: Vector2, accent: Color, delay: float) -> void:
	_origin = at
	var m := _flash.material as ShaderMaterial
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("origin", _shader_point(at))
	m.set_shader_parameter("bg", Color(0, 0, 0, 0))
	m.set_shader_parameter("fill", 0.0)
	m.set_shader_parameter("ring", 120.0)
	m.set_shader_parameter("radius", 0.0)
	m.set_shader_parameter("fade", 1.0)
	var k := maxf(Settings.anim_scale(), 0.6)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): _flash.visible = true)
	tw.set_parallel(true)
	tw.tween_method(func(r: float): m.set_shader_parameter("radius", r), 0.0, _diag() * 0.6, 0.7 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(f: float): m.set_shader_parameter("fade", f), 1.0, 0.0, 0.7 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func(): _flash.visible = false)


## The win screen. player: the winner (0 or 1), for the banner's colours. Plays at once when
## animations are off.
func show_win(title: String, button_text: String, player: int, accent: Color) -> void:
	_title.text = title
	_button.text = button_text
	var fill := Board3D._team(player)
	var edge := Board3D._team(1 - player)
	_banner.add_theme_stylebox_override("panel", HexStyleBox.new(fill, accent, 4.0, 40.0, 36.0))
	_title.add_theme_color_override("font_color", edge)
	_title.add_theme_color_override("font_outline_color", accent)
	_title.add_theme_constant_override("outline_size", 6)
	var m := _screen.material as ShaderMaterial
	m.set_shader_parameter("accent", accent)
	var at := _origin if _origin.x >= 0.0 else get_viewport_rect().size / 2.0
	m.set_shader_parameter("origin", _shader_point(at))
	m.set_shader_parameter("bg", Color(0.06, 0.06, 0.07, 0.94))
	m.set_shader_parameter("ring", 220.0)
	m.set_shader_parameter("fade", 1.0)
	_screen.visible = true
	var k := Settings.anim_scale()
	if k <= 0.0:
		m.set_shader_parameter("radius", _diag() * 1.3)
		m.set_shader_parameter("fill", 0.32)
		_banner.modulate.a = 1.0
		return
	m.set_shader_parameter("radius", 0.0)
	m.set_shader_parameter("fill", 0.32)
	_banner.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(r: float): m.set_shader_parameter("radius", r), 0.0, _diag() * 1.3, 0.9 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# The banner drops in from above once the flood has mostly passed.
	tw.tween_property(_banner, "modulate:a", 1.0, 0.18 * k).set_delay(0.45 * k)
	tw.tween_method(_drop_banner, -140.0, 0.0, 0.3 * k).set_delay(0.45 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _drop_banner(y: float) -> void:
	# Centred like the CenterContainer would, plus the drop.
	_banner.position = (_banner.get_parent() as Control).size / 2.0 - _banner.size / 2.0 + Vector2(0, y)


func hide_win() -> void:
	_screen.visible = false


## A canvas point in the framebuffer pixels the shader's FRAGCOORD uses (differs under stretch).
func _shader_point(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p
