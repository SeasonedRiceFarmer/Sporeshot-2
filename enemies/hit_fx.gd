class_name HitFx
extends Node2D
# Hit juice: hit-stop, screen shake, and a pixel spark burst (an instance of this node).

const GRID := 2.0  # world pixels per art pixel, so sparks match the map's chunky pixels

static var _stop_until := 0


static func hit_stop(tree: SceneTree, duration: float) -> void:
	Engine.time_scale = 0.05
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	_stop_until = maxi(_stop_until, until)
	await tree.create_timer(duration, true, false, true).timeout
	if until >= _stop_until:  # no longer freeze was started meanwhile
		Engine.time_scale = 1.0


static func shake(viewport: Viewport, strength: float) -> void:
	var camera := viewport.get_camera_2d()
	if camera == null or strength < 0.5:
		return
	var rest: Vector2 = camera.get_meta("shake_rest", camera.offset)
	camera.set_meta("shake_rest", rest)
	var t := camera.create_tween().set_ignore_time_scale(true)
	for i in 6:
		var k := strength * (1.0 - i / 6.0)
		t.tween_property(camera, "offset", rest + Vector2(randf_range(-k, k), randf_range(-k, k)).round(), 0.035)
	t.tween_property(camera, "offset", rest, 0.035)


static func spark(parent: Node, pos: Vector2, size: float, color := Color("ffe066")) -> void:
	var s := HitFx.new()
	s.size = size
	s.tint = color
	s.top_level = true
	s.z_index = 50
	parent.add_child(s)
	s.global_position = pos


var size := 1.0
var tint := Color("ffe066")
var age := 0.0
var rays: Array[Vector2] = []
const LIFE := 0.25


func _ready() -> void:
	var n := 8
	for i in n:
		rays.append(Vector2.RIGHT.rotated(TAU * i / n + randf_range(-0.25, 0.25)))


func _process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := age / LIFE
	var fade := 1.0 - t
	var reach := lerpf(6.0, 22.0, sqrt(t)) * size
	for dir in rays:
		var steps := 3
		for k in steps:
			var p := (dir * reach * (0.45 + 0.55 * k / steps) / GRID).round() * GRID
			var c := Color.WHITE if k < steps - 1 else tint
			c.a = fade
			draw_rect(Rect2(p - Vector2(GRID, GRID) * 0.5, Vector2(GRID, GRID)), c)
	if t < 0.4:
		var core := Color(1, 1, 1, 1.0 - t / 0.4)
		var r := ceilf(3.0 * size / GRID) * GRID
		draw_rect(Rect2(Vector2(-r, -GRID / 2), Vector2(2 * r, GRID)), core)
		draw_rect(Rect2(Vector2(-GRID / 2, -r), Vector2(GRID, 2 * r)), core)
