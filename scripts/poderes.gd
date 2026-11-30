class_name Poderes
extends RefCounted
## Os poderes novos da árvore de habilidades. Cada um só funciona depois de aprendido.
##   U = Raio (LUA)          I = Terra (LUA)          Y = Teleporte (LUA)
##   Imortalidade (LUA)      = passiva: ao morrer, volta uma vez com a vida cheia
##   Lâmina Errante (HUMANO) = ↑ + J com a espada: onda cortante que atravessa inimigos
##   Magia de Sangue (FERA)  = a mordida do lobisomem cura 1 de vida
##   Uivo Ancestral (FERA)   = U como lobisomem: atordoa e empurra quem está perto
##   Galope Selvagem (FERA)  = lobisomem corre mais rápido e derruba quem encostar

const CUSTO := {"raio": 25.0, "terra": 30.0, "teleporte": 20.0, "lamina": 15.0}
const ESPERA := {"raio": 1.2, "terra": 1.5, "teleporte": 0.8, "lamina": 0.6, "uivo": 6.0}

static var _espera := {}   # poder -> instante (ms) em que libera de novo


static func aprendeu(id: String) -> bool:
	return Game.talent(id) > 0


static func _pronto(p: Node, poder: String) -> bool:
	var agora := Time.get_ticks_msec()
	if agora < int(_espera.get(poder, 0)):
		return false
	var custo := float(CUSTO.get(poder, 0.0)) * Game.mana_cost_mult()
	if custo > 0.0:
		if float(p.mana) < custo:
			p._float_text("Sem mana", Color(0.5, 0.7, 1.0))
			return false
		p.mana -= custo
		p._update_hud()
	_espera[poder] = agora + int(float(ESPERA.get(poder, 0.5)) * 1000.0)
	return true


static func _inimigos(p: Node) -> Array:
	var out: Array = []
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is Node2D and e.get("state") != "dead" and not e.get("dead"):
			out.append(e)
	return out


static func _centro(e: Node2D) -> Vector2:
	return e.global_position + Vector2(0, -20 if not e.is_in_group("boss") else -120)


# ---------------- RAIO ----------------
static func raio(p: Node) -> void:
	if not aprendeu("l_raio"):
		p._float_text("Aprenda RAIO na árvore (H)", Color(0.7, 0.8, 1.0))
		return
	var lista := _inimigos(p)
	var origem: Vector2 = p.global_position + Vector2(p._facing() * 30.0, 20.0)
	var alvo: Node2D = null
	var melhor := 750.0
	for e in lista:
		var d: float = e.global_position.distance_to(p.global_position)
		if d < melhor:
			melhor = d
			alvo = e
	if alvo == null or not _pronto(p, "raio"):
		if alvo == null:
			p._float_text("Nenhum inimigo perto", Color(0.7, 0.8, 1.0))
		return
	var dano := 2 + Game.fire_damage()
	# ele empurra a mão pra frente (animação nova); o raio sai no quadro do empurrão
	var espera: float = p._magia_anim("raio") if p.has_method("_magia_anim") else 0.0
	if espera > 0.0:
		_faiscas_mao(p, espera)
		await p.get_tree().create_timer(espera).timeout
		if not is_instance_valid(p) or not is_instance_valid(alvo):
			return
		origem = p.global_position + Vector2(p._facing() * 52.0, -2.0)
	var atingidos: Array = []
	var de := origem
	var atual := alvo
	for salto in 3:
		if atual == null:
			break
		atingidos.append(atual)
		var ate := _centro(atual)
		_relampago(p, de, ate)
		if salto == 0:
			_relampago(p, ate + Vector2(randf_range(-40, 40), -620), ate)   # e um raio desce do céu no primeiro
		atual.take_damage(dano, ate.x - p._facing())
		de = ate
		# pula pro inimigo mais perto que ainda não levou
		var prox: Node2D = null
		var pd := 340.0
		for e in lista:
			if atingidos.has(e) or not is_instance_valid(e):
				continue
			var d: float = e.global_position.distance_to(atual.global_position)
			if d < pd:
				pd = d
				prox = e
		atual = prox
	Sfx.play("thunder", -2.0, 0.1)
	Game.shake(6.0, 5)


# ---------- desenho em pixel art (cada "pixel" = PX unidades na tela) ----------
const PX := 3.0
const C_RAIO_MIOLO := Color(1.0, 1.0, 1.0)
const C_RAIO_CLARO := Color(0.72, 0.88, 1.0)
const C_RAIO_BORDA := Color(0.3, 0.45, 1.0)


static func _px_linha(img: Image, a: Vector2i, b: Vector2i, cor: Color, grossura: int) -> void:
	var d := b - a
	var n := maxi(absi(d.x), absi(d.y))
	for i in n + 1:
		var t := float(i) / maxf(1.0, n)
		var x := int(round(lerpf(a.x, b.x, t)))
		var y := int(round(lerpf(a.y, b.y, t)))
		for ox in range(-grossura, grossura + 1):
			for oy in range(-grossura, grossura + 1):
				if absi(ox) + absi(oy) <= grossura and x + ox >= 0 and y + oy >= 0 and x + ox < img.get_width() and y + oy < img.get_height():
					img.set_pixel(x + ox, y + oy, cor)


## caminho quebrado do raio (deslocamento do ponto do meio, recursivo)
static func _zigue(a: Vector2, b: Vector2, desvio: float, nivel: int, out: Array) -> void:
	if nivel == 0:
		out.append(b)
		return
	var m := (a + b) * 0.5
	var normal := (b - a).orthogonal().normalized()
	m += normal * randf_range(-desvio, desvio)
	_zigue(a, m, desvio * 0.55, nivel - 1, out)
	_zigue(m, b, desvio * 0.55, nivel - 1, out)


## um quadro do raio: tronco grosso (borda azul, claro, miolo branco) + galhos finos
static func _quadro_raio(tam: Vector2i, a: Vector2, b: Vector2) -> ImageTexture:
	var img := Image.create(tam.x, tam.y, false, Image.FORMAT_RGBA8)
	var pts: Array = [a]
	_zigue(a, b, a.distance_to(b) * 0.18, 5, pts)
	var galhos: Array = []
	for i in range(2, pts.size() - 2, 5):
		if randf() < 0.6:
			var ini: Vector2 = pts[i]
			var dir := (b - a).normalized().rotated(randf_range(-1.1, 1.1))
			var fim := ini + dir * randf_range(6, 16)
			var g: Array = [ini]
			_zigue(ini, fim, 3.0, 3, g)
			galhos.append(g)
	for camada in 3:
		var cor: Color = [C_RAIO_BORDA, C_RAIO_CLARO, C_RAIO_MIOLO][camada]
		var gr: int = [2, 1, 0][camada]
		for i in pts.size() - 1:
			_px_linha(img, Vector2i(pts[i]), Vector2i(pts[i + 1]), cor, gr)
		for g in galhos:
			for i in g.size() - 1:
				_px_linha(img, Vector2i(g[i]), Vector2i(g[i + 1]), cor, maxi(gr - 1, 0))
	return ImageTexture.create_from_image(img)


static func _relampago(p: Node, a: Vector2, b: Vector2) -> void:
	var cena: Node = p.get_tree().current_scene
	# área do desenho em pixels de arte
	var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(30, 30) * PX
	var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(30, 30) * PX
	var tam := Vector2i(((mx - mn) / PX).ceil())
	var la := (a - mn) / PX
	var lb := (b - mn) / PX
	var quadros: Array = []
	for i in 3:   # 3 formas diferentes: o raio "treme" trocando de forma
		quadros.append(_quadro_raio(tam, la, lb))
	var spr := Sprite2D.new()
	spr.centered = false
	spr.texture = quadros[0]
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(PX, PX)
	spr.global_position = mn
	spr.z_index = 20
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = mat
	cena.add_child(spr)
	var tw := spr.create_tween()
	for i in 6:
		tw.tween_callback(func(): spr.texture = quadros[i % 3])
		tw.tween_interval(0.04)
		if i == 2:
			tw.tween_callback(func(): spr.modulate.a = 0.35)   # pisca
			tw.tween_interval(0.03)
			tw.tween_callback(func(): spr.modulate.a = 1.0)
	tw.tween_property(spr, "modulate:a", 0.0, 0.12)
	tw.tween_callback(spr.queue_free)
	_clarao(cena, b, Color(0.7, 0.85, 1.0), 1.0)
	Vfx.play("faisca", b, 1.6, false, 10, 1.5)
	# a tela pisca azul num instante
	var flash := ColorRect.new()
	flash.color = Color(0.6, 0.75, 1.0, 0.18)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl := CanvasLayer.new()
	cl.layer = 50
	cl.add_child(flash)
	cena.add_child(cl)
	var tf := flash.create_tween()
	tf.tween_property(flash, "color:a", 0.0, 0.15)
	tf.tween_callback(cl.queue_free)


## clarão redondo em pixel art no ponto do impacto (anéis que abrem e somem)
static func _clarao(cena: Node, at: Vector2, cor: Color, escala: float) -> void:
	var r := 14
	var img := Image.create(r * 2 + 1, r * 2 + 1, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x - r, y - r).length()
			if d <= r * 0.45:
				img.set_pixel(x, y, Color.WHITE)
			elif d <= r * 0.75:
				img.set_pixel(x, y, cor.lerp(Color.WHITE, 0.4))
			elif d <= r and int(x + y) % 2 == 0:
				img.set_pixel(x, y, Color(cor, 0.8))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.global_position = at
	s.z_index = 21
	s.scale = Vector2.ONE * PX * 0.4 * escala
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	cena.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2.ONE * PX * 1.1 * escala, 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.18)
	tw.tween_callback(s.queue_free)


## faíscas azuis estalando na mão enquanto ele prepara o raio
static func _faiscas_mao(p: Node, dur: float) -> void:
	var c := CPUParticles2D.new()
	c.amount = 14
	c.lifetime = 0.18
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 10.0
	c.spread = 180.0
	c.initial_velocity_min = 40.0
	c.initial_velocity_max = 120.0
	c.gravity = Vector2.ZERO
	c.scale_amount_min = 2.0
	c.scale_amount_max = 4.0
	c.color = C_RAIO_CLARO
	c.position = Vector2(-p._facing() * 12.0 / p.scale.x, 20.0 / p.scale.y)
	c.z_index = 5
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c.material = mat
	p.add_child(c)
	p.get_tree().create_timer(dur).timeout.connect(func():
		if is_instance_valid(c):
			c.emitting = false
			c.get_tree().create_timer(0.3).timeout.connect(c.queue_free))


# ---------------- TERRA ----------------
static func terra(p: Node) -> void:
	if not aprendeu("l_terra"):
		p._float_text("Aprenda TERRA na árvore (H)", Color(0.8, 0.7, 0.5))
		return
	if not p.is_on_floor() or not _pronto(p, "terra"):
		return
	var f: float = p._facing()
	var chao: float = p.global_position.y + 81.0
	var dano := 3 + Game.fire_damage()
	# ele ergue os braços e soca o chão (animação nova); os pilares sobem no soco
	var espera: float = p._magia_anim("terra") if p.has_method("_magia_anim") else 0.0
	if espera > 0.0:
		await p.get_tree().create_timer(espera).timeout
		if not is_instance_valid(p):
			return
		f = p._facing()
		chao = p.global_position.y + 81.0
	Sfx.play("explode", -4.0, 0.1)
	Game.shake(7.0, 4)
	_racha_chao(p, Vector2(p.global_position.x + f * 40.0, chao), f)
	for i in 4:
		var x: float = p.global_position.x + f * (90.0 + i * 85.0)
		p.get_tree().create_timer(0.09 * i).timeout.connect(func(): _pilar(p, Vector2(x, chao), dano))


static func _pilar(p: Node, pe: Vector2, dano: int) -> void:
	if not is_instance_valid(p):
		return
	var cena: Node = p.get_tree().current_scene
	# pilar de pedra em pixel art: sobe rasgando o chão, treme, racha e desmorona em pedaços
	var spr := Sprite2D.new()
	spr.texture = _textura_pilar()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.offset = Vector2(-spr.texture.get_width() / 2.0, -spr.texture.get_height())
	spr.scale = Vector2(PX, PX * 0.05)
	spr.flip_h = randf() < 0.5
	var clip := Node2D.new()   # o pilar nasce de dentro do chão
	clip.position = pe
	clip.z_index = 30          # na frente de troncos e decoração
	clip.add_child(spr)
	cena.add_child(clip)
	var tw := spr.create_tween()
	tw.tween_property(spr, "scale:y", PX * 1.08, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "scale:y", PX, 0.05)
	tw.tween_interval(0.4)
	for i in 3:   # treme antes de quebrar
		tw.tween_property(spr, "position:x", 2.0, 0.025)
		tw.tween_property(spr, "position:x", -2.0, 0.025)
	tw.tween_callback(func(): _desmorona(cena, pe, spr.flip_h))
	tw.tween_property(spr, "scale:y", 0.0, 0.12)
	tw.tween_callback(clip.queue_free)
	_pedras(cena, pe, 10, Color(0.42, 0.35, 0.28))
	Vfx.play("poeira", pe, 1.6)
	Game.shake(4.0, 3)
	for e in _inimigos(p):
		var dx: float = absf(e.global_position.x - pe.x)
		var dy: float = absf(e.global_position.y - pe.y)
		if dx < 48.0 + (120.0 if e.is_in_group("boss") else 0.0) and dy < 260.0:
			e.take_damage(dano, pe.x)
			if e is CharacterBody2D and not e.is_in_group("boss"):
				e.velocity.y = -520.0


const PEDRA := [Color(0.07, 0.05, 0.06), Color(0.2, 0.15, 0.14), Color(0.33, 0.25, 0.21), Color(0.47, 0.37, 0.29), Color(0.72, 0.58, 0.42)]
static var _pilares: Array = []

## desenha 4 variações de pilar (espeto de pedra com sombra, luz na borda, rachaduras e musgo)
static func _textura_pilar() -> ImageTexture:
	if _pilares.is_empty():
		for v in 4:
			var w := 22
			var h := 42 + v * 2
			var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
			var topo := randi_range(7, 13)
			for y in h:
				var t := float(y) / h          # 0 = ponta, 1 = base
				var meia := lerpf(1.0, w * 0.5 - 1.0, pow(t, 0.7))
				var cx := topo + (w * 0.5 - topo) * t + sin(y * 0.6 + v) * 0.8
				for x in w:
					var dx := x - cx
					if absf(dx) > meia:
						continue
					var u := (dx + meia) / (2.0 * meia)   # 0 = esquerda (sombra), 1 = direita (luz)
					var tom := 1 + int(u * 3.2)
					if absf(dx) > meia - 1.0:
						tom = 0                             # contorno escuro
					elif u > 0.8 and t < 0.9:
						tom = 4                             # borda iluminada
					if (x * 7 + y * 13 + v) % 11 == 0 and tom > 1:
						tom -= 1                            # textura granulada
					img.set_pixel(x, y, PEDRA[clampi(tom, 0, 4)])
			# rachaduras
			for k in 3:
				var px := int(w * 0.5) + randi_range(-3, 3)
				var py := randi_range(int(h * 0.3), h - 6)
				for s in randi_range(4, 8):
					if px >= 0 and px < w and py >= 0 and py < h and img.get_pixel(px, py).a > 0.0:
						img.set_pixel(px, py, PEDRA[0])
					px += randi_range(-1, 1)
					py += 1
			# um pouco de terra/musgo na base
			for x in w:
				for y in range(h - 4, h):
					if img.get_pixel(x, y).a > 0.0 and (x + y) % 3 != 0:
						img.set_pixel(x, y, Color(0.22, 0.28, 0.16) if (x + v) % 4 == 0 else Color(0.3, 0.22, 0.15))
			_pilares.append(ImageTexture.create_from_image(img))
	return _pilares[randi() % _pilares.size()]


## pedrinhas quadradas voando (pixel art) com gravidade
static func _pedras(cena: Node, at: Vector2, n: int, cor: Color) -> void:
	for i in n:
		var r := ColorRect.new()
		var s := PX * randi_range(1, 3)
		r.size = Vector2(s, s)
		r.color = cor.darkened(randf_range(0.0, 0.4))
		r.position = at + Vector2(randf_range(-20, 20), -randf_range(0, 20))
		r.z_index = 31
		cena.add_child(r)
		var vel := Vector2(randf_range(-160, 160), randf_range(-420, -200))
		var voo := func(tt: float) -> void:
			if is_instance_valid(r):
				r.position = at + Vector2(vel.x * tt, vel.y * tt + 900.0 * tt * tt)
				r.rotation = tt * 8.0
		var tw := r.create_tween()
		tw.tween_method(voo, 0.0, 0.6, 0.6)
		tw.parallel().tween_property(r, "modulate:a", 0.0, 0.2).set_delay(0.4)
		tw.tween_callback(r.queue_free)


## quando o pilar quebra: lascas maiores e poeira
static func _desmorona(cena: Node, pe: Vector2, _flip: bool) -> void:
	_pedras(cena, pe + Vector2(0, -60), 14, PEDRA[2])
	Vfx.play("poeira", pe + Vector2(0, -10), 1.2)


## rachadura no chão saindo do soco na direção dos pilares
static func _racha_chao(p: Node, de: Vector2, f: float) -> void:
	var cena: Node = p.get_tree().current_scene
	var img := Image.create(120, 7, false, Image.FORMAT_RGBA8)
	var y := 3
	for x in 120:
		y = clampi(y + randi_range(-1, 1), 1, 5)
		img.set_pixel(x, y, PEDRA[0])
		if x % 2 == 0:
			img.set_pixel(x, clampi(y - 1, 0, 6), Color(0.9, 0.6, 0.3, 0.8))   # brilho de magia na fenda
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.offset = Vector2(0, -3.5)
	s.scale = Vector2(PX * f, PX)
	s.global_position = de
	s.z_index = 29
	cena.add_child(s)
	var tw := s.create_tween()
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 1, 7)
	tw.tween_property(s, "region_rect", Rect2(0, 0, 120, 7), 0.3)
	tw.tween_interval(0.5)
	tw.tween_property(s, "modulate:a", 0.0, 0.4)
	tw.tween_callback(s.queue_free)


# ---------------- TELEPORTE ----------------
static func teleporte(p: Node) -> void:
	if not aprendeu("l_teleporte"):
		p._float_text("Aprenda TELEPORTE na árvore (H)", Color(0.7, 0.5, 1.0))
		return
	if not _pronto(p, "teleporte"):
		return
	var f: float = p._facing()
	var dist := 230.0
	# não atravessa parede: anda o máximo que der
	var passo := Vector2(f * 10.0, 0)
	var andou := 0.0
	var t := Transform2D(0.0, p.global_position)
	while andou < dist and not p.test_move(t, passo):
		t.origin += passo
		andou += 10.0
	_fumaca(p, p.global_position)
	p.global_position = t.origin
	p.velocity = Vector2(f * 120.0, 0.0)
	p.invuln = maxf(float(p.invuln), 0.35)
	_fumaca(p, p.global_position)
	Sfx.play("dash", -2.0, 0.0)


static func _fumaca(p: Node, at: Vector2) -> void:
	var cena: Node = p.get_tree().current_scene
	var c := CPUParticles2D.new()
	c.one_shot = true
	c.emitting = true
	c.amount = 26
	c.lifetime = 0.6
	c.explosiveness = 0.95
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	c.emission_rect_extents = Vector2(18, 50)
	c.direction = Vector2(0, -1)
	c.spread = 180.0
	c.initial_velocity_min = 30.0
	c.initial_velocity_max = 110.0
	c.gravity = Vector2(0, -60)
	c.scale_amount_min = 4.0
	c.scale_amount_max = 9.0
	c.color = Color(0.35, 0.2, 0.55, 0.85)
	c.global_position = at + Vector2(0, 40)
	c.z_index = 15
	cena.add_child(c)
	c.get_tree().create_timer(1.0).timeout.connect(c.queue_free)


# ---------------- IMORTALIDADE ----------------
## Chamado quando a vida chega a zero. Devolve true se a lua salvou o herói.
static func imortal(p: Node) -> bool:
	if not aprendeu("l_imortal") or Game.flags.get("_imortal_usado", false):
		return false
	Game.flags["_imortal_usado"] = true   # 1 vez (volta ao descansar no altar)
	p.hp = int(p.max_hp)
	p.invuln = 2.5
	p._update_hud()
	p._float_text("A LUA TE DEVOLVE A VIDA", Color(0.85, 0.92, 1.0))
	Sfx.play("levelup", 0.0, 0.0)
	var luz := CPUParticles2D.new()
	luz.one_shot = true
	luz.emitting = true
	luz.amount = 40
	luz.lifetime = 1.0
	luz.explosiveness = 0.8
	luz.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	luz.emission_rect_extents = Vector2(30, 70)
	luz.direction = Vector2(0, -1)
	luz.spread = 25.0
	luz.initial_velocity_min = 60.0
	luz.initial_velocity_max = 160.0
	luz.gravity = Vector2.ZERO
	luz.scale_amount_min = 3.0
	luz.scale_amount_max = 6.0
	luz.color = Color(0.8, 0.9, 1.0)
	luz.position = Vector2(0, 30)
	p.add_child(luz)
	luz.get_tree().create_timer(1.5).timeout.connect(luz.queue_free)
	return true


# ---------------- LÂMINA ERRANTE ----------------
static func lamina(p: Node) -> bool:
	if not aprendeu("h_espada") or str(p.weapon_id) != "espada" or p.is_wolf or p.is_lady:
		return false
	if not _pronto(p, "lamina"):
		return true   # segurou ↑: não solta o golpe normal sem mana
	var f: float = p._facing()
	var onda := Node2D.new()
	onda.global_position = p.global_position + Vector2(f * 60.0, 40.0)
	onda.z_index = 12
	var arco := Line2D.new()
	for i in 9:
		var a := lerpf(-1.1, 1.1, i / 8.0)
		arco.add_point(Vector2(cos(a) * 34.0 * f, sin(a) * 60.0))
	arco.width = 10.0
	arco.width_curve = Curve.new()
	arco.width_curve.add_point(Vector2(0, 0.1))
	arco.width_curve.add_point(Vector2(0.5, 1.0))
	arco.width_curve.add_point(Vector2(1, 0.1))
	arco.default_color = Color(0.75, 0.9, 1.0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	arco.material = mat
	onda.add_child(arco)
	p.get_tree().current_scene.add_child(onda)
	var dano := Game.melee_damage(int(Weapons.data("espada").get("damage", 3))) + 2
	var ja: Array = []
	var tw := onda.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(onda):
			return
		onda.global_position.x += f * 14.0
		onda.modulate.a = 1.0 - t * 0.8
		for e in _inimigos(p):
			if ja.has(e):
				continue
			var r := 50.0 + (150.0 if e.is_in_group("boss") else 0.0)
			if absf(e.global_position.x - onda.global_position.x) < r \
					and absf(e.global_position.y - onda.global_position.y) < 140.0:
				ja.append(e)
				e.take_damage(dano, onda.global_position.x - f)
				Vfx.play("faisca", _centro(e), 1.3, f < 0.0, 10, 1.5), 0.0, 1.0, 0.55)
	tw.tween_callback(onda.queue_free)
	Sfx.play("swing", 2.0, 0.0)
	return true


# ---------------- FERA ----------------
static func sangue(p: Node) -> void:
	if aprendeu("f_sangue") and int(p.hp) < int(p.max_hp):
		p.hp = int(p.hp) + 1
		p._update_hud()
		p._float_text("+1", Color(0.9, 0.2, 0.25))


static func uivo(p: Node) -> void:
	if not aprendeu("f_uivo"):
		p._float_text("Aprenda UIVO na árvore (H)", Color(0.4, 1.0, 0.45))
		return
	if not _pronto(p, "uivo"):
		return
	p._wolf_howl_sound()
	Game.shake(8.0, 8)
	var anel := Line2D.new()
	for i in 33:
		var a := TAU * i / 32.0
		anel.add_point(Vector2(cos(a), sin(a)) * 20.0)
	anel.width = 6.0
	anel.default_color = Color(0.45, 1.0, 0.5, 0.8)
	anel.global_position = p.global_position + Vector2(0, 40)
	anel.z_index = 14
	p.get_tree().current_scene.add_child(anel)
	var tw := anel.create_tween()
	tw.tween_property(anel, "scale", Vector2(16, 16), 0.5)
	tw.parallel().tween_property(anel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(anel.queue_free)
	for e in _inimigos(p):
		var d: float = e.global_position.distance_to(p.global_position)
		if d < 340.0 + (150.0 if e.is_in_group("boss") else 0.0):
			e.take_damage(1 + Game.talent("f_garras"), p.global_position.x)
			if e is CharacterBody2D and not e.is_in_group("boss"):
				e.velocity = Vector2(signf(e.global_position.x - p.global_position.x) * 420.0, -280.0)
				if e.get("state") != null:
					e.set("state", "idle")
				if e.get("idle_t") != null:
					e.set("idle_t", 2.0)   # atordoado


## Galope Selvagem: correndo de 4 patas, derruba quem encostar.
static func galope(p: Node) -> void:
	if not aprendeu("f_galope"):
		return
	var agora := Time.get_ticks_msec()
	for e in _inimigos(p):
		if e.is_in_group("boss"):
			continue
		if absf(e.global_position.x - p.global_position.x) < 70.0 \
				and absf(e.global_position.y - (p.global_position.y + 70.0)) < 90.0 \
				and agora > int(e.get_meta("_galope", 0)):
			e.set_meta("_galope", agora + 600)
			e.take_damage(2 + Game.talent("f_garras"), p.global_position.x)
			if e is CharacterBody2D:
				e.velocity = Vector2(p._facing() * 380.0, -300.0)
