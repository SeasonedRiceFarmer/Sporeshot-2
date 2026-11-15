class_name Wave
extends Resource
# One wave: the enemies it sends in, in order.

@export var enemies: Array[PackedScene] = []
@export var spawn_interval := 0.7  ## seconds between enemies flying in
