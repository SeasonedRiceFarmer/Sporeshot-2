extends Area2D

@export var spawn_path := NodePath("../Spawn")


func _ready() -> void:
	collision_mask = 1 | 2 | 4  # world, player, enemies
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.scene_file_path == "res://player/player.tscn":
		KoFx.knockout(body, body.velocity, body.damage_label.modulate)  # before lose_heart resets the number
		if body.has_method("lose_heart"):
			body.lose_heart()
		if body.get("hearts") == 0:
			return  # last heart: let them fall; the game over screen takes over
		body.respawn(get_node(spawn_path).global_position)
	elif body.has_method("knock_out"):
		body.knock_out()
	else:
		body.queue_free()
