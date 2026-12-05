class_name Victory
extends Node
# The victory ceremony. After the last wave, a gold emblem lights up on the main island.
# A "YOU WON!" slams in and an arrow points the way to the emblem (from the screen edge if
# it's off screen). Stepping into it turns the world golden-hour amber for the rest of the run: light shafts
# come down, a gold ring settles over the emblem, the music softens into piano and a crowd
# cheers somewhere far away. Then Continue? (endless) and Quit fade in. The player keeps
# full control the whole time. Layout lives in victory.tscn; art in ui/victory/textures.

const CROWD := "res://assets/vendor/Kyles_Crowd/crowd_surge.ogg"
const TITLE := "res://ui/title/title_screen.tscn"
const EMBLEM_DELAY := 1.0  ## seconds after the last KO before the emblem lights up
const GRADE_TIME := 1.5  ## seconds for the world to turn amber
const BUTTONS_DELAY := 4.0  ## seconds after stepping in before the buttons show
const RING_FROM := -210.0  ## ring height above the emblem as it starts descending
const RING_TO := -105.0  ## where it settles
const SHAFT_ANGLE := -22.0  ## degrees; the light comes in from the upper right
const PIANO_FROM := 20.0  ## seconds into the piano track to start; the drums come in at 24
const WON_TOP := 22.0  ## where "YOU WON!" moves up to once the HUD has faded
const WARM := Color(1.0, 0.9, 0.74)  ## tint on the player in the golden light
const ARROW_EDGE := 70.0  ## how far in from the screen edge the arrow stays when the emblem is off screen

@onready var emblem: Area2D = $Emblem
@onready var grade: ShaderMaterial = $Grade/Rect.material
@onready var grade_layer: CanvasLayer = $Grade
@onready var glow: Node2D = $Light/Glow
@onready var ring: Sprite2D = $Light/Glow/Ring
@onready var shafts: Node2D = $Light/Glow/Shafts
@onready var buttons: Control = $UI/Buttons
@onready var won_label: Label = $UI/Won
@onready var arrow: Sprite2D = $UI/Arrow
@onready var continue_button: Button = $UI/Buttons/Row/Endless/Continue
@onready var quit_button: Button = $UI/Buttons/Row/Quit

var triggered := false


func _ready() -> void:
	add_to_group("victory")
	emblem.hide()
	emblem.monitoring = false
	grade_layer.hide()
	glow.hide()
	buttons.hide()
	won_label.hide()
	arrow.hide()
	emblem.body_entered.connect(_on_body_entered)
	quit_button.pressed.connect(leave_to_title)
	await get_tree().process_frame  # the wave manager joins its group in its own _ready
	var waves := get_tree().get_first_node_in_group("wave_manager")
	if waves:
		waves.all_waves_cleared.connect(start)


## Light up the emblem on the main island, where the player first spawned.
func start() -> void:
	await get_tree().create_timer(EMBLEM_DELAY).timeout
	var spawn := get_tree().get_first_node_in_group("spawn_point") as Node2D
	if spawn == null:
		return
	emblem.global_position = _floor_below(spawn.global_position)
	emblem.modulate.a = 0.0
	emblem.show()
	emblem.monitoring = true
	var t := emblem.create_tween()
	t.tween_property(emblem, "modulate:a", 1.0, 0.8)
	t.tween_callback(_pulse)
	Sfx.play(&"wave_clear", 0.8, -6.0)
	_show_won()
	arrow.show()


# "YOU WON!" slams in under the wave counter, then holds for the rest of the run.
func _show_won() -> void:
	won_label.show()
	won_label.pivot_offset = won_label.size / 2.0
	won_label.scale = Vector2(2.5, 2.5)
	won_label.modulate.a = 0.0
	var t := won_label.create_tween().set_parallel()
	t.tween_property(won_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(won_label, "modulate:a", 1.0, 0.15)
	HitFx.shake(get_viewport(), 6.0)


# The arrow bobs above the emblem, or waits at the screen edge pointing toward it.
func _process(_delta: float) -> void:
	if not arrow.visible:
		return
	var view := get_viewport().get_visible_rect().size
	var target := get_viewport().get_canvas_transform() * (emblem.global_position + Vector2(0, -16))
	var bob := sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 6.0
	var inner := Rect2(Vector2(ARROW_EDGE, ARROW_EDGE + 60.0), view - Vector2(ARROW_EDGE * 2.0, ARROW_EDGE * 2.0 + 60.0))
	if inner.has_point(target + Vector2(0, -60)):
		arrow.position = (target + Vector2(0, -50.0 + bob)).round()
		arrow.rotation = 0.0
	else:
		var pos := target.clamp(inner.position, inner.end)
		arrow.rotation = (target - pos).angle() - PI / 2.0
		arrow.position = (pos - Vector2.DOWN.rotated(arrow.rotation) * bob).round()


# The spawn point floats a little above the ground; put the emblem on the floor under it.
func _floor_below(at: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(at, at + Vector2(0, 400), 1)
	var hit := emblem.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.position if hit else at


func _pulse() -> void:
	var t := emblem.create_tween().set_loops()
	t.tween_property(emblem, "modulate:a", 0.65, 0.8).set_trans(Tween.TRANS_SINE)
	t.tween_property(emblem, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		transform()


## The one-way change to golden hour. Movement is left alone.
func transform() -> void:
	if triggered:
		return
	triggered = true
	create_tween().tween_property(arrow, "modulate:a", 0.0, 0.3)
	create_tween().tween_property(won_label, "position:y", WON_TOP, 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)  # up where the wave counter was
	get_tree().create_timer(0.3).timeout.connect(arrow.hide)
	grade_layer.show()
	var t := create_tween()
	t.tween_method(func(v: float): grade.set_shader_parameter("amount", v), 0.0, 1.0, GRADE_TIME) \
		.set_trans(Tween.TRANS_SINE)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		for c in hud.get_children():
			if c is CanvasItem:
				create_tween().tween_property(c, "modulate:a", 0.0, 1.0)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("damage_label"):  # it isn't covered by the amber, so let it go
		create_tween().tween_property(player.damage_label, "modulate:a", 0.0, 1.0)
	if player:
		_lift_player(player)
	var pause_menu := get_tree().get_first_node_in_group("pause_menu")
	if pause_menu:
		pause_menu.hide_button = true
	Music.play(&"ceremony", PIANO_FROM)
	Music.play_ambience(CROWD, -2.0, 3.0)  # loops under the piano until you quit or restart
	_show_light()
	get_tree().create_timer(BUTTONS_DELAY).timeout.connect(_show_buttons)


# Draw the player's sprite above the light and the amber (so the ring and shafts never cover
# it, and it stays in colour, warmly lit). Only the sprite moves layers; it follows the body.
func _lift_player(player: Node2D) -> void:
	var sprite: CanvasItem = player.get("sprite")
	if sprite == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = $Light.layer + 1
	layer.follow_viewport_enabled = true
	add_child(layer)
	var holder := Node2D.new()
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.modulate = WARM
	layer.add_child(holder)
	var follow := RemoteTransform2D.new()
	player.add_child(follow)
	follow.remote_path = follow.get_path_to(holder)
	sprite.reparent(holder, false)


func _show_light() -> void:
	glow.global_position = emblem.global_position
	glow.modulate.a = 0.0
	glow.show()
	create_tween().tween_property(glow, "modulate:a", 1.0, 2.0)
	for s: Sprite2D in shafts.get_children():  # each shaft breathes at its own pace
		s.rotation_degrees = SHAFT_ANGLE
		var base := s.modulate.a
		var t := s.create_tween().set_loops()
		var time := randf_range(2.2, 3.4)
		t.tween_property(s, "modulate:a", base * 0.55, time).set_trans(Tween.TRANS_SINE)
		t.tween_property(s, "modulate:a", base, time).set_trans(Tween.TRANS_SINE)
	ring.position.y = RING_FROM
	var r := ring.create_tween()
	r.tween_property(ring, "position:y", RING_TO, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	r.tween_callback(func():
		var bob := ring.create_tween().set_loops()
		bob.tween_property(ring, "position:y", RING_TO - 6.0, 1.6).set_trans(Tween.TRANS_SINE)
		bob.tween_property(ring, "position:y", RING_TO, 1.6).set_trans(Tween.TRANS_SINE))


func _show_buttons() -> void:
	buttons.modulate.a = 0.0
	buttons.show()
	create_tween().tween_property(buttons, "modulate:a", 1.0, 1.0)


func leave_to_title() -> void:
	Music.stop_ambience(0.5)
	Music.muffle(false)
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE)
