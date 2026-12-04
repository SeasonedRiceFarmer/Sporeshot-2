class_name DamageLabel
extends Label
# The damage number over enemies and the player: white -> yellow -> orange -> red as it climbs.
# Look is in damage_label.tscn. It's drawn in screen space at a whole-pixel size so it stays
# crisp however the camera zooms, and follows the point above its owner's head.

const COLORS := [Color.WHITE, Color("ffd23a"), Color("ff8a2a"), Color("ff3a2a")]
const RED_AT := 120.0  ## damage at which the number is fully red

var target: Node2D
var offset := Vector2.ZERO  # in the target's local space
var goal := 0.0  # > 0: shown as "damage/goal" (a boss that can't be knocked out before this)


## Adds a damage number floating at `at` above `parent` (freed together with it).
static func create(parent: Node2D, at: Vector2) -> DamageLabel:
	var layer: CanvasLayer = load("res://enemies/damage_label.tscn").instantiate()
	parent.add_child(layer)
	var l: DamageLabel = layer.get_node("DamageLabel")
	l.target = parent
	l.offset = at
	return l


# Position right before drawing, after the camera has moved (otherwise it wobbles).
func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_follow)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_follow)


func _follow() -> void:
	if is_instance_valid(target):
		visible = target.is_visible_in_tree()
		position = (target.get_global_transform_with_canvas() * offset - size / 2.0).round()


func set_damage(value: float, pop := true) -> void:
	text = str(roundi(value)) if goal <= 0.0 or value >= goal else "%d/%d" % [roundi(value), roundi(goal)]
	var k := clampf(value / RED_AT, 0.0, 1.0) * (COLORS.size() - 1)
	var i := mini(int(k), COLORS.size() - 2)
	modulate = COLORS[i].lerp(COLORS[i + 1], k - i)
	if pop:
		scale = Vector2(5.7, 5.7)
		create_tween().tween_property(self, "scale", Vector2(3, 3), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
