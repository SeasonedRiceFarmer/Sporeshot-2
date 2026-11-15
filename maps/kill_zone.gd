extends Area2D

@export var spawn_path := NodePath("../Spawn")


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.scene_file_path == "res://player.tscn":
		body.set_deferred("global_position", get_node(spawn_path).global_position)
		body.velocity = Vector2.ZERO
	else:
		body.queue_free()
