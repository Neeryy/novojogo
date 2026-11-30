extends Node2D
## ÁRVORE do Devorador. Dois jeitos:
##   modo "cai"     → cai do céu: uma sombra cresce no chão (aviso) e a árvore despenca.
##   modo "lancada" → ele arrancou e JOGOU: voa girando em arco até o chão.
## Machuca o herói se acertar. Quebra em lascas ao bater no chão.

@export var modo := "cai"
@export var dano := 1
@export var aviso := 0.8
@export var chao_y := 280.0
var vel := Vector2.ZERO

const PX := 3.0
static var _tex: Texture2D

var _spr: Sprite2D
var _t := 0.0
var _fase := "aviso"
var _hit_done := false


func _ready() -> void:
	z_index = 5
	if _tex == null:
		_tex = _make_tex()
	_spr = Sprite2D.new()
	_spr.texture = _tex
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(PX, PX)
	_spr.offset = Vector2(0, -_tex.get_height() * 0.5)   # base da árvore na origem
	add_child(_spr)
	if modo == "cai":
		_spr.position.y = -1100.0
		_spr.rotation = randf_range(-0.15, 0.15)
	else:
		_fase = "voando"
		_spr.offset = Vector2(0, 0)   # gira pelo meio
		_spr.rotation = -0.8


func _process(delta: float) -> void:
	_t += delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	match _fase:
		"aviso":
			if _t >= aviso:
				_fase = "caindo"
				vel = Vector2(0, 900)
				Sfx.play("swing", -2.0, 0.2)
		"caindo":
			vel.y += 3200.0 * delta
			_spr.position.y += vel.y * delta
			if p and not _hit_done:
				var top := global_position.y + _spr.position.y - _tex.get_height() * PX
				var feet := p.global_position.y + 81.0
				if absf(p.global_position.x - global_position.x) < 70.0 and feet > top and p.global_position.y - 81.0 < global_position.y + _spr.position.y:
					_hit(p)
			if _spr.position.y >= 0.0:
				_spr.position.y = 0.0
				_crash()
		"voando":
			vel.y += 1500.0 * delta
			position += vel * delta
			_spr.rotation += delta * 9.0 * signf(vel.x)
			if p and not _hit_done and p.global_position.distance_to(global_position) < 95.0:
				_hit(p)
			if global_position.y >= chao_y - 30.0 and vel.y > 0.0:
				global_position.y = chao_y - 30.0
				_crash()
		"no_chao":
			if _t > 0.7:
				modulate.a -= delta * 2.0
				if modulate.a <= 0.0:
					queue_free()
	queue_redraw()


func _hit(p: Node2D) -> void:
	_hit_done = true
	if p.has_method("take_damage"):
		p.take_damage(dano, global_position.x)


func _crash() -> void:
	_fase = "no_chao"
	_t = 0.0
	SonsChefe.tocar(self, "tronco", 2.0, randf_range(0.85, 1.1))
	# poeira e lascas de terra (Pixellab VFX)
	Vfx.play("impacto_chao", Vector2(global_position.x, chao_y), 1.2, false, -1, 1.6)
	Vfx.play("poeira", Vector2(global_position.x - 50.0, chao_y - 30.0), 1.8)
	Vfx.play("poeira", Vector2(global_position.x + 50.0, chao_y - 30.0), 1.8, true)
	Game.shake(10.0, 8)
	Sfx.play("branch_hit", 4.0, 0.15)
	Sfx.play("explode", -6.0, 0.2)
	# quem estiver bem do lado também toma (o impacto)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and not _hit_done and absf(p.global_position.x - global_position.x) < 80.0 and absf(p.global_position.y + 81.0 - chao_y) < 60.0:
		_hit(p)
	for i in 10:
		var c := ColorRect.new()
		c.size = Vector2(PX * 2, PX * 2)
		c.color = [Color(0.25, 0.16, 0.10), Color(0.12, 0.22, 0.10), Color(0.35, 0.24, 0.14)][i % 3]
		c.position = Vector2(global_position.x + randf_range(-30, 30), chao_y - 20)
		c.z_index = 6
		get_parent().add_child(c)
		var tw := c.create_tween()
		var dest := c.position + Vector2(randf_range(-140, 140), randf_range(-120, -20))
		tw.tween_property(c, "position", dest, 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "position:y", chao_y - 6, 0.3).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.5)
		tw.tween_callback(c.queue_free)
	if modo == "lancada":
		# deita no chão depois do tombo
		var tw2 := create_tween()
		tw2.tween_property(_spr, "rotation", PI * 0.5 * signf(vel.x if vel.x != 0.0 else 1.0), 0.15)


func _draw() -> void:
	if modo == "cai" and _fase in ["aviso", "caindo"]:
		var k := clampf(_t / (aviso + 0.35), 0.0, 1.0)
		var w := lerpf(20.0, 85.0, k)
		draw_rect(Rect2(-w, -5, w * 2.0, 8), Color(0, 0, 0, 0.25 + 0.4 * k))
		draw_rect(Rect2(-w * 0.6, -7, w * 1.2, 4), Color(0.8, 0.2, 0.15, 0.35 * k))


## Árvore em pixel art (gerada): tronco retorcido escuro, copa de folhas, raízes arrancadas.
func _make_tex() -> Texture2D:
	var w := 34
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 77
	n.frequency = 0.22
	var bark := [Color(0.13, 0.09, 0.07), Color(0.22, 0.15, 0.10), Color(0.30, 0.21, 0.13)]
	var leaf := [Color(0.07, 0.15, 0.08), Color(0.12, 0.24, 0.11), Color(0.20, 0.33, 0.14)]
	# copa
	for y in 30:
		for x in w:
			var d := Vector2((x - w * 0.5) / 15.0, (y - 15.0) / 14.0).length()
			var v := n.get_noise_2d(x * 1.0, y * 1.0)
			if d + v * 0.35 < 1.0:
				var c: Color = leaf[1]
				if v > 0.2:
					c = leaf[2]
				elif v < -0.15 or d > 0.8:
					c = leaf[0]
				img.set_pixel(x, y, c)
	# tronco
	for y in range(18, 56):
		var cx := w * 0.5 + sin(y * 0.18) * 1.5
		var half := 2.5 + (y - 18) * 0.06
		for x in w:
			if absf(x - cx) <= half:
				var c: Color = bark[1]
				if absf(x - cx) > half - 1.0:
					c = bark[0]
				elif n.get_noise_2d(x * 3.0, y * 0.6) > 0.25:
					c = bark[2]
				img.set_pixel(x, y, c)
	# raízes arrancadas + torrão de terra
	for y in range(54, h):
		for x in w:
			var dx := x - w * 0.5
			var root := absf(dx - (y - 54) * 1.3) < 1.0 or absf(dx + (y - 54) * 1.3) < 1.0 or absf(dx) < 1.5
			var clod := Vector2(dx / 7.0, (y - 57.0) / 4.0).length() < 1.0
			if clod:
				img.set_pixel(x, y, Color(0.18, 0.12, 0.08) if (x + y) % 3 else Color(0.25, 0.17, 0.10))
			elif root:
				img.set_pixel(x, y, bark[0])
	return ImageTexture.create_from_image(img)
