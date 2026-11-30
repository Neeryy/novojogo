extends Node2D
## Área secreta: uma copa de folhas bem fechada na frente de um cantinho escondido.
## Quando o jogador entra, as folhas ficam transparentes e aparece "Lugar secreto!".
## A origem é o canto de cima à esquerda; "tamanho" é largura x altura (em pixels do jogo).

@export var tamanho := Vector2(400, 300)
@export var segredo_id := ""

const PX := 4.0   # tamanho de cada "pixel" da folhagem (igual ao estilo do cenário)
var _area: Area2D
var _inside := false
var _found := false
var _alpha := 1.0


func _ready() -> void:
	z_index = 8   # na frente do jogador e das plataformas
	_found = segredo_id != "" and Game.flags.get("seg_" + segredo_id, false)
	_build_sprite()
	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = tamanho - Vector2(60, 60)
	cs.shape = r
	cs.position = tamanho * 0.5
	_area.add_child(cs)
	add_child(_area)
	_area.body_entered.connect(func(b): if b.is_in_group("player"): _enter())
	_area.body_exited.connect(func(b): if b.is_in_group("player"): _inside = false)


func _enter() -> void:
	_inside = true
	if not _found:
		_found = true
		if segredo_id != "":
			Game.flags["seg_" + segredo_id] = true
		Sfx.play("levelup", -4.0, 0.0)
		var scene := get_tree().current_scene
		if scene and scene.has_method("show_tip"):
			scene.show_tip("Lugar secreto!", 2.5)


func _process(delta: float) -> void:
	var target := 0.12 if _inside else 1.0
	_alpha = move_toward(_alpha, target, delta * 2.5)
	modulate.a = _alpha


## Cobre o cantinho secreto com a vegetação de verdade do cenário (arbustos, samambaias
## e flores em pixel art da pasta assets/forest), uma camada por cima da outra.
const MATO := ["res://assets/forest/deco_47.png", "res://assets/forest/deco_49.png",
	"res://assets/forest/deco_45.png", "res://assets/forest/deco_39.png", "res://assets/forest/deco_25.png",
	"res://assets/forest/deco_26.png", "res://assets/forest/deco_44.png"]

func _build_sprite() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(position.x) * 3 + int(position.y)
	var texs: Array = []
	for p in MATO:
		if ResourceLoader.exists(p):
			texs.append(load(p))
	if texs.is_empty():
		_build_sprite_antigo()
		return
	var passo := 46.0
	var linhas := int(ceil(tamanho.y / passo)) + 1
	var colunas := int(ceil(tamanho.x / passo)) + 1
	for j in linhas:
		for i in colunas:
			var t: Texture2D = texs[0] if rng.randf() < 0.45 else texs[rng.randi() % texs.size()]
			var s := Sprite2D.new()
			s.texture = t
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var esc := rng.randf_range(1.6, 2.2)   # mesmo tamanho de pixel das plantas do chão
			s.scale = Vector2(esc, esc)
			s.flip_h = rng.randf() < 0.5
			s.position = Vector2(i * passo + rng.randf_range(-20, 20), j * passo + rng.randf_range(-15, 15))
			# o miolo fica mais escuro (sombra), as bordas mais claras
			var borda := minf(minf(s.position.x, tamanho.x - s.position.x), minf(s.position.y, tamanho.y - s.position.y)) / 120.0
			var luz := lerpf(0.6, 0.22, clampf(borda, 0.0, 1.0))
			s.modulate = Color(luz * 0.8, luz * 0.95, luz)   # na sombra da floresta (mais escuro e azulado)
			add_child(s)


func _build_sprite_antigo() -> void:
	var w := int(tamanho.x / PX)
	var h := int(tamanho.y / PX)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = int(position.x) * 3 + int(position.y)
	n1.frequency = 0.07
	n1.fractal_octaves = 3
	var n2 := FastNoiseLite.new()
	n2.seed = n1.seed + 77
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.16
	var shades := [Color(0.03, 0.05, 0.07), Color(0.05, 0.10, 0.12), Color(0.08, 0.15, 0.16), Color(0.12, 0.21, 0.20)]
	var rim := Color(0.24, 0.36, 0.34)
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			# formato de copa: retângulo de cantos bem arredondados (superelipse)
			var ax := absf((x + 0.5) / (w * 0.5) - 1.0)
			var ay := absf((y + 0.5) / (h * 0.5) - 1.0)
			var e := clampf((1.0 - (pow(ax, 4.0) + pow(ay, 4.0))) * 2.4, 0.0, 1.0)   # 0 na borda, 1 no meio
			var v := n1.get_noise_2d(x, y) * 0.5 + 0.5
			solid[y * w + x] = 1 if v * 0.8 + e > 0.95 else 0
	for y in h:
		for x in w:
			if solid[y * w + x] == 0:
				continue
			var leaf := n2.get_noise_2d(x, y) * 0.5 + 0.5   # "folhas" em bolinhas
			var depth := n1.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
			var k := clampi(int(leaf * 2.2 + depth * 1.6), 0, 3)
			var c: Color = shades[k]
			# borda de cima (luz da lua) e borda de baixo (sombra)
			if y == 0 or solid[(y - 1) * w + x] == 0:
				c = rim
			elif y == h - 1 or solid[(y + 1) * w + x] == 0:
				c = shades[0]
			img.set_pixel(x, y, c)
	# alguns pontinhos de luz e cipós pendurados embaixo
	var rng := RandomNumberGenerator.new()
	rng.seed = n1.seed
	for i in int(w * h / 90.0):
		var px := rng.randi_range(2, w - 3)
		var py := rng.randi_range(2, h - 3)
		if solid[py * w + px] == 1:
			img.set_pixel(px, py, Color(0.30, 0.44, 0.40))
	for i in int(w / 10.0):
		var vx := rng.randi_range(4, w - 5)
		var vy := h - 1
		while vy > 0 and solid[vy * w + vx] == 0:
			vy -= 1
		for j in rng.randi_range(3, 9):
			if vy + j < h:
				img.set_pixel(vx, vy + j, Color(0.06, 0.12, 0.12))
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.scale = Vector2(PX, PX)
	add_child(spr)
