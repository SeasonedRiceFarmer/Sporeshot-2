extends Node
# Pixel crosshair mouse cursor: bright with a red dot when the player's fling is ready,
# grey while it recharges. Uses the hardware cursor, so it never lags behind the mouse.

const READY := preload("res://ui/cursor/textures/cursor_ready.png")
const RECHARGING := preload("res://ui/cursor/textures/cursor_recharging.png")

@export var cursor_scale := 3  ## each art pixel becomes this many screen pixels

var ready_texture: ImageTexture
var recharging_texture: ImageTexture
var showing_ready := true
var player: Node


func _ready() -> void:
	ready_texture = _scaled(READY)
	recharging_texture = _scaled(RECHARGING)
	_apply(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	var ready: bool = player == null or player.can_launch
	if ready != showing_ready:
		_apply(ready)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)  # back to the system cursor


func _apply(ready: bool) -> void:
	showing_ready = ready
	var texture := ready_texture if ready else recharging_texture
	var hotspot := (texture.get_size() / 2.0).floor()  # the centre dot is the exact click point
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hotspot)


func _scaled(source: Texture2D) -> ImageTexture:
	var img := source.get_image()
	img.resize(img.get_width() * cursor_scale, img.get_height() * cursor_scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
