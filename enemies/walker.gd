extends Enemy
# Ground enemy AI: chase the player anywhere on the map. Jumps up to ledges, jumps
# across gaps when there's ground to land on, and drops down to follow the player
# below; otherwise turns around at edges. When close, flashes a warning and lunges
# (with a little hop). A lunge that connects knocks the player back.

@export var walk_speed := 85.0
@export var attack_range := 46.0  ## how close before it winds up
@export var windup := 0.35  ## warning time before the lunge
@export var lunge_speed := 360.0
@export var lunge_time := 0.25
@export var attack_cooldown := 0.8
@export var jump_velocity := -430.0  ## upward speed of a jump (more negative = higher)
@export var max_gap := 190.0  ## widest gap it will try to jump across
@export var far_distance := 280.0  ## beyond this from the player it sprints and takes big leaps
@export var sprint_multiplier := 1.6  ## walk speed boost while far away
@export var leap_reach := 340.0  ## widest gap it will leap while far away (e.g. the big central pit)
@export var walk_animation := &"run"

const GRAVITY := 980.0

var state := &"walk"
var timer := 0.0
var jump_timer := 0.0  # > 0 while a deliberate jump/hop is in the air
var jump_vx := 0.0  # forward speed to keep during that jump (walls would otherwise cancel it)
var dir := -1.0


func _ready() -> void:
	super()
	steers = true
	dir = -1.0 if randf() < 0.5 else 1.0


func _behavior(delta: float) -> void:
	timer -= delta
	jump_timer -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	match state:
		&"walk":
			if not is_on_floor():
				# keep momentum in the air, but not off a cliff unless it was a deliberate jump
				if jump_timer > 0.0:
					velocity.x = jump_vx  # keep going over the step or gap
				elif velocity.x != 0.0 and not _solid_ground(global_position + Vector2(signf(velocity.x) * 20.0, 0.0), 200.0):
					velocity.x = 0.0
				return
			var move := dir
			var dy := 0.0
			var far := player != null and global_position.distance_to(player.global_position) > far_distance
			var speed := walk_speed * (sprint_multiplier if far else 1.0)
			if player:
				var dx := player.global_position.x - global_position.x
				dy = player.global_position.y + 16.0 - global_position.y  # player centre vs ours
				dir = signf(dx) if absf(dx) > 4.0 else dir
				move = dir
				if absf(dx) < attack_range and absf(dy) < 50.0:
					if timer <= 0.0:
						_start_windup()
						return
					move = 0.0
				elif dy < -45.0 and absf(dx) < 160.0 and jump_timer <= 0.0 \
						and _solid_ground(Vector2(player.global_position.x, player.global_position.y + 10.0), 60.0):
					_jump(clampf(absf(dx) + 10.0, 40.0, 160.0))  # player is above, on something: jump up to them
					return
			if move != 0.0 and not ground_ahead(move):
				var gap := _landing_distance(move, leap_reach if far else max_gap)
				if dy > 40.0 and _ground_below(move):
					pass  # player is below and it's a safe drop: walk off and follow
				elif gap > 0.0 and jump_timer <= 0.0:
					_jump(gap + 44.0)  # aim well past the far edge
					return
				elif player:
					move = 0.0  # can't get across yet: wait at the edge, facing the player
				else:
					dir = -dir
					move = 0.0
			if move != 0.0 and is_on_wall() and jump_timer <= 0.0:
				# blocked by a step or wall: hop up it
				jump_vx = move * speed * 1.2
				velocity = Vector2(jump_vx, jump_velocity * 0.75)
				jump_timer = 0.5
				face(dir)
				return
			velocity.x = move * speed
			face(dir)
			_play(walk_animation if move != 0.0 else rest_animation)
		&"windup":
			velocity.x = 0.0
			if timer <= 0.0:
				state = &"lunge"
				timer = lunge_time
				attacking = true
				if is_on_floor():
					velocity.y = -150.0  # little hop so it can hit a player standing a bit higher
				_play(&"attack")
		&"lunge":
			# never lunge off an edge, even mid-hop
			velocity.x = dir * lunge_speed if _solid_ground(global_position + Vector2(dir * 28.0, 0.0), 120.0) else 0.0
			if timer <= 0.0:
				attacking = false
				state = &"walk"
				timer = attack_cooldown


# Jump forward so it lands about `distance` pixels ahead.
func _jump(distance: float) -> void:
	if jump_velocity > -1.0:  # jumping turned off for this enemy
		dir = -dir
		return
	var airtime := 2.0 * absf(jump_velocity) / GRAVITY
	jump_vx = dir * distance / airtime
	velocity = Vector2(jump_vx, jump_velocity)
	jump_timer = airtime + 0.1  # deliberate for the whole flight
	face(dir)
	_squash(Vector2(0.8, 1.2))
	_play(walk_animation)


# Distance to ground across a gap ahead (0 if none within max_gap at about our height).
# Only lands on ground that also continues past where it aims (gap + 44).
func _landing_distance(d: float, reach: float) -> float:
	var step := 24.0
	while step <= reach:
		var here := global_position + Vector2(d * step, -40.0)
		var past := global_position + Vector2(d * (step + 44.0), -40.0)
		if _solid_ground(here, 100.0) and _solid_ground(past, 100.0):
			return step
		step += 12.0
	return 0.0


# Is there ground within a safe drop just past the edge?
func _ground_below(d: float) -> bool:
	return _solid_ground(global_position + Vector2(d * 22.0, 0.0), 230.0)


# Solid, non-moving ground within `depth` below `from`. The moving log doesn't
# count: it would slide away before the enemy lands.
func _solid_ground(from: Vector2, depth: float) -> bool:
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0, depth), 1))
	return not hit.is_empty() and not hit.collider is AnimatableBody2D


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
