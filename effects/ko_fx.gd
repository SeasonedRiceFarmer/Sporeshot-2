class_name KoFx
extends Node2D
# Platform-fighter knockout. KoFx.knockout() does the whole thing for anyone who's out
# (enemies through the blast zone or a pit, and the player losing a heart):
#  - the KO beam: an endless band of pixel-art energy through the point where they left the
#    screen, shooting back toward the stage, behind the islands and fighters, coloured from
#    their damage number (drawn by ko_blast.gdshader on the map's pixel grid)
#  - a "KO!" message that slams in near that spot
#  - a short freeze, directional shake, the boom and a music dip
# Everything runs in real time (hit-stop can't slow it) and keeps going on the paused
# game over screen.

const SHADER := preload("res://effects/ko_blast.gdshader")
const FONT := preload("res://ui/font/pixel_font.fnt")
const LIFE := 1.6
const WIDTH := 32.0  ## band half-width, world px
const PIX := 4.0  ## world px per effect pixel (2 map pixels)
const SPAN := 4000.0  ## how far the band is drawn each way (well past any screen)

static var _white: ImageTexture

var dir := Vector2.RIGHT  # from the blast point toward the stage
var tint := Color("ffd23a")
var rainbow := false
var start := 0
var mat: ShaderMaterial
var area := Rect2()  # local rect the shader is drawn over


## Knock `who` out: beam, KO! message, freeze, shake and sound. velocity is how they were
## moving; color is the beam's colour (a washed-out one falls back to yellow). rainbow
## makes it a special rainbow KO (bosses, the last enemy of a wave).
static func knockout(who: Node2D, velocity: Vector2, color: Color, rainbow := false) -> void:
	var pos := who.global_position
	var camera := who.get_viewport().get_camera_2d()
	if camera:  # at the screen edge they flew out of, so you see the KO
		var half := who.get_viewport_rect().size / camera.zoom / 2.0 - Vector2(12, 12)
		var c := camera.get_screen_center_position()
		pos = pos.clamp(c - half, c + half)
	if color.s < 0.3:
		color = Color("ffd23a")
	var parent := who.get_parent()
	var fx := blast(parent, pos, velocity, color, rainbow)
	_ko_message(who, pos, fx.dir, color, rainbow)
	HitFx.hit_stop(who.get_tree(), 0.07)
	HitFx.shake(who.get_viewport(), 12.0, who.global_position - pos)  # toward where they flew off
	Sfx.play(&"ko")
	Sfx.play(&"hit_heavy", 0.6, 2.0)
	Music.duck(10.0, 0.35, 1.0)
	Sfx.play(&"ko", 0.6, -6.0, 0.14)  # deeper echo right after, like it hit something far away


## Just the beam, through world_pos. exit_velocity is how the fighter was moving; the beam
## points the opposite way, leaning toward the middle of the view.
static func blast(parent: Node, world_pos: Vector2, exit_velocity: Vector2, color: Color, rainbow := false) -> KoFx:
	var fx := KoFx.new()
	fx.tint = color
	fx.rainbow = rainbow
	fx.z_index = -10  # behind the map (0), in front of the backdrop (-100)
	fx.process_mode = Node.PROCESS_MODE_ALWAYS
	var to_center := Vector2.ZERO
	var camera := parent.get_viewport().get_camera_2d()
	if camera:
		to_center = (camera.get_screen_center_position() - world_pos).normalized()
	var back := -exit_velocity.normalized() if exit_velocity.length() > 50.0 else to_center
	fx.dir = (back + to_center).normalized()
	if fx.dir == Vector2.ZERO:
		fx.dir = to_center if to_center != Vector2.ZERO else Vector2.UP
	parent.add_child(fx)
	fx.global_position = world_pos
	return fx


# "KO!" slams in near where they left the screen, wobbles, then pops away.
static func _ko_message(who: Node, world_pos: Vector2, beam_dir: Vector2, color: Color, rainbow := false) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11  # above the HUD
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var label := Label.new()
	label.text = "KO!"
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = 84
	settings.font_color = Color.WHITE.lerp(color, 0.25)
	settings.shadow_color = color.darkened(0.55)
	settings.shadow_offset = Vector2(8, 8)
	label.label_settings = settings
	layer.add_child(label)
	who.get_tree().current_scene.add_child(layer)

	var view := who.get_viewport().get_visible_rect().size
	var screen := who.get_viewport().get_canvas_transform() * world_pos
	var spot := screen + beam_dir * 170.0  # a little way in from the edge, along the beam
	label.reset_size()
	var half := label.size / 2.0
	spot = spot.clamp(half + Vector2(24, 70), view - half - Vector2(24, 24))
	label.position = (spot - half).round()
	label.pivot_offset = half

	var t := label.create_tween().set_ignore_time_scale(true)
	label.scale = Vector2(3, 3)
	label.rotation = deg_to_rad(-12.0)
	t.tween_property(label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(label, "rotation", deg_to_rad(-4.0), 0.22)
	for i in 6:  # a little shudder while it holds
		var k := 4.0 * (1.0 - i / 6.0)
		t.tween_property(label, "position", label.position + Vector2(randf_range(-k, k), randf_range(-k, k)).round(), 0.04)
	t.tween_property(label, "position", label.position, 0.04)
	t.tween_interval(0.6)
	t.tween_property(label, "scale", Vector2(1.4, 1.4), 0.25).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(label, "modulate:a", 0.0, 0.25)
	t.tween_callback(layer.queue_free)
	if rainbow:  # cycle the text and its shadow through the rainbow while it's up
		label.create_tween().set_ignore_time_scale(true).tween_method(func(v: float):
			settings.font_color = Color.from_hsv(fmod(v, 1.0), 0.35, 1.0)
			settings.shadow_color = Color.from_hsv(fmod(v + 0.5, 1.0), 0.9, 0.45), 0.0, 4.0, 1.4)


func _ready() -> void:
	start = Time.get_ticks_msec()
	if _white == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("dir", dir)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("life", LIFE)
	mat.set_shader_parameter("width", WIDTH)
	mat.set_shader_parameter("pix", PIX)
	mat.set_shader_parameter("seed", randf() * 100.0)
	mat.set_shader_parameter("rainbow", 1.0 if rainbow else 0.0)
	material = mat
	# Cover the whole band, both ways, plus room for the lines and sparkles beside it.
	var side := dir.orthogonal() * WIDTH * 3.6
	area = Rect2(dir * SPAN + side, Vector2.ZERO)
	for p in [dir * SPAN - side, -dir * SPAN + side, -dir * SPAN - side]:
		area = area.expand(p)


func _process(_delta: float) -> void:
	var t := _age() / LIFE
	if t >= 1.0:
		queue_free()
		return
	mat.set_shader_parameter("progress", t)
	mat.set_shader_parameter("origin", global_position)
	queue_redraw()


func _age() -> float:
	return (Time.get_ticks_msec() - start) / 1000.0


func _draw() -> void:
	draw_texture_rect(_white, area, false)  # the shader paints the beam over this
