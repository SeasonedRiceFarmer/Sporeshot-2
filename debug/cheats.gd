extends CanvasLayer
# Testing cheats. Only exist in debug builds (running from the editor or a debug export):
# in a release export this node deletes itself on startup, so players can't hit it.
# F1 turns cheats on/off (off at the start); while on, a list of keys sits bottom left.
# Uses raw keys instead of input map actions so nothing leaks into project settings.

const ENEMIES: Array[PackedScene] = [
	preload("res://enemies/mushroom.tscn"),
	preload("res://enemies/goblin.tscn"),
	preload("res://enemies/skeleton.tscn"),
	preload("res://enemies/flying_eye.tscn"),
	preload("res://enemies/minotaur.tscn"),
]
const ENEMY_NAMES := ["mushroom", "goblin", "skeleton", "flying eye", "minotaur"]
const SLOW := 0.3  # time scale in slow motion
const BIG_DAMAGE := 100.0
const FONT := preload("res://ui/font/pixel_font.fnt")

var enabled := false
var god := false
var slow_mo := false
var spawn_type := 0
var label: Label
var panel: PanelContainer
var _hooked_player: Node  # the player whose hearts_changed god mode listens to


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS  # the overlay stays up in the pause menu
	label = Label.new()
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = 14
	settings.shadow_color = Color(0.004, 0.086, 0.051)
	settings.shadow_offset = Vector2(2, 2)
	label.label_settings = settings
	panel = PanelContainer.new()  # dark backing so the text reads over the clouds
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.004, 0.086, 0.051, 0.7)
	box.set_content_margin_all(8)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.hide()


func _process(_delta: float) -> void:
	if slow_mo and Engine.time_scale > SLOW:  # hit-stop sets the scale back to 1 when it ends
		Engine.time_scale = SLOW
	var player := _player()
	if player and player != _hooked_player:  # new player after a restart: hook god mode up again
		_hooked_player = player
		player.hearts_changed.connect(_on_hearts_changed)
	if panel.visible:
		_update_label()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F1:
		enabled = not enabled
		panel.visible = enabled
		if not enabled:
			_set_slow_mo(false)
		_handled()
		return
	if not enabled or get_tree().paused:
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			jump_to_wave(key.physical_keycode - KEY_1)
		KEY_N:
			var wm := _waves()
			if wm:
				jump_to_wave(wm.reached)  # reached is the 1-based wave number, so the next index
		KEY_K:
			ko_all()
		KEY_E:
			spawn_enemy(_mouse_world())
		KEY_Q:
			spawn_type = (spawn_type + 1) % ENEMIES.size()
		KEY_G:
			god = not god
			if god:
				refill_hearts()
		KEY_H:
			refill_hearts()
		KEY_Z:
			set_player_damage(0.0)
		KEY_X:
			set_player_damage(BIG_DAMAGE)
		KEY_T:
			_set_slow_mo(not slow_mo)
		_:
			return
	_handled()


func jump_to_wave(index: int) -> void:
	var wm := _waves()
	if wm and index < wm.waves.size():
		wm.jump_to_wave(index)


## Knock out every enemy on the map, as if each flew off screen.
func ko_all() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_out:
			enemy.knock_out(true)  # even a boss below its KO threshold


## A test enemy that doesn't count toward the wave.
func spawn_enemy(pos: Vector2) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var enemy: Node2D = ENEMIES[spawn_type].instantiate()
	scene.add_child(enemy)
	enemy.appear_at(pos)


func refill_hearts() -> void:
	var player := _player()
	if player:
		player.refill_hearts()


func set_player_damage(value: float) -> void:
	var player := _player()
	if player:
		player.damage = value
		player.damage_label.set_damage(value)


func _set_slow_mo(on: bool) -> void:
	slow_mo = on
	Engine.time_scale = SLOW if on else 1.0


# God mode: put a lost heart straight back. hearts is fixed right away, so the kill zone
# respawns the player and lose_heart never sees 0 (no game over); the refill that tells
# the heart HUD waits a frame, so it lands after every other listener has had the drop.
func _on_hearts_changed(hearts: int) -> void:
	var player := _player()
	if god and player and hearts < player.MAX_HEARTS:
		player.hearts = player.MAX_HEARTS
		player.refill_hearts.call_deferred()


func _update_label() -> void:
	var wm := _waves()
	var wave := "-"
	if wm:
		wave = "%d/%d" % [wm.reached, wm.waves.size()]
	var lines := [
		"CHEATS (F1 to hide)",
		"1-9  jump to wave   (now %s)" % wave,
		"N    next wave",
		"K    knock out all",
		"E    spawn at mouse: %s" % ENEMY_NAMES[spawn_type],
		"Q    next enemy type",
		"G    god mode: %s" % ("ON" if god else "off"),
		"H    refill hearts",
		"Z/X  damage 0 / %d" % BIG_DAMAGE,
		"T    slow motion: %s" % ("ON" if slow_mo else "off"),
	]
	label.text = "\n".join(lines)


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _waves() -> Node:
	return get_tree().get_first_node_in_group("wave_manager")


func _mouse_world() -> Vector2:
	var vp := get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()


func _handled() -> void:
	get_viewport().set_input_as_handled()
