extends Control
# Player portrait + row of hearts in the top-left. Follows the player's hearts_changed signal.

const FULL := preload("res://ui/hearts/textures/heart_full.png")
const EMPTY := preload("res://ui/hearts/textures/heart_empty.png")
const PLAYER_FRAMES := preload("res://player_frames.tres")

@export var ui_scale := 3  ## heart pixel size
@export var portrait_scale := 2  ## same pixel size as the player in the world
@export var gap := 2  ## art pixels between hearts

var icons: Array[TextureRect] = []
var portrait: TextureRect
var portrait_frames := {}  # animation name -> Array[AtlasTexture], cropped to the character
var portrait_anim := &"idle"
var portrait_time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var player := get_tree().get_first_node_in_group("player")
	var count: int = player.MAX_HEARTS if player else 3

	_make_portrait()
	var hearts_x := portrait.size.x + 4 * ui_scale
	var hearts_y := (portrait.size.y - FULL.get_height() * ui_scale) / 2.0
	for i in count:
		var icon := TextureRect.new()
		icon.texture = FULL
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size = FULL.get_size() * ui_scale
		icon.position = Vector2(hearts_x + i * (FULL.get_width() + gap) * ui_scale, hearts_y)
		icon.pivot_offset = icon.size / 2.0
		add_child(icon)
		icons.append(icon)
	if player:
		show_hearts(player.hearts, false)
		player.hearts_changed.connect(show_hearts.bind(true))


func _process(delta: float) -> void:
	var frames: Array = portrait_frames[portrait_anim]
	portrait_time += delta * PLAYER_FRAMES.get_animation_speed(portrait_anim)
	var i := int(portrait_time)
	if i >= frames.size():
		if portrait_anim == &"hit":  # play the flinch once, then back to idle
			portrait_anim = &"idle"
			portrait_time = 0.0
			i = 0
		else:
			portrait_time = fmod(portrait_time, frames.size())
			i = int(portrait_time)
	portrait.texture = portrait_frames[portrait_anim][i]


func show_hearts(hearts: int, animate: bool) -> void:
	for i in icons.size():
		var full := i < hearts
		var icon := icons[i]
		if animate and not full and icon.texture == FULL:
			_lose(icon)
		elif animate and full and icon.texture == EMPTY:
			icon.texture = FULL
			_pop(icon)
		else:
			icon.texture = FULL if full else EMPTY


func _make_portrait() -> void:
	# Crop every idle/hit frame to one box around the character so it doesn't jiggle.
	var crop := Rect2i()
	for anim in [&"idle", &"hit"]:
		for f in PLAYER_FRAMES.get_frame_count(anim):
			var used := PLAYER_FRAMES.get_frame_texture(anim, f).get_image().get_used_rect()
			crop = used if crop.size == Vector2i.ZERO else crop.merge(used)
	for anim in [&"idle", &"hit"]:
		var list := []
		for f in PLAYER_FRAMES.get_frame_count(anim):
			var img := PLAYER_FRAMES.get_frame_texture(anim, f).get_image().get_region(crop)
			list.append(ImageTexture.create_from_image(img))
		portrait_frames[anim] = list
	portrait = TextureRect.new()
	portrait.texture = portrait_frames[&"idle"][0]
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.flip_h = true  # the art faces left; face the hearts instead
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size = Vector2(crop.size) * portrait_scale
	portrait.pivot_offset = Vector2(portrait.size.x / 2.0, portrait.size.y)
	add_child(portrait)


func _lose(icon: TextureRect) -> void:
	# flash white, shake, then go dark; the portrait flinches
	var t := create_tween()
	icon.modulate = Color(4, 4, 4)
	icon.scale = Vector2(1.4, 1.4)
	t.tween_property(icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(icon, "modulate", Color.WHITE, 0.2)
	var base_x := icon.position.x
	for i in 6:
		t.tween_property(icon, "position:x", base_x + (4.0 if i % 2 == 0 else -4.0) * (1.0 - i / 6.0), 0.04)
	t.tween_property(icon, "position:x", base_x, 0.04)
	t.tween_callback(func(): icon.texture = EMPTY)
	for other in icons:
		if other != icon and other.texture == FULL:
			_pop(other, 1.15)

	portrait_anim = &"hit"
	portrait_time = 0.0
	portrait.modulate = Color(4, 4, 4)
	portrait.scale = Vector2(1.2, 0.85)
	var p := create_tween()
	p.tween_property(portrait, "modulate", Color.WHITE, 0.25)
	p.parallel().tween_property(portrait, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _pop(icon: TextureRect, amount := 1.3) -> void:
	icon.scale = Vector2(amount, amount)
	var t := create_tween()
	t.tween_property(icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
