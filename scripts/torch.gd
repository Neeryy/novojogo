extends Node2D
## Poste de madeira podre com lanterna pendurada (Pixellab). A lanterna ilumina de verdade:
## PointLight2D quente que tremula como vela + halo suave + mariposinhas de luz.

@export var scale_px := 1.6
@export var flip := false

const LANTERN := Vector2(40, 62)   # centro da lanterna na imagem (54x121)

var _light: PointLight2D
var _halo: Sprite2D
var _t := randf() * 10.0


func _ready() -> void:
	z_index = -1
	var tex: Texture2D = load("res://assets/props/lamp_post.png")
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.flip_h = flip
	spr.scale = Vector2.ONE * scale_px
	spr.position = Vector2(-tex.get_width() / 2.0, -tex.get_height()) * scale_px
	add_child(spr)
	var lx := LANTERN.x if not flip else tex.get_width() - LANTERN.x
	var lp := spr.position + Vector2(lx, LANTERN.y) * scale_px
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr; g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	g.width = 256; g.height = 256
	_light = PointLight2D.new()
	_light.texture = g
	_light.color = Color(1.0, 0.64, 0.30)
	_light.energy = 1.2
	_light.texture_scale = 2.0
	_light.position = lp
	add_child(_light)
	_halo = Sprite2D.new()
	_halo.texture = g
	_halo.scale = Vector2.ONE * 0.3
	_halo.modulate = Color(1.0, 0.6, 0.25, 0.4)
	var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = m
	_halo.position = lp
	add_child(_halo)
	# pontinhos de luz voando em volta (mariposas / brasas)
	var p := CPUParticles2D.new()
	p.position = lp
	p.amount = 5
	p.lifetime = 2.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 22
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 3; p.initial_velocity_max = 10
	p.spread = 180
	p.scale_amount_min = 1.5; p.scale_amount_max = 2.0
	var cr := Gradient.new()
	cr.set_color(0, Color(1.0, 0.85, 0.45, 0)); cr.add_point(0.3, Color(1.0, 0.8, 0.4, 0.9)); cr.set_color(cr.get_point_count() - 1, Color(1.0, 0.5, 0.2, 0))
	p.color_ramp = cr
	p.material = m
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	var f := sin(_t * 6.0) * 0.08 + sin(_t * 17.0) * 0.05 + randf() * 0.04
	_light.energy = 1.15 + f
	_halo.modulate.a = 0.36 + f
