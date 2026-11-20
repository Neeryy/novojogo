extends Node2D
## Raio de energia de fogo: sai fino das mãos, abre em leque e vira um feixe grosso
## até bater em algo. Sem bola girando nas mãos.

var direction := 1.0
var shooter: CollisionObject2D = null
var duration := 1.2          # quanto tempo o raio fica ativo
var max_length := 900.0
var power := 1.0             # 0.55..1.0 conforme o tempo carregando (espessura)

const FLARE_LEN := 110.0      # onde o leque da mão encontra o feixe
const HEAD_CX := 22.0        # centro da ponta dentro da textura

var _len := 0.0
var _t := 0.0
var _thick := 0.0
var _dmg_timer := 0.0
var _body: Sprite2D
var _flare: Sprite2D
var _head: Sprite2D
var _glow: Sprite2D
var _sparks: CPUParticles2D
var _beam_tex: Array[Texture2D] = []
var _flare_tex: Array[Texture2D] = []
var _head_tex: Array[Texture2D] = []
var _frame_t := 0.0
var _frame := 0


func _ready() -> void:
	z_index = 5
	for i in 4:
		_beam_tex.append(load("res://assets/effects/beam_%d.png" % i))
		_flare_tex.append(load("res://assets/effects/burst_%d.png" % i))
		_head_tex.append(load("res://assets/effects/head_%d.png" % i))

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/effects/fire_glow.png")
	_glow.material = add
	_glow.centered = false
	_glow.modulate = Color(1, 1, 1, 0.4)
	add_child(_glow)

	_body = _make_sprite(_beam_tex[0], Vector2(0, -28))
	_body.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_body.region_enabled = true
	_head = _make_sprite(_head_tex[0], Vector2(-HEAD_CX, -36))
	# explosão em forma de domo nas mãos: o raio nasce dela
	_flare = _make_sprite(_flare_tex[0], Vector2(-10, -52))

	_sparks = CPUParticles2D.new()
	_sparks.amount = 60
	_sparks.lifetime = 0.5
	_sparks.local_coords = false
	_sparks.direction = Vector2(-direction, -0.6)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 80.0
	_sparks.initial_velocity_max = 240.0
	_sparks.gravity = Vector2(0, 300)
	_sparks.scale_amount_min = 2.0
	_sparks.scale_amount_max = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.6, 1))
	grad.set_color(1, Color(0.7, 0.1, 0.05, 0))
	_sparks.color_ramp = grad
	add_child(_sparks)


func _make_sprite(tex: Texture2D, off: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.offset = off
	add_child(s)
	return s


func _physics_process(delta: float) -> void:
	_t += delta
	# abre rápido, segura, e fecha no final
	var target_thick := power
	if _t < 0.12:
		target_thick = power * (_t / 0.12)
	elif _t > duration:
		target_thick = power * maxf(0.0, 1.0 - (_t - duration) / 0.25)
		if target_thick <= 0.0:
			queue_free()
			return
	_thick = 1.4 * target_thick * (1.0 + 0.05 * sin(_t * 60.0))  # tremida de energia

	# até onde o raio vai (bate em parede/chão/inimigo)
	var from := global_position
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(direction * max_length, 0))
	q.collision_mask = 1 | 2 | 4   # cenário + bloqueio de magia das plataformas
	if shooter:
		q.exclude = [shooter.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	var target_len := max_length
	if hit:
		target_len = absf(hit.position.x - from.x)
	# inimigos baixos (rato, slime) também param o raio
	var low_hit: Node = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("state") == "dead":
			continue
		var dx: float = (e.global_position.x - from.x) * direction
		var dy: float = e.global_position.y - from.y
		if dx > 0.0 and dx - 20.0 < target_len and dy > -20.0 and dy < 150.0:
			target_len = maxf(0.0, dx - 20.0)
			low_hit = e
	_len = minf(_len + 2600.0 * delta, target_len)

	# dano em quem estiver na ponta
	_dmg_timer -= delta
	if (hit or low_hit) and _dmg_timer <= 0.0 and _len >= target_len - 1.0:
		_dmg_timer = 0.35
		var c: Object = low_hit if low_hit else hit.collider
		if c and c.has_method("take_damage"):
			c.take_damage(Game.fire_damage(), global_position.x)

	# troca os quadros (chamas tremulando)
	_frame_t += delta
	if _frame_t > 0.06:
		_frame_t = 0.0
		_frame = (_frame + 1) % 4
		_body.texture = _beam_tex[_frame]
		_flare.texture = _flare_tex[_frame]
		_head.texture = _head_tex[_frame]

	# leque saindo da mão (encolhe se o raio for curto)
	var fl := minf(_len, FLARE_LEN)
	_flare.scale = Vector2(direction * fl / FLARE_LEN, _thick)
	# feixe grosso depois do leque, rolando pra frente
	var body_len := maxf(0.0, _len - FLARE_LEN + 4.0)
	_body.visible = body_len > 0.0
	_body.position = Vector2(direction * (FLARE_LEN - 4.0), 0)
	_body.region_rect = Rect2(-fmod(_t * 420.0, 64.0), 0, maxf(body_len, 1.0), 56)
	_body.scale = Vector2(direction, _thick)
	# ponta arredondada
	_head.position = Vector2(direction * _len, 0)
	_head.scale = Vector2(direction, _thick)
	_head.visible = _len > FLARE_LEN * 0.5


	_glow.scale = Vector2(direction * _len / 64.0, _thick * 1.8)
	_glow.position = Vector2(0, -32.0 * _thick * 1.8)
	_sparks.position = _head.position
	_sparks.emitting = _thick > 0.2 and not hit.is_empty()
