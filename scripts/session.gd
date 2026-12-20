class_name Session
extends RefCounted
## Carries choices between screens (which decks were picked). Static, so no autoload is needed.

static var decks: Array = [[], []]
static var deck_names: Array = ["", ""]
static var ai: Array = [false, true]
static var ai_delay := 0.8
