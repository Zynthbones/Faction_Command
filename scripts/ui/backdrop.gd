class_name Backdrop
extends ColorRect
## Full-screen moving halftone background (shaders/background.gdshader).
## Sweeps use both players' accent colours, read from Session so menu picks show at once.

const SHADER := preload("res://shaders/background.gdshader")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("bg", UiTheme.BG)
	material = m
	_update_accents()


func _process(_delta: float) -> void:
	_update_accents()


func _update_accents() -> void:
	var m := material as ShaderMaterial
	m.set_shader_parameter("accent_a", Session.accent(0))
	m.set_shader_parameter("accent_b", Session.accent(1))
