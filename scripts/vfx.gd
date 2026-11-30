extends Node
## EFEITOS VISUAIS (feitos no Pixellab VFX Creator) — autoload "Vfx".
## Folhas em res://assets/vfx/<nome>.png + vfx.json (tamanho, quadros, colunas, ms, pivô).
## Os efeitos ficam numa camada própria que segue a câmera: brilham mesmo com a arena escura.
##
##   Vfx.play("impacto", posicao)                      -> toca uma vez e some
##   Vfx.play("corte", pos, 3.0, true)                 -> escala 3, virado
##   var s = Vfx.loop("bola", pos, 4.0)                -> fica tocando (você move/apaga)
##
## Nomes: raio, bola, explosao, impacto_chao, onda_chao, sigilo, faisca, impacto, corte, corte_boss, poeira

const DIR := "res://assets/vfx/"
var info := {}
var _frames := {}
var layer: CanvasLayer


func _ready() -> void:
	layer = CanvasLayer.new()
	layer.layer = 4
	layer.follow_viewport_enabled = true
	add_child(layer)
	var f := FileAccess.open(DIR + "vfx.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			info = d


func has(nome: String) -> bool:
	return info.has(nome)


func _sf(nome: String, max_q: int) -> SpriteFrames:
	var key := "%s_%d" % [nome, max_q]
	if _frames.has(key):
		return _frames[key]
	var sf := SpriteFrames.new()
	sf.add_animation("a")
	var tex := load(DIR + nome + ".png") as Texture2D
	var d: Dictionary = info.get(nome, {})
	if tex and not d.is_empty():
		var w := int(d.w)
		var h := int(d.h)
		var cols := maxi(1, int(d.cols))
		var n := int(d.n) if max_q <= 0 else mini(int(d.n), max_q)
		for i in n:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % cols) * w, floori(float(i) / cols) * h, w, h)
			sf.add_frame("a", at)
		sf.set_animation_speed("a", 1000.0 / maxf(16.0, float(d.ms)))
	sf.set_animation_loop("a", false)
	_frames[key] = sf
	return sf


func _make(nome: String, pos: Vector2, escala: float, virar: bool, max_q: int, vel: float) -> AnimatedSprite2D:
	if not info.has(nome):
		return null
	var d: Dictionary = info[nome]
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _sf(nome, max_q)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = true
	var piv: Dictionary = d.get("pivot", {"x": 0.5, "y": 0.5})
	s.offset = Vector2((0.5 - float(piv.x)) * float(d.w), (0.5 - float(piv.y)) * float(d.h))
	if virar:
		s.offset.x = -s.offset.x
	s.flip_h = virar
	s.scale = Vector2(escala, escala)
	s.speed_scale = vel
	s.global_position = pos
	if nome == "poeira":
		s.modulate = Color(0.8, 0.7, 0.6, 0.9)   # poeira de terra (não tão branca)
	layer.add_child(s)
	return s


## Toca uma vez e apaga sozinho.
func play(nome: String, pos: Vector2, escala := 3.0, virar := false, max_q := -1, vel := 1.0) -> AnimatedSprite2D:
	var s := _make(nome, pos, escala, virar, max_q, vel)
	if s == null:
		return null
	s.animation_finished.connect(s.queue_free)
	s.play("a")
	return s


## Fica tocando em loop até alguém apagar (queue_free).
func loop(nome: String, pos: Vector2, escala := 3.0) -> AnimatedSprite2D:
	var s := _make(nome, pos, escala, false, -1, 1.0)
	if s == null:
		return null
	var sf := SpriteFrames.new()
	sf.add_animation("a")
	for i in s.sprite_frames.get_frame_count("a"):
		sf.add_frame("a", s.sprite_frames.get_frame_texture("a", i))
	sf.set_animation_speed("a", s.sprite_frames.get_animation_speed("a"))
	sf.set_animation_loop("a", true)
	s.sprite_frames = sf
	s.play("a")
	return s


## Limpa tudo (troca de cena).
func clear() -> void:
	for c in layer.get_children():
		c.queue_free()
