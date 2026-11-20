extends Node2D
## Placa de madeira desenhada no código (pixel art grossa, contorno escuro como o resto do jogo).

@export var text := "PERIGO"
@export var tilt := -4.0          # grau de inclinação (placa velha, torta)
@export var width := 0.0          # 0 = automático pelo tamanho do texto

const OUT := Color(0.08, 0.05, 0.04)
const WOOD := Color(0.42, 0.27, 0.15)
const WOOD_D := Color(0.30, 0.18, 0.10)
const WOOD_L := Color(0.55, 0.37, 0.21)
const PAINT := Color(0.78, 0.16, 0.12)

var _w := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1
	_w = width if width > 0.0 else max(70.0, text.length() * 13.0 + 26.0)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", PAINT)
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.03, 0.02))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size = Vector2(_w, 34)
	lbl.position = Vector2(-_w / 2.0, -84)
	lbl.pivot_offset = Vector2(_w / 2.0, 17)
	lbl.rotation_degrees = tilt
	add_child(lbl)
	queue_redraw()


func _draw() -> void:
	# poste (base no chão = y 0)
	draw_rect(Rect2(-7, -70, 14, 70), OUT)
	draw_rect(Rect2(-5, -70, 10, 70), WOOD_D)
	draw_rect(Rect2(-5, -70, 3, 70), WOOD)
	draw_rect(Rect2(-9, -4, 18, 4), Color(0.12, 0.10, 0.08))   # terra na base
	# tábua (gira junto com o texto)
	draw_set_transform(Vector2(0, -67), deg_to_rad(tilt))
	var h := 38.0
	var r := Rect2(-_w / 2.0, -h / 2.0, _w, h)
	draw_rect(r.grow(3), OUT)
	draw_rect(r, WOOD)
	# veios e tábuas
	draw_rect(Rect2(r.position.x, r.position.y + h / 2.0 - 1, _w, 2), WOOD_D)
	draw_rect(Rect2(r.position.x, r.position.y, _w, 3), WOOD_L)
	for i in int(_w / 22.0):
		var x := r.position.x + 9 + i * 22 + (i % 2) * 5
		draw_rect(Rect2(x, r.position.y + 6 + (i % 3) * 9, 9, 1), WOOD_D)
	# pregos
	for px in [r.position.x + 5, r.end.x - 7]:
		draw_rect(Rect2(px, r.position.y + 5, 3, 3), Color(0.55, 0.55, 0.6))
		draw_rect(Rect2(px, r.end.y - 8, 3, 3), Color(0.55, 0.55, 0.6))
	# lasca quebrada no canto
	draw_colored_polygon(PackedVector2Array([r.end - Vector2(14, 0), r.end, r.end - Vector2(0, 10)]), OUT)
	draw_set_transform(Vector2.ZERO)
