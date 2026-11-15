extends Camera2D
# Smash-style camera: keeps the player and nearby enemies on screen, zooming out as
# they spread apart and back in when they close in. The player always stays in view.

@export var max_zoom := 2.0  ## closest view (player alone)
@export var min_zoom := 1.0  ## furthest out it will go
@export var margin := Vector2(150, 110)  ## room kept around everyone, in world pixels
@export var track_range := 900.0  ## enemies further than this from the player are ignored
@export var player_bias := 0.35  ## 0 = centre on the whole group, 1 = centre on the player
@export var follow_speed := 4.0
@export var zoom_speed := 2.5
@export var player_edge_room := Vector2(90, 70)  ## the player is kept at least this far inside the screen

var player: Node2D


func _ready() -> void:
	make_current()
	zoom = Vector2(max_zoom, max_zoom)
	player = get_tree().get_first_node_in_group("player")
	if player:
		global_position = _player_point()


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	var p := _player_point()
	var rect := Rect2(p, Vector2.ZERO)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_out or e.entering > 0.0:  # skip enemies still flying in from off the map
			continue
		if e.global_position.distance_to(p) < track_range:
			rect = rect.expand(e.global_position)
	rect = rect.grow_individual(margin.x, margin.y, margin.x, margin.y)

	var view := get_viewport_rect().size
	var target_zoom := clampf(minf(view.x / rect.size.x, view.y / rect.size.y), min_zoom, max_zoom)
	var target := rect.get_center().lerp(p, player_bias)
	var half := view / (2.0 * target_zoom) - player_edge_room
	target = target.clamp(p - half, p + half)  # never lose the player off screen

	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
	var z := lerpf(zoom.x, target_zoom, 1.0 - exp(-zoom_speed * delta))
	zoom = Vector2(z, z)


func _player_point() -> Vector2:
	return player.global_position + Vector2(0, 16)  # middle of the player's body
