extends CharacterBody2D


const SPEED = 220.0
const JUMP_VELOCITY = -400.0
const GROUND_ACCEL = 2400.0
const GROUND_FRICTION = 2400.0
const AIR_ACCEL = 700.0
const AIR_DRAG = 120.0
const AIR_FRICTION = 400.0
const MIN_DRAG = 20.0
const CENTER = Vector2(0, 16)
const DOT_SPACING = 10.0
const MAX_AIM_LENGTH = 100.0
const DOT_COUNT = int(MAX_AIM_LENGTH / DOT_SPACING)
const DOT_MIN_SCALE = 0.3
const DOT_MAX_SCALE = 0.8
const MAX_JUMPS = 2
const ANCHOR_RADIUS = 10.0
const FEET = Vector2(0, 33)
const DOUBLE_JUMP_EFFECT = preload("res://effects/double_jump_effect.tscn")
const SLAM_EFFECT = preload("res://effects/slam_effect.tscn")
const SLAM_ANGLE = PI / 4
const SLAM_HEIGHT = 40.0  # minimum drop for a slam to count
const SLAM_RADIUS = 72.0  # how far sideways the shockwave reaches
const DUST_MIN_SPEED = 40.0
const DUST_DEPTH = 4.0
const DUST_INSET = 8.0
const MAX_HEARTS = 3
const CLOUD_FADE = Vector2(300, 380)  # falling below the map, the player fades out between these heights
const FLASH_SHADER = preload("res://enemies/hit_flash.gdshader")
const JUMP_CUT = 0.45  # letting go of jump early keeps this much of the rise
const JUMP_BUFFER = 0.12  # a jump pressed this long before it's possible still happens
const COYOTE_TIME = 0.1  # grace period after walking off a ledge where a jump still counts as from the ground
const LAND_MIN_SPEED = 150.0  # softer landings than this get no squash

signal hearts_changed(hearts: int)
signal out_of_hearts

@export var launch_power := 5.0
@export var max_launch_speed := 750.0
@export var min_launch_time := 0.15
@export var max_launch_time := 1.0

var drag_start := Vector2.ZERO
var dragging := false
var launch_timer := 0.0
var launching := false
var slamming := false
var slam_start_y := 0.0
var can_launch := true
var jumps_left := MAX_JUMPS
var surface_images := {}
var hearts := MAX_HEARTS
var jump_buffer := 0.0
var coyote := 0.0
var jump_rising := false
var was_on_floor := true
var squash_tween: Tween
var hurt_timer := 0.0  # > 0 for 0.5s after an enemy hit: invincible and flickering
var damage := 0.0  # Smash-style number: enemy hits raise it, knockback grows with it, resets on losing a heart
var damage_label: DamageLabel
const DAMAGE_FOR_DOUBLE_KNOCKBACK = 60.0  # at this number, enemy hits push twice as far

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var arrow: Sprite2D = $AimArrow
@onready var aim_line: Node2D = $AimLine
@onready var anchor: Node2D = $AimAnchor/Circle
@onready var dust: CPUParticles2D = $Dust


func _ready() -> void:
	add_to_group("player")
	sprite.material = ShaderMaterial.new()
	sprite.material.shader = FLASH_SHADER
	damage_label = DamageLabel.create(self, Vector2(0, -10))
	var dot := aim_line.get_child(0)
	for i in DOT_COUNT - 1:
		aim_line.add_child(dot.duplicate())
	anchor.draw.connect(func(): anchor.draw_arc(Vector2.ZERO, ANCHOR_RADIUS, 0, TAU, 32, Color.WHITE, 1.0, true))


func _physics_process(delta: float) -> void:
	modulate.a = clampf(inverse_lerp(CLOUD_FADE.y, CLOUD_FADE.x, position.y), 0.0, 1.0)
	hurt_timer = maxf(hurt_timer - delta, 0.0)
	sprite.modulate.a = 0.35 if hurt_timer > 0.0 and int(hurt_timer * 16.0) % 2 == 0 else 1.0
	jump_buffer = JUMP_BUFFER if Input.is_action_just_pressed("jump") else jump_buffer - delta
	if is_on_floor():
		jumps_left = MAX_JUMPS
		coyote = COYOTE_TIME
		if not launching:
			can_launch = true
	else:
		coyote -= delta
		if coyote <= 0.0 and jumps_left == MAX_JUMPS:
			jumps_left = MAX_JUMPS - 1

	if Input.is_action_just_pressed("launch") and can_launch:
		dragging = true
		drag_start = get_viewport().get_mouse_position()
		anchor.position = drag_start
		anchor.visible = true

	if dragging:
		var pull := drag_start - get_viewport().get_mouse_position()
		if Input.is_action_just_released("launch"):
			dragging = false
			anchor.visible = false
			hide_aim()
			if pull.length() > MIN_DRAG:
				launch(pull)
		else:
			show_aim(pull)

	if not is_on_floor():
		velocity += get_gravity() * delta

	if launching:
		launch_timer += delta
		velocity.x = move_toward(velocity.x, 0, friction() * delta)
		_move()
		if slamming:
			if is_on_floor():
				launching = false
				if global_position.y - slam_start_y > SLAM_HEIGHT:
					spawn_effect(SLAM_EFFECT)
					Sfx.play(&"slam", lerpf(1.1, 0.8, clampf((global_position.y - slam_start_y) / 220.0, 0.0, 1.0)))
					slam_shockwave(global_position.y - slam_start_y)
		elif launch_timer >= min_launch_time and (is_on_floor() or is_on_wall()):
			launching = false
		elif launch_timer >= max_launch_time:
			launching = false
			jumps_left = maxi(jumps_left, 1)
		return

	if jump_buffer > 0.0 and jumps_left > 0:
		if is_on_floor() or coyote > 0.0:
			squash(Vector2(0.8, 1.25))
		else:
			spawn_effect(DOUBLE_JUMP_EFFECT)
			Sfx.play(&"fling", 1.3, -8.0)  # soft puff of air
			squash(Vector2(0.85, 1.2))
		velocity.y = JUMP_VELOCITY
		jumps_left -= 1
		jump_buffer = 0.0
		coyote = 0.0
		jump_rising = true
	if jump_rising and (velocity.y >= 0.0 or not Input.is_action_pressed("jump")):
		jump_rising = false
		if velocity.y < 0.0:
			velocity.y *= JUMP_CUT

	var direction := Input.get_axis("left", "right")
	var accel: float
	if is_on_floor():
		accel = GROUND_ACCEL if direction else GROUND_FRICTION
	else:
		accel = AIR_ACCEL if direction else AIR_DRAG
	velocity.x = move_toward(velocity.x, direction * SPEED, accel * delta)

	_move()

	if direction:
		sprite.flip_h = direction > 0
	sprite.play("run" if velocity.x != 0 else "idle")
	update_dust()


func _move() -> void:
	var fall := velocity.y
	move_and_slide()
	if is_on_floor() and not was_on_floor and fall > LAND_MIN_SPEED:
		var k := clampf((fall - LAND_MIN_SPEED) / 550.0, 0.0, 1.0)
		squash(Vector2(1.1 + 0.3 * k, 0.9 - 0.25 * k))
		land_puff(k)
	was_on_floor = is_on_floor()


# Squash/stretch the sprite from its feet, springing back to normal.
func squash(amount: Vector2) -> void:
	if squash_tween:
		squash_tween.kill()
	squash_tween = create_tween()
	squash_tween.tween_method(_set_squash, amount, Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_squash(s: Vector2) -> void:
	sprite.scale = s
	sprite.position.y = FEET.y * (1.0 - s.y)


func land_puff(k: float) -> void:
	var puff: CPUParticles2D = dust.duplicate()
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.amount = 6 + int(10 * k)
	puff.direction = Vector2.UP
	puff.spread = 80.0
	puff.initial_velocity_max = 60.0 + 80.0 * k
	puff.top_level = true
	get_parent().add_child(puff)
	puff.global_position = global_position + FEET
	var floor_hit := move_and_collide(Vector2(0, DUST_DEPTH), true)
	if floor_hit:
		puff.color = surface_color(floor_hit.get_collider(), floor_hit.get_position() + Vector2(0, DUST_DEPTH))
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


func friction() -> float:
	return GROUND_FRICTION if is_on_floor() else AIR_FRICTION


func spawn_effect(scene: PackedScene) -> void:
	var effect: AnimatedSprite2D = scene.instantiate()
	get_parent().add_child(effect)
	effect.global_position = global_position + FEET
	effect.animation_finished.connect(effect.queue_free)


func update_dust() -> void:
	var floor_hit := move_and_collide(Vector2(0, DUST_DEPTH), true)
	dust.emitting = floor_hit != null and absf(velocity.x) > DUST_MIN_SPEED
	if not dust.emitting:
		return
	dust.direction = Vector2(-signf(velocity.x), -1)
	var point := floor_hit.get_position()
	point.x = move_toward(point.x, global_position.x, DUST_INSET)
	point.y += DUST_DEPTH
	dust.color = surface_color(floor_hit.get_collider(), point)


func surface_color(body: Node, point: Vector2) -> Color:
	var sprites := body.get_parent().find_children("*", "Sprite2D", true, false)
	sprites.reverse()
	for s: Sprite2D in sprites:
		var local := s.to_local(point)
		if s.is_pixel_opaque(local):
			if not surface_images.has(s.texture):
				surface_images[s.texture] = s.texture.get_image()
			var pixel := Vector2i(local - s.get_rect().position)
			if s.region_enabled:
				pixel += Vector2i(s.region_rect.position)
			return surface_images[s.texture].get_pixelv(pixel)
	return dust.color


func launch_velocity(pull: Vector2) -> Vector2:
	return (pull * launch_power).limit_length(max_launch_speed)


func launch(pull: Vector2) -> void:
	velocity = launch_velocity(pull)
	var strength := velocity.length() / max_launch_speed
	Sfx.play(&"fling", lerpf(1.25, 0.85, strength), lerpf(-8.0, 0.0, strength))
	launch_timer = 0.0
	launching = true
	can_launch = false
	slamming = absf(velocity.angle_to(Vector2.DOWN)) < SLAM_ANGLE
	slam_start_y = global_position.y
	jump_rising = false
	dust.emitting = false
	var stretch := 1.0 + 0.3 * strength
	squash(Vector2(stretch, 1.0 / stretch) if absf(velocity.x) > absf(velocity.y) else Vector2(1.0 / stretch, stretch))
	sprite.flip_h = velocity.x > 0
	sprite.play("fling")


# Landing a downslam knocks nearby enemies up and away; a higher drop hits harder.
func slam_shockwave(fall: float) -> void:
	var power := clampf(fall / 220.0, 0.45, 1.0)
	var feet := global_position + FEET
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_out or enemy.hit_cooldown > 0.0:  # already hit by the slam itself
			continue
		var d: Vector2 = enemy.global_position - feet
		if absf(d.x) < SLAM_RADIUS and d.y > -70.0 and d.y < 40.0:
			var side := signf(d.x) if d.x != 0.0 else 1.0
			enemy.take_hit(Vector2(side * 0.6, -1.0) * 700.0, power, feet)
	HitFx.shake(get_viewport(), 3.0 + 5.0 * power, Vector2.DOWN)


# Called by the map's kill zone when the player falls off.
func lose_heart() -> void:
	hearts = maxi(hearts - 1, 0)
	Sfx.play(&"lose_heart")
	damage = 0.0  # fresh start, like a new stock
	damage_label.set_damage(damage, false)
	hearts_changed.emit(hearts)
	if hearts == 0:
		out_of_hearts.emit()  # the game over screen takes it from here


func respawn(pos: Vector2) -> void:
	set_deferred("global_position", pos)
	velocity = Vector2.ZERO
	hurt_timer = 1.2
	if squash_tween:
		squash_tween.kill()
	_set_squash(Vector2.ZERO)
	squash_tween = create_tween()
	squash_tween.tween_interval(0.3)
	squash_tween.tween_callback(func():
		HitFx.spark(get_parent(), global_position, 2.0, Color("b8f0ff"))
		Sfx.play(&"spawn", 1.2))
	squash_tween.tween_method(_set_squash, Vector2.ZERO, Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Back to full hearts and a fresh number (the game over screen's testing-only Continue).
func refill_hearts() -> void:
	hearts = MAX_HEARTS
	damage = 0.0
	damage_label.set_damage(damage, false)
	hearts_changed.emit(hearts)


# Called by an Enemy whose attack connects: knocked back with no control until landing.
# The player can still fling to recover, and is invincible for a moment.
func get_hit(knockback: Vector2, amount := 8.0) -> void:
	if hurt_timer > 0.0:
		return
	hurt_timer = 0.5
	damage += amount
	damage_label.set_damage(damage)
	velocity = knockback * (1.0 + damage / DAMAGE_FOR_DOUBLE_KNOCKBACK)
	launching = true
	slamming = false
	launch_timer = 0.0
	dragging = false
	anchor.visible = false
	hide_aim()
	can_launch = true
	sprite.flip_h = knockback.x < 0.0
	sprite.play("hit")
	HitFx.hit_stop(get_tree(), 0.08)
	HitFx.shake(get_viewport(), 4.0, knockback)
	var mat := sprite.material as ShaderMaterial
	mat.set_shader_parameter("flash", 1.0)
	create_tween().tween_method(func(v): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.2)
	Sfx.play(&"ouch", lerpf(1.1, 0.85, clampf(damage / 120.0, 0.0, 1.0)))


# Called by an Enemy when this player's fling hits it: bounce back off it and get the fling back.
func on_fling_hit(enemy: Node2D, power: float) -> void:
	var away := signf(global_position.x - enemy.global_position.x)
	if away == 0.0:
		away = -signf(velocity.x)
	velocity = Vector2(away * lerpf(180.0, 300.0, power), lerpf(-260.0, -380.0, power))
	launching = false
	can_launch = true
	jumps_left = maxi(jumps_left, 1)


func show_aim(pull: Vector2) -> void:
	if pull.length() <= MIN_DRAG:
		hide_aim()
		return

	var dir := pull.normalized()
	var strength := launch_velocity(pull).length() / max_launch_speed
	var length := MAX_AIM_LENGTH * strength
	var dot_scale := Vector2.ONE * lerpf(DOT_MIN_SCALE, DOT_MAX_SCALE, strength)
	for i in DOT_COUNT:
		var dot: Sprite2D = aim_line.get_child(i)
		var dist := DOT_SPACING * (i + 1)
		dot.position = CENTER + dir * dist
		dot.scale = dot_scale
		dot.visible = dist < length

	arrow.position = CENTER + dir * (length + DOT_SPACING)
	arrow.rotation = dir.angle()
	arrow.visible = true


func hide_aim() -> void:
	arrow.visible = false
	for dot in aim_line.get_children():
		dot.visible = false
