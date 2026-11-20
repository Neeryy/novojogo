extends Sprite2D
## Barraca do mercador. Cada ponto em `lanterns` (em pixels da imagem, origem no canto
## superior esquerdo) recebe uma luz quente de verdade que tremula + um brilho suave.

@export var tex_path := "res://assets/props/stall.png"
@export var lanterns: Array[Vector2] = []
@export var light_color := Color(1.0, 0.68, 0.32)

var _lights: Array[PointLight2D] = []
var _t := 0.0


func _ready() -> void:
	texture = load(tex_path)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	if texture:
		offset = Vector2(0, -texture.get_height() / 2.0)   # base da imagem no chão
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr; g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	g.width = 256; g.height = 256
	for p in lanterns:
		var local := p - Vector2(texture.get_width() / 2.0, texture.get_height())
		var l := PointLight2D.new()
		l.texture = g
		l.color = light_color
		l.energy = 1.3
		l.texture_scale = 1.4
		l.position = local
		add_child(l)
		_lights.append(l)
		var glow := Sprite2D.new()   # halo visível em volta da lanterna
		glow.texture = g
		glow.scale = Vector2.ONE * 0.18
		glow.modulate = Color(light_color, 0.45)
		var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = m
		glow.position = local
		add_child(glow)


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		_lights[i].energy = 1.2 + sin(_t * 7.0 + i * 2.1) * 0.1 + sin(_t * 19.0 + i) * 0.06
