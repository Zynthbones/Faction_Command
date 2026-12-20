class_name Settings
extends RefCounted
## Player settings, saved to user://settings.cfg. Static, like Session.

const PATH := "user://settings.cfg"
## Animation speed choices: [name, time multiplier]. 0 turns animations off.
const ANIM_SPEEDS := [["Slow", 1.6], ["Normal", 1.0], ["Fast", 0.6], ["Off", 0.0]]

static var anim_speed := 1          # index into ANIM_SPEEDS
static var volume := 0.8            # 0..1, master sound volume
static var shake := 1.0             # 0..1, screen shake, wounded shake and threat quiver
static var force_off := false       # tests and screenshots set this; never saved
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		anim_speed = clampi(int(cf.get_value("anim", "speed", 1)), 0, ANIM_SPEEDS.size() - 1)
		volume = clampf(float(cf.get_value("sound", "volume", 0.8)), 0.0, 1.0)
		shake = clampf(float(cf.get_value("anim", "shake", 1.0)), 0.0, 1.0)
	apply_volume()


static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("anim", "speed", anim_speed)
	cf.set_value("anim", "shake", shake)
	cf.set_value("sound", "volume", volume)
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


## Sets the master bus to the saved volume.
static func apply_volume() -> void:
	AudioServer.set_bus_mute(0, volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))


## Screen shake strength, 0..1 (0 when animations are off).
static func shake_scale() -> float:
	load_once()
	return shake if anim_scale() > 0.0 else 0.0
