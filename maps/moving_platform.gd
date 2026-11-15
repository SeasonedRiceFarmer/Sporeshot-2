extends AnimatableBody2D

@export var travel := Vector2(96, 0)
@export var period := 4.0

var start := Vector2.ZERO
var time := 0.0


func _ready() -> void:
	start = position


func _physics_process(delta: float) -> void:
	time += delta
	position = start + travel * (0.5 - 0.5 * cos(time * TAU / period))
