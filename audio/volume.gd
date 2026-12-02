extends Node
# Player volume settings (autoload "Volume", after Sfx and Music so their buses exist).
# Music and sound effects each go 0..1, are saved to user://settings.cfg and applied
# on start. The pause menu's sliders call set_music() / set_sfx() and save().

const PATH := "user://settings.cfg"

var music := 1.0
var sfx := 1.0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		music = clampf(cfg.get_value("audio", "music", music), 0.0, 1.0)
		sfx = clampf(cfg.get_value("audio", "sfx", sfx), 0.0, 1.0)
	set_music(music)
	set_sfx(sfx)


func set_music(level: float) -> void:
	music = clampf(level, 0.0, 1.0)
	Music.set_user_volume(music)


func set_sfx(level: float) -> void:
	sfx = clampf(level, 0.0, 1.0)
	var i := AudioServer.get_bus_index(Sfx.BUS)
	AudioServer.set_bus_volume_db(i, to_db(sfx))
	AudioServer.set_bus_mute(i, sfx <= 0.0)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)
	cfg.save(PATH)


## Slider 0..1 to dB. Squared so the slider feels even to the ear (half way is about -12 dB).
static func to_db(level: float) -> float:
	return linear_to_db(level * level) if level > 0.0 else -80.0
