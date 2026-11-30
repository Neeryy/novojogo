extends StaticBody2D
## Portão de RAÍZES VERDES COM ESPINHOS que brota do chão e fecha a arena do chefe.
## close() fecha (cresce do chão), open() abre (afunda). Começa aberto.
## Arte do Pixellab: assets/boss_devorador/parede_espinho_meio.png (repete na vertical)
## e parede_espinho_topo.png (ponta de cima). Sem a arte, desenha raízes no código.

@export var altura := 420.0
@export var largura := 56.0

const ARTE_MEIO := "res://assets/boss_devorador/parede_espinho_meio.png"
const ARTE_TOPO := "res://assets/boss_devorador/parede_espinho_topo.png"
const ESCALA_ARTE := 1.4

var _shape: CollisionShape2D
var _vis: Node2D        # tudo que aparece; cresce do chão (scale.y de 0 a 1)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, altura)
	_shape.shape = r
	_shape.position = Vector2(0, -altura * 0.5)
	_shape.disabled = true
	add_child(_shape)
	_vis = Node2D.new()
	_vis.z_index = 4
	_vis.scale = Vector2(1, 0)
	add_child(_vis)
	if ResourceLoader.exists(ARTE_MEIO):
		_build_arte()
	else:
		_build_codigo()


## Recorta a parte desenhada da imagem (tira o vazio em volta).
static func _recorte(caminho: String) -> ImageTexture:
	var img := (load(caminho) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var u := img.get_used_rect()
	return ImageTexture.create_from_image(img.get_region(u))


func _build_arte() -> void:
	var meio := _recorte(ARTE_MEIO)
	var k := ESCALA_ARTE
	var topo_h := 0.0
	var topo: Sprite2D = null
	if ResourceLoader.exists(ARTE_TOPO):
		topo = Sprite2D.new()
		topo.texture = _recorte(ARTE_TOPO)
		topo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		topo.centered = false
		topo.scale = Vector2(k, k)
		topo_h = topo.texture.get_height() * k * 0.75   # a ponta encaixa um pouco por cima
	# coluna de raízes repetida até a altura do portão
	var col := Sprite2D.new()
	col.texture = meio
	col.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	col.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	col.centered = false
	col.region_enabled = true
	var alto_px := (altura - topo_h) / k
	col.region_rect = Rect2(0, 0, meio.get_width(), alto_px)
	col.scale = Vector2(k, k)
	col.position = Vector2(-meio.get_width() * k * 0.5, -alto_px * k)
	_vis.add_child(col)
	if topo:
		topo.position = Vector2(-topo.texture.get_width() * k * 0.5, -altura - topo.texture.get_height() * k * 0.25)
		_vis.add_child(topo)
	_vis.modulate = Color(0.9, 0.95, 0.9)


func _build_codigo() -> void:
	var px := 4.0
	var w := int(largura / px)
	var h := int(altura / px)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = int(global_position.x)
	n.frequency = 0.15
	for y in h:
		for x in w:
			var twist := sin(y * 0.25 + x * 0.9) * 1.5
			var v := n.get_noise_2d(x * 2.0 + twist, y * 0.5)
			var c := Color(0.08, 0.16, 0.08)
			if v > 0.15:
				c = Color(0.16, 0.32, 0.14)
			if v > 0.42:
				c = Color(0.30, 0.50, 0.22)
			if x == 0 or x == w - 1:
				c = Color(0.04, 0.08, 0.04)
			img.set_pixel(x, y, c)
	for y in range(2, h - 2, 5):
		for s in [0, 1]:
			var x0 := 0 if s == 0 else w - 1
			var dx := -1 if s == 0 else 1
			for i in 3:
				var xx := x0 + dx * i
				if xx >= 0 and xx < w:
					img.set_pixel(xx, y - i, Color(0.80, 0.85, 0.62))
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.scale = Vector2(px, px)
	spr.position = Vector2(-largura * 0.5, -altura)
	_vis.add_child(spr)


func close() -> void:
	_shape.set_deferred("disabled", false)
	Sfx.play("branch_hit", 4.0, 0.0)
	SonsChefe.tocar(self, "raiz", 2.0)
	Game.shake(6.0, 6)
	Vfx.play("poeira", global_position + Vector2(0, -20), 2.2)
	var tw := create_tween()
	tw.tween_property(_vis, "scale:y", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func open() -> void:
	_shape.set_deferred("disabled", true)
	SonsChefe.tocar(self, "raiz", -2.0, 0.8)
	var tw := create_tween()
	tw.tween_property(_vis, "scale:y", 0.0, 0.7)
