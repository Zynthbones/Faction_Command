class_name Tips
extends CanvasLayer
## Touch-friendly tooltips. Touch and hold a control (or rest the pointer on it on a computer)
## to show its tip in a cut-corner box. A tap anywhere hides it.
## Usage: Tips.attach(button, "What this does."), or Tips.show_text("...", position).

const HOLD_TIME := 0.45
const HOVER_TIME := 0.6
const MOVE_SLOP := 24.0
const MAX_W := 520.0

static var _inst: Tips

var _panel: PanelContainer
var _label: RichTextLabel
var _hold_token := 0
var _press_pos := Vector2.ZERO
var _swallow: Control = null


static func instance(from: Node) -> Tips:
	if _inst == null or not is_instance_valid(_inst):
		_inst = Tips.new()
		from.get_tree().root.add_child.call_deferred(_inst)
	return _inst


## Gives a control a tip. Calling again replaces the text.
static func attach(c: Control, text: String) -> void:
	c.set_meta("tip", text)
	if c.has_meta("tip_hooked"):
		return
	c.set_meta("tip_hooked", true)
	c.gui_input.connect(func(e): instance(c)._on_input(c, e))
	if not OS.has_feature("mobile"):
		c.mouse_entered.connect(func(): instance(c)._on_hover(c))
		c.mouse_exited.connect(func(): instance(c)._on_unhover(c))


static func show_text(from: Node, text: String, at: Vector2) -> void:
	instance(from)._show(text, at)


static func hide_tip() -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._hide()


func _init() -> void:
	layer = 100
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.make()
	_panel.add_theme_stylebox_override("panel", HexStyleBox.new(Color(0.04, 0.04, 0.05, 0.97), UiTheme.SOFT_WHITE, 2.0, 10.0, 12.0))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(MAX_W, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("normal_font_size", 22)
	_label.add_theme_font_size_override("bold_font_size", 22)
	_label.add_theme_color_override("default_color", UiTheme.SOFT_WHITE)
	_panel.add_child(_label)


func _input(e: InputEvent) -> void:
	# Any new press hides the tip (the press itself still goes through).
	if e is InputEventMouseButton and e.pressed and _panel.visible:
		_hide()


func _on_input(c: Control, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_hold_token += 1
			_press_pos = e.global_position
			var token := _hold_token
			if not c.is_inside_tree():
				return
			# The tip layer may not be in the tree yet (it is added deferred), so time with the control's tree.
			c.get_tree().create_timer(HOLD_TIME).timeout.connect(func():
				if token == _hold_token and is_instance_valid(c) and c.is_visible_in_tree():
					_swallow = c
					_show(c.get_meta("tip", ""), c.get_global_rect().get_center()))
		else:
			_hold_token += 1
			if _swallow == c:
				# A long press shows the tip instead of pressing the button.
				_swallow = null
				c.accept_event()
				if c is BaseButton:
					c.set_pressed_no_signal(c.button_pressed)
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if e.global_position.distance_to(_press_pos) > MOVE_SLOP:
			_hold_token += 1   # dragging (scrolling the hand), not holding


func _on_hover(c: Control) -> void:
	_hold_token += 1
	var token := _hold_token
	if not c.is_inside_tree():
		return
	c.get_tree().create_timer(HOVER_TIME).timeout.connect(func():
		if token == _hold_token and is_instance_valid(c) and c.is_visible_in_tree():
			_show(c.get_meta("tip", ""), c.get_global_rect().get_center()))


func _on_unhover(_c: Control) -> void:
	_hold_token += 1
	if _swallow == null:
		_hide()


func _show(text: String, at: Vector2) -> void:
	if text == "":
		return
	_label.text = text
	_panel.visible = true
	_panel.reset_size()
	if not is_inside_tree():
		await tree_entered
	await get_tree().process_frame
	_panel.reset_size()
	var vp := _panel.get_viewport_rect().size
	var s := _panel.size
	# Prefer above the finger so it is not hidden under it.
	var pos := Vector2(at.x - s.x / 2.0, at.y - s.y - 40.0)
	if pos.y < 8.0:
		pos.y = at.y + 40.0
	pos.x = clampf(pos.x, 8.0, vp.x - s.x - 8.0)
	pos.y = clampf(pos.y, 8.0, vp.y - s.y - 8.0)
	_panel.position = pos


func _hide() -> void:
	_panel.visible = false
