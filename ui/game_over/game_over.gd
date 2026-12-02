extends CanvasLayer
# Game over: pauses the game, drains the screen to grey, shows the run summary and Restart.
# Layout lives in game_over.tscn. The invisible Continue button (bottom-right corner) is for testing.

@onready var drain: ShaderMaterial = $Drain.material
@onready var center: Control = $Center
@onready var title: Label = $Center/Box/Title
@onready var fallen: Control = $Center/Box/Fallen
@onready var mushroom: AnimatedSprite2D = $Center/Box/Fallen/Mushroom
@onready var summary: Label = $Center/Box/Summary
@onready var restart: Button = $Center/Box/Restart
var pulse: Tween


func _ready() -> void:
	get_tree().get_first_node_in_group("player").out_of_hearts.connect(_show)


func _show() -> void:
	var waves := get_tree().get_first_node_in_group("wave_manager")
	var wave: int = maxi(waves.reached, 1) if waves else 1
	var kos: int = waves.knocked_out_total if waves else 0
	_set_summary(wave, 0)
	for c: Control in [title, summary, restart]:
		c.modulate.a = 0.0
	restart.disabled = true
	show()
	get_tree().paused = true
	Sfx.play(&"game_over")
	Music.stop(1.2)

	mushroom.visible = false
	mushroom.play(&"hit")

	var t := create_tween()
	t.tween_method(func(v): drain.set_shader_parameter("amount", v), 0.0, 1.0, 0.6)
	t.tween_callback(_center_pivots)
	t.tween_callback(func(): mushroom.visible = true)
	t.tween_property(mushroom, "position:y", fallen.custom_minimum_size.y, 0.4).from(-400.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(_land)
	t.tween_interval(0.5)
	t.tween_callback(mushroom.play.bind(&"die"))
	t.tween_interval(0.7)  # frame 7 of "die" is where it hits the ground
	t.tween_callback(_thud)
	t.tween_interval(0.4)
	t.tween_property(title, "modulate:a", 1.0, 0.05)
	t.parallel().tween_property(title, "scale", Vector2.ONE, 0.18).from(Vector2(2.5, 2.5)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(_shake.bind(10.0))
	t.tween_callback(Sfx.play.bind(&"ko", 0.8))
	t.tween_interval(0.3)
	t.tween_property(summary, "modulate:a", 1.0, 0.2)
	t.tween_method(func(n): _set_summary(wave, int(n)), 0.0, float(kos), clampf(kos * 0.04, 0.2, 1.0))
	t.tween_interval(0.2)
	t.tween_callback(_show_restart)


func _center_pivots() -> void:
	title.pivot_offset = title.size / 2.0
	restart.pivot_offset = restart.size / 2.0
	mushroom.position.x = fallen.size.x / 2.0


func _land() -> void:
	mushroom.play(&"idle")
	_squash(Vector2(4.8, 3.1))
	_dust(mushroom.global_position, 2.5)
	_shake(4.0)
	Sfx.play(&"thud")


func _thud() -> void:
	_squash(Vector2(4.4, 3.6))
	_dust(mushroom.global_position + Vector2(-68, 0), 3.0)
	_shake(6.0)
	Sfx.play(&"thud", 0.75)


func _squash(to: Vector2) -> void:
	mushroom.scale = to
	create_tween().tween_property(mushroom, "scale", Vector2(4, 4), 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _dust(pos: Vector2, size: float) -> void:
	HitFx.spark(fallen, pos, size, Color("ddb292"))


func _set_summary(wave: int, kos: int) -> void:
	summary.text = "Wave %d reached\n%d enemies knocked out" % [wave, kos]


func _shake(strength: float) -> void:
	var t := create_tween()
	for i in 6:
		var k := strength * (1.0 - i / 6.0)
		t.tween_property(center, "position", Vector2(randf_range(-k, k), randf_range(-k, k)).round(), 0.03)
	t.tween_property(center, "position", Vector2.ZERO, 0.03)


func _show_restart() -> void:
	restart.disabled = false
	restart.grab_focus()
	var t := create_tween()
	t.tween_property(restart, "modulate:a", 1.0, 0.15)
	t.parallel().tween_property(restart, "scale", Vector2.ONE, 0.3).from(Vector2(0.6, 0.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pulse = create_tween().set_loops()
	pulse.tween_interval(0.3)
	pulse.tween_property(restart, "scale", Vector2(1.06, 1.06), 0.45).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(restart, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_continue_pressed() -> void:  # testing only: full hearts, back at the spawn point
	if pulse:
		pulse.kill()
	restart.scale = Vector2.ONE
	hide()
	get_tree().paused = false
	var player := get_tree().get_first_node_in_group("player")
	player.respawn(get_tree().get_first_node_in_group("spawn_point").global_position)
	player.refill_hearts()
	Music.play(&"fight")
