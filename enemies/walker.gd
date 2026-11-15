extends Enemy
# Ground enemy AI: walk toward the player (never off an edge), and when close,
# flash a warning and lunge. A lunge that connects knocks the player back.
# If the player isn't on roughly the same level, pace back and forth.

@export var walk_speed := 60.0
@export var attack_range := 46.0  ## how close before it winds up
@export var windup := 0.45  ## warning time before the lunge
@export var lunge_speed := 320.0
@export var lunge_time := 0.25
@export var attack_cooldown := 1.2
@export var sight_height := 70.0  ## only chases when the player is within this height
@export var walk_animation := &"run"

var state := &"walk"
var timer := 0.0
var dir := -1.0


func _ready() -> void:
	super()
	steers = true
	dir = -1.0 if randf() < 0.5 else 1.0


func _behavior(delta: float) -> void:
	timer -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	match state:
		&"walk":
			var move := dir
			if player and absf(player.global_position.y - global_position.y) < sight_height:
				var dx := player.global_position.x - global_position.x
				dir = signf(dx) if dx != 0.0 else dir
				move = dir
				if absf(dx) < attack_range:
					move = 0.0
					if timer <= 0.0:
						_start_windup()
						return
			if move != 0.0 and not ground_ahead(move):
				dir = -dir  # turn around at edges
				move = 0.0
			velocity.x = move * walk_speed
			face(dir)
			_play(walk_animation if move != 0.0 else rest_animation)
		&"windup":
			velocity.x = 0.0
			if timer <= 0.0:
				state = &"lunge"
				timer = lunge_time
				attacking = true
				_play(&"attack")
		&"lunge":
			velocity.x = dir * lunge_speed if ground_ahead(dir) else 0.0
			if timer <= 0.0:
				attacking = false
				state = &"walk"
				timer = attack_cooldown


func _start_windup() -> void:
	state = &"windup"
	timer = windup
	velocity.x = 0.0
	face(dir)
	telegraph(windup)


func _recover() -> void:
	super()
	state = &"walk"
	timer = attack_cooldown * 0.5


func _play(anim: StringName) -> void:
	if sprite.sprite_frames.has_animation(anim) and sprite.animation != anim and sprite.animation != &"take_hit":
		sprite.play(anim)
