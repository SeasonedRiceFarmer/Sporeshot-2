extends Node
# Background music (autoload "Music"). Music.play(&"fight") crossfades to a track;
# Music.stop() fades out. It plays through a "Music" bus that sits quieter than the
# sound effects and softens the chiptune treble, and Music.duck() dips it briefly so a
# big hit or knockout punches through.

const V := "res://assets/vendor/Retro_Game_Music_Pack/"
const TRACKS := {
	&"fight": "level2.ogg",
	&"final": "level1.ogg",  # last wave: faster and busier
	&"victory": "ending.ogg",
}
const BUS := &"Music"
const VOLUME_DB := -14.0  ## overall music level; the effects sit on top of this
const FADE := 0.8  ## seconds for crossfades

var _a: AudioStreamPlayer  # two players so tracks can crossfade
var _b: AudioStreamPlayer
var current := &""
var user_db := 0.0  # the player's music volume (pause menu), on top of VOLUME_DB
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps playing on the paused game over screen
	_make_bus()
	_a = _make_player()
	_b = _make_player()


## Crossfade to a track (does nothing if it's already playing).
func play(track: StringName) -> void:
	if track == current and _a.playing:
		return
	current = track
	var stream: AudioStream = load(V + TRACKS[track])
	stream.loop = true  # every track in the pack loops seamlessly
	var old := _a
	_a = _b
	_b = old
	_a.stream = stream
	_a.volume_db = -40.0
	_a.play()
	var t := create_tween().set_parallel()
	t.tween_property(_a, "volume_db", 0.0, FADE)
	if _b.playing:
		t.tween_property(_b, "volume_db", -40.0, FADE)
		t.chain().tween_callback(_b.stop)


func stop(fade := FADE) -> void:
	current = &""
	for p in [_a, _b]:
		if p.playing:
			var t := create_tween()
			t.tween_property(p, "volume_db", -40.0, fade)
			t.tween_callback(p.stop)


## Set the player's music volume, 0..1 (0 mutes). Used by the Volume settings.
func set_user_volume(level: float) -> void:
	user_db = Volume.to_db(level)
	var i := AudioServer.get_bus_index(BUS)
	if _duck_tween:
		_duck_tween.kill()
	AudioServer.set_bus_volume_db(i, VOLUME_DB + user_db)
	AudioServer.set_bus_mute(i, level <= 0.0)


## Dip the music for a moment (amount in dB) so a big sound effect stands out.
func duck(amount := 6.0, hold := 0.15, release := 0.5) -> void:
	var i := AudioServer.get_bus_index(BUS)
	var base := VOLUME_DB + user_db
	if _duck_tween:
		_duck_tween.kill()
	AudioServer.set_bus_volume_db(i, base - amount)
	_duck_tween = create_tween()
	_duck_tween.tween_interval(hold)
	_duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(i, v), base - amount, base, release)


func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	add_child(p)
	return p


# Music bus: quieter than the effects, with the buzzy top end turned down.
func _make_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return  # already set up in the editor's bus layout
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")
	AudioServer.set_bus_volume_db(i, VOLUME_DB)
	var shelf := AudioEffectHighShelfFilter.new()
	shelf.cutoff_hz = 3000.0
	shelf.gain = 0.4  # about -8 dB above the cutoff
	AudioServer.add_bus_effect(i, shelf)
