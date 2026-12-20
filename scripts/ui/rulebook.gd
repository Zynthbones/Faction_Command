class_name Rulebook
extends Control
## Full-screen in-game rulebook: section tabs on the left, the text on the right.
## Underlined terms show their tooltip when tapped.

var _text: RichTextLabel
var _tabs: Array[Button] = []
var _section := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.07, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 32)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	m.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Label.new()
	t.text = "Rulebook"
	t.add_theme_font_size_override("font_size", 52)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(220, 76)
	close.pressed.connect(func(): visible = false; Tips.hide_tip())
	head.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	v.add_child(body)

	var tab_scroll := ScrollContainer.new()
	tab_scroll.custom_minimum_size = Vector2(380, 0)
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(tab_scroll)
	var tabs := VBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 8)
	tab_scroll.add_child(tabs)
	for i in HelpText.SECTIONS.size():
		var b := Button.new()
		b.text = HelpText.SECTIONS[i][0]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 68)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_section.bind(i))
		tabs.add_child(b)
		_tabs.append(b)

	var page := PanelContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", HexStyleBox.new(Color(0.09, 0.09, 0.1), Color(0.4, 0.4, 0.4), 2.0, 20.0, 28.0))
	body.add_child(page)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.add_theme_font_size_override("normal_font_size", 28)
	_text.add_theme_font_size_override("bold_font_size", 28)
	_text.add_theme_color_override("default_color", UiTheme.SOFT_WHITE)
	_text.add_theme_constant_override("line_separation", 8)
	_text.meta_clicked.connect(func(meta): Tips.show_text(self, HelpText.tip(str(meta)), get_global_mouse_position()))
	page.add_child(_text)
	show_section(0)


func open(section := -1) -> void:
	visible = true
	if section >= 0:
		show_section(section)


func show_section(i: int) -> void:
	_section = i
	for j in _tabs.size():
		_tabs[j].set_pressed_no_signal(j == i)
	_text.text = "[font_size=40]%s[/font_size]\n\n%s" % [HelpText.SECTIONS[i][0], HelpText.linkify(HelpText.SECTIONS[i][1])]
	_text.scroll_to_line(0)
