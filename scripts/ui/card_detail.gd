class_name CardDetail
extends VBoxContainer
## Shows one card: its movement pattern (units) and its text.

var pattern_view: PatternView
var label: RichTextLabel

func _init() -> void:
	pattern_view = PatternView.new()
	pattern_view.custom_minimum_size = Vector2(260, 260)
	add_child(pattern_view)
	label = RichTextLabel.new()
	label.bbcode_enabled = true
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", 22)
	label.add_theme_font_size_override("bold_font_size", 26)
	label.meta_clicked.connect(func(meta): Tips.show_text(self, HelpText.tip(str(meta)), get_global_mouse_position()))
	add_child(label)

func show_card(card: Dictionary, wounded := false, owner := -1) -> void:
	var s := "[b]%s[/b]  (%s)\n" % [card.name, card.title if card.type == "unit" else card.type.capitalize()]
	if owner >= 0:
		s += "Player %d%s\n" % [owner + 1, "  ([url=wounded]wounded[/url])" if wounded else ""]
	if card.type == "unit":
		s += "[url=offense]Offense[/url] %d   [url=defense]Defense[/url] %d\n" % [card.off, card.def]
	s += "\n" + HelpText.linkify(card.text)
	if card.notes != "":
		s += "\n\n[color=#fff200]Note: %s[/color]" % card.notes
	label.text = s
	pattern_view.pattern = card.pattern
	pattern_view.accent = Session.accent(maxi(owner, 0))
	pattern_view.visible = card.type == "unit"
	pattern_view.queue_redraw()

func clear() -> void:
	label.text = ""
	pattern_view.pattern = []
	pattern_view.queue_redraw()
