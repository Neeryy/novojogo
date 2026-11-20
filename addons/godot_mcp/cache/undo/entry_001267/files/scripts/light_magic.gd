extends Node2D
## Magias de luz da dama (tudo desenhado por código, em pixel art):
##  "bolt"   = estrela de luz que voa girando, deixa rastro e explode no inimigo
##  "nova"   = círculo mágico no chão + anéis de luz e raios em volta dela
##  "pillar" = círculo mágico no chão do inimigo (aviso) e depois uma coluna de luz cai do céu
## Cada magia também acende uma luz de verdade (PointLight2D), então ilumina o cenário escuro.

var kind := "bolt"
var direction := 1.0
var damage := 2
var t := 0.0
var done := false
var _hit := {}

const GOLD := Color(1.0, 0.86, 0.45)
const WHITE := Color(1.0, 1.0, 0.94)
const PALE := Color(0.75, 0.88, 1.0)

static var _cache := {}


# ================= texturas (geradas uma vez e guardadas) =================
static func _tex(key: String, maker: Callable) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(maker.call())
	return _cache[key]


static func _glow_img(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 5.0) / 5.0))
	return img


static func _ring_img(size: int, thick: float) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	var r := size / 2.0 - thick
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			if absf(d - r) <= thick * 0.5:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	return img


static func _star_img() -> Image:
	# estrela de 4 pontas com miolo branco (17x17)
	var img := Image.create(17, 17, false, Image.FORMAT_RGBA8)
	for i in 17:
		var a := 1.0 - absf(i - 8) / 9.0
		img.set_pixel(i, 8, Color(1, 1, 1, a))
		img.set_pixel(8, i, Color(1, 1, 1, a))
	for i in range(-2, 3):
		for j in range(-2, 3):
			if absf(i) + absf(j) <= 3:
				img.set_pixel(8 + i, 8 + j, Color(1, 1, 1, 1))
	for i in range(-3, 4):
		img.set_pixel(8 + i, 8 + i, Color(1, 1, 1, 0.45))
		img.set_pixel(8 + i, 8 - i, Color(1, 1, 1, 0.45))
	return img


static func _circle_img() -> Image:
	# círculo mágico: dois anéis, tracinhos de runa e um losango no meio (64x64)
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := 31.5
	for y in s:
		for x in s:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			var ang := atan2(v.y, v.x)
			var on := absf(d - 30.0) < 0.8 or absf(d - 25.0) < 0.6 or absf(d - 13.0) < 0.6
			# runas entre os dois anéis de fora
			if d > 26.0 and d < 29.0 and int(floor((ang + PI) / TAU * 24.0)) % 2 == 0 \
					and fmod((ang + PI) / TAU * 24.0, 1.0) < 0.45:
				on = true
			# estrela de 6 pontas (linhas) dentro
			for k in 6:
				var a0 := k * TAU / 6.0
				var p0 := Vector2(cos(a0), sin(a0)) * 25.0
				var p1 := Vector2(cos(a0 + TAU / 3.0), sin(a0 + TAU / 3.0)) * 25.0
				var seg := p1 - p0
				var tt := clampf((v - p0).dot(seg) / seg.length_squared(), 0.0, 1.0)
				if (p0 + seg * tt - v).length() < 0.7:
					on = true
			if absf(v.x) + absf(v.y) < 4.0:
				on = true
			if on:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	return img


static func _dot_img() -> Image:
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.set_pixel(1, 0, Color(1, 1, 1, 0.6)); img.set_pixel(0, 1, Color(1, 1, 1, 0.6))
	img.set_pixel(1, 1, Color.WHITE)
	img.set_pixel(2, 1, Color(1, 1, 1, 0.6)); img.set_pixel(1, 2, Color(1, 1, 1, 0.6))
	return img


func _glow(size := 32) -> Texture2D: return _tex("glow%d" % size, _glow_img.bind(size))
func _ring() -> Texture2D: return _tex("ring", _ring_img.bind(64, 2.0))
func _star() -> Texture2D: return _tex("star", _star_img)
func _circle() -> Texture2D: return _tex("circle", _circle_img)
func _dot() -> Texture2D: return _tex("dot", _dot_img)


func _add(n: CanvasItem) -> CanvasItem:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	n.material = m
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	return n


func _sprite(tex: Texture2D, col: Color, sc: Vector2, pos := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.modulate = col
	s.scale = sc
	s.position = pos
	_add(s)
	return s


func _light(energy: float, scale_k: float, pos := Vector2.ZERO) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _glow(64)
	l.color = GOLD
	l.energy = energy
	l.texture_scale = scale_k
	l.position = pos
	add_child(l)
	return l


func _particles(n: int, life: float, vmin: float, vmax: float, spread: float, dir: Vector2,
		grav: Vector2, one_shot: bool, col_a: Color, col_b: Color, tex: Texture2D = null) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex if tex else _dot()
	p.amount = n
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.9 if one_shot else 0.0
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var g := Gradient.new()
	g.set_color(0, col_a)
	g.add_point(0.6, Color(col_b, 0.8))
	g.set_color(g.get_point_count() - 1, Color(col_b, 0.0))
	p.color_ramp = g
	_add(p)
	p.emitting = true
	return p


func _ready() -> void:
	z_index = 4
	match kind:
		"bolt": _make_bolt()
		"nova": _make_nova()
		"pillar": _make_pillar()


# ================= ESTRELA DE LUZ =================
var core: Sprite2D
var halo: Sprite2D
var light: PointLight2D
var trail_line: Line2D
var trail_pts: Array[Vector2] = []
var motes: Array[Sprite2D] = []

func _make_bolt() -> void:
	halo = _sprite(_glow(32), Color(GOLD, 0.6), Vector2(2.2, 2.2))
	core = _sprite(_star(), WHITE, Vector2(2.4, 2.4))
	for i in 3:   # pontinhos que orbitam a estrela
		motes.append(_sprite(_dot(), Color(PALE if i % 2 else GOLD, 1.0), Vector2(2, 2)))
	light = _light(1.4, 2.2)
	trail_line = Line2D.new()
	trail_line.width = 14.0
	trail_line.top_level = true
	trail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	var g := Gradient.new()
	g.set_color(0, Color(GOLD, 0.0))
	g.set_color(1, Color(WHITE, 0.75))
	trail_line.gradient = g
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0.1))
	wc.add_point(Vector2(1, 1))
	trail_line.width_curve = wc
	_add(trail_line)
	var tp := _particles(40, 0.6, 10.0, 40.0, 180.0, Vector2.UP, Vector2(0, -20), false, WHITE, GOLD)
	tp.local_coords = false
	# brilho na mão no instante do disparo
	_flash(Vector2.ZERO, 1.6, 0.18)


# ================= EXPLOSÃO DE LUZ =================
func _make_nova() -> void:
	var feet := Vector2(0, 84)
	# círculo mágico no chão (achatado = em perspectiva), girando
	var circ := _sprite(_circle(), Color(GOLD, 0.0), Vector2(3.2, 1.0), feet)
	var tw := circ.create_tween()
	tw.tween_property(circ, "modulate:a", 1.0, 0.12)
	tw.tween_interval(0.45)
	tw.tween_property(circ, "modulate:a", 0.0, 0.4)
	circ.set_meta("spin", 1.5)
	# luz forte
	var l := _light(0.0, 4.5, Vector2(0, 30))
	var lt := l.create_tween()
	lt.tween_property(l, "energy", 2.4, 0.08)
	lt.tween_property(l, "energy", 0.0, 0.7)
	# 3 anéis que se expandem um atrás do outro
	for i in 3:
		var r := _sprite(_ring(), Color(WHITE if i == 0 else GOLD, 0.95), Vector2(0.2, 0.2), Vector2(0, 30))
		var rt := r.create_tween()
		rt.tween_interval(i * 0.08)
		rt.tween_property(r, "scale", Vector2(5.5 - i, 4.2 - i * 0.8), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		rt.parallel().tween_property(r, "modulate:a", 0.0, 0.5)
	# raios saindo do centro
	for k in 12:
		var a := k * TAU / 12.0 + randf_range(-0.1, 0.1)
		var ray := Line2D.new()
		ray.width = 4.0 if k % 2 == 0 else 2.0
		ray.default_color = WHITE if k % 3 == 0 else GOLD
		ray.add_point(Vector2.ZERO)
		ray.add_point(Vector2(cos(a), sin(a) * 0.75) * 30.0)
		ray.position = Vector2(0, 30)
		_add(ray)
		var len := randf_range(120.0, 190.0)
		var rt := ray.create_tween()
		rt.tween_method(func(v: float): ray.set_point_position(1, Vector2(cos(a), sin(a) * 0.75) * v), 30.0, len, 0.25)
		rt.parallel().tween_property(ray, "modulate:a", 0.0, 0.35).set_delay(0.12)
	_flash(Vector2(0, 30), 4.0, 0.25)
	_particles(80, 0.9, 80.0, 280.0, 180.0, Vector2.UP, Vector2(0, -40), true, WHITE, GOLD)
	_particles(30, 1.4, 20.0, 60.0, 40.0, Vector2.UP, Vector2(0, -60), true, PALE, WHITE, _star())
	_damage_radius(175.0, 115.0)


# ================= COLUNA DO CÉU =================
func _make_pillar() -> void:
	var feet := Vector2(0, 84)
	# 1) aviso: círculo mágico aparece no chão do inimigo
	var circ := _sprite(_circle(), Color(GOLD, 0.0), Vector2(2.2, 0.7), feet)
	circ.set_meta("spin", 2.5)
	var ct := circ.create_tween()
	ct.tween_property(circ, "modulate:a", 1.0, 0.15)
	ct.parallel().tween_property(circ, "scale", Vector2(2.8, 0.9), 0.3)
	ct.tween_interval(0.45)
	ct.tween_property(circ, "modulate:a", 0.0, 0.5)
	var warn := _light(0.0, 1.8, feet)
	warn.create_tween().tween_property(warn, "energy", 0.8, 0.3)
	# poeirinha de luz subindo do círculo
	var up := _particles(20, 0.6, 30.0, 70.0, 15.0, Vector2.UP, Vector2.ZERO, false, GOLD, WHITE)
	up.position = feet
	up.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	up.emission_rect_extents = Vector2(50, 4)
	# 2) a coluna cai
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(func():
		up.emitting = false
		var outer := _sprite(_glow(32), Color(GOLD, 0.9), Vector2(3.5, 0.1), Vector2(0, -260))
		var inner := _sprite(_glow(32), Color(WHITE, 1.0), Vector2(1.4, 0.1), Vector2(0, -260))
		for s in [outer, inner]:
			var st: Tween = s.create_tween()
			st.tween_property(s, "scale:y", 22.0, 0.08)
			st.tween_interval(0.18)
			st.tween_property(s, "scale:x", 0.1, 0.35).set_ease(Tween.EASE_IN)
			st.parallel().tween_property(s, "modulate:a", 0.0, 0.35)
		var l := _light(3.0, 4.0, Vector2(0, 20))
		l.create_tween().tween_property(l, "energy", 0.0, 0.8)
		warn.queue_free()
		_flash(feet, 5.0, 0.3)
		# anel de impacto no chão
		var r := _sprite(_ring(), WHITE, Vector2(0.4, 0.15), feet)
		var rt := r.create_tween()
		rt.tween_property(r, "scale", Vector2(5.0, 1.6), 0.4).set_ease(Tween.EASE_OUT)
		rt.parallel().tween_property(r, "modulate:a", 0.0, 0.45)
		var sp := _particles(70, 0.9, 120.0, 320.0, 70.0, Vector2.UP, Vector2(0, 500), true, WHITE, GOLD)
		sp.position = feet
		var fall := _particles(40, 0.5, 400.0, 600.0, 5.0, Vector2.DOWN, Vector2.ZERO, true, WHITE, PALE)
		fall.position = Vector2(0, -300)
		fall.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		fall.emission_rect_extents = Vector2(18, 10)
		Sfx.play("thunder", -10.0, 0.0)
		_shake()
		_damage_radius(75.0, 140.0))


# ================= utilidades =================
func _flash(pos: Vector2, size: float, dur: float) -> void:
	var f := _sprite(_glow(32), Color(WHITE, 1.0), Vector2(size, size) * 0.4, pos)
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector2(size, size), dur * 0.4)
	tw.parallel().tween_property(f, "modulate:a", 0.0, dur)
	tw.tween_callback(f.queue_free)


func _shake() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := cam.create_tween()
	for i in 6:
		tw.tween_property(cam, "offset", Vector2(randf_range(-6, 6), randf_range(-5, 5)), 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)


func _damage_radius(rx: float, ry: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(e) or not e.has_method("take_damage") or e.get("state") == "dead":
			continue
		var d: Vector2 = e.global_position - (global_position + Vector2(0, 80))
		if absf(d.x) <= rx and absf(d.y) <= ry:
			_hit[e] = true
			e.take_damage(damage, global_position.x)


func _process(delta: float) -> void:
	t += delta
	for c in get_children():
		if c is Sprite2D and c.has_meta("spin"):
			c.rotation += delta * float(c.get_meta("spin"))
	if kind == "bolt" and not done:
		position.x += direction * 560.0 * delta
		position.y += sin(t * 18.0) * 0.6           # leve ondulação
		core.rotation += delta * 9.0
		var pulse := 1.0 + 0.18 * sin(t * 30.0)
		core.scale = Vector2(2.4, 2.4) * pulse
		halo.scale = Vector2(2.2, 2.2) * (1.0 + 0.12 * sin(t * 22.0))
		light.energy = 1.3 + 0.3 * sin(t * 25.0)
		for i in motes.size():
			var a := t * 12.0 + i * TAU / motes.size()
			motes[i].position = Vector2(cos(a) * 16.0, sin(a) * 10.0)
		trail_pts.push_front(global_position)
		if trail_pts.size() > 9:
			trail_pts.pop_back()
		trail_line.points = PackedVector2Array(trail_pts.duplicate())
		trail_line.points = trail_line.points.duplicate()
		var pts := trail_line.points
		pts.reverse()
		trail_line.points = pts
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.has_method("take_damage") or e.get("state") == "dead":
				continue
			var dx: float = e.global_position.x - global_position.x
			var dy: float = e.global_position.y - global_position.y
			if absf(dx) < 30.0 and dy > -20.0 and dy < 150.0:
				e.take_damage(damage, global_position.x)
				_explode()
				return
		if t > 1.3:
			_explode()
	if t > 3.2:
		queue_free()


func _explode() -> void:
	done = true
	trail_line.visible = false
	for m in motes:
		m.visible = false
	var tw := core.create_tween()
	tw.tween_property(core, "scale", Vector2(7, 7), 0.12)
	tw.parallel().tween_property(core, "modulate:a", 0.0, 0.2)
	tw.parallel().tween_property(halo, "scale", Vector2(5, 5), 0.15)
	tw.parallel().tween_property(halo, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(light, "energy", 0.0, 0.3)
	var r := _sprite(_ring(), WHITE, Vector2(0.2, 0.2))
	var rt := r.create_tween()
	rt.tween_property(r, "scale", Vector2(2.4, 2.4), 0.25).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(r, "modulate:a", 0.0, 0.3)
	_particles(45, 0.55, 90.0, 240.0, 180.0, Vector2.UP, Vector2(0, 150), true, WHITE, GOLD)
	_particles(8, 0.7, 40.0, 90.0, 180.0, Vector2.UP, Vector2.ZERO, true, WHITE, PALE, _star())
	Sfx.play("branch_hit", -8.0, 0.2)
	t = 2.5
