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
@export var attack_knockback := Vector2(440, -280)  ## base push on the player at 0 damage (x = sideways)
@export var attack_damage := 10.0  ## added to the player's number per hit
@export var art_faces_right := true  ## which way the sprite art looks when not flipped
@export var ko_color := Color(0, 0, 0, 0)  ## KO beam colour; fully transparent = use the damage number's colour
@export var ko_rainbow := false  ## always get the special rainbow KO (bosses)
@export var ko_threshold := 0.0  ## damage needed before it can be knocked out; below it, flying off or falling in the void just sends it back to the stage
@export var boss_name := ""  ## set for a boss: a name banner and health bar when it arrives, and a bigger attack warning
@export var armor := 1.0  ## knockback is divided by this too while damage is under ko_threshold

const PLAYER_LAYER := 2
const ENEMY_LAYER := 4
const FLASH_SHADER := preload("res://enemies/hit_flash.gdshader")

var damage := 0.0
var hitstun := 0.0
var hit_cooldown := 0.0
var spin := 0.0
var is_out := false
var entering := 0.0  # > 0 while flying in from the map edge
var entry_tween: Tween
var attacking := false  # set by AI during a lunge/dive; touching the player then hits them
var steers := false  # AI scripts set this so the base class doesn't brake their movement
var returning := false  # flying back to the stage after a knockout it was too tough for
var return_y := 0.0  # height of the spot it's flying back to
var announced := false  # boss banner shown

var sprite: AnimatedSprite2D
var hurtbox: Area2D
var label: DamageLabel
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
	label = DamageLabel.create(self, label_offset)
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
		if body.get("launching") and body.get("hurt_timer") < 0.35:  # flings count again 0.15s after being hit
			_try_hit(body)  # the player's fling always wins
		elif attacking and body.has_method("get_hit") and body.get("hurt_timer") <= 0.0:
			_hit_player(body)

	if entering > 0.0:
		entering -= delta
		if not flies:  # ballistic arc onto the map; ends on landing
			velocity += get_gravity() * delta
			if returning and collision_mask == 0 and velocity.y > 0.0 and global_position.y < return_y - 20.0:
				collision_mask = 1  # coming down onto the stage: solid again so it lands
			move_and_slide()
			if is_on_floor():  # land with a thud instead of sliding off the edge
				entering = 0.0
				returning = false
				velocity.x = 0.0
				_squash(Vector2(1.3, 0.75))
				Sfx.play(&"bonk", 0.7 / weight)
		if entering <= 0.0:
			trail.emitting = false
	elif hitstun > 0.0:
		hitstun -= delta
		_tumble(delta)
		if hitstun <= 0.0:
			_recover()
	else:
		_behavior(delta)
		if flies:
			if not steers:
				velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		else:
			velocity += get_gravity() * delta
			if is_on_floor() and not steers:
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
			Sfx.play(&"bonk", 1.0, clampf((velocity.length() - 400.0) / 60.0, -6.0, 3.0))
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


## Pop into existence at pos (ground enemies), then drop onto the ground below.
func appear_at(pos: Vector2) -> void:
	global_position = pos
	entering = 1.0  # no AI until it has landed
	trail.emitting = false
	sprite.scale = Vector2.ZERO
	var t := create_tween()
	t.tween_property(sprite, "scale", sprite_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	HitFx.spark(get_parent(), pos, 2.0, Color("b8f0ff"))
	Sfx.play(&"spawn")
	_announce()


## Fly in from start (off the map edge) to target. Ground enemies are launched in an arc
## and land near target; flyers glide in and hover there. Used by the wave manager.
func enter_from(start: Vector2, target: Vector2, duration := 1.2) -> void:
	global_position = start
	face(signf(target.x - start.x))
	trail.emitting = true
	if flies:
		velocity = Vector2.ZERO
		entering = duration
		entry_tween = create_tween()
		entry_tween.tween_property(self, "global_position", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		# get_gravity() is zero until the first physics frame, so use the project setting here.
		var g := Vector2.DOWN * float(ProjectSettings.get_setting("physics/2d/default_gravity"))
		velocity = (target - start) / duration - 0.5 * g * duration
		entering = duration + 1.0  # extra time in case it lands a bit late
	_announce()


func _hit_player(player: Node2D) -> void:
	var side := signf(player.global_position.x - global_position.x)
	if side == 0.0:
		side = 1.0
	player.get_hit(Vector2(side * attack_knockback.x, attack_knockback.y), attack_damage)
	HitFx.spark(get_parent(), (player.global_position + global_position) / 2.0, 1.5, Color("ff5a4a"))
	attacking = false


## Point the sprite left (-1) or right (+1).
func face(dir: float) -> void:
	if dir != 0.0:
		sprite.flip_h = (dir < 0.0) == art_faces_right


## Brief red flash + crouch: the "I'm about to attack" warning. Bosses get a bigger one:
## a "!" over their head, a ground shake and a deeper rumble.
func telegraph(duration: float) -> void:
	_squash(Vector2(1.2, 0.8))
	Sfx.play(&"warn", 0.9 / sqrt(weight))
	if boss_name != "":
		_boss_warning(duration)
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(1.8, 0.45, 0.45), duration * 0.5)
	t.tween_property(sprite, "modulate", Color.WHITE, duration * 0.5)


## Is there ground just ahead in this direction? Walkers use it to avoid walking off edges.
func ground_ahead(dir: float, reach := 18.0) -> bool:
	var from := global_position + Vector2(dir * reach, 0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 80), 1)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Knock this enemy back. power is 0..1 (how hard the fling was).
func take_hit(hit_velocity: Vector2, power: float, from: Vector2) -> void:
	attacking = false
	entering = 0.0
	if returning:  # hit on the way back up: solid again so it can't fall through the floor
		returning = false
		collision_mask = 1
	if entry_tween:
		entry_tween.kill()
	hit_cooldown = 0.3
	damage += lerpf(min_damage_per_hit, max_damage_per_hit, power)
	var dir := hit_velocity.normalized() if hit_velocity.length() > 10.0 else (global_position - from).normalized()
	dir = (dir + Vector2(0, -0.45)).normalized()  # lift so enemies arc up and away
	var force := (base_knockback + damage * knockback_per_damage) * lerpf(0.6, 1.0, power) / weight
	if damage < ko_threshold:
		force /= armor  # shrugs hits off until it's worn down
	velocity = dir * force
	hitstun = clampf(force / 1400.0, 0.15, 0.9)
	spin = signf(dir.x if dir.x != 0.0 else 1.0) * force / 45.0

	var heavy := clampf(force / 900.0, 0.0, 1.0)
	if ko_threshold > 0.0 and damage >= ko_threshold and damage - lerpf(min_damage_per_hit, max_damage_per_hit, power) < ko_threshold:
		_threshold_reached()
	HitFx.hit_stop(get_tree(), 0.04 + 0.1 * heavy)
	HitFx.shake(get_viewport(), 1.0 + 5.0 * heavy, dir)
	HitFx.spark(get_parent(), (global_position + from) / 2.0, 1.2 + 1.5 * heavy)
	Sfx.play(&"hit", lerpf(0.95, 0.75, heavy))  # pitched down: less click, more thump
	if heavy > 0.25:
		Sfx.play(&"hit_heavy", lerpf(1.0, 0.8, heavy), lerpf(-8.0, 0.0, heavy))
	if heavy > 0.6:
		Music.duck(4.0 * heavy)
	_flash()
	_squash(Vector2(1.4, 0.65))
	label.set_damage(damage)
	if sprite.sprite_frames.has_animation(&"take_hit"):
		sprite.play(&"take_hit")


## Remove from play (blast zone or pit). Emits knocked_out for the wave system.
## Below ko_threshold it flies back to the stage instead, unless forced (cheats).
func knock_out(force := false) -> void:
	if is_out:
		return
	if damage < ko_threshold and not force:
		_return_to_stage()
		return
	is_out = true
	knocked_out.emit(self)
	var color := ko_color if ko_color.a > 0.0 else label.modulate
	var waves := get_tree().get_first_node_in_group("wave_manager")
	var last_of_wave: bool = waves != null and waves.remaining == 0 and not waves.spawning
	KoFx.knockout(self, velocity, color, ko_rainbow or last_of_wave)  # beam, KO! message, shake and boom
	queue_free()


# Too tough to be knocked out yet: shoot back up onto the stage in a high arc, passing
# through the islands on the way up, and land on the landing spot nearest to where it fell.
func _return_to_stage() -> void:
	var g := Vector2.DOWN * float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var start := global_position
	var zone := get_tree().get_first_node_in_group("blast_zone")
	if zone:  # back inside the blast zone right away, so it doesn't count as out again
		var r := Rect2(zone.global_position + zone.rect.position, zone.rect.size).grow(-60.0)
		start = start.clamp(r.position, r.end)
	var target := start
	var best := INF
	for spot: Node2D in get_tree().get_nodes_in_group("landing_spot"):
		var d := absf(spot.global_position.x - start.x)
		if d < best:
			best = d
			target = spot.global_position
	global_position = start
	hitstun = 0.0
	attacking = false
	spin = 0.0
	sprite.rotation = 0.0
	if entry_tween:
		entry_tween.kill()
	if flies:
		enter_from(start, target + Vector2(0, -90), 1.0)
	else:
		# Top of the arc: above the landing spot, and a hop up from where it came back in.
		# Knocked out the top, it's already high enough to just drop.
		var peak_y := target.y - 160.0
		if start.y > peak_y:
			peak_y = minf(peak_y, start.y - 60.0)
		else:
			peak_y = start.y
		var up := sqrt(2.0 * g.y * (start.y - peak_y))
		var duration := up / g.y + sqrt(2.0 * (target.y - peak_y) / g.y)
		velocity = Vector2((target.x - start.x) / duration, -up)
		entering = duration + 1.5
		returning = true
		return_y = target.y
		collision_mask = 0  # pass up through the islands
		trail.emitting = true
	_flash()
	_squash(Vector2(0.7, 1.4))
	HitFx.spark(get_parent(), global_position, 2.5, Color("ff6a3a"))
	Sfx.play(&"boing", 0.7)
	Sfx.play(&"hit_heavy", 0.5, -4.0)


# The boss's bigger attack warning: "!" over its head, ground shake, deeper rumble.
func _boss_warning(duration: float) -> void:
	var mark := Label.new()
	mark.text = "!"
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.z_index = 70
	var s := LabelSettings.new()
	s.font = preload("res://ui/font/pixel_font.fnt")
	s.font_size = 42
	s.font_color = Color(1, 0.29, 0.23)
	s.shadow_color = Color(0.004, 0.086, 0.051)
	s.shadow_offset = Vector2(4, 4)
	mark.label_settings = s
	add_child(mark)
	mark.reset_size()
	mark.position = label_offset + Vector2(-mark.size.x / 2.0, -mark.size.y - 30.0)  # clear of the damage number
	mark.pivot_offset = mark.size / 2.0
	var t := mark.create_tween()
	t.tween_property(mark, "scale", Vector2.ONE, 0.15).from(Vector2(2.2, 2.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(duration - 0.15, 0.05))
	t.tween_callback(mark.queue_free)
	var blink := mark.create_tween().set_loops()  # flicker red/white so it reads at a glance
	blink.tween_callback(func(): s.font_color = Color.WHITE).set_delay(0.08)
	blink.tween_callback(func(): s.font_color = Color(1, 0.29, 0.23)).set_delay(0.08)
	HitFx.shake(get_viewport(), 3.5, Vector2.DOWN)
	HitFx.spark(get_parent(), global_position + Vector2(0, 18), 1.6, Color("ddb292"))
	Sfx.play(&"thud", 0.6, 2.0)


# Damage just reached ko_threshold: from now on it can be knocked out.
func _threshold_reached() -> void:
	Sfx.play(&"wave_clear", 1.25, -2.0)
	Sfx.play(&"ko", 0.7, -6.0)
	HitFx.spark(get_parent(), global_position + label_offset, 3.0, Color("ff3a2a"))
	HitFx.hit_stop(get_tree(), 0.18)  # a beat to say "now you can finish it"
	HitFx.shake(get_viewport(), 7.0)


# Boss arrival: name banner, a dramatic zoom and a low boom.
func _announce() -> void:
	if announced or boss_name == "":
		return
	announced = true
	var layer := CanvasLayer.new()
	layer.layer = 11
	get_tree().current_scene.add_child(layer)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 16)  # the big font's glyphs hang low
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(box)
	var font := preload("res://ui/font/pixel_font.fnt")
	for line in [[boss_name.to_upper(), 56, Color(1, 0.82, 0.23)], ["Get it to %d to knock it out" % roundi(ko_threshold), 21, Color.WHITE]]:
		if line[0] == "Get it to 0 to knock it out":
			continue
		var l := Label.new()
		l.text = line[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var s := LabelSettings.new()
		s.font = font
		s.font_size = line[1]
		s.font_color = line[2]
		s.shadow_color = Color(0.004, 0.086, 0.051)
		s.shadow_offset = Vector2(6, 6) if line[1] > 30 else Vector2(3, 3)
		l.label_settings = s
		box.add_child(l)
	BossBar.create(self)
	var view := get_viewport().get_visible_rect().size
	box.reset_size()
	box.size.x = view.x
	box.position = Vector2(-view.x, 190)  # under the health bar
	var t := box.create_tween()
	t.tween_property(box, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.2)
	t.tween_property(box, "position:x", view.x, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(layer.queue_free)
	var camera := get_viewport().get_camera_2d()
	if camera and camera.has_method("punch_in"):
		camera.punch_in(global_position, 1.4)
	HitFx.shake(get_viewport(), 8.0)
	Sfx.play(&"ko", 0.5, -2.0)
	Music.duck(8.0, 0.6, 1.0)


func _flash() -> void:
	var mat := sprite.material as ShaderMaterial
	mat.set_shader_parameter("flash", 1.0)
	var t := create_tween()
	t.tween_method(func(v): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.18)


func _squash(amount: Vector2) -> void:
	sprite.scale = sprite_scale * amount
	var t := create_tween()
	t.tween_property(sprite, "scale", sprite_scale, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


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
