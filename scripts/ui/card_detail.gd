class_name CardDetail
extends VBoxContainer
## Shows one card: its movement pattern (units), its piece slowly turning, and its text.

const TURN_SPEED := 0.5           # radians per second

var pattern_view: PatternView
var label: RichTextLabel
var default_owner := 0            # whose colours a hand card's piece uses
var _preview: SubViewportContainer
var _preview_vp: SubViewport
var _piece: Node3D

func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	pattern_view = PatternView.new()
	pattern_view.custom_minimum_size = Vector2(220, 220)
	row.add_child(pattern_view)
	_preview = SubViewportContainer.new()
	_preview.stretch = true
	_preview.custom_minimum_size = Vector2(220, 220)
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_preview)
	_preview_vp = SubViewport.new()
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = true
	_preview_vp.msaa_3d = Viewport.MSAA_4X
	_preview.add_child(_preview_vp)
	var cam := Camera3D.new()
	cam.fov = 30
	_preview_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.9, 3.1), Vector3(0, 0.55, 0), Vector3.UP)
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
	pattern_view.team = maxi(owner, 0)
	pattern_view.visible = card.type == "unit"
	pattern_view.queue_redraw()
	_show_piece(card, wounded, owner if owner >= 0 else default_owner)

func clear() -> void:
	label.text = ""
	pattern_view.pattern = []
	pattern_view.queue_redraw()
	_show_piece({}, false, 0)


func _show_piece(card: Dictionary, wounded: bool, owner: int) -> void:
	if _piece:
		_piece.queue_free()
		_piece = null
	_preview.visible = not card.is_empty() and card.type != "action"
	if not _preview.visible:
		return
	_piece = PieceModels.build(card.id, owner, Session.accent(owner))
	_piece.scale = Vector3.ONE * 1.5
	PieceModels.set_wounded(_piece, wounded)
	_preview_vp.add_child(_piece)


func _process(delta: float) -> void:
	if _piece:
		_piece.rotation.y += TURN_SPEED * delta
