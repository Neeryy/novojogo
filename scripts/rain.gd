extends Node2D
## Chuva fina: gotas caindo na diagonal + respingos no chão.
## Segue a câmera, então chove sempre na tela inteira.

@export var amount: int = 260          # quantidade de gotas
@export var drop_speed: float = 950.0  # velocidade da queda
@export var wind: float = 0.22         # inclinação (vento)
@export var ground_y: float = 280.0    # altura do chão (respingos)
@export var drop_alpha: float = 0.55   # transparência das gotas

var rain: CPUParticles2D
var splash: CPUParticles2D


func _ready() -> void:
	z_index = 20
	add_to_group("rain")
	visible = bool(Game.settings.get("rain", true))
	rain = CPUParticles2D.new()
	rain.texture = load("res://assets/forest/rain_drop.png")
	rain.amount = amount
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(900, 10)
	rain.direction = Vector2(wind, 1.0).normalized()
	rain.spread = 2.0
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = drop_speed * 0.85
	rain.initial_velocity_max = drop_speed
	rain.particle_flag_align_y = true
	rain.scale_amount_min = 0.8
	rain.scale_amount_max = 1.3
	rain.modulate = Color(1, 1, 1, drop_alpha)
	rain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(rain)

	splash = CPUParticles2D.new()
	splash.texture = load("res://assets/forest/rain_splash.png")
	splash.amount = 40
	splash.lifetime = 0.25
	splash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	splash.emission_rect_extents = Vector2(650, 1)
	splash.direction = Vector2(0, -1)
	splash.spread = 30.0
	splash.gravity = Vector2(0, 300)
	splash.initial_velocity_min = 10.0
	splash.initial_velocity_max = 30.0
	splash.scale_amount_min = 1.0
	splash.scale_amount_max = 1.6
	splash.modulate = Color(1, 1, 1, 0.6)
	splash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(splash)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position()
	# gotas nascem acima da tela, um pouco para trás por causa do vento
	rain.global_position = Vector2(c.x - 120.0, c.y - 420.0)
	splash.global_position = Vector2(c.x, ground_y - 2.0)
