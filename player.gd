extends CharacterBody2D


const SPEED = 300.0
const JUMP_VELOCITY = -400.0
const GROUND_FRICTION = 2400.0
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
const DOUBLE_JUMP_EFFECT = preload("res://double_jump_effect.tscn")

@export var launch_power := 5.0
@export var max_launch_speed := 750.0
@export var launch_time := 0.4

var drag_start := Vector2.ZERO
var dragging := false
var launch_timer := 0.0
var can_launch := true
var jumps_left := MAX_JUMPS

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var arrow: Sprite2D = $AimArrow
@onready var aim_line: Node2D = $AimLine
@onready var anchor: Node2D = $AimAnchor/Circle


func _ready() -> void:
	var dot := aim_line.get_child(0)
	for i in DOT_COUNT - 1:
		aim_line.add_child(dot.duplicate())
	anchor.draw.connect(func(): anchor.draw_arc(Vector2.ZERO, ANCHOR_RADIUS, 0, TAU, 32, Color.WHITE, 1.0, true))


func _physics_process(delta: float) -> void:
	show()
	if position.y>300:
		hide()
	if is_on_floor():
		jumps_left = MAX_JUMPS
		if launch_timer <= 0:
			can_launch = true
	elif jumps_left == MAX_JUMPS:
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

	if launch_timer > 0:
		launch_timer -= delta
		velocity.x = move_toward(velocity.x, 0, friction() * delta)
		move_and_slide()
		return

	if Input.is_action_just_pressed("jump") and jumps_left > 0:
		if not is_on_floor():
			spawn_double_jump_effect()
		velocity.y = JUMP_VELOCITY
		jumps_left -= 1

	var direction := Input.get_axis("left", "right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, friction() * delta)

	move_and_slide()

	if direction:
		sprite.flip_h = direction > 0
	sprite.play("run" if velocity.x != 0 else "idle")


func friction() -> float:
	return GROUND_FRICTION if is_on_floor() else AIR_FRICTION


func spawn_double_jump_effect() -> void:
	var effect: AnimatedSprite2D = DOUBLE_JUMP_EFFECT.instantiate()
	get_parent().add_child(effect)
	effect.global_position = global_position + FEET
	effect.animation_finished.connect(effect.queue_free)


func launch_velocity(pull: Vector2) -> Vector2:
	return (pull * launch_power).limit_length(max_launch_speed)


func launch(pull: Vector2) -> void:
	velocity = launch_velocity(pull)
	launch_timer = launch_time
	can_launch = false
	sprite.flip_h = velocity.x > 0
	sprite.play("attack")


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
