class_name DamageLabel
extends Label
# The damage number shown over enemies and the player: white -> yellow -> orange -> red as it climbs.
# Drawn in screen space at a fixed whole-pixel size, so it stays crisp however the camera
# zooms or moves; each frame it follows the point above its owner's head.

const FONT := preload("res://ui/wave_banner/font/wave_font.fnt")
const COLORS := [Color.WHITE, Color("ffd23a"), Color("ff8a2a"), Color("ff3a2a")]
const RED_AT := 120.0  ## damage at which the number is fully red
const PIXEL_SCALE := 3.0  ## screen pixels per font pixel (whole number = crisp)

var target: Node2D  # whose head it floats over
var offset := Vector2.ZERO  # in the target's local space


## Adds a damage number that floats at `offset` above `parent` (e.g. just above the head).
static func create(parent: Node2D, at: Vector2) -> DamageLabel:
	var layer := CanvasLayer.new()  # screen space, but freed together with the parent
	layer.name = "DamageNumberLayer"
	layer.layer = 5  # above the world, below the HUD
	parent.add_child(layer)

	var l := DamageLabel.new()
	l.name = "DamageLabel"
	l.target = parent
	l.offset = at
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = 9  # the pixel font's native size; anything else stretches the glyphs unevenly
	settings.shadow_color = Color("1a1326")
	settings.shadow_offset = Vector2(1, 1)
	l.label_settings = settings
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(48, 12)
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2.ONE * PIXEL_SCALE
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(l)
	l.set_damage(0.0, false)
	l._follow()
	return l


# Position right before the frame is drawn, after the camera has moved; doing it in
# _process would use last frame's camera and make the number wobble against its owner.
func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_follow)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_follow)


func _follow() -> void:
	if not is_instance_valid(target):
		return
	visible = target.is_visible_in_tree()
	var screen := target.get_global_transform_with_canvas() * offset
	position = (screen - size / 2.0).round()  # whole screen pixels: no shimmer while moving


func set_damage(value: float, pop := true) -> void:
	text = str(roundi(value))
	var k := clampf(value / RED_AT, 0.0, 1.0) * (COLORS.size() - 1)
	var i := mini(int(k), COLORS.size() - 2)
	modulate = COLORS[i].lerp(COLORS[i + 1], k - i)
	if pop:
		scale = Vector2.ONE * PIXEL_SCALE * 1.9
		var t := create_tween()
		t.tween_property(self, "scale", Vector2.ONE * PIXEL_SCALE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
