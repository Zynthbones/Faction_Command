class_name Coach
extends Control
## The tutorial's speech box plus a pulsing cut-corner frame around whatever it points at.

signal next_pressed
signal back_pressed
signal quit_pressed

var accent := Color("00f0ff")
var frames: Array = []            # Rect2s in screen space to outline (what to tap next)
var _panel: PanelContainer
var _step: Label
var _text: RichTextLabel
var _next: Button
var _back: Button
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", HexStyleBox.new(Color(0.04, 0.04, 0.05, 0.97), accent, 3.0, 16.0, 18.0))
	_panel.custom_minimum_size = Vector2(800, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	_step = Label.new()
	_step.add_theme_font_size_override("font_size", 20)
	_step.add_theme_color_override("font_color", accent)
	v.add_child(_step)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(760, 0)
	_text.add_theme_font_size_override("normal_font_size", 24)
	_text.add_theme_font_size_override("bold_font_size", 24)
	_text.add_theme_color_override("default_color", UiTheme.SOFT_WHITE)
	_text.meta_clicked.connect(func(meta): Tips.show_text(self, HelpText.tip(str(meta)), get_global_mouse_position()))
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var quit := Button.new()
	quit.text = "Leave tutorial"
	quit.custom_minimum_size = Vector2(0, 60)
	quit.pressed.connect(func(): quit_pressed.emit())
	row.add_child(quit)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_back = Button.new()
	_back.text = "Back"
	_back.custom_minimum_size = Vector2(160, 60)
	_back.pressed.connect(func(): back_pressed.emit())
	row.add_child(_back)
	_next = Button.new()
	_next.text = "Next"
	_next.custom_minimum_size = Vector2(200, 60)
	_next.pressed.connect(func(): next_pressed.emit())
	row.add_child(_next)


## at: where to put the box (its top-left, in screen space). show_back: Back is usable (it is
## always shown, greyed out on the first step).
func say(step: String, text: String, show_next: bool, at := Vector2(-1, -1), next_text := "Next", show_back := false) -> void:
	_step.text = step
	_text.text = HelpText.linkify(text)
	_back.disabled = not show_back    # always shown beside Next so it is easy to find
	_next.visible = show_next
	_next.text = next_text
	_panel.reset_size()
	if at.x >= 0:
		_panel.position = at
	queue_redraw()


func panel_height() -> float:
	_panel.reset_size()
	return _panel.get_combined_minimum_size().y


func panel_rect() -> Rect2:
	return _panel.get_global_rect()


func _process(d: float) -> void:
	_t += d
	if not frames.is_empty():
		queue_redraw()


func _draw() -> void:
	for f in frames:
		_frame(f)


func _frame(rect: Rect2) -> void:
	var r := rect.grow(6.0 + 4.0 * sin(_t * 4.0))
	r.position -= get_global_rect().position
	var c := minf(14.0, r.size.y / 2.0)
	var p := r.position
	var s := r.size
	var pts := PackedVector2Array([
		p + Vector2(c, 0), p + Vector2(s.x - c, 0), p + Vector2(s.x, c), p + Vector2(s.x, s.y - c),
		p + Vector2(s.x - c, s.y), p + Vector2(c, s.y), p + Vector2(0, s.y - c), p + Vector2(0, c), p + Vector2(c, 0)])
	var col := accent
	col.a = 0.6 + 0.4 * sin(_t * 4.0)
	draw_polyline(pts, Color(0, 0, 0, col.a), 8.0, true)
	draw_polyline(pts, col, 4.0, true)
