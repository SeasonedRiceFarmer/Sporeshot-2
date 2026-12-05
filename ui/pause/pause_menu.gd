extends CanvasLayer
# Pause menu: Esc or P pauses, so does the pause button in the top right corner, and so
# does the window losing focus. Resume, Restart and Title Screen (both ask to confirm first),
# music and sound volume sliders, and Quit (hidden in web builds, where it can't close the tab).
# Layout lives in pause_menu.tscn; volumes are saved through the Volume autoload.

@onready var menu: Control = $Menu
@onready var box: Control = $Menu/Center/Box
@onready var resume: Button = $Menu/Center/Box/Resume
@onready var restart: Button = $Menu/Center/Box/Restart
@onready var to_title: Button = $Menu/Center/Box/ToTitle
@onready var quit: Button = $Menu/Center/Box/Quit
@onready var music_slider: HSlider = $Menu/Center/Box/Volume/MusicSlider
@onready var music_value: Label = $Menu/Center/Box/Volume/MusicValue
@onready var sfx_slider: HSlider = $Menu/Center/Box/Volume/SfxSlider
@onready var sfx_value: Label = $Menu/Center/Box/Volume/SfxValue
@onready var confirm: Control = $Menu/Center/Confirm
@onready var confirm_title: Label = $Menu/Center/Confirm/Title
@onready var confirm_yes: Button = $Menu/Center/Confirm/Buttons/Yes
@onready var confirm_no: Button = $Menu/Center/Confirm/Buttons/No
@onready var pause_button: TextureButton = $PauseButton

var is_open := false
var hide_button := false  # set by the victory ceremony while the HUD is faded out
var _leave_to_title := false  # what the confirm box's Yes does: back to the title, or restart


func _ready() -> void:
	add_to_group("pause_menu")
	menu.hide()
	confirm.hide()
	quit.visible = not OS.has_feature("web")
	var grabber := _scaled(preload("res://ui/kit/textures/slider_grabber.png"))
	for s: HSlider in [music_slider, sfx_slider]:
		s.add_theme_icon_override(&"grabber", grabber)
		s.add_theme_icon_override(&"grabber_highlight", grabber)
	music_slider.value = Volume.music
	sfx_slider.value = Volume.sfx
	_update_labels()
	# Fires on mouse *down* (action_mode in the scene), so the game pauses before the
	# player's physics frame can read the same click as the start of a fling.
	pause_button.pressed.connect(open)
	resume.pressed.connect(close)
	restart.pressed.connect(_ask_restart)
	to_title.pressed.connect(_ask_restart.bind(true))
	confirm_yes.pressed.connect(_on_restart)
	confirm_no.pressed.connect(_cancel_restart)
	quit.pressed.connect(_on_quit)
	music_slider.value_changed.connect(func(v): Volume.set_music(v); _update_labels())
	sfx_slider.value_changed.connect(func(v): Volume.set_sfx(v); _update_labels())
	sfx_slider.drag_ended.connect(func(_changed): Sfx.play(&"hit_heavy"))  # hear the new level


func _process(_delta: float) -> void:
	pause_button.visible = not get_tree().paused and not hide_button  # hidden in the menu and on the game over screen


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if confirm.visible:
			_cancel_restart()  # Esc backs out of the question rather than closing everything
		elif is_open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		open()  # alt-tabbed or clicked away: don't let the enemies keep going


func open() -> void:
	if is_open or get_tree().paused:  # already paused by something else (the game over screen)
		return
	is_open = true
	get_tree().paused = true
	box.show()
	confirm.hide()
	menu.show()
	Music.muffle(true)
	resume.grab_focus()
	_pop(box)


func close() -> void:
	if not is_open:
		return
	is_open = false
	Volume.save()
	menu.hide()
	Music.muffle(false)
	get_tree().paused = false


func _ask_restart(to_title_screen := false) -> void:
	_leave_to_title = to_title_screen
	confirm_title.text = "QUIT RUN" if to_title_screen else "RESTART RUN"
	confirm_yes.text = "Quit" if to_title_screen else "Restart"
	box.hide()
	confirm.show()
	confirm_no.grab_focus()  # the safe choice is the default
	_pop(confirm)


func _cancel_restart() -> void:
	confirm.hide()
	box.show()
	(to_title if _leave_to_title else restart).grab_focus()


func _on_restart() -> void:
	Volume.save()
	Music.muffle(false)  # Music outlives the scene reload
	Music.stop_ambience(0.2)  # the victory crowd, if it's playing
	get_tree().paused = false
	if _leave_to_title:
		get_tree().change_scene_to_file("res://ui/title/title_screen.tscn")
	else:
		get_tree().reload_current_scene()


func _on_quit() -> void:
	Volume.save()
	get_tree().quit()


func _pop(c: Control) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.85, 0.85)
	create_tween().set_ignore_time_scale(true).tween_property(c, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_labels() -> void:
	music_value.text = str(roundi(music_slider.value * 10.0))  # 0-10 (the pixel font has no %)
	sfx_value.text = str(roundi(sfx_slider.value * 10.0))


# The UI art is drawn at 1x; slider handles are plain textures, so blow it up here.
func _scaled(source: Texture2D, factor := 3) -> ImageTexture:
	var img := source.get_image()
	img.resize(img.get_width() * factor, img.get_height() * factor, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
