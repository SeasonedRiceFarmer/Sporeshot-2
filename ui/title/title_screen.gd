extends Node2D
# Title screen: the sky backdrop slowly drifting past behind the logo, the mushroom bobbing,
# Play and Quit (hidden in web builds), and the controls in the corner.
# Play flings the mushroom off the top of the screen, fades out and loads the level.
# Layout lives in title_screen.tscn.

const LEVEL := "res://levels/test_level.tscn"

@export var drift_speed := 14.0  ## world pixels per second the camera pans sideways
@export var sway_height := 10.0  ## camera's gentle up and down
@export var sway_period := 9.0
@export var bob_height := 8.0  ## the mushroom's bob, in screen pixels
@export var bob_period := 2.4

@onready var camera: Camera2D = $Camera
@onready var title: Control = $UI/Center/Box/Title
@onready var logo: TextureRect = $UI/Center/Box/Title/Logo  # cut from the game's thumbnail
@onready var hero: Control = $UI/Center/Box/Hero
@onready var mushroom: AnimatedSprite2D = $UI/Center/Box/Hero/Mushroom
@onready var play: Button = $UI/Center/Box/Play
@onready var quit: Button = $UI/Center/Box/Quit
@onready var fade: ColorRect = $UI/Fade

var _time := 0.0
var _camera_y := 0.0
var _leaving := false


func _ready() -> void:
	get_tree().paused = false  # in case we came here from the pause menu
	Music.muffle(false)
	Music.play(&"title")
	quit.visible = not OS.has_feature("web")
	play.pressed.connect(_on_play)
	quit.pressed.connect(_on_quit)
	_camera_y = camera.position.y
	mushroom.play(&"idle")
	play.grab_focus()

	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)
	title.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(0.25)
	t.tween_callback(_center_pivots)
	t.tween_property(title, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(title, "scale", Vector2.ONE, 0.45).from(Vector2(2.2, 2.2)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(Sfx.play.bind(&"boing"))


func _process(delta: float) -> void:
	_time += delta
	camera.position.x += drift_speed * delta  # the backdrop layers repeat, so this never runs out
	camera.position.y = _camera_y + sin(_time * TAU / sway_period) * sway_height
	mushroom.position.x = hero.size.x / 2.0
	if not _leaving:
		# Snapped to whole art pixels (the sprite is drawn 4x) so the bob stays crisp.
		mushroom.position.y = hero.size.y + snappedf(sin(_time * TAU / bob_period) * bob_height, 4.0)
		logo.position.y = snappedf(sin(_time * TAU / 4.0) * 6.0, 4.0)  # the logo floats too


func _center_pivots() -> void:
	title.pivot_offset = title.size / 2.0


func _on_play() -> void:
	if _leaving:
		return
	_leaving = true
	play.disabled = true
	quit.disabled = true
	Sfx.play(&"fling")
	mushroom.play(&"fling")
	var t := create_tween()
	t.tween_property(mushroom, "position:y", -900.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(fade, "color:a", 1.0, 0.45).set_delay(0.15)
	t.tween_callback(get_tree().change_scene_to_file.bind(LEVEL))  # the level starts the fight music


func _on_quit() -> void:
	Volume.save()
	get_tree().quit()
