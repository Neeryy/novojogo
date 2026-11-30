extends Node2D
## Mercador andarilho (Pixellab). Respira parado, olha para o herói, e com E fala uma frase.
## (A loja de verdade pode entrar depois usando o mesmo open().)

const LINES := [
	"Hehe... um viajante vivo nessa floresta? Raro.",
	"Poções, lâminas, ossos da sorte... tudo tem seu preço.",
	"Não passe das placas vermelhas. Quem passa... não volta.",
	"Essa lanterna nunca apaga. Paguei caro por ela.",
	"Volte quando tiver mais moedas, jovem.",
]

var spr: AnimatedSprite2D
var hint: Label
var bubble: Label
var _line := 0
var _bubble_t := 0.0


func _ready() -> void:
	add_to_group("pickups")
	z_index = 0
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", 6.0)
	for i in 8:
		sf.add_frame(&"default", load("res://assets/npc/merchant_idle_%d.png" % i))
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.15, 1.15)
	spr.offset = Vector2(-6, -59)    # pés (y 143 de 168) no chão
	spr.play()
	add_child(spr)
	hint = _label("E  loja", 14, Color(1, 1, 1))
	hint.position = Vector2(-30, -200)
	hint.visible = false
	add_child(hint)
	bubble = _label("", 15, Color(1.0, 0.9, 0.65))
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.size = Vector2(260, 60)
	bubble.position = Vector2(-130, -250)
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bubble.modulate.a = 0.0
	add_child(bubble)


func _label(t: String, s: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	spr.flip_h = p.global_position.x < global_position.x   # sprite olha p/ direita; vira p/ o herói
	var near: bool = absf(p.global_position.x - global_position.x) < 90.0 \
		and absf(p.global_position.y + 100.0 - global_position.y) < 120.0
	hint.visible = near and bubble.modulate.a < 0.1
	if near:
		p.set("near_pickup", self)
	if _bubble_t > 0.0:
		_bubble_t -= delta
		bubble.modulate.a = minf(1.0, bubble.modulate.a + delta * 5.0)
	else:
		bubble.modulate.a = maxf(0.0, bubble.modulate.a - delta * 3.0)
	if not near and _bubble_t > 0.5:
		_bubble_t = 0.5


func open() -> void:
	bubble.text = LINES[_line % LINES.size()]
	_line += 1
	_bubble_t = 2.0
	load("res://scripts/shop.gd").open_shop(get_tree())
