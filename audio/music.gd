extends Node
# Background music (autoload "Music"). Music.play(&"fight") crossfades to a track;
# Music.stop() fades out. It plays through a "Music" bus that sits quieter than the
# sound effects and softens the chiptune treble, and Music.duck() dips it briefly so a
# big hit or knockout punches through. Music.muffle(true) makes it sound like it's
# coming from another room (used by the pause menu). Music.play_ambience() loops a
# background sound (the victory crowd) on a "Crowd" bus that makes it sound distant and
# faint: muffled, echoing, and quiet under the music.

const V := "res://assets/vendor/Retro_Game_Music_Pack/"
const TRACKS := {
	&"fight": "level2.ogg",
	&"final": "level1.ogg",  # last wave: faster and busier
	&"victory": "ending.ogg",
	&"title": "title.ogg",
	&"ceremony": "res://assets/vendor/DizzyCrow_Piano/valentin.ogg",  # victory ceremony piano
}
const BUS := &"Music"
const VOLUME_DB := -14.0  ## overall music level; the effects sit on top of this
const FADE := 0.8  ## seconds for crossfades
const MUFFLED_HZ := 650.0  ## low-pass cutoff while muffled; lower = more muffled
const OPEN_HZ := 20000.0  ## cutoff with the filter wide open (no audible effect)
const MUFFLE_TIME := 0.3  ## seconds to sweep in or out
const CROWD_BUS := &"Crowd"
const CROWD_HZ := 4000.0  ## the crowd's low-pass: just takes the edge off, the cheering itself gets through

var _a: AudioStreamPlayer  # two players so tracks can crossfade
var _b: AudioStreamPlayer
var current := &""
var user_db := 0.0  # the player's music volume (pause menu), on top of VOLUME_DB
var _duck_tween: Tween
var _lowpass: AudioEffectLowPassFilter
var _muffle_tween: Tween
var _muffled := false
var _ambience: AudioStreamPlayer
var _ambience_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps playing on the paused game over screen
	_make_bus()
	_add_lowpass()
	_a = _make_player()
	_b = _make_player()
	_make_crowd_bus()
	_ambience = _make_player()
	_ambience.bus = CROWD_BUS


## Crossfade to a track (does nothing if it's already playing). from = seconds into the
## track to start at (it still loops back to the very start).
func play(track: StringName, from := 0.0) -> void:
	if track == current and _a.playing:
		return
	current = track
	var path: String = TRACKS[track]
	var stream: AudioStream = load(path if path.begins_with("res://") else V + path)
	stream.loop = true  # every track in the pack loops seamlessly
	var old := _a
	_a = _b
	_b = old
	_a.stream = stream
	_a.volume_db = -40.0
	_a.play(from)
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


## Loop a background sound on the Crowd bus (distant and faint), fading in. volume_db is
## on top of the bus's own quietness. Replaces whatever ambience was playing.
func play_ambience(path: String, volume_db := -6.0, fade := 2.5) -> void:
	var stream: AudioStream = load(path)
	stream.loop = true
	if _ambience_tween:
		_ambience_tween.kill()
	_ambience.stream = stream
	_ambience.volume_db = -40.0
	_ambience.play()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", volume_db, fade).set_ease(Tween.EASE_OUT)


func stop_ambience(fade := 1.0) -> void:
	if _ambience_tween:
		_ambience_tween.kill()
	if not _ambience.playing:
		return
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", -40.0, fade)
	_ambience_tween.tween_callback(_ambience.stop)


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


## Sweep a low-pass filter in (true) or out (false) so the music sounds muffled.
func muffle(on: bool) -> void:
	if on == _muffled:
		return
	_muffled = on
	var i := AudioServer.get_bus_index(BUS)
	var lp := AudioServer.get_bus_effect_count(i) - 1  # added last in _add_lowpass()
	if _muffle_tween:
		_muffle_tween.kill()
	if on:
		AudioServer.set_bus_effect_enabled(i, lp, true)
	# Sweep in log space so it sounds even (ears hear pitch on a log scale).
	var from := log(_lowpass.cutoff_hz)
	var to := log(MUFFLED_HZ if on else OPEN_HZ)
	_muffle_tween = create_tween().set_ignore_time_scale(true)
	_muffle_tween.tween_method(func(v): _lowpass.cutoff_hz = exp(v), from, to, MUFFLE_TIME) 		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not on:  # fully open again: switch the filter off
		_muffle_tween.tween_callback(AudioServer.set_bus_effect_enabled.bind(i, lp, false))


func _add_lowpass() -> void:
	var i := AudioServer.get_bus_index(BUS)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(i, _lowpass)
	AudioServer.set_bus_effect_enabled(i, AudioServer.get_bus_effect_count(i) - 1, false)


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


# Crowd bus, feeding into the Music bus (so the music volume and the pause muffle apply):
# a gentle low-pass and some stadium reverb so it sounds a little way off, and quiet.
func _make_crowd_bus() -> void:
	if AudioServer.get_bus_index(CROWD_BUS) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, CROWD_BUS)
	AudioServer.set_bus_send(i, BUS)
	AudioServer.set_bus_volume_db(i, -6.0)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = CROWD_HZ
	lp.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(i, lp)
	var verb := AudioEffectReverb.new()
	verb.room_size = 0.7
	verb.damping = 0.5
	verb.dry = 0.7
	verb.wet = 0.35
	AudioServer.add_bus_effect(i, verb)
