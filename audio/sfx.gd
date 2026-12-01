extends Node
# Sound effects (autoload "Sfx"). Call Sfx.play(&"hit") from anywhere. Each name picks a
# random variation; untuned sounds (thuds, whooshes) also get a small random pitch so
# repeats don't sound copy-pasted. To swap a sound, change its file list in SOUNDS; to
# make it louder/quieter, VOLUME. Everything plays through an "SFX" bus that softens
# the treble and limits the peaks so overlapping sounds don't get harsh.
# Keep it sparse: only things worth hearing make a sound (no jump/recharge bleeps).

const V := "res://assets/vendor/"
const SOUNDS := {
	# hitting enemies
	&"hit": ["Thwack_Sounds/thwack-01.wav", "Thwack_Sounds/thwack-02.wav", "Thwack_Sounds/thwack-03.wav",
		"Thwack_Sounds/thwack-05.wav", "Thwack_Sounds/thwack-06.wav", "Thwack_Sounds/thwack-07.wav"],
	&"hit_heavy": ["Hits_and_Punches/hit01.ogg", "Hits_and_Punches/hit03.ogg", "Hits_and_Punches/hit06.ogg",
		"Hits_and_Punches/hit07.ogg", "Hits_and_Punches/hit09.ogg", "Hits_and_Punches/hit10.ogg",
		"Hits_and_Punches/hit12.ogg", "Hits_and_Punches/hit19.ogg"],
	&"ko": ["Retro_SFX_512/sfx_exp_short_hard1.wav", "Retro_SFX_512/sfx_exp_short_hard2.wav",
		"Retro_SFX_512/sfx_exp_short_hard4.wav", "Retro_SFX_512/sfx_exp_short_hard6.wav"],
	&"bonk": ["Hits_and_Punches/hit10.ogg", "Hits_and_Punches/hit12.ogg"],
	# enemies
	&"spawn": ["OwlishMedia_8bit_SFX/plop.wav"],
	&"warn": ["OwlishMedia_8bit_SFX/wobbleup.wav"],
	# player
	&"fling": ["Swishes/swish-1.wav", "Swishes/swish-2.wav", "Swishes/swish-3.wav", "Swishes/swish-4.wav",
		"Swishes/swish-5.wav", "Swishes/swish-6.wav", "Swishes/swish-7.wav", "Swishes/swish-8.wav",
		"Swishes/swish-9.wav", "Swishes/swish-10.wav", "Swishes/swish-11.wav", "Swishes/swish-12.wav",
		"Swishes/swish-13.wav"],
	&"slam": ["Retro_SFX_512/sfx_exp_shortest_hard2.wav", "Retro_SFX_512/sfx_exp_shortest_hard4.wav"],
	&"ouch": ["OwlishMedia_8bit_SFX/ouch.wav"],
	&"lose_heart": ["Retro_SFX_512/sfx_sounds_negative2.wav"],
	# map
	&"boing": ["OwlishMedia_8bit_SFX/spring1.wav", "OwlishMedia_8bit_SFX/spring2.wav",
		"OwlishMedia_8bit_SFX/spring3.wav", "OwlishMedia_8bit_SFX/spring4.wav"],
	# waves and menus
	&"wave_clear": ["Retro_SFX_512/sfx_sounds_fanfare1.wav"],
	&"game_over": ["Retro_SFX_512/sfx_sound_shutdown1.wav"],
	&"thud": ["Retro_SFX_512/sfx_sounds_impact2.wav", "Retro_SFX_512/sfx_sounds_impact5.wav"],
}
const VOLUME := {  # dB, to even out how loud the packs are
	&"hit": -5.0,
	&"hit_heavy": -1.0,
	&"ko": -4.0,
	&"bonk": -12.0,
	&"spawn": -10.0,
	&"warn": -20.0,
	&"fling": -9.0,
	&"slam": -6.0,
	&"ouch": -2.0,
	&"lose_heart": -8.0,
	&"boing": -8.0,
	&"wave_clear": -10.0,
	&"game_over": -8.0,
	&"thud": -6.0,
}
const TUNED := [&"warn", &"boing", &"wave_clear", &"game_over", &"lose_heart", &"spawn", &"ouch"]  ## never pitch-wobbled (would sound out of tune)
const PITCH_WOBBLE := 0.04
const VOICES := 12  # how many sounds can play at once
const REPEAT_GAP := 60  # ms: the same sound twice inside this is dropped (stops stacking)
const BUS := &"SFX"

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working on the paused game over screen
	_make_bus()
	for sound in SOUNDS:
		var list: Array[AudioStream] = []
		for path in SOUNDS[sound]:
			list.append(load(V + path))
		_streams[sound] = list
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_players.append(p)


## Play a sound by name. pitch < 1 is deeper/heavier. delay is in real seconds (ignores hit-stop).
func play(sound: StringName, pitch := 1.0, volume_db := 0.0, delay := 0.0) -> void:
	if not _streams.has(sound):
		push_warning("Sfx: no sound called %s" % sound)
		return
	if delay > 0.0:
		await get_tree().create_timer(delay, true, false, true).timeout
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -100000)) < REPEAT_GAP:
		return
	_last_played[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	if sound not in TUNED:
		pitch *= randf_range(1.0 - PITCH_WOBBLE, 1.0 + PITCH_WOBBLE)
	p.stream = _streams[sound].pick_random()
	p.pitch_scale = maxf(pitch, 0.05)
	p.volume_db = VOLUME.get(sound, 0.0) + volume_db
	p.play()


# SFX bus: a high-shelf cut takes the edge off clicky/buzzy sounds, then a limiter
# catches the peaks when several sounds land at once.
func _make_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return  # already set up in the editor's bus layout
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")
	var shelf := AudioEffectHighShelfFilter.new()
	shelf.cutoff_hz = 3500.0
	shelf.gain = 0.45  # about -7 dB above the cutoff
	AudioServer.add_bus_effect(i, shelf)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(i, limiter)
