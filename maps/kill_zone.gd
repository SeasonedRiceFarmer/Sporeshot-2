extends Area2D

@export var spawn_path := NodePath("../Spawn")

const PLAYER_KO_COLOR := Color("3ae0ff")  # the player's signature cyan KO beam


func _ready() -> void:
	collision_mask = 1 | 2 | 4  # world, player, enemies
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.scene_file_path == "res://player/player.tscn":
		var waves := get_tree().get_first_node_in_group("wave_manager")
		if waves and waves.won:  # the victory ceremony: falling off costs nothing
			body.respawn(get_node(spawn_path).global_position)
			return
		KoFx.knockout(body, body.velocity, PLAYER_KO_COLOR)
		if body.has_method("lose_heart"):
			body.lose_heart()
		if body.get("hearts") == 0:
			return  # last heart: let them fall; the game over screen takes over
		body.respawn(get_node(spawn_path).global_position)
	elif body.has_method("knock_out"):
		body.knock_out()
	else:
		body.queue_free()
