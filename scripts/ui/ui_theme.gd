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


## Buttons shrink a little while held down, and buttons and panels get a drifting drop-shadow
## border. Call once per screen; it hooks every Button and PanelContainer added from then on.
static func add_press_feedback(tree: SceneTree) -> void:
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


static func _on_node_added(n: Node) -> void:
	if (n is Button or n is PanelContainer) and not n.has_meta("shadow_edge") and not (n is ShadowEdge):
		n.set_meta("shadow_edge", true)
		n.add_child.call_deferred(ShadowEdge.new())
	if n is Button and not n.has_meta("press_fx"):
		var b: Button = n
		b.set_meta("press_fx", true)
		b.button_down.connect(_squash.bind(b, 0.93))
		b.button_down.connect(Sfx.play_tick)
		b.button_up.connect(_squash.bind(b, 1.0))


static func _squash(b: Button, to: float) -> void:
	if not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE * to, 0.08)
