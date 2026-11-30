extends Node2D
## ÁRVORE SAGRADA da arena do Devorador: uma árvore gigante e bonita com uma ESPADA cravada.
## Chegue perto e aperte E para pegar a espada -> avisa a arena (sinal espada_tocada),
## que faz a árvore se transformar no Devorador da Mata.
## A origem fica no chão, no meio do tronco.

signal espada_tocada

const ARTE := "res://assets/boss_devorador/arvore_sagrada.png"
@export var escala := 3.0
@export var espada_pos := Vector2(-6, -170)   # onde a espada está cravada (a partir do chão)

var arvore: Sprite2D
var espada: Node2D
var _brilho: Sprite2D
var hint: Label
var t := 0.0
var ativa := true      # ainda dá pra pegar a espada
var alcance_e := 185.0 # distância em que o E funciona (a árvore é larga)
var _altura := 600.0
var _fundo := 0.0   # linha da imagem onde a árvore encosta no chão


func _ready() -> void:
	add_to_group("pickups")
	z_index = -1
	arvore = Sprite2D.new()
	arvore.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arvore.centered = false
	if ResourceLoader.exists(ARTE):
		arvore.texture = load(ARTE)
	else:
		arvore.texture = _arvore_codigo()
	var w := arvore.texture.get_width() * escala
	var usado := arvore.texture.get_image().get_used_rect()
	_fundo = float(usado.position.y + usado.size.y)
	var h := _fundo * escala
	_altura = h
	arvore.scale = Vector2(escala, escala)
	arvore.position = Vector2(-w * 0.5, -h + 6.0)
	add_child(arvore)
	_build_espada()
	hint = Label.new()
	hint.text = "E  pegar a espada"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 6)
	hint.position = espada_pos + Vector2(-70, -110)
	hint.visible = false
	hint.z_index = 20
	add_child(hint)


## Espada cravada (pixel art desenhada aqui), com um brilho pulsando.
func _build_espada() -> void:
	espada = Node2D.new()
	espada.position = espada_pos
	espada.z_index = 2
	add_child(espada)
	_brilho = Sprite2D.new()
	var g := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			g.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 4.0) / 4.0))
	_brilho.texture = ImageTexture.create_from_image(g)
	_brilho.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_brilho.material = m
	_brilho.modulate = Color(0.55, 1.0, 0.7, 0.7)
	_brilho.scale = Vector2(4, 4)
	_brilho.position = Vector2(0, -30)
	espada.add_child(_brilho)
	# lâmina enfiada na diagonal: cabo pra fora, ponta dentro do tronco
	var arte := [
		"....GG....",
		"...GYYG...",
		"....GG....",
		"....BB....",
		"....BB....",
		"....BB....",
		"..GGGGGG..",
		".GYYYYYYG.",
		"..GGGGGG..",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
		"....WS....",
	]
	var img := Image.create(10, arte.size(), false, Image.FORMAT_RGBA8)
	for y in arte.size():
		for x in 10:
			match arte[y][x]:
				"G": img.set_pixel(x, y, Color(0.55, 0.42, 0.18))
				"Y": img.set_pixel(x, y, Color(0.95, 0.82, 0.38))
				"B": img.set_pixel(x, y, Color(0.30, 0.18, 0.12))
				"W": img.set_pixel(x, y, Color(0.92, 0.96, 1.0))
				"S": img.set_pixel(x, y, Color(0.55, 0.62, 0.75))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(4.5, 4.5)
	s.position = Vector2(0, -arte.size() * 2.25)
	espada.add_child(s)
	espada.rotation = deg_to_rad(-28.0)


func _process(delta: float) -> void:
	t += delta
	if espada and is_instance_valid(espada) and _brilho:
		_brilho.scale = Vector2.ONE * (6.0 + sin(t * 2.6) * 0.8)
		_brilho.modulate.a = 0.55 + sin(t * 2.6) * 0.2
	if not ativa:
		hint.visible = false
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = p != null and absf(p.global_position.x - global_position.x) < 180.0 \
		and absf(p.global_position.y + 81.0 - global_position.y) < 80.0
	hint.visible = near
	if near:
		p.set("near_pickup", self)


## Chamado pelo jogador ao apertar E perto da árvore.
func open() -> void:
	if not ativa:
		return
	ativa = false
	espada_tocada.emit()


## Tira a espada do tronco: ela sobe girando e some na luz (o chefe a guarda).
func arrancar_espada(destino: Vector2) -> void:
	if espada == null or not is_instance_valid(espada):
		return
	var e := espada
	var tw := create_tween()
	tw.tween_property(e, "rotation", e.rotation + TAU * 2.0, 1.0)
	tw.parallel().tween_property(e, "global_position", destino, 1.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_brilho, "scale", Vector2(10, 10), 1.0)
	tw.tween_property(e, "modulate:a", 0.0, 0.3)
	tw.tween_callback(e.queue_free)


## A árvore treme, escurece e afunda (vira o Devorador).
func transformar(secs: float) -> void:
	var tw := create_tween()
	var base := arvore.position
	for i in int(secs / 0.08):
		var k := float(i) / (secs / 0.08)
		tw.tween_property(arvore, "position", base + Vector2(randf_range(-6, 6) * (1.0 + k * 2.0), randf_range(-2, 2)), 0.08)
	var tw2 := create_tween()
	tw2.tween_property(arvore, "modulate", Color(0.35, 0.18, 0.2, 1.0), secs * 0.7)
	tw2.tween_property(arvore, "modulate", Color(0.1, 0.05, 0.05, 0.0), secs * 0.3)


## Depois da luta: árvore volta (poupou) ou fica um tronco morto (matou).
func estado_final(poupou: bool, anim := true) -> void:
	ativa = false
	if espada and is_instance_valid(espada):
		espada.queue_free()
	var cor := Color(1, 1, 1, 1) if poupou else Color(0.32, 0.3, 0.33, 1)
	var esc := Vector2(escala, escala) * (0.75 if poupou else 1.0)
	var w := arvore.texture.get_width() * esc.x
	var h := _fundo * esc.y
	if anim:
		arvore.modulate = Color(cor.r, cor.g, cor.b, 0.0)
		arvore.scale = esc * Vector2(1.0, 0.2)
		arvore.position = Vector2(-w * 0.5, -h * 0.2 + 8.0)
		var tw := create_tween().set_parallel()
		tw.tween_property(arvore, "modulate", cor, 2.0)
		tw.tween_property(arvore, "scale", esc, 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(arvore, "position", Vector2(-w * 0.5, -h + 8.0), 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		arvore.modulate = cor
		arvore.scale = esc
		arvore.position = Vector2(-w * 0.5, -h + 8.0)


## Árvore desenhada no código (usada só se a arte do Pixellab ainda não existir).
func _arvore_codigo() -> ImageTexture:
	var w := 120
	var h := 200
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.08
	var casca := [Color(0.13, 0.09, 0.08), Color(0.22, 0.15, 0.11), Color(0.32, 0.22, 0.15), Color(0.42, 0.30, 0.19)]
	var folha := [Color(0.07, 0.18, 0.12), Color(0.10, 0.28, 0.17), Color(0.16, 0.40, 0.22), Color(0.30, 0.58, 0.30)]
	# copa
	for y in 110:
		for x in w:
			var dx := (x - w * 0.5) / (w * 0.5)
			var dy := (y - 55.0) / 55.0
			var r := dx * dx + dy * dy * 1.3 + n.get_noise_2d(x * 2.0, y * 2.0) * 0.35
			if r < 1.0:
				var k := clampi(int((1.0 - r) * 2.5 + n.get_noise_2d(x * 4.0, y * 4.0) * 1.5 - dy), 0, 3)
				img.set_pixel(x, y, folha[k])
	# tronco + raízes
	for y in range(70, h):
		var meia := 14.0 + maxf(0.0, (y - 160.0)) * 0.9
		for x in w:
			var dx := absf(x - w * 0.5)
			if dx < meia + n.get_noise_2d(x * 3.0, y * 0.5) * 3.0:
				var k := clampi(int(2.0 - (x - w * 0.5) / meia * 1.4 + n.get_noise_2d(x * 1.5, y * 6.0) * 1.2), 0, 3)
				img.set_pixel(x, y, casca[k])
	# vagalumes/flores brilhando na copa
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 40:
		var x := rng.randi_range(10, w - 10)
		var y := rng.randi_range(10, 100)
		if img.get_pixel(x, y).a > 0.0:
			img.set_pixel(x, y, Color(0.75, 1.0, 0.7) if i % 3 else Color(1.0, 0.85, 0.5))
	return ImageTexture.create_from_image(img)
