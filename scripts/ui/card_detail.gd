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
	add_child(label)

func show_card(card: Dictionary, wounded := false, owner := -1) -> void:
	var s := "[b]%s[/b]  (%s)\n" % [card.name, card.title if card.type == "unit" else card.type.capitalize()]
	if owner >= 0:
		s += "Player %d%s\n" % [owner + 1, "  (wounded)" if wounded else ""]
	if card.type == "unit":
		s += "Offense %d   Defense %d\n" % [card.off, card.def]
	s += "\n" + card.text
	if card.type == "building":
		s += "\n\n[i]Building effects are not built yet.[/i]"
	elif card.type == "action":
		s += "\n\n[i]Action effects are not built yet.[/i]"
	elif card.id != "bug":
		s += "\n\n[i]Abilities are not built yet; movement works.[/i]"
	if card.notes != "":
		s += "\n\n[color=#e0a800]Note: %s[/color]" % card.notes
	label.text = s
	pattern_view.pattern = card.pattern
	pattern_view.visible = card.type == "unit"
	pattern_view.queue_redraw()

func clear() -> void:
	label.text = ""
	pattern_view.pattern = []
	pattern_view.queue_redraw()
