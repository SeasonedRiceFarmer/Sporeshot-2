@tool
extends Node2D
# Enemies knocked outside this rectangle are out (Smash-style blast zone).
# Shown as a red outline in the editor only.

@export var rect := Rect2(-240, -560, 2208, 1160):
	set(value):
		rect = value
		queue_redraw()


func _ready() -> void:
	add_to_group("blast_zone")


func contains(point: Vector2) -> bool:
	return Rect2(global_position + rect.position, rect.size).has_point(point)


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(rect, Color(1, 0.2, 0.2, 0.8), false, 2.0)
