extends CanvasLayer
# Game over: pauses the game, drains the screen to grey, shows the run summary and Restart.
# Layout lives in game_over.tscn. The invisible Continue button (bottom-right corner) is for testing.

@onready var drain: ShaderMaterial = $Drain.material
@onready var summary: Label = $Center/Box/Summary
@onready var restart: Button = $Center/Box/Restart


func _ready() -> void:
	get_tree().get_first_node_in_group("player").out_of_hearts.connect(_show)


func _show() -> void:
	var waves := get_tree().get_first_node_in_group("wave_manager")
	if waves:
		summary.text = "Wave %d reached\n%d enemies knocked out" % [maxi(waves.reached, 1), waves.knocked_out_total]
	show()
	get_tree().paused = true
	create_tween().tween_method(func(v): drain.set_shader_parameter("amount", v), 0.0, 1.0, 0.6)
	restart.grab_focus()


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_continue_pressed() -> void:  # testing only: full hearts, back at the spawn point
	hide()
	get_tree().paused = false
	var player := get_tree().get_first_node_in_group("player")
	player.global_position = get_tree().get_first_node_in_group("spawn_point").global_position
	player.velocity = Vector2.ZERO
	player.refill_hearts()
