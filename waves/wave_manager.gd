extends Node
# Runs the waves: ground enemies pop in at the "landing_spot" markers, flyers glide in
# from the map edges ("entry_point" markers). When every enemy in a wave is knocked out,
# the next wave starts after a short pause.
# Edit the waves in the Inspector (Waves -> each Wave's Enemies list).

signal wave_started(wave_number: int)
signal wave_cleared(wave_number: int)
signal all_waves_cleared

@export var waves: Array[Wave] = []
@export var hud_path: NodePath
@export var first_wave_delay := 1.5
@export var between_waves_delay := 2.0
@export var flyer_hover_height := 90.0  ## flyers hover this far above their landing spot
@export var spawn_warning := 0.5  ## seconds a ground spawn spot flashes before the enemy appears

var current := -1
var reached := 0  # highest wave number started (for the game over screen)
var knocked_out_total := 0  # enemies knocked out this run (for the game over screen)
var remaining := 0
var spawning := false
var hud: Control
var won := false  # every wave cleared: the victory ceremony (ui/victory) takes over
var run := 0  # bumped by every start_wave, so a wave's leftover timers know it was replaced (cheat wave skips)


func _ready() -> void:
	add_to_group("wave_manager")
	Music.play(&"fight")  # starts before the first wave so it's not silent while waiting
	hud = get_node_or_null(hud_path)
	if hud:
		hud.total_waves = waves.size()
		hud.current_wave = 1
		hud.enemies_left = waves[0].enemies.size() if waves.size() > 0 else 0
	await get_tree().create_timer(first_wave_delay).timeout
	if run == 0:  # a cheat may have started a wave already
		start_wave(0)


func start_wave(index: int) -> void:
	run += 1
	var my_run := run
	current = index
	reached = index + 1
	var wave := waves[index]
	remaining = wave.enemies.size()
	if hud:
		hud.current_wave = index + 1
		hud.enemies_left = remaining
		_pop_banner(1.35)
	Sfx.play(&"thud", 0.8)  # the banner landing
	Music.play(&"final" if index == waves.size() - 1 and waves.size() > 1 else &"fight")
	wave_started.emit(index + 1)

	var spots := get_tree().get_nodes_in_group("landing_spot")
	spots.shuffle()
	spawning = true
	for i in wave.enemies.size():
		_spawn(wave.enemies[i], spots[i % spots.size()].global_position)
		await get_tree().create_timer(wave.spawn_interval).timeout
		if run != my_run:
			return  # jumped to another wave meanwhile
	spawning = false
	_check_cleared()


# Flyers glide in from the nearer map edge; ground enemies pop in at the spot
# after a short warning flash there.
func _spawn(scene: PackedScene, target: Vector2) -> void:
	var my_run := run
	var enemy: Enemy = scene.instantiate()
	if not enemy.flies:
		HitFx.spark(get_parent(), target, 1.0, Color("b8f0ff"))  # warning
		await get_tree().create_timer(spawn_warning).timeout
		if run != my_run:
			enemy.free()
			return
	get_parent().add_child(enemy)
	enemy.knocked_out.connect(_on_enemy_out)
	if not enemy.flies:
		enemy.appear_at(target)
		return
	target += Vector2(0, -flyer_hover_height)
	var start := target
	var entries := get_tree().get_nodes_in_group("entry_point")
	if entries.size() > 0:
		entries.sort_custom(func(a, b): return absf(a.global_position.x - target.x) < absf(b.global_position.x - target.x))
		start = Vector2(entries[0].global_position.x, target.y)
	enemy.enter_from(start, target, 1.3)


func _on_enemy_out(enemy: Enemy) -> void:
	knocked_out_total += 1
	remaining = maxi(remaining - 1, 0)
	if remaining == 0 and not spawning:  # last KO of the wave: zoom in on it
		var camera := get_viewport().get_camera_2d()
		if camera and camera.has_method("punch_in"):
			camera.punch_in(enemy.global_position)
	if hud:
		hud.enemies_left = remaining
	_check_cleared()


func _check_cleared() -> void:
	if spawning or remaining > 0 or current < 0:
		return
	var cleared := current
	current = -1  # so this wave can't clear twice
	wave_cleared.emit(cleared + 1)
	Sfx.play(&"wave_clear", 1.0, 0.0, 0.25)  # after the last KO's boom
	if hud:
		_pop_banner(1.2)
	if cleared + 1 >= waves.size():
		won = true
		all_waves_cleared.emit()  # ui/victory starts the ceremony
		Music.play(&"victory")
		return
	var my_run := run
	await get_tree().create_timer(between_waves_delay).timeout
	if run == my_run:
		start_wave(cleared + 1)


## Cheats: drop the current wave (its enemies vanish without counting as KOs) and start wave index.
func jump_to_wave(index: int) -> void:
	if waves.is_empty():
		return
	index = clampi(index, 0, waves.size() - 1)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.knocked_out.is_connected(_on_enemy_out):
			enemy.queue_free()
	start_wave(index)


func _pop_banner(amount: float) -> void:
	hud.pivot_offset = hud.size / 2.0
	hud.scale = Vector2(amount, amount)
	var t := hud.create_tween()
	t.tween_property(hud, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
