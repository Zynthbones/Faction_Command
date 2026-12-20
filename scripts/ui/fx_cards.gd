class_name FxCards
extends Control
## Flat cards flying between the hands and the board (2D, over the whole game screen).
## A card on its "under" leg is drawn below everything (z_index -1), so the 3D board hides it:
## it looks like it slides out from, or tucks in, under the board. The Backdrop sits lower still.

var board: Board3D
var hand: HandView
var icons: PieceIcons
var hand_owner := 0          # whose hand is shown at the bottom (the other one is the face-down row)

const Z_UNDER := -1
const Z_OVER := 20


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Where a player's hand is on screen.
func hand_point(player: int) -> Vector2:
	if player == hand_owner and hand:
		var r := hand.get_global_rect()
		return Vector2(board.get_global_rect().get_center().x, r.end.y - CardFace.REST / 2.0 - 10.0)
	if hand and hand.opp_backs:
		return hand.opp_backs.get_global_rect().get_center()
	return Vector2.ZERO


## Playing a card: it flies from the hand to its square and shrinks as it lands.
func fly_play(player: int, card_id: String, to: Vector2, delay: float, dur: float) -> void:
	var c := _card(player, card_id, player == hand_owner)
	c.position = hand_point(player)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(c.show)
	tw.set_parallel(true)
	tw.tween_property(c, "position", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * 0.35, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(c.queue_free)


## Action card: flies to the middle of the board, spins and folds away to nothing.
func fly_action(player: int, card_id: String, to: Vector2, delay: float, dur: float) -> void:
	var c := _card(player, card_id, true)
	c.position = hand_point(player)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(c.show)
	tw.tween_property(c, "position", to, dur * 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(c, "scale", Vector2(0.02, 1.3), dur * 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "rotation", PI / 4.0, dur * 0.45)
	tw.chain().tween_callback(c.queue_free)


## Draw: a card slides out from under the board on the player's side and flies into the hand.
func draw_card(player: int, delay: float, dur: float) -> void:
	var path := board.under_board_path(player)
	var c := _card(player, "", false)
	c.position = path[0]
	c.scale = Vector2.ONE * 0.5
	c.z_index = Z_UNDER
	_hold(player, 1)
	var to := hand_point(player)
	if player == hand_owner and hand:
		to = hand.slot_point(hand.hand_size() - hand.hide_new, to)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(c.show)
	tw.tween_property(c, "position", path[1], dur * 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): c.z_index = Z_OVER)
	tw.set_parallel(true)
	tw.tween_property(c, "position", to, dur * 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, dur * 0.55)
	tw.chain().tween_callback(func(): _hold(player, -1); c.queue_free())


## Discard: the reverse of a draw, from the hand around the board's edge and under it.
func discard_card(player: int, card_id: String, delay: float, dur: float) -> void:
	var path := board.under_board_path(player)
	var c := _card(player, card_id, true)
	c.position = hand_point(player)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(c.show)
	tw.set_parallel(true)
	tw.tween_property(c, "position", path[1], dur * 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * 0.6, dur * 0.5)
	tw.chain().tween_callback(func(): c.z_index = Z_UNDER)
	tw.set_parallel(true)
	tw.tween_property(c, "position", path[0], dur * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "scale", Vector2.ONE * 0.4, dur * 0.5)
	tw.chain().tween_callback(c.queue_free)


## Hides the newest card(s) in a hand while a drawn card is still on its way.
func _hold(player: int, n: int) -> void:
	if not hand:
		return
	if player == hand_owner:
		hand.hide_new = maxi(0, hand.hide_new + n)
	elif hand.opp_backs:
		hand.opp_backs.in_flight = maxi(0, hand.opp_backs.in_flight + n)
		hand.opp_backs.queue_redraw()


func _card(player: int, card_id: String, face_up: bool) -> FlyCard:
	var c := FlyCard.new()
	c.player = player
	c.face_up = face_up and card_id != ""
	if c.face_up and icons:
		c.icon = icons.icon(card_id, player)
	c.z_index = Z_OVER
	c.visible = false
	add_child(c)
	return c


## One flying card: a face-up octagon with the piece icon, or a face-down back in the owner's colour.
class FlyCard:
	extends Node2D
	var player := 0
	var face_up := false
	var icon: Texture2D
	const S := 120.0

	func _draw() -> void:
		var pts := CardFace.octagon(Vector2.ZERO, S, S)
		var fill := CardFace.FACE if face_up else Board3D._team(player)
		var edge := CardFace.EDGE if face_up else Board3D._team(1 - player)
		draw_colored_polygon(pts, fill)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, edge, 3.0)
		if face_up and icon:
			var sz := Vector2(CardFace.ICON, CardFace.ICON)
			draw_texture_rect(icon, Rect2(-sz / 2.0, sz), false)
