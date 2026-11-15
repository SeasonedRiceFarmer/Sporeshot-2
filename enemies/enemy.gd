class_name Enemy
extends CharacterBody2D
# Base for every enemy. To make one: a CharacterBody2D scene with an AnimatedSprite2D
# and a CollisionShape2D, then attach this script (or a script that `extends Enemy`
# and overrides _behavior() for its AI). The hurtbox, damage number, hit flash and
# trail are added automatically. Uses the "take_hit" animation if the sprite has one.

signal knocked_out(enemy: Enemy)

@export var flies := false  ## no gravity outside of hitstun
@export var weight := 1.0  ## higher = harder to knock away
@export var base_knockback := 220.0
@export var knockback_per_damage := 7.0
@export var min_damage_per_hit := 5.0  ## weakest fling
@export var max_damage_per_hit := 15.0  ## full-power fling
@export var label_offset := Vector2(0, -34)  ## where the damage number sits

const PLAYER_LAYER := 2
const ENEMY_LAYER := 4
const FONT := preload("res://ui/wave_banner/font/wave_font.fnt")
const FLASH_SHADER := preload("res://enemies/hit_flash.gdshader")
const DAMAGE_COLORS := [Color.WHITE, Color("ffd23a"), Color("ff8a2a"), Color("ff3a2a")]

var damage := 0.0
var hitstun := 0.0
var hit_cooldown := 0.0
var spin := 0.0
var is_out := false

var sprite: AnimatedSprite2D
var hurtbox: Area2D
var label: Label
var trail: CPUParticles2D
var rest_animation: StringName
var sprite_scale := Vector2.ONE


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = ENEMY_LAYER
	collision_mask = 1
	sprite = find_children("*", "AnimatedSprite2D", false)[0]
	rest_animation = sprite.animation
	sprite_scale = sprite.scale
	var mat := ShaderMaterial.new()
	mat.shader = FLASH_SHADER
	sprite.material = mat
	sprite.animation_finished.connect(_on_animation_finished)
	_make_hurtbox()
	_make_label()
	_make_trail()


# Override in a subclass for AI. Called every physics frame while not stunned;
# set velocity here and the base class moves the body.
func _behavior(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if is_out:
		return
	hit_cooldown -= delta
	for body in hurtbox.get_overlapping_bodies():
		_try_hit(body)

	if hitstun > 0.0:
		hitstun -= delta
		_tumble(delta)
		if hitstun <= 0.0:
			_recover()
	else:
		_behavior(delta)
		if flies:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		else:
			velocity += get_gravity() * delta
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()

	var zone := get_tree().get_first_node_in_group("blast_zone")
	if zone and not zone.contains(global_position):
		knock_out()


func _tumble(delta: float) -> void:
	velocity += get_gravity() * delta
	velocity = velocity.move_toward(Vector2.ZERO, 120.0 * delta)
	var hit := move_and_collide(velocity * delta)
	if hit:
		var n := hit.get_normal()
		if velocity.length() > 250.0:
			velocity = velocity.bounce(n) * 0.55  # bounce off walls and floors when hit hard
			_squash(Vector2(0.75, 1.25) if absf(n.x) > 0.5 else Vector2(1.25, 0.75))
		else:
			velocity = velocity.slide(n)
	sprite.rotation += spin * delta
	trail.emitting = velocity.length() > 260.0


func _recover() -> void:
	trail.emitting = false
	var t := create_tween()
	t.tween_property(sprite, "rotation", 0.0, 0.12)
	if sprite.animation == &"take_hit":
		sprite.play(rest_animation)


func _try_hit(body: Node2D) -> void:
	if hit_cooldown > 0.0 or not body.has_method("on_fling_hit") or not body.get("launching"):
		return
	var max_speed: float = body.get("max_launch_speed") if body.get("max_launch_speed") else 750.0
	var power := clampf(body.velocity.length() / max_speed, 0.15, 1.0)
	take_hit(body.velocity, power, body.global_position)
	body.on_fling_hit(self, power)


## Knock this enemy back. power is 0..1 (how hard the fling was).
func take_hit(hit_velocity: Vector2, power: float, from: Vector2) -> void:
	hit_cooldown = 0.3
	damage += lerpf(min_damage_per_hit, max_damage_per_hit, power)
	var dir := hit_velocity.normalized() if hit_velocity.length() > 10.0 else (global_position - from).normalized()
	dir = (dir + Vector2(0, -0.45)).normalized()  # lift so enemies arc up and away
	var force := (base_knockback + damage * knockback_per_damage) * lerpf(0.6, 1.0, power) / weight
	velocity = dir * force
	hitstun = clampf(force / 1400.0, 0.15, 0.9)
	spin = signf(dir.x if dir.x != 0.0 else 1.0) * force / 45.0

	var heavy := clampf(force / 900.0, 0.0, 1.0)
	HitFx.hit_stop(get_tree(), 0.04 + 0.1 * heavy)
	HitFx.shake(get_viewport(), 1.0 + 5.0 * heavy)
	HitFx.spark(get_parent(), (global_position + from) / 2.0, 1.2 + 1.5 * heavy)
	_flash()
	_squash(Vector2(1.4, 0.65))
	_update_label(true)
	if sprite.sprite_frames.has_animation(&"take_hit"):
		sprite.play(&"take_hit")


## Remove from play (blast zone or pit). Emits knocked_out for the wave system.
func knock_out() -> void:
	if is_out:
		return
	is_out = true
	knocked_out.emit(self)
	var pos := global_position
	var camera := get_viewport().get_camera_2d()
	if camera:  # burst at the screen edge it flew out of, so you see the KO
		var half := get_viewport_rect().size / camera.zoom / 2.0 - Vector2(12, 12)
		var c := camera.get_screen_center_position()
		pos = pos.clamp(c - half, c + half)
	HitFx.spark(get_parent(), pos, 3.5, Color("ff6a3a"))
	HitFx.shake(get_viewport(), 7.0)
	queue_free()


func _flash() -> void:
	var mat := sprite.material as ShaderMaterial
	mat.set_shader_parameter("flash", 1.0)
	var t := create_tween()
	t.tween_method(func(v): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.18)


func _squash(amount: Vector2) -> void:
	sprite.scale = sprite_scale * amount
	var t := create_tween()
	t.tween_property(sprite, "scale", sprite_scale, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _update_label(pop: bool) -> void:
	label.text = str(roundi(damage))
	var k := clampf(damage / 120.0, 0.0, 1.0) * (DAMAGE_COLORS.size() - 1)
	var i := mini(int(k), DAMAGE_COLORS.size() - 2)
	label.modulate = DAMAGE_COLORS[i].lerp(DAMAGE_COLORS[i + 1], k - i)
	if pop:
		label.scale = Vector2(1.9, 1.9)
		var t := create_tween()
		t.tween_property(label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_animation_finished() -> void:
	if sprite.animation == &"take_hit" and hitstun <= 0.0:
		sprite.play(rest_animation)


func _make_hurtbox() -> void:
	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 0
	hurtbox.collision_mask = PLAYER_LAYER
	for shape in find_children("*", "CollisionShape2D", false):
		var copy: CollisionShape2D = shape.duplicate()
		copy.scale *= 1.35  # a bit bigger than the body so fast flings don't skip past
		hurtbox.add_child(copy)
	add_child(hurtbox)


func _make_label() -> void:
	label = Label.new()
	label.name = "DamageLabel"
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.shadow_color = Color("1a1326")
	settings.shadow_offset = Vector2(1, 1)
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(48, 12)
	label.position = label_offset - label.size / 2.0
	label.pivot_offset = label.size / 2.0
	label.z_index = 40
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(label)
	_update_label(false)


func _make_trail() -> void:
	trail = CPUParticles2D.new()
	trail.name = "Trail"
	trail.emitting = false
	trail.amount = 24
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.gravity = Vector2.ZERO
	trail.initial_velocity_max = 0.0
	trail.scale_amount_min = 3.0
	trail.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.8))
	ramp.set_color(1, Color(1, 0.85, 0.4, 0.0))
	trail.color_ramp = ramp
	trail.z_index = -1
	add_child(trail)
