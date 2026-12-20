extends Node2D
## Placeholder start scene. Replaced once the rules are written.

func _ready() -> void:
	var label := Label.new()
	label.text = "Card Board Game: scaffold OK"
	label.position = Vector2(40, 40)
	add_child(label)
