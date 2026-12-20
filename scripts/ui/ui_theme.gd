class_name UiTheme
extends RefCounted
## One theme for every screen: greys, soft white and black, cut-corner boxes, Outfit font.

const BG := Color(0.14, 0.14, 0.15)
const SOFT_WHITE := Color(0.93, 0.92, 0.9)


static func make(accent := Color("00f0ff")) -> Theme:
	var t := Theme.new()
	t.default_font = load("res://fonts/Outfit.ttf")
	t.default_font_size = 26
	var normal := HexStyleBox.new(Color(0.1, 0.1, 0.11), Color(0.55, 0.55, 0.55), 2.0)
	var hover := HexStyleBox.new(Color(0.17, 0.17, 0.18), SOFT_WHITE, 2.0)
	var pressed := HexStyleBox.new(SOFT_WHITE, accent, 3.0)
	var disabled := HexStyleBox.new(Color(0.1, 0.1, 0.11, 0.6), Color(0.3, 0.3, 0.3), 1.5)
	var focus := HexStyleBox.new(Color(0, 0, 0, 0), accent, 2.0)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, SOFT_WHITE)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.BLACK)
		t.set_color("font_hover_pressed_color", type, Color.BLACK)
		t.set_color("font_disabled_color", type, Color(0.45, 0.45, 0.45))
		t.set_color("font_focus_color", type, SOFT_WHITE)
	var panel := HexStyleBox.new(Color(0.09, 0.09, 0.1), Color(0.4, 0.4, 0.4), 2.0, 16.0, 16.0)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupMenu", panel)
	t.set_stylebox("normal", "LineEdit", HexStyleBox.new(Color(0.08, 0.08, 0.09), Color(0.55, 0.55, 0.55), 2.0))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "Label", SOFT_WHITE)
	t.set_color("default_color", "RichTextLabel", Color(0.8, 0.8, 0.8))
	return t
