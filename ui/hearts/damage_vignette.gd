extends ColorRect
# Flashes a red vignette whenever the player loses a heart (stronger on the last one).

var last_hearts := -1


func _ready() -> void:
	# Own copy of the material: scene resources are shared, so after a restart the new level
	# would otherwise inherit the old level's half-faded red (it froze mid-fade at game over).
	material = material.duplicate()
	(material as ShaderMaterial).set_shader_parameter("strength", 0.0)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var player := get_tree().get_first_node_in_group("player")
	if player:
		last_hearts = player.hearts
		player.hearts_changed.connect(_on_hearts_changed)


func _on_hearts_changed(hearts: int) -> void:
	if hearts < last_hearts:
		flash(1.0 if hearts == 0 else 0.75, 1.2 if hearts == 0 else 0.7)
	last_hearts = hearts


func flash(peak: float, duration: float) -> void:
	var mat := material as ShaderMaterial
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_method(func(v): mat.set_shader_parameter("strength", v), peak, 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
