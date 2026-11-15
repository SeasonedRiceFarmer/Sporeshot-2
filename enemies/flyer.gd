extends Enemy
# Flying enemy AI: drift around above the player, then flash a warning and dive at them.

@export var hover_height := 80.0  ## how far above the player it hangs around
@export var drift_speed := 95.0
@export var windup := 0.35
@export var dive_speed := 460.0
@export var dive_time := 0.6
@export var attack_cooldown := 1.5
@export var notice_range := 380.0  ## only dives when the player is this close
@export var far_boost := 2.5  ## flies this many times faster while further than notice_range

var state := &"hover"
var timer := 1.5
var dive_dir := Vector2.ZERO
var wobble := randf() * TAU


func _ready() -> void:
	super()
	steers = true


func _behavior(delta: float) -> void:
	timer -= delta
	wobble += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	match state:
		&"hover":
			if player == null:
				velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
				return
			var goal := player.global_position + Vector2(sin(wobble * 0.9) * 60.0, -hover_height + sin(wobble * 2.0) * 10.0)
			var far := global_position.distance_to(player.global_position) > notice_range
			var speed := drift_speed * (far_boost if far else 1.0)
			velocity = velocity.move_toward((goal - global_position).limit_length(speed), 400.0 * delta)
			face(signf(player.global_position.x - global_position.x))
			if timer <= 0.0 and global_position.distance_to(player.global_position) < notice_range:
				state = &"windup"
				timer = windup
				telegraph(windup)
		&"windup":
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			if timer <= 0.0 and player:
				dive_dir = (player.global_position + Vector2(0, 10) - global_position).normalized()
				face(signf(dive_dir.x))
				state = &"dive"
				timer = dive_time
				attacking = true
				if sprite.sprite_frames.has_animation(&"attack"):
					sprite.play(&"attack")
		&"dive":
			velocity = dive_dir * dive_speed
			var bumped := timer < dive_time - 0.15 and (is_on_floor() or is_on_wall())
			if timer <= 0.0 or bumped:
				attacking = false
				state = &"hover"
				timer = attack_cooldown
				sprite.play(rest_animation)


func _recover() -> void:
	super()
	state = &"hover"
	timer = attack_cooldown * 0.5
