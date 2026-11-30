class_name Terra
## Monta blocos de terra (paredões, degraus, paredes) usando a MESMA arte do chão principal
## (assets/forest_dark/ground2.png): grama em cima, terra com raízes e pedras no meio.
## Assim todo obstáculo combina com o chão do jogo.

const ARQ := "res://assets/forest_dark/ground2.png"
const TOPO := 80        # linha da imagem onde começam as folhas da grama
const SUPERFICIE := 88  # linha onde o herói pisa
const CORPO0 := 122     # começo da terra (depois da grama pendurada)
const CORPO1 := 178     # fim do trecho de terra que se repete
const ESCALA := 2.0     # o chão é desenhado com escala 2

static var _src: Image


static func _fonte() -> Image:
	if _src == null:
		var t := load(ARQ) as Texture2D
		_src = t.get_image()
		if _src.is_compressed():
			_src.decompress()
		_src.convert(Image.FORMAT_RGBA8)
	return _src


## Cria o Sprite2D de um bloco com a origem no CHÃO, no meio (igual aos obstáculos).
## largura/altura = tamanho da colisão em pixels do mundo.
## rachado = desenha rachaduras (parede que quebra).
static func sprite_bloco(largura: float, altura: float, semente: int, rachado := false) -> Sprite2D:
	var src := _fonte()
	var sw := src.get_width()
	var w := int(ceil(largura / ESCALA))
	var topo_extra := SUPERFICIE - TOPO
	var h := int(ceil(altura / ESCALA)) + topo_extra
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ox := absi(semente * 37) % sw
	var periodo := CORPO1 - CORPO0
	var banda := CORPO0 - TOPO
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	for y in h:
		var sy: int
		if y < banda:
			sy = TOPO + y
		else:
			# repete a terra espelhando (sem emenda aparente)
			var i := (y - banda) % (periodo * 2)
			if i >= periodo:
				i = periodo * 2 - 1 - i
			sy = CORPO0 + i
		for x in w:
			var c := src.get_pixel((x + ox) % sw, sy)
			if c.a < 0.05:
				continue
			# laterais: sombra e contorno escuro (parece um barranco de verdade)
			var borda := mini(x, w - 1 - x)
			if y >= topo_extra - 1:
				if borda == 0:
					c = Color(0.03, 0.03, 0.06, 1.0)
				elif borda < 4:
					c = c.darkened(0.45 - borda * 0.1)
				elif x > w - 9:
					c = c.darkened(0.15)
			else:
				# folhas da grama nos cantos ficam mais ralas
				if borda < 2 and (x + y) % 2 == 0:
					continue
			img.set_pixel(x, y, c)
	# base um pouco mais escura (sombra no pé do barranco)
	for y in range(maxi(0, h - 6), h):
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, c.darkened(0.25))
	if rachado:
		for k in 4:
			var cx := rng.randi_range(4, maxi(5, w - 5))
			var cy := rng.randi_range(banda + 2, maxi(banda + 3, h - 8))
			for i in rng.randi_range(8, 16):
				cx = clampi(cx + rng.randi_range(-1, 1), 2, w - 3)
				cy = clampi(cy + 1, 1, h - 2)
				img.set_pixel(cx, cy, Color(0.02, 0.02, 0.03))
				img.set_pixel(cx + 1, cy, Color(0.42, 0.34, 0.26))
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.scale = Vector2(ESCALA, ESCALA)
	spr.position = Vector2(-largura * 0.5, -altura - topo_extra * ESCALA)
	return spr
