extends Node
## Autoload "Sfx": toca efeitos sonoros, música de fundo, som da chuva
## e cria efeitos visuais pequenos (poeira, folhas, "pisar no ar").

const DIR := "res://assets/audio/sfx/"
var _cache := {}
var music: AudioStreamPlayer
var rain: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []

# volume de cada som (dB). 0 = normal, negativo = mais baixo
const VOL := {
	"step_grass": -13.0, "step_wood": -12.0, "jump": -10.0, "air_step": -6.0, "land": -12.0,
	"dash": -5.0, "slide": -6.0, "swing": -7.0, "hit": -4.0, "player_hurt": -10.0,
	"hurt_man": -5.0, "hurt_woman": -5.0, "die_man": -3.0, "die_woman": -3.0,
	"fireball": -6.0, "beam": -3.0, "explode": -6.0,
	"rat_hurt": -6.0, "rat_attack": -8.0, "rat_die": -5.0,
	"goblin_hurt": -6.0, "goblin_attack": -7.0, "goblin_die": -5.0,
	"slime_hurt": -5.0, "slime_attack": -7.0, "slime_die": -5.0,
	"slime_hop": -18.0, "thunder": -4.0, "coin": -6.0, "xp": -8.0, "levelup": -2.0,
	"pickup": -2.0, "branch_hit": -4.0, "ui_click": -6.0, "ui_hover": -14.0, "ui_back": -6.0,
}
var charge: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = AudioStreamPlayer.new()
	var m: AudioStreamMP3 = load("res://assets/audio/music_forest.mp3")
	m.loop = true
	music.stream = m
	music.volume_db = -14.0
	add_child(music)
	music.play()
	rain = AudioStreamPlayer.new()
	var r: AudioStreamOggVorbis = load("res://assets/audio/rain_loop.ogg")
	r.loop = true
	rain.stream = r
	rain.volume_db = -16.0
	add_child(rain)
	charge = AudioStreamPlayer.new()
	var c: AudioStreamOggVorbis = load(DIR + "charge_loop.ogg")
	c.loop = true
	c.loop_offset = 0.4
	charge.stream = c
	charge.volume_db = -8.0
	add_child(charge)
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func _process(_d: float) -> void:
	# chuva só toca na fase (onde existe a chuva) e se estiver ligada nas configurações
	var want := bool(Game.settings.get("rain", true)) and get_tree().get_nodes_in_group("rain").size() > 0
	if want and not rain.playing:
		rain.play()
	elif not want and rain.playing:
		rain.stop()


func _stream(n: String) -> AudioStream:
	if not _cache.has(n):
		var list: Array = []
		if ResourceLoader.exists(DIR + n + ".ogg"):
			var s = load(DIR + n + ".ogg")
			if s:
				list.append(s)
		var i := 0
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [n, i]):
			list.append(load(DIR + "%s_%d.ogg" % [n, i]))
			i += 1
		_cache[n] = list
	var l: Array = _cache[n]
	return null if l.is_empty() else l.pick_random()


func play(n: String, extra_db := 0.0, pitch_var := 0.08) -> void:
	var s := _stream(n)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = float(VOL.get(n, -6.0)) + extra_db
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return


## som de carregar a magia: começa grave e vai ficando agudo enquanto segura
func charge_start() -> void:
	charge.pitch_scale = 0.8
	charge.play()


func charge_level(k: float) -> void:
	charge.pitch_scale = lerpf(0.8, 1.35, k)


func charge_stop() -> void:
	charge.stop()


# ---------------- efeitos visuais ----------------
func _dot_tex() -> Texture2D:
	if not _cache.has("_dot"):
		var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_cache["_dot"] = ImageTexture.create_from_image(img)
	return _cache["_dot"]


const LEAF := [
	"..##...",
	".####..",
	"######.",
	".#####L",
	"..###..",
]

func _leaf_tex(v: int) -> Texture2D:
	# folhinha em pixel art (formato de folha com cabinho), 3 tons de verde
	var key := "_leaf%d" % v
	if not _cache.has(key):
		# folhas secas: marrom, ocre e laranja queimado
		var cols := [Color(0.62, 0.42, 0.22), Color(0.78, 0.55, 0.25), Color(0.55, 0.33, 0.18)]
		var base: Color = cols[v]
		var img := Image.create(7, 5, false, Image.FORMAT_RGBA8)
		for y in 5:
			for x in 7:
				var ch: String = LEAF[y][x]
				if ch == "#":
					img.set_pixel(x, y, base.lightened(0.25) if y < 2 else base)
				elif ch == "L":
					img.set_pixel(x, y, base.darkened(0.4))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## folhas de verdade: caem rodando e balançando
func leaves(parent: Node, pos: Vector2, dir_x: float, amount: int) -> void:
	for v in 3:
		var p := CPUParticles2D.new()
		p.texture = _leaf_tex(v)
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = maxi(1, int(amount / 3.0) + (1 if v < amount % 3 else 0))
		p.lifetime = 1.4
		p.direction = Vector2(-0.6 * dir_x, -1.0).normalized()
		p.spread = 35.0
		p.initial_velocity_min = 90.0
		p.initial_velocity_max = 170.0
		p.gravity = Vector2(0, 180)
		p.damping_min = 40.0
		p.damping_max = 70.0
		p.angular_velocity_min = -360.0
		p.angular_velocity_max = 360.0
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.scale_amount_min = 1.6
		p.scale_amount_max = 2.4
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(10, 2)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.7, Color(1, 1, 1, 1))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		p.color_ramp = g

		p.global_position = pos
		p.z_index = 2
		parent.add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)


func _burst(parent: Node, pos: Vector2, tex: Texture2D, amount: int, color: Color, vel: Vector2,
		spread: float, grav: float, life: float, dir_x: float) -> void:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = life
	p.direction = Vector2(vel.x * dir_x, vel.y).normalized() if vel != Vector2.ZERO else Vector2.UP
	p.spread = spread
	p.initial_velocity_min = vel.length() * 0.5
	p.initial_velocity_max = vel.length()
	p.gravity = Vector2(0, grav)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color, 0.0))
	p.color_ramp = g
	p.global_position = pos
	p.z_index = 2
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## poeira + folhinhas nos pés (correndo / dash / pouso)
func dust(parent: Node, pos: Vector2, dir_x: float, strong := false) -> void:
	# grama molhada: respingos de água + folhas
	_burst(parent, pos, _dot_tex(), 8 if strong else 4, Color(0.6, 0.75, 1.0, 0.8),
			Vector2(-60, -90), 45.0, 400.0, 0.4, dir_x)
	splash(parent, pos, dir_x, strong)   # só água (sem folhas secas)


## passo na grama molhada: gotas de água que espirram para trás e um anel na poça
func splash(parent: Node, pos: Vector2, dir_x: float, strong := false) -> void:
	_burst(parent, pos + Vector2(0, -2), _dot_tex(), 9 if strong else 6, Color(0.65, 0.8, 1.0, 0.9),
			Vector2(-70, -120), 40.0, 520.0, 0.38, dir_x)
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 17:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a) * 7.0, sin(a) * 2.0))
	ring.points = pts
	ring.width = 1.5
	ring.default_color = Color(0.7, 0.85, 1.0, 0.7)
	ring.global_position = pos + Vector2(0, 2)
	ring.z_index = 1
	parent.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2(2.6, 2.6), 0.35)
	tw.tween_property(ring, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(ring.queue_free)


## segundo pulo: "pisar no ar" (anel de vento + faíscas azuis)
func air_step(parent: Node, pos: Vector2) -> void:
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 7.0))
	ring.points = pts
	ring.width = 3.0
	ring.default_color = Color(0.75, 0.88, 1.0, 0.9)
	ring.global_position = pos
	ring.z_index = 2
	parent.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2(2.2, 2.2), 0.3)
	tw.tween_property(ring, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(ring.queue_free)
	_burst(parent, pos, _dot_tex(), 10, Color(0.7, 0.85, 1.0, 0.9), Vector2(0, 90), 70.0, 0.0, 0.35, 1.0)
