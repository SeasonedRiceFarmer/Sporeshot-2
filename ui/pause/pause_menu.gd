extends CanvasLayer
# Pause menu: Esc or P pauses (and so does the window losing focus). Resume, Restart,
# music and sound volume sliders, and Quit (hidden in web builds, where it can't close
# the tab). Layout lives in pause_menu.tscn; volumes are saved through the Volume autoload.

@onready var box: Control = $Center/Box
@onready var resume: Button = $Center/Box/Resume
@onready var restart: Button = $Center/Box/Restart
@onready var quit: Button = $Center/Box/Quit
@onready var music_slider: HSlider = $Center/Box/Volume/MusicSlider
@onready var music_value: Label = $Center/Box/Volume/MusicValue
@onready var sfx_slider: HSlider = $Center/Box/Volume/SfxSlider
@onready var sfx_value: Label = $Center/Box/Volume/SfxValue

var is_open := false


func _ready() -> void:
	hide()
	quit.visible = not OS.has_feature("web")
	var grabber := _scaled(preload("res://ui/kit/textures/slider_grabber.png"))
	for s: HSlider in [music_slider, sfx_slider]:
		s.add_theme_icon_override(&"grabber", grabber)
		s.add_theme_icon_override(&"grabber_highlight", grabber)
	music_slider.value = Volume.music
	sfx_slider.value = Volume.sfx
	_update_labels()
	resume.pressed.connect(close)
	restart.pressed.connect(_on_restart)
	quit.pressed.connect(_on_quit)
	music_slider.value_changed.connect(func(v): Volume.set_music(v); _update_labels())
	sfx_slider.value_changed.connect(func(v): Volume.set_sfx(v); _update_labels())
	sfx_slider.drag_ended.connect(func(_changed): Sfx.play(&"hit_heavy"))  # hear the new level


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if is_open:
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
	show()
	resume.grab_focus()
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2(0.85, 0.85)
	create_tween().set_ignore_time_scale(true).tween_property(box, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not is_open:
		return
	is_open = false
	Volume.save()
	hide()
	get_tree().paused = false


func _on_restart() -> void:
	Volume.save()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_quit() -> void:
	Volume.save()
	get_tree().quit()


func _update_labels() -> void:
	music_value.text = str(roundi(music_slider.value * 10.0))  # 0-10 (the pixel font has no %)
	sfx_value.text = str(roundi(sfx_slider.value * 10.0))


# The UI art is drawn at 1x; slider handles are plain textures, so blow it up here.
func _scaled(source: Texture2D, factor := 3) -> ImageTexture:
	var img := source.get_image()
	img.resize(img.get_width() * factor, img.get_height() * factor, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
