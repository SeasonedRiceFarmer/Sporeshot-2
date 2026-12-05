class_name BossBar
extends CanvasLayer
# Boss health bar across the top of the screen, under the wave counter. It's the boss's
# damage counted down: full at 0, empty at its ko_threshold. A yellow chunk trails behind
# each hit, and once it's empty it flashes "KNOCK IT OUT!" (the boss can now be knocked
# out). Made by Enemy._announce() as a child of the boss, so it goes when the boss does.
# Art: ui/kit/textures/boss_bar_*.png (1x, drawn 3x).

const FONT := preload("res://ui/font/pixel_font.fnt")
const UNDER := preload("res://ui/kit/textures/boss_bar_under.png")
const FILL := preload("res://ui/kit/textures/boss_bar_fill.png")
const LAG := preload("res://ui/kit/textures/boss_bar_lag.png")
const ART_WIDTH := 160  ## bar width in art pixels (drawn 3x)
const PIXEL := 3
const WIDTH := ART_WIDTH * PIXEL
const TOP := 128  ## screen y of the bar
const OUTLINE := Color(0.004, 0.086, 0.051)

var boss: Enemy
var shown := 1.0  # health fraction drawn
var lag := 1.0  # the yellow chunk left behind by a hit
var lag_wait := 0.0
var jolt := 0.0  # shakes the bar when hit
var empty := false
var root: Control
var lag_bar: TextureProgressBar  # frame, empty bar and the yellow chunk
var bar: TextureProgressBar  # the red fill on top
var title: Label
var status: Label


static func create(enemy: Enemy) -> BossBar:
	var b := BossBar.new()
	b.boss = enemy
	enemy.add_child(b)
	return b


func _ready() -> void:
	layer = 10  # with the HUD, under the KO message
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)
	title = _label(boss.boss_name.to_upper(), 21, Color(1, 0.82, 0.23))
	status = _label("", 21, Color.WHITE)
	lag_bar = _bar(UNDER, LAG)
	bar = _bar(null, FILL)
	# Slide down into place.
	root.position.y = -TOP - 60
	root.create_tween().tween_property(root, "position:y", 0.0, 0.45) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bar(under: Texture2D, fill: Texture2D) -> TextureProgressBar:
	var t := TextureProgressBar.new()
	t.texture_under = under
	t.texture_progress = fill
	t.nine_patch_stretch = true  # 3px ends stay put, the middle stretches
	t.stretch_margin_left = 3
	t.stretch_margin_right = 3
	t.max_value = 1.0
	t.step = 0.0
	t.value = 1.0
	t.size = Vector2(ART_WIDTH, FILL.get_height())
	t.scale = Vector2(PIXEL, PIXEL)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(t)
	return t


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font = FONT
	s.font_size = size
	s.font_color = color
	s.shadow_color = OUTLINE
	s.shadow_offset = Vector2(3, 3)
	l.label_settings = s
	root.add_child(l)
	return l


func _process(delta: float) -> void:
	if not is_instance_valid(boss):
		return
	var target := 1.0 - clampf(boss.damage / boss.ko_threshold, 0.0, 1.0)
	if target < shown - 0.001:  # just got hit
		lag_wait = 0.45
		jolt = 5.0
	shown = move_toward(shown, target, delta * 1.5)
	lag_wait -= delta
	if lag_wait <= 0.0:
		lag = move_toward(lag, shown, delta * 0.6)
	lag = maxf(lag, shown)
	jolt = move_toward(jolt, 0.0, delta * 40.0)
	if target <= 0.0 and not empty:
		empty = true
		lag = 0.0
	var t := Time.get_ticks_msec() / 1000.0
	if empty:
		status.text = "KNOCK IT OUT!"
		status.label_settings.font_color = Color.WHITE if fmod(t, 0.3) < 0.15 else Color("ff3a2a")
	else:
		status.text = "%d/%d" % [roundi(boss.damage), roundi(boss.ko_threshold)]

	lag_bar.value = 1.0 if empty else lag
	bar.value = shown
	if empty:  # the whole bar flashes once it can be knocked out
		lag_bar.tint_progress = Color("ff3a2a") if fmod(t, 0.3) < 0.15 else Color.WHITE

	var x := roundf((root.size.x - WIDTH) / 2.0)
	var shake := Vector2(randf_range(-jolt, jolt), randf_range(-jolt, jolt) * 0.5).round()
	for b: Control in [lag_bar, bar]:
		b.position = Vector2(x, TOP) + shake
	title.reset_size()
	title.position = Vector2(x, TOP - title.size.y - 2) + shake
	status.reset_size()
	status.position = Vector2(x + WIDTH - status.size.x, TOP - status.size.y - 2) + shake
