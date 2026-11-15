@tool
extends Node2D
# Anything knocked outside this rectangle is out (Smash-style blast zone): enemies are
# knocked out, and the player loses a heart exactly as if they fell into a pit.
# Shown as a red outline in the editor only.

@export var rect := Rect2(-240, -560, 2208, 1160):
	set(value):
		rect = value
		queue_redraw()
@export var kill_zone_path := NodePath("../KillZone")  ## handles the player's fall (heart + respawn)


func _ready() -> void:
	add_to_group("blast_zone")


func contains(point: Vector2) -> bool:
	return Rect2(global_position + rect.position, rect.size).has_point(point)


var cooldown := 0.0  # the respawn lands at the end of the frame; don't count the same fall twice


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	cooldown -= delta
	var player := get_tree().get_first_node_in_group("player")
	# Knocked too far sideways or up to ever reach the pit: count it as a fall.
	if player and player.hearts > 0 and cooldown <= 0.0 and not contains(player.global_position):
		cooldown = 0.5
		get_node(kill_zone_path)._on_body_entered(player)


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(rect, Color(1, 0.2, 0.2, 0.8), false, 2.0)
