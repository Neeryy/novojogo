extends Node2D
## Tocha animada (frames do Pixellab) com luz que tremula e faíscas subindo.

@export_enum("post", "wall") var kind := "post"
@export var scale_px := 1.3

var _light: PointLight2D
var _t := randf() * 10.0


func _ready() -> void:
	z_index = -1
	var sf := SpriteFrames.new()
	sf.add_animation("burn")
	sf.set_animation_speed("burn", 8)
	for i in 4:
		sf.add_frame("burn", load("res://assets/props/torch_%s_%d.png" % [kind, i]))
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2.ONE * scale_px
	spr.offset = Vector2(0, -50)       # base da tocha na origem (chão)
	spr.play("burn")
	spr.frame = randi() % 4
	add_child(spr)
	var flame_y := (-80.0 if kind == "post" else -72.0) * scale_px
	var flame_x := (0.0 if kind == "post" else 8.0) * scale_px
	# luz quente
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr; g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	g.width = 256; g.height = 256
	_light = PointLight2D.new()
	_light.texture = g
	_light.color = Color(1.0, 0.62, 0.28)
	_light.energy = 1.1
	_light.texture_scale = 1.6
	_light.position = Vector2(flame_x, flame_y)
	add_child(_light)
	# faíscas
	var p := CPUParticles2D.new()
	p.position = Vector2(flame_x, flame_y - 6)
	p.amount = 10
	p.lifetime = 1.1
	p.direction = Vector2(0, -1)
	p.spread = 25
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = 15; p.initial_velocity_max = 40
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4
	p.scale_amount_min = 1.5; p.scale_amount_max = 2.5
	var cr := Gradient.new()
	cr.set_color(0, Color(1.0, 0.9, 0.4, 1)); cr.set_color(1, Color(1.0, 0.3, 0.1, 0))
	p.color_ramp = cr
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	_light.energy = 1.0 + sin(_t * 9.0) * 0.08 + sin(_t * 23.0) * 0.06 + randf() * 0.05
