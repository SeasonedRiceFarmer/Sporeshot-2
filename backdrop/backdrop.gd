extends Node2D

@export var pixel_scale := 2.0
@export var island_bob_height := 2.0
@export var island_bob_period := 6.0

@onready var _sky_material: ShaderMaterial = $SkyLayer/Sky.material
@onready var _islands: Sprite2D = $Islands/Sprite2D

var _islands_base_y := 0.0
var _time := 0.0

func _ready() -> void:
	_islands_base_y = _islands.position.y

func _process(delta: float) -> void:
	_time += delta
	var bob := sin(_time * TAU / island_bob_period) * island_bob_height
	_islands.position.y = _islands_base_y + snappedf(bob, pixel_scale)

	var camera := get_viewport().get_camera_2d()
	var zoom := camera.zoom.x if camera else 1.0
	var stretch := get_viewport().get_final_transform().get_scale().x
	_sky_material.set_shader_parameter("pixel_size", maxf(1.0, stretch * zoom * pixel_scale))
