extends StaticBody2D
## Tronco caído apoiado em galhos, com um vão baixo embaixo.
## Em pé não passa (e é alto demais pra pular por cima) — só DESLIZANDO (↓ ou S no chão).
## A origem fica no chão, no meio da passagem.
##   largura = comprimento do tronco (= tamanho da passagem)
##   vao     = altura do buraco por onde ele desliza (deslizando ele tem ~60 px)
##   altura  = grossura do tronco

@export var largura := 260.0
@export var vao := 78.0
@export var altura := 150.0

const PX := 4.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, altura)
	cs.shape = r
	cs.position = Vector2(0, -vao - altura * 0.5)
	add_child(cs)
	_build_visual()


func _build_visual() -> void:
	var seed_v := int(global_position.x)
	var grain := FastNoiseLite.new()     # veios da casca (esticados na horizontal)
	grain.seed = seed_v
	grain.frequency = 0.25
	var knots := FastNoiseLite.new()     # nós e buracos na madeira
	knots.seed = seed_v + 3
	knots.noise_type = FastNoiseLite.TYPE_CELLULAR
	knots.frequency = 0.07
	var moss := FastNoiseLite.new()
	moss.seed = seed_v + 7
	moss.frequency = 0.15

	# sombra embaixo do tronco (atrás do herói)
	var sh := ColorRect.new()
	sh.color = Color(0.02, 0.02, 0.05, 0.55)
	sh.position = Vector2(-largura * 0.5 + 16.0, -vao)
	sh.size = Vector2(largura - 32.0, vao)
	sh.z_index = -2
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sh)

	# galhos apoiando o tronco nas pontas (atrás do herói)
	for s in [-1, 1]:
		_leg(s, seed_v)

	# ---- o tronco ----
	var w := int(largura / PX)
	var h := int(altura / PX)
	var end_w := int(h * 0.32)           # largura da "tampa" com os anéis nas pontas
	var img := Image.create(w + end_w, h + 4, false, Image.FORMAT_RGBA8)
	var bark := [Color(0.07, 0.05, 0.06), Color(0.13, 0.09, 0.09), Color(0.20, 0.14, 0.12), Color(0.29, 0.21, 0.16)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for x in w:
		for y in h:
			var t := float(y) / (h - 1)            # 0 em cima, 1 embaixo
			var shade := 2.6 - t * 2.4             # cilindro: claro em cima, escuro embaixo
			if t < 0.12:
				shade -= (0.12 - t) * 6.0          # borda de cima arredondada
			var g := grain.get_noise_2d(x * 0.18, y * 1.6)
			var k := clampi(int(round(shade + g * 1.1)), 0, 3)
			var c: Color = bark[k]
			if absf(grain.get_noise_2d(x * 0.12, y * 2.2 + 40.0)) < 0.05:
				c = bark[0]                        # rachaduras na casca
			if knots.get_noise_2d(x, y) > 0.82 and t > 0.25 and t < 0.85:
				c = Color(0.04, 0.03, 0.04)        # buraco/nó
			img.set_pixel(x + end_w / 2, y, c)
	# musgo em cima, escorrendo um pouco
	for x in w:
		var m := moss.get_noise_1d(x * 1.0) * 0.5 + 0.5
		var depth := int(m * 4.0)
		for y in depth + 1:
			var c := Color(0.26, 0.44, 0.28) if y == 0 else Color(0.15, 0.30, 0.19)
			img.set_pixel(x + end_w / 2, y, c)
		if m > 0.72 and x % 3 == 0:
			for y in range(depth + 1, depth + rng.randi_range(2, 5)):
				img.set_pixel(x + end_w / 2, y, Color(0.11, 0.23, 0.15))
	# pontas: corte do tronco com anéis (lado direito) e lado esquerdo quebrado
	var cx := w + end_w / 2.0
	var cy := h / 2.0
	for x in range(w, w + end_w):
		for y in h:
			var dx := (x - cx + 0.5) / (end_w / 2.0)
			var dy := (y - cy + 0.5) / (h / 2.0)
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var c := Color(0.45, 0.34, 0.23)
			if d > 0.86:
				c = Color(0.16, 0.11, 0.10)        # casca
			elif int(d * 6.0) % 2 == 1:
				c = Color(0.36, 0.26, 0.18)        # anéis
			if d < 0.12:
				c = Color(0.27, 0.19, 0.14)
			img.set_pixel(x, y, c)
	for y in h:
		# lado esquerdo: madeira lascada (pontas irregulares)
		var cut := int((sin(y * 1.3) * 0.5 + 0.5) * end_w * 0.6 + rng.randf() * 2.0)
		for x in range(cut, end_w / 2 + 1):
			var c: Color = Color(0.33, 0.24, 0.17) if x == cut else bark[1]
			img.set_pixel(x, y, c)
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.scale = Vector2(PX, PX)
	spr.position = Vector2(-largura * 0.5 - end_w / 2.0 * PX, -vao - altura)
	spr.modulate = Color(0.82, 0.84, 1.0)   # luz da lua
	add_child(spr)


## Galho grosso em forma de "Y" apoiando o tronco, ligeiramente inclinado.
func _leg(s: int, seed_v: int) -> void:
	var lw := 16
	var lh := int(vao / PX) + 6
	var img := Image.create(lw, lh, false, Image.FORMAT_RGBA8)
	for y in lh:
		var t := float(y) / (lh - 1)
		var thick := int(lerpf(5.0, 8.0, t))
		var x0 := int(lerpf(9.0, 4.0, t) + sin(y * 0.7 + seed_v) * 0.8)
		for x in range(x0, mini(x0 + thick, lw)):
			var c := Color(0.22, 0.15, 0.12)
			if x == x0:
				c = Color(0.36, 0.26, 0.19)
			elif x >= x0 + thick - 2:
				c = Color(0.09, 0.06, 0.07)
			img.set_pixel(x, y, c)
	# raízes abrindo no chão
	for x in range(1, lw - 1):
		img.set_pixel(x, lh - 1, Color(0.12, 0.08, 0.08))
	var ls := Sprite2D.new()
	ls.texture = ImageTexture.create_from_image(img)
	ls.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ls.centered = false
	ls.scale = Vector2(PX, PX)
	ls.flip_h = s > 0
	ls.position = Vector2(s * (largura * 0.5 - 30.0) - lw * PX * 0.5, -vao - 20.0)
	ls.modulate = Color(0.78, 0.78, 0.95)
	ls.z_index = -1
	add_child(ls)
