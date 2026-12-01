extends Control
# Player portrait + hearts (layout in heart_hud.tscn). Follows the player's hearts_changed signal.

const FULL := preload("res://ui/hearts/textures/heart_full.png")
const EMPTY := preload("res://ui/hearts/textures/heart_empty.png")

@onready var portrait: AnimatedSprite2D = $Portrait
@onready var hearts := $Hearts.get_children()


func _ready() -> void:
	get_tree().get_first_node_in_group("player").hearts_changed.connect(_on_hearts_changed)
	portrait.animation_finished.connect(func(): portrait.play(&"idle"))


func _on_hearts_changed(count: int) -> void:
	for i in hearts.size():
		var heart: TextureRect = hearts[i]
		var full := i < count
		if heart.texture == FULL and not full:  # this heart was just lost
			portrait.play(&"hit")
			_pop(portrait, Vector2(2, 2))
			_pop(heart, Vector2.ONE)
		heart.texture = FULL if full else EMPTY


func _pop(node: CanvasItem, rest_scale: Vector2) -> void:  # white flash + bounce
	if node is Control:
		node.pivot_offset = node.size / 2.0
	node.modulate = Color(4, 4, 4)
	node.scale = rest_scale * 1.4
	var t := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)  # finish even when game over pauses
	t.tween_property(node, "modulate", Color.WHITE, 0.25)
	t.tween_property(node, "scale", rest_scale, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
