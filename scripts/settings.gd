class_name Settings
extends RefCounted
## Player settings, saved to user://settings.cfg. Static, like Session.

const PATH := "user://settings.cfg"
## Animation speed choices: [name, time multiplier]. 0 turns animations off.
const ANIM_SPEEDS := [["Slow", 1.6], ["Normal", 1.0], ["Fast", 0.6], ["Off", 0.0]]

static var anim_speed := 1          # index into ANIM_SPEEDS
static var force_off := false       # tests and screenshots set this; never saved
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		anim_speed = clampi(int(cf.get_value("anim", "speed", 1)), 0, ANIM_SPEEDS.size() - 1)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("anim", "speed", anim_speed)
	cf.save(PATH)


## Multiplier for animation times. 0 means skip animations (also when headless or in tests).
static func anim_scale() -> float:
	load_once()
	if force_off or DisplayServer.get_name() == "headless":
		return 0.0
	return ANIM_SPEEDS[anim_speed][1]


static func anim_name() -> String:
	load_once()
	return ANIM_SPEEDS[anim_speed][0]
