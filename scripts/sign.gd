extends Node2D
## Placa pequena de madeira podre (dark fantasy), desenhada em pixel art no código.
## Madeira escura e úmida, rachaduras, musgo, pedaço quebrado, letras pintadas desbotadas.

@export var text := "PERIGO"
@export var tilt := -4.0
@export var px := 2.0              # tamanho do "pixel" (mesma grossura dos outros sprites)

const OUT := Color(0.04, 0.035, 0.04)
const W0 := Color(0.13, 0.10, 0.09)    # sombra
const W1 := Color(0.20, 0.15, 0.12)    # madeira
const W2 := Color(0.27, 0.21, 0.16)    # luz da madeira
const ROT := Color(0.10, 0.11, 0.08)   # podre/umidade
const MOSS := Color(0.20, 0.28, 0.14)
const MOSS_L := Color(0.30, 0.40, 0.18)
const IRON := Color(0.25, 0.20, 0.17)
const PAINT := Color(0.52, 0.11, 0.09) # vermelho sangue desbotado

var _cols := 0
var _rows := 11
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = -1
	_rng.seed = hash(text)
	_cols = max(22, text.length() * 5 + 8)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", PAINT)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var w := _cols * px
	var h := _rows * px
	lbl.size = Vector2(w, h)
	lbl.position = Vector2(-w / 2.0, _board_y() - h / 2.0)
	lbl.pivot_offset = Vector2(w / 2.0, h / 2.0)
	lbl.rotation_degrees = tilt
	lbl.modulate.a = 0.85
	add_child(lbl)
	queue_redraw()


func _board_y() -> float:
	return -26.0 * px


func _p(x: float, y: float, c: Color, w := 1.0, h := 1.0) -> void:
	draw_rect(Rect2(x * px, y * px, w * px, h * px), c)


func _draw() -> void:
	_rng.seed = hash(text)
	# ---- poste torto (2 px de largura + contorno) ----
	for y in range(-24, 0):
		var lean := 0 if y > -12 else -1 if tilt < 0 else 1
		_p(-2 + lean, y, OUT, 4)
		_p(-1 + lean, y, W1, 2)
		_p(-1 + lean, y, W2 if y % 5 != 0 else W0)
	# base afundada na lama + capim
	_p(-4, -1, OUT, 8)
	_p(-3, -2, ROT, 6)
	for gx in [-5, -3, 2, 4]:
		_p(gx, -3 - _rng.randi() % 2, MOSS, 1, 2)
	# ---- tábua ----
	draw_set_transform(Vector2(0, _board_y()), deg_to_rad(tilt))
	var hw := _cols / 2.0
	var hh := _rows / 2.0
	var x0 := -hw
	var y0 := -hh
	# contorno com bordas irregulares
	_p(x0 - 1, y0, OUT, _cols + 2, _rows)
	_p(x0, y0 - 1, OUT, _cols, _rows + 2)
	# duas tábuas
	for row in _rows:
		var c := W1
		if row == 0 or row == 6:
			c = W2
		elif row == 5 or row == _rows - 1:
			c = W0
		_p(x0, y0 + row, c, _cols, 1)
	_p(x0, y0 + 5, OUT, _cols, 1)   # fresta entre as tábuas
	# veios e manchas de podridão
	for i in _cols / 3:
		var vx := x0 + 1 + _rng.randi() % int(_cols - 3)
		var vy := y0 + 1 + _rng.randi() % (_rows - 2)
		if vy == y0 + 5:
			continue
		_p(vx, vy, W0, 2 + _rng.randi() % 3, 1)
	for i in 3:
		var rx := x0 + 1 + _rng.randi() % int(_cols - 4)
		var ry := y0 + 1 + _rng.randi() % (_rows - 3)
		_p(rx, ry, ROT, 2, 2)
		_p(rx + 1, ry + 2, ROT)
	# rachadura escorrendo de cima
	var cx := x0 + int(_cols * 0.62)
	for k in 4:
		_p(cx + (k % 2), y0 + k, OUT)
	# pedaço quebrado (canto inferior direito comido)
	_p(x0 + _cols - 3, y0 + _rows - 2, OUT, 3, 2)
	_p(x0 + _cols - 1, y0 + _rows - 4, OUT, 1, 2)
	_p(x0 + _cols - 5, y0 + _rows - 1, OUT, 2, 1)
	# musgo pendurado no topo esquerdo
	_p(x0 - 1, y0 - 1, MOSS, 5, 1)
	_p(x0, y0 - 2, MOSS_L, 3, 1)
	_p(x0, y0, MOSS, 2, 2)
	_p(x0 + 1, y0 + 2, MOSS, 1, 2)
	_p(x0 + 3, y0, MOSS, 1, 1)
	# pregos enferrujados
	_p(x0 + 1, y0 + 2, IRON)
	_p(x0 + _cols - 2, y0 + 2, IRON)
	_p(x0 + 1, y0 + 8, IRON)
	# escorrido de tinta vermelha
	_p(x0 + int(_cols * 0.3), y0 + 8, PAINT * Color(1, 1, 1, 0.7), 1, 2)
	_p(x0 + int(_cols * 0.7), y0 + 8, PAINT * Color(1, 1, 1, 0.6), 1, 1)
	draw_set_transform(Vector2.ZERO)
