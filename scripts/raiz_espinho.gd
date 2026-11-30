extends Node2D
## Raiz pontuda que brota do chão (ataque do Devorador).
## Primeiro o chão treme e solta terra (aviso), depois a raiz sobe rasgando e machuca.
## A origem fica no chão.

var aviso := 0.7            # tempo de aviso antes de subir
var altura := 170.0
var largura := 46.0
var t := 0.0
var _hit := false
var _phase := 0             # 0 aviso, 1 subindo/em pé, 2 descendo
var _spr: Sprite2D
var _dust_t := 0.0


func _ready() -> void:
	z_index = 2
	var px := 4.0
	var w := int(largura / px)
	var h := int(altura / px)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for y in h:
		var half := lerpf(0.5, w * 0.5, float(y) / h)          # ponta fina em cima
		var bend := sin(y * 0.35 + rng.randf() * 0.2) * 1.2
		for x in w:
			var dx := x - (w - 1) * 0.5 - bend
			if absf(dx) > half:
				continue
			var c := Color(0.20, 0.13, 0.11)
			if dx < -half + 1.5:
				c = Color(0.38, 0.27, 0.20)                         # lado iluminado
			elif dx > half - 1.5:
				c = Color(0.08, 0.05, 0.06)
			if (y * 3 + x * 5) % 13 == 0:
				c = Color(0.45, 0.18, 0.16)                         # veios avermelhados
			img.set_pixel(x, y, c)
		# espinhos laterais
		if y > 4 and y % 6 == 0:
			var side := 1 if (y / 6) % 2 == 0 else -1
			var sx := int((w - 1) * 0.5 + side * (half + 1.0))
			if sx >= 0 and sx < w:
				img.set_pixel(sx, y, Color(0.75, 0.70, 0.62))
	_spr = Sprite2D.new()
	_spr.texture = ImageTexture.create_from_image(img)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.centered = false
	_spr.scale = Vector2(px, px)
	_spr.position = Vector2(-largura * 0.5, 0)
	_spr.visible = false
	add_child(_spr)


func _process(delta: float) -> void:
	t += delta
	match _phase:
		0:
			# aviso: terra pulando e o chão tremendo
			_dust_t -= delta
			if _dust_t <= 0.0:
				_dust_t = 0.06
				_dirt()
			if t >= aviso:
				_phase = 1
				t = 0.0
				_spr.visible = true
				Sfx.play("branch_hit", 2.0, 0.15)
				Game.shake(5.0, 4)
		1:
			var k := clampf(t / 0.09, 0.0, 1.0)
			_spr.position.y = -altura * k
			_spr.scale.y = 4.0 * k
			if not _hit:
				_check_hit()
			if t > 0.7:
				_phase = 2
				t = 0.0
		2:
			var k2 := clampf(1.0 - t / 0.3, 0.0, 1.0)
			_spr.position.y = -altura * k2
			_spr.scale.y = 4.0 * k2
			if t > 0.3:
				queue_free()


func _check_hit() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var feet := p.global_position + Vector2(0, 81)
	var top := global_position.y - altura * clampf(t / 0.09, 0.0, 1.0)
	if absf(feet.x - global_position.x) < largura * 0.5 + 12.0 and feet.y > top and feet.y - 162.0 < global_position.y:
		_hit = true
		if p.has_method("take_damage"):
			p.take_damage(1, global_position.x)


func _dirt() -> void:
	var c := ColorRect.new()
	c.size = Vector2(6, 6)
	c.color = [Color(0.25, 0.18, 0.14), Color(0.16, 0.12, 0.10), Color(0.30, 0.38, 0.22)][randi() % 3]
	c.position = global_position + Vector2(randf_range(-largura * 0.6, largura * 0.6), -4)
	c.z_index = 3
	get_parent().add_child(c)
	var tw := c.create_tween()
	tw.tween_property(c, "position:y", c.position.y - randf_range(20, 50), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "position:y", c.position.y, 0.2).set_ease(Tween.EASE_IN)
	tw.tween_callback(c.queue_free)
