extends Area2D

@export var bounce_speed := 600.0
@export var squished_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var normal_texture := sprite.texture
@onready var sprite_y := sprite.position.y


func _ready() -> void:
	collision_mask = 1 | 2 | 4  # world, player, enemies
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		if body.velocity.y < 0.0:
			return
		if body is Enemy and body.hitstun <= 0.0:  # enemies only bounce when knocked by the player
			return
		body.velocity.y = -bounce_speed
		if "jumps_left" in body:
			body.jumps_left = maxi(body.jumps_left, 1)
		if "can_launch" in body:
			body.can_launch = true
		if "launching" in body:
			body.launching = false
	elif body is RigidBody2D:
		body.linear_velocity.y = -bounce_speed
	else:
		return	
	_boing()


func _boing() -> void:
	Sfx.play(&"boing")
	if squished_texture:
		sprite.texture = squished_texture
	var t := create_tween()
	t.tween_property(sprite, "position:y", sprite_y + 4.0, 0.05)
	t.tween_property(sprite, "position:y", sprite_y, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_callback(func(): sprite.texture = normal_texture).set_delay(0.12)
