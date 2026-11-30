extends CharacterBody2D
## CHEFE: O DEVORADOR DA MATA
## Começa DORMINDO. A arena (arena_devorador.gd) chama wake_up() quando o herói chega:
## ele acorda, fala, grita e a luta começa.
##   FASE 1 (100% → 50%): lento e assustador. Garra de longe, raízes que brotam do chão
##                         embaixo de você, corvos.
##   FASE 2 (50% → 0%): "PORRA LOKA" — a arena apaga, ele fica rápido, combo de garras,
##                       onda de raízes, afunda no chão e aparece ATRÁS de você, chuva de raízes.
## Animações (pasta res://assets/boss_devorador/<nome>/*.png, virado pra direita):
##   idle, walk, claw, combo, roar, sleep, slam, hurt, death

signal phase_two
signal defeated
signal said(text: String)

@export var max_hp := 50
const SCALE := 1.5
const ART := "res://assets/boss_devorador/"

var hp := 70
var state := "sleep"          # sleep, waking, idle, walk, claw, combo, slam, roar, sink, hidden, rise, hurt, dead
var phase := 1
var active := false
var invuln := true
var _t := 0.0
var _think_t := 1.5
var _hit_done := false
var _contact_cd := 0.0
var _hurt_count := 0
var gravity := 1500.0
var sprite: AnimatedSprite2D
var _shadow: Sprite2D
var _glow_layer: CanvasLayer
var _eyes: Sprite2D
var _heart: Sprite2D
var _growl: AudioStreamPlayer
var _bar_layer: CanvasLayer
var _bar: Range
var _bar_back: Range
var _placeholder := false


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 1 | 8
	hp = max_hp
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(SCALE, SCALE)
	sprite.sprite_frames = _build_frames()
	sprite.modulate = Color(0.85, 0.85, 1.0)
	add_child(sprite)
	sprite.animation_changed.connect(_align)
	sprite.frame_changed.connect(_on_frame)
	sprite.animation_finished.connect(_on_anim_done)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(70, 300)
	cs.shape = r
	cs.position = Vector2(0, -150)
	add_child(cs)
	_growl = AudioStreamPlayer.new()
	_growl.bus = "SFX"
	add_child(_growl)
	_make_glow()
	_play("sleep")


# ---------------- animações ----------------
func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	var info := {
		"idle": [8.0, true], "walk": [8.0, true], "claw": [12.0, false], "combo": [14.0, false],
		"roar": [8.0, false], "sleep": [3.0, true], "wake": [6.0, false], "slam": [10.0, false],
		"hurt": [12.0, false], "death": [6.0, false],
		"kick": [10.0, false], "throw": [9.0, false], "energy": [6.0, false], "cast": [8.0, false],
	}
	for a in info:
		sf.add_animation(a)
		sf.set_animation_speed(a, info[a][0])
		sf.set_animation_loop(a, info[a][1])
	var found := 0
	for a in ["idle", "walk", "claw", "combo", "roar", "slam", "hurt", "death", "kick", "throw", "energy", "cast"]:
		for tex in _load_dir(ART + a):
			sf.add_frame(a, tex)
			found += 1
	# dormir = últimos quadros de "sleep" indo e voltando; acordar = "sleep" ao contrário
	var sl := _load_dir(ART + "sleep")
	if sl.size() > 0:
		var last := sl.slice(maxi(0, sl.size() - 3))
		for tex in last:
			sf.add_frame("sleep", tex)
		for i in range(last.size() - 2, 0, -1):
			sf.add_frame("sleep", last[i])
		var rev := sl.duplicate()
		rev.reverse()
		for tex in rev:
			sf.add_frame("wake", tex)
	if found == 0:
		_placeholder = true
		var tex := _placeholder_tex()
		for a in info:
			sf.add_frame(a, tex)
	else:
		# golpes novos sem arte ainda: usa um parecido
		var parecido := {"kick": "claw", "throw": "slam", "energy": "roar", "cast": "roar"}
		for a in parecido:
			var src: String = parecido[a]
			if sf.get_frame_count(a) == 0 and sf.get_frame_count(src) > 0:
				for i in sf.get_frame_count(src):
					sf.add_frame(a, sf.get_frame_texture(src, i))
		# se faltar alguma animação, usa o parado no lugar
		for a in info:
			if sf.get_frame_count(a) == 0 and sf.get_frame_count("idle") > 0:
				for i in sf.get_frame_count("idle"):
					sf.add_frame(a, sf.get_frame_texture("idle", i))
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	return sf


func _load_dir(path: String) -> Array:
	var out := []
	var d := DirAccess.open(path)
	if d == null:
		return out
	var names: Array[String] = []
	for f in d.get_files():
		var n := f.trim_suffix(".import")
		if n.ends_with(".png") and not names.has(n):
			names.append(n)
	names.sort()
	for n in names:
		var tex = load(path + "/" + n)
		if tex:
			out.append(tex)
	return out


## Silhueta provisória (enquanto a arte não chega).
func _placeholder_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var body := absf(x - 32) < 6 + y * 0.08 and y > 14
			var antler := y < 14 and (absf(x - 32 - (14 - y)) < 2 or absf(x - 32 + (14 - y)) < 2)
			var head := Vector2(x - 34, y - 16).length() < 6
			if body or antler or head:
				img.set_pixel(x, y, Color(0.08, 0.07, 0.07))
	img.set_pixel(36, 15, Color(0.4, 1.0, 0.4))
	img.set_pixel(32, 28, Color(1.0, 0.2, 0.2))
	return ImageTexture.create_from_image(img)


func _play(a: String) -> void:
	if sprite.sprite_frames.has_animation(a):
		sprite.play(a)
		_align()


## Pés no chão: alinha a base do quadro com a origem (os quadros podem ter tamanhos diferentes).
func _align() -> void:
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	if tex == null:
		return
	var h := tex.get_height()
	var pad := 6.0 if not _placeholder else 0.0
	if _placeholder:
		sprite.scale = Vector2(5.5, 5.5)
	sprite.offset = Vector2(0, -h * 0.5 + pad)


# ---------------- brilho dos olhos e do coração (aparece no escuro) ----------------
func _make_glow() -> void:
	_glow_layer = CanvasLayer.new()
	_glow_layer.follow_viewport_enabled = true
	_glow_layer.layer = 3
	add_child(_glow_layer)
	_eyes = _glow_sprite(Color(0.45, 1.0, 0.45), 2.2)
	_heart = _glow_sprite(Color(1.0, 0.15, 0.15), 3.2)
	_eyes.visible = false
	_heart.visible = false


func _glow_sprite(c: Color, s: float) -> Sprite2D:
	var g := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			g.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 4.0) / 4.0))
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(g)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sp.material = m
	sp.modulate = c
	sp.scale = Vector2(s, s)
	_glow_layer.add_child(sp)
	return sp


func show_glow(on: bool) -> void:
	_eyes.visible = on
	_heart.visible = on


func _update_glow() -> void:
	var f := -1.0 if sprite.flip_h else 1.0
	var vis := visible and state not in ["hidden", "dead"] and modulate.a > 0.3
	_eyes.global_position = global_position + Vector2(f * 16.0, -270.0) * (SCALE / 1.5)
	_heart.global_position = global_position + Vector2(f * 24.0, -210.0) * (SCALE / 1.5)
	var beat := 0.75 + 0.25 * sin(Time.get_ticks_msec() * (0.012 if phase == 2 else 0.007))
	_heart.modulate.a = beat if vis else 0.0
	_eyes.modulate.a = (0.9 if vis else 0.0)


# ---------------- som ----------------
func growl(name_: String, pitch := 0.5, db := 4.0) -> void:
	var s: AudioStream = Sfx._stream(name_)
	if s == null:
		return
	_growl.stream = s
	_growl.pitch_scale = pitch
	_growl.volume_db = db
	_growl.play()


# ---------------- roteiro (chamado pela arena) ----------------
func wake_up() -> void:
	state = "waking"
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		_face(p.global_position.x - global_position.x)
	_play("wake")
	growl("goblin_hurt", 0.35, 2.0)


func start_fight() -> void:
	active = true
	invuln = false
	state = "idle"
	_think_t = 1.0
	_make_bar()


func roar() -> void:
	state = "roar"
	_play("roar")
	growl("thunder", 0.55, 8.0)
	get_tree().create_timer(0.15).timeout.connect(func(): growl("goblin_die", 0.4, 6.0))
	Game.shake(16.0, 16)
	Vfx.play("onda_chao", global_position + Vector2(0, -6), 5.0, false, -1, 0.8)


# ---------------- luta ----------------
func _physics_process(delta: float) -> void:
	if not is_on_floor() and state not in ["hidden"]:
		velocity.y += gravity * delta
	_contact_cd -= delta
	_update_glow()
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or not active or state == "dead":
		velocity.x = 0.0
		move_and_slide()
		return
	var dx := p.global_position.x - global_position.x
	var fast := phase == 2
	match state:
		"idle":
			velocity.x = move_toward(velocity.x, 0.0, 2000.0 * delta)
			_face(dx)
			_think_t -= delta
			if _think_t <= 0.0:
				_decide(p, dx)
		"walk":
			_face(dx)
			velocity.x = signf(dx) * (190.0 if fast else 75.0)
			_t -= delta
			if _t <= 0.0 or absf(dx) < 200.0:
				velocity.x = 0.0
				if absf(dx) < 240.0:
					_attack_claw(fast)
				else:
					_to_idle(0.3)
		"claw", "combo", "slam", "roar", "hurt", "kick", "throw", "cast":
			velocity.x = move_toward(velocity.x, 0.0, 3000.0 * delta)
		"energy":
			velocity.x = 0.0
			if _ball and is_instance_valid(_ball) and _ball.estado == "carga":
				_ball.global_position = _hand_pos()
		"sink":
			velocity.x = 0.0
			modulate.a = maxf(0.0, modulate.a - delta * 2.5)
			if modulate.a <= 0.0:
				state = "hidden"
				_t = 0.9
				collision_layer = 0
		"hidden":
			# viaja por baixo da terra até atrás do herói (rastro de terra)
			velocity = Vector2.ZERO
			_t -= delta
			var side := signf(p.global_position.x - _sink_x)
			if side == 0.0:
				side = 1.0
			var behind := p.global_position.x + side * 150.0   # sai do outro lado: ATRÁS do herói
			global_position.x = move_toward(global_position.x, behind, 900.0 * delta)
			if int(_t * 20.0) % 2 == 0:
				_dirt_puff(global_position)
			if _t <= 0.0:
				_rise(p)
		"rise":
			modulate.a = minf(1.0, modulate.a + delta * 5.0)
	move_and_slide()
	# encostar nele machuca
	# (só na fase 2: na fase 1 passar por baixo dele não machuca, dá pra rolar/atravessar)
	if phase == 2 and _contact_cd <= 0.0 and state not in ["hidden", "sink", "dead"]:
		var feet := p.global_position + Vector2(0, 81)
		if absf(feet.x - global_position.x) < 40.0 and feet.y > global_position.y - 300.0 and feet.y < global_position.y + 30.0:
			_contact_cd = 1.0
			if p.has_method("take_damage"):
				p.take_damage(1, global_position.x)


func _face(dx: float) -> void:
	if absf(dx) > 8.0:
		sprite.flip_h = dx < 0.0


func _to_idle(wait := 1.0) -> void:
	state = "idle"
	# fase 1 respira mais entre os golpes: é a janela pra o herói bater
	_think_t = wait * (0.6 if phase == 2 else 1.6)
	_play("idle")


## Escolhe o próximo golpe.
## Perto: porradas, BICUDA, pancada no chão.  Longe: raízes, raios, árvores, arremesso, BOLA DE ENERGIA.
func _decide(p: Node2D, dx: float) -> void:
	var dist := absf(dx)
	var r := randf()
	var agora := Time.get_ticks_msec() * 0.001
	if _ball_t < 0.0:
		_ball_t = agora - 4.0   # primeira bola só ~10 s depois da luta começar
	var pode_bola := agora - _ball_t > (14.0 if phase == 1 else 8.0)
	if phase == 1:
		if dist < 250.0:
			if r < 0.5:
				_attack_claw(false)
			elif r < 0.8:
				_attack_kick()
			else:
				_attack_slam_melee(p, 0)
		elif pode_bola and r < 0.15:
			_attack_energy(p)
		elif r < 0.40:
			state = "walk"
			_t = 1.6
			_play("walk")
		elif r < 0.58:
			_attack_slam_melee(p, 3)          # raízes saindo do chão
		elif r < 0.78:
			_attack_throw(p)                  # arranca árvore e joga
		else:
			_attack_lightning(p, 2)           # raios (fase 1: só 2, com aviso mais longo)
	else:
		if dist < 250.0:
			if r < 0.4:
				_attack_claw(true)
			elif r < 0.75:
				_attack_kick()
			else:
				_attack_wave(p)
		elif pode_bola and r < 0.22:
			_attack_energy(p)
		elif r < 0.34:
			state = "walk"
			_t = 0.9
			_play("walk")
		elif r < 0.46:
			_attack_sink()
		elif r < 0.60:
			_attack_throw(p)
		elif r < 0.74:
			_attack_tree_rain(p)              # árvores caindo do céu
		elif r < 0.88:
			_attack_lightning(p, 6)           # tempestade de raios
		else:
			_attack_rain(p)                   # chuva de raízes


## Teste: força um golpe específico (raios, arvores, arremesso, bola, bicuda, pancada, garra).
func debug_attack(nome: String) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	match nome:
		"raios": _attack_lightning(p, 6 if phase == 2 else 3)
		"arvores": _attack_tree_rain(p)
		"arremesso": _attack_throw(p)
		"bola": _attack_energy(p)
		"bicuda": _attack_kick()
		"pancada": _attack_slam_melee(p, 3)
		"garra": _attack_claw(phase == 2)
		"um_raio":
			var r := Node2D.new()
			r.set_script(load("res://scripts/raio.gd"))
			r.global_position = Vector2(p.global_position.x, global_position.y)
			get_parent().add_child(r)


func _dmg(base: int) -> int:
	return base + (1 if phase == 2 else 0)


## Onde fica a bola de energia: na frente do peito, entre as garras.
func _hand_pos() -> Vector2:
	var f := -1.0 if sprite.flip_h else 1.0
	return global_position + Vector2(f * 125.0, -205.0)


# ---------- BICUDA ----------
func _attack_kick() -> void:
	_hit_done = false
	state = "kick"
	_play("kick")
	growl("goblin_attack", 0.4, 5.0)


func _kick_hit() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	Sfx.play("swing", 4.0, 0.0)
	SonsChefe.tocar(self, "bicuda", 2.0)
	var fk := -1.0 if sprite.flip_h else 1.0
	Vfx.play("corte_boss", global_position + Vector2(fk * 160.0, -60.0), 3.0, fk < 0.0, -1, 1.5)
	if p == null:
		return
	var f := -1.0 if sprite.flip_h else 1.0
	var dx := p.global_position.x - global_position.x
	var dy := absf(p.global_position.y + 81.0 - global_position.y)
	if signf(dx) == f and absf(dx) < 260.0 and dy < 140.0 and p.has_method("take_damage"):
		p.take_damage(_dmg(1), global_position.x)
		Vfx.play("impacto", p.global_position, 2.4, f < 0.0)
		# a bicuda ARREMESSA o herói longe
		if "velocity" in p:
			p.set("velocity", Vector2(f * (560.0 if phase == 1 else 760.0), -380.0))
		Game.hitstop(0.08, 0.05)
		Game.shake(12.0, 8)


# ---------- PANCADA NO CHÃO (+ raízes) ----------
var _slam_roots := 0

func _attack_slam_melee(p: Node2D, raizes: int) -> void:
	_slam_roots = raizes
	_slam_target = p
	state = "slam"
	_play("slam")
	growl("goblin_attack", 0.35, 4.0)

var _slam_target: Node2D

func _slam_hit() -> void:
	Game.shake(12.0, 8)
	growl("explode", 0.5, 0.0)
	SonsChefe.tocar(self, "pancada", 4.0)
	var fs := -1.0 if sprite.flip_h else 1.0
	Vfx.play("onda_chao", global_position + Vector2(fs * 90.0, -6.0), 3.4)
	Vfx.play("impacto_chao", global_position + Vector2(fs * 110.0, 0.0), 1.1, false, -1, 1.8)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and absf(p.global_position.x - global_position.x) < 230.0 and absf(p.global_position.y + 81.0 - global_position.y) < 60.0:
		if p.has_method("take_damage"):
			p.take_damage(_dmg(1), global_position.x)
	for i in _slam_roots:
		get_tree().create_timer(0.15 + i * 0.45).timeout.connect(func():
			if state != "dead" and is_instance_valid(p):
				_spike(p.global_position.x)
				SonsChefe.tocar(self, "raiz", 0.0))
	_slam_roots = 0


# ---------- ARRANCA ÁRVORE E JOGA ----------
func _attack_throw(_p: Node2D) -> void:
	state = "throw"
	_play("throw")
	growl("goblin_attack", 0.3, 6.0)
	Sfx.play("branch_hit", 2.0, 0.1)
	SonsChefe.tocar(self, "raiz", 0.0, 0.8)   # arrancando a árvore do chão
	_dirt_puff(global_position + Vector2((-1.0 if sprite.flip_h else 1.0) * 60.0, 0))


func _throw_release() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var f := -1.0 if sprite.flip_h else 1.0
	var a := Node2D.new()
	a.set_script(load("res://scripts/arvore_boss.gd"))
	a.set("modo", "lancada")
	a.set("dano", _dmg(1))
	a.set("chao_y", global_position.y)
	a.global_position = global_position + Vector2(f * 150.0, -310.0)
	# arco que cai em cima do herói
	var tempo := 0.85
	var dx := p.global_position.x - a.global_position.x
	var dy := (p.global_position.y) - a.global_position.y
	a.set("vel", Vector2(dx / tempo, (dy - 0.5 * 1500.0 * tempo * tempo) / tempo))
	get_parent().add_child(a)
	Sfx.play("swing", 6.0, 0.0)


# ---------- ÁRVORES CAINDO DO CÉU ----------
func _attack_tree_rain(p: Node2D) -> void:
	state = "roar"
	_play("roar")
	growl("thunder", 0.5, 4.0)
	Game.shake(8.0, 10)
	for i in 5:
		get_tree().create_timer(0.3 + i * 0.32).timeout.connect(func():
			if state == "dead" or not is_instance_valid(p):
				return
			var a := Node2D.new()
			a.set_script(load("res://scripts/arvore_boss.gd"))
			a.set("modo", "cai")
			a.set("dano", _dmg(1))
			a.set("chao_y", global_position.y)
			var x := p.global_position.x + (0.0 if i == 0 else randf_range(-380.0, 380.0))
			a.global_position = Vector2(x, global_position.y)
			get_parent().add_child(a))


# ---------- RAIOS ----------
func _attack_lightning(p: Node2D, n: int) -> void:
	state = "cast"
	_play("cast")
	growl("thunder", 0.45, 2.0)
	_cast_n = n
	_cast_target = p

var _cast_n := 0
var _cast_target: Node2D

func _cast_release() -> void:
	var p := _cast_target
	for i in _cast_n:
		get_tree().create_timer(i * (0.28 if phase == 2 else 0.4)).timeout.connect(func():
			if state == "dead" or not is_instance_valid(p):
				return
			var r := Node2D.new()
			r.set_script(load("res://scripts/raio.gd"))
			r.set("dano", _dmg(1))
			r.set("aviso", 0.6 if phase == 2 else 0.95)
			var x := p.global_position.x + (0.0 if i % 2 == 0 else randf_range(-260.0, 260.0))
			r.global_position = Vector2(x, global_position.y)
			get_parent().add_child(r))
	_cast_n = 0


# ---------- ESPECIAL: BOLA DE ENERGIA GIGANTE ----------
var _ball = null
var _ball_t := -100.0

func _attack_energy(_p: Node2D) -> void:
	state = "energy"
	_ball_t = Time.get_ticks_msec() * 0.001
	_play("energy")
	growl("goblin_hurt", 0.25, 6.0)
	SonsChefe.tocar(self, "carga", -2.0)
	Vfx.play("sigilo", global_position + Vector2(0, 4), 1.6, false, -1, 0.9)
	_ball = Node2D.new()
	_ball.set_script(load("res://scripts/bola_energia.gd"))
	_ball.set("dano", 1 if phase == 1 else 2)
	_ball.set("raio_max", 75.0 if phase == 1 else 95.0)
	get_parent().add_child(_ball)
	_ball.global_position = _hand_pos()
	var n := sprite.sprite_frames.get_frame_count("energy")
	var secs := n / sprite.sprite_frames.get_animation_speed("energy") * 0.7
	_ball.carregar(secs)
	Game.shake(3.0, int(secs * 10.0))


func _energy_release() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if _ball and is_instance_valid(_ball) and p:
		_ball.lancar(p.global_position, global_position.y, 480.0 if phase == 1 else 600.0)
	_ball = null
	growl("goblin_die", 0.35, 6.0)
	SonsChefe.tocar(self, "disparo", 2.0)


func _attack_claw(fast: bool) -> void:
	_hit_done = false
	if fast and randf() < 0.7:
		state = "combo"
		_play("combo")
	else:
		state = "claw"
		_play("claw")
	growl("goblin_attack", 0.45 if not fast else 0.6, 4.0)


## Chamado a cada quadro: no meio do golpe, a garra acerta (alcance grande).
func _on_frame() -> void:
	if state in ["claw", "combo"]:
		var n := sprite.sprite_frames.get_frame_count(sprite.animation)
		var hits := [int(n * 0.5)] if state == "claw" else [int(n * 0.3), int(n * 0.75)]
		if sprite.frame in hits:
			_claw_hit()
	var nf := sprite.sprite_frames.get_frame_count(sprite.animation)
	match state:
		"slam":
			if sprite.frame == int(nf * 0.6):
				_slam_hit()
		"kick":
			if sprite.frame == int(nf * 0.5):
				_kick_hit()
		"throw":
			if sprite.frame == int(nf * 0.9):
				_throw_release()
		"cast":
			if sprite.frame == int(nf * 0.55):
				_cast_release()
		"energy":
			if sprite.frame == int(nf * 0.8):
				_energy_release()


func _claw_hit() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	Sfx.play("swing", 2.0, 0.1)
	var fc := -1.0 if sprite.flip_h else 1.0
	Vfx.play("corte_boss", global_position + Vector2(fc * 170.0, -120.0), 3.2, fc < 0.0, -1, 1.3)
	if p == null:
		return
	var f := -1.0 if sprite.flip_h else 1.0
	var dx := p.global_position.x - global_position.x
	var dy := absf(p.global_position.y + 81.0 - global_position.y)
	if signf(dx) == f and absf(dx) < (230.0 if phase == 1 else 260.0) and dy < 160.0 and p.has_method("take_damage"):
		p.take_damage(1 if phase == 1 else 2, global_position.x)
		Game.shake(6.0, 4)


func _attack_roots(p: Node2D, n: int) -> void:
	state = "slam"
	_play("slam")
	for i in n:
		get_tree().create_timer(0.45 + i * 0.5).timeout.connect(func():
			if state == "dead" or not is_instance_valid(p):
				return
			_spike(p.global_position.x))


func _attack_wave(p: Node2D) -> void:
	state = "slam"
	_play("slam")
	var dir := signf(p.global_position.x - global_position.x)
	for i in 9:
		get_tree().create_timer(0.4 + i * 0.09).timeout.connect(func():
			if state != "dead":
				_spike(global_position.x + dir * (110.0 + i * 95.0), 0.25))


func _attack_rain(p: Node2D) -> void:
	state = "slam"
	_play("slam")
	for i in 6:
		get_tree().create_timer(0.35 + i * 0.18).timeout.connect(func():
			if state != "dead" and is_instance_valid(p):
				_spike(p.global_position.x + randf_range(-320.0, 320.0), 0.55))


func _spike(x: float, warn := 0.7) -> void:
	var s := Node2D.new()
	s.set_script(load("res://scripts/raiz_espinho.gd"))
	s.set("aviso", warn)
	s.global_position = Vector2(x, global_position.y)
	get_parent().add_child(s)


func _attack_crows(n: int) -> void:
	state = "roar"
	_play("roar")
	growl("rat_attack", 0.5, 2.0)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var cam := get_viewport().get_camera_2d()
	var half := 700.0
	for i in n:
		get_tree().create_timer(0.3 + i * 0.35).timeout.connect(func():
			if state == "dead" or p == null:
				return
			var side := 1.0 if i % 2 == 0 else -1.0
			var c := Node2D.new()
			c.set_script(load("res://scripts/corvo.gd"))
			var cx := cam.get_screen_center_position().x if cam else p.global_position.x
			c.global_position = Vector2(cx + side * half, p.global_position.y - randf_range(60.0, 220.0))
			c.set("dir", -side)
			c.set("alvo_y", p.global_position.y - 20.0)
			c.set("speed", 340.0 if phase == 2 else 280.0)
			get_parent().add_child(c))


var _sink_x := 0.0

func _attack_sink() -> void:
	state = "sink"
	_sink_x = global_position.x
	invuln = true
	growl("goblin_hurt", 0.3, 4.0)
	_dirt_puff(global_position)


func _rise(p: Node2D) -> void:
	state = "rise"
	collision_layer = 4
	invuln = false
	_face(p.global_position.x - global_position.x)
	Game.shake(8.0, 6)
	growl("goblin_attack", 0.5, 6.0)
	for i in 6:
		_dirt_puff(global_position + Vector2(randf_range(-40, 40), 0))
	get_tree().create_timer(0.25).timeout.connect(func():
		if state == "rise":
			_attack_claw(true))


func _dirt_puff(pos: Vector2) -> void:
	Vfx.play("poeira", pos + Vector2(randf_range(-20, 20), -26.0), randf_range(1.2, 1.8), randf() < 0.5)
	for i in 1:
		var c := ColorRect.new()
		c.size = Vector2(8, 8)
		c.color = [Color(0.22, 0.16, 0.12), Color(0.14, 0.10, 0.09)][i]
		c.position = pos + Vector2(randf_range(-30, 30), -6)
		c.z_index = 3
		get_parent().add_child(c)
		var tw := c.create_tween()
		tw.tween_property(c, "position:y", c.position.y - randf_range(20, 60), 0.25).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.45)
		tw.tween_callback(c.queue_free)


func _on_anim_done() -> void:
	match sprite.animation:
		&"wake":
			_play("idle")
		&"claw", &"combo", &"slam", &"hurt", &"kick", &"throw", &"cast", &"energy":
			if state != "dead":
				if _ball and is_instance_valid(_ball):
					_energy_release()
				_to_idle(0.9)
		&"roar":
			if state == "roar":
				_to_idle(0.6)


# ---------------- dano ----------------
func take_damage(amount: int, _from_x: float = INF) -> void:
	if state == "dead" or invuln or not active:
		return
	hp -= amount
	var tw := create_tween()
	sprite.modulate = Color(3, 2.2, 2.2)
	tw.tween_property(sprite, "modulate", Color(0.85, 0.85, 1.0), 0.15)
	Sfx.play("hit", 0.0, 0.1)
	if _bar:
		_bar.value = hp
		var tb := create_tween()
		tb.tween_interval(0.3)
		tb.tween_property(_bar_back, "value", float(hp), 0.4)
	_hurt_count += 1
	if hp <= 0:
		_die()
		return
	if phase == 1 and hp <= max_hp * 0.5:
		_go_phase_two()
		return
	# de vez em quando ele sente o golpe (não trava a luta)
	# fase 1: a cada 5 golpes ele cambaleia até no meio do ataque (recompensa quem chega junto)
	var pode_cambalear := ["idle", "walk"] if phase == 2 else ["idle", "walk", "claw", "kick"]
	if _hurt_count % (5 if phase == 1 else 7) == 0 and state in pode_cambalear:
		state = "hurt"
		_play("hurt")
		growl("goblin_hurt", 0.4, 2.0)


func _go_phase_two() -> void:
	phase = 2
	invuln = true
	velocity = Vector2.ZERO
	if _ball and is_instance_valid(_ball):
		_energy_release()
	roar()
	phase_two.emit()
	get_tree().create_timer(2.2).timeout.connect(func():
		if state == "dead":
			return
		invuln = false
		_to_idle(0.3))


func _die() -> void:
	state = "dead"
	active = false
	if _ball and is_instance_valid(_ball):
		_ball.queue_free()
		_ball = null
	invuln = true
	remove_from_group("enemies")
	collision_layer = 0
	_play("death")
	growl("goblin_die", 0.3, 10.0)
	Vfx.play("explosao", global_position + Vector2(0, -200), 4.5, false, -1, 0.7)
	Vfx.play("onda_chao", global_position + Vector2(0, -6), 5.0)
	for i in 4:
		get_tree().create_timer(0.3 + i * 0.25).timeout.connect(func():
			Vfx.play("impacto_chao", global_position + Vector2(randf_range(-120, 120), 0), 1.0, randf() < 0.5))
	Game.hitstop(0.5, 0.08)
	Game.shake(20.0, 20)
	if _bar_layer:
		_bar_layer.queue_free()
		_bar_layer = null
	defeated.emit()


# ---------------- barra de vida ----------------
## Barra do chefe: a mesma placa de ferro do HUD do herói, mas enferrujada/vermelha,
## com espinhos de raiz nas pontas e um olho verde no meio (a cara do Devorador).
func _make_bar_moldura() -> void:
	if ResourceLoader.exists("res://assets/ui/barra_chefe_ponta.png") and ResourceLoader.exists("res://assets/ui/barra_chefe_meio.png"):
		_make_bar_madeira()
		return
	var root := Control.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = -360
	root.offset_top = -118
	_bar_layer.add_child(root)
	const PS := 0.55
	var plate := NinePatchRect.new()
	plate.texture = load("res://assets/ui/gen_panel2.png")
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for m in ["patch_margin_left", "patch_margin_top", "patch_margin_right", "patch_margin_bottom"]:
		plate.set(m, 68)
	plate.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	plate.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	plate.size = Vector2(720, 96) / PS
	plate.scale = Vector2(PS, PS)
	plate.self_modulate = Color(1.0, 0.62, 0.55)   # ferro enferrujado de sangue
	root.add_child(plate)
	# espinhos de raiz saindo das pontas
	for lado in [-1, 1]:
		var esp := Sprite2D.new()
		esp.texture = _espinhos_tex()
		esp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		esp.scale = Vector2(3, 3)
		esp.flip_h = lado > 0
		esp.position = Vector2(-10.0 if lado < 0 else 730.0, 50)
		root.add_child(esp)
	# nome em cima, entalhado
	var nome := Game.make_label("O DEVORADOR DA MATA", 22, Color(0.95, 0.45, 0.35))
	nome.position = Vector2(0, -6)
	nome.size = Vector2(720, 30)
	root.add_child(nome)
	# barras (mesmas texturas do herói): atrás = dano recente (claro), frente = vida (vermelho escuro)
	for i in 2:
		var b := TextureProgressBar.new()
		b.texture_under = load("res://assets/ui/gen_bar_bg.png") if i == 0 else null
		b.texture_progress = load("res://assets/ui/gen_bar_hp.png")
		b.nine_patch_stretch = true
		b.position = Vector2(70, 40)
		b.size = Vector2(580, 16)
		b.max_value = max_hp
		b.value = hp
		b.tint_progress = Color(1.0, 0.85, 0.7) if i == 0 else Color(0.85, 0.15, 0.12)
		root.add_child(b)
		if i == 0:
			_bar_back = b
		else:
			_bar = b
	# olho verde no meio, piscando
	var olho := Sprite2D.new()
	olho.texture = _olho_tex()
	olho.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	olho.scale = Vector2(3, 3)
	olho.position = Vector2(360, 48)
	root.add_child(olho)
	var tw := olho.create_tween().set_loops()
	tw.tween_property(olho, "modulate", Color(1.6, 1.6, 1.6), 0.8)
	tw.tween_property(olho, "modulate", Color(1, 1, 1), 0.8)


## Barra do chefe em MADEIRA com raízes verdes de espinho (arte do Pixellab):
## ponta esquerda + pedaço do meio repetido + ponta direita (espelhada).
func _make_bar_madeira() -> void:
	const W := 760.0
	var root := Control.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = -W * 0.5
	root.offset_top = -126
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_layer.add_child(root)
	# (a arte veio com um tufo de espinhos em cima: recorta só a madeira)
	var ponta := _recorte_tex("res://assets/ui/barra_chefe_ponta.png", Rect2i(6, 51, 83, 71))
	var meio := _recorte_tex("res://assets/ui/barra_chefe_meio.png", Rect2i(2, 61, 100, 52))
	var kc := 100.0 / ponta.get_height()          # pontas com ~100 px de altura
	var km := 58.0 / meio.get_height()            # madeira do meio com ~58 px
	var cap_w := ponta.get_width() * kc
	var cy := 62.0                                 # linha do meio da barra
	# madeira do meio, repetida
	var mid := TextureRect.new()
	mid.texture = meio
	mid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid.stretch_mode = TextureRect.STRETCH_TILE
	mid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var mid_w := W - cap_w * 1.2
	mid.size = Vector2(mid_w / km, meio.get_height())
	mid.scale = Vector2(km, km)
	mid.position = Vector2(cap_w * 0.6, cy - 29.0)
	root.add_child(mid)
	# barras de vida por cima da madeira
	for i in 2:
		var b := TextureProgressBar.new()
		b.texture_under = load("res://assets/ui/gen_bar_bg.png") if i == 0 else null
		b.texture_progress = load("res://assets/ui/gen_bar_hp.png")
		b.nine_patch_stretch = true
		b.position = Vector2(cap_w * 0.8, cy - 9.0)
		b.size = Vector2(W - cap_w * 1.6, 18)
		b.max_value = max_hp
		b.value = hp
		b.tint_progress = Color(1.0, 0.85, 0.7) if i == 0 else Color(0.85, 0.15, 0.12)
		root.add_child(b)
		if i == 0:
			_bar_back = b
		else:
			_bar = b
	# pontas (direita = esquerda espelhada) por cima de tudo
	for lado in [0, 1]:
		var s := TextureRect.new()
		s.texture = ponta
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.size = Vector2(ponta.get_width(), ponta.get_height())
		s.scale = Vector2(kc, kc)
		s.flip_h = lado == 1
		s.position = Vector2(0.0 if lado == 0 else W - cap_w, cy - ponta.get_height() * kc * 0.5)
		root.add_child(s)
	var nome := Game.make_label("O DEVORADOR DA MATA", 22, Color(0.75, 1.0, 0.55))
	nome.position = Vector2(0, -8)
	nome.size = Vector2(W, 30)
	root.add_child(nome)


static func _recorte_tex(caminho: String, area := Rect2i()) -> ImageTexture:
	var img := (load(caminho) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	if area.size == Vector2i.ZERO:
		area = img.get_used_rect()
	return ImageTexture.create_from_image(img.get_region(area))


func _espinhos_tex() -> ImageTexture:
	var img := Image.create(16, 20, false, Image.FORMAT_RGBA8)
	var cor := [Color(0.16, 0.10, 0.08), Color(0.30, 0.19, 0.13), Color(0.18, 0.40, 0.20)]
	for y in 20:
		var w := int(12 - absf(y - 10) * 1.1)
		for x in maxi(0, w):
			var c: Color = cor[1] if (x + y) % 4 else cor[0]
			if x == 0:
				c = cor[0]
			img.set_pixel(15 - x, y, c)
	for p in [Vector2i(2, 4), Vector2i(1, 15), Vector2i(4, 10)]:
		img.set_pixel(p.x, p.y, cor[2])
		img.set_pixel(p.x + 1, p.y, cor[2])
	return ImageTexture.create_from_image(img)


func _olho_tex() -> ImageTexture:
	var img := Image.create(14, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 14:
			var d := Vector2((x - 6.5) / 7.0, (y - 3.5) / 4.0).length()
			if d < 1.0:
				var c := Color(0.12, 0.08, 0.06)
				if d < 0.8:
					c = Color(0.45, 0.95, 0.35)
				if d < 0.35:
					c = Color(0.05, 0.1, 0.03)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_bar() -> void:
	_bar_layer = CanvasLayer.new()
	_bar_layer.layer = 20
	add_child(_bar_layer)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -330
	box.offset_right = 330
	box.offset_top = -100
	box.offset_bottom = -30
	_bar_layer.add_child(box)
	box.visible = false
	_make_bar_moldura()
	return
	box.add_child(Game.make_label("O DEVORADOR DA MATA", 26, Color(0.9, 0.35, 0.3)))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(660, 18)
	box.add_child(holder)
	for i in 2:
		var b := ProgressBar.new()
		b.show_percentage = false
		b.max_value = max_hp
		b.value = hp
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.03, 0.04, 0.9) if i == 0 else Color(0, 0, 0, 0)
		bg.border_color = Color(0.45, 0.2, 0.18)
		bg.set_border_width_all(2 if i == 0 else 0)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(1.0, 0.9, 0.8) if i == 0 else Color(0.7, 0.08, 0.1)
		b.add_theme_stylebox_override("background", bg)
		b.add_theme_stylebox_override("fill", fg)
		holder.add_child(b)
		if i == 0:
			_bar_back = b
		else:
			_bar = b
