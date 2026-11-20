extends Area2D
## Bola de fogo do jogador: voa pra frente com rastro de faíscas e explode ao bater.

var direction := 1.0
var speed := 520.0
var life := 1.6
var shooter: Node = null

var _anim: AnimatedSprite2D
var _glow: Sprite2D
var _trail: CPUParticles2D
var _line: Line2D
const TRAIL_POINTS := 10
var _dead := false


func _ready() -> void:
	# animação da bola
	var sf := SpriteFrames.new()
	sf.add_animation(&"fly")
	sf.set_animation_speed(&"fly", 14.0)
	sf.set_animation_loop(&"fly", true)
	for i in 6:
		sf.add_frame(&"fly", load("res://assets/effects/fireball_%d.png" % i))
	sf.add_animation(&"boom")
	sf.set_animation_speed(&"boom", 16.0)
	sf.set_animation_loop(&"boom", false)
	for i in 7:
		sf.add_frame(&"boom", load("res://assets/effects/explode_%d.png" % i))
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")

	# brilho laranja (soma luz no cenário)
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/effects/fire_glow.png")
	_glow.scale = Vector2(2.2, 2.2)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.modulate = Color(1, 1, 1, 0.55)
	add_child(_glow)

	# rastro: faixa de fogo suave que afina e some atrás da bola
	_line = Line2D.new()
	_line.top_level = true
	_line.width = 22.0
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0.0))
	wc.add_point(Vector2(0.6, 0.55))
	wc.add_point(Vector2(1, 1.0))
	_line.width_curve = wc
	var lg := Gradient.new()
	lg.set_color(0, Color(0.55, 0.08, 0.03, 0.0))
	lg.add_point(0.45, Color(0.95, 0.35, 0.08, 0.55))
	lg.add_point(0.8, Color(1.0, 0.7, 0.2, 0.85))
	lg.set_color(lg.get_point_count() - 1, Color(1.0, 0.95, 0.7, 0.95))
	_line.gradient = lg
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var lm := CanvasItemMaterial.new()
	lm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_line.material = lm
	_line.z_index = -1
	add_child(_line)

	# poucas brasas pequenas que sobem e somem
	_trail = CPUParticles2D.new()
	_trail.amount = 14
	_trail.lifetime = 0.5
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 5.0
	_trail.direction = Vector2(-direction, -0.6)
	_trail.spread = 20.0
	_trail.initial_velocity_min = 15.0
	_trail.initial_velocity_max = 40.0
	_trail.gravity = Vector2(0, -60)
	_trail.scale_amount_min = 1.5
	_trail.scale_amount_max = 2.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.5, 1))
	grad.set_color(1, Color(0.8, 0.2, 0.05, 0))
	_trail.color_ramp = grad
	add_child(_trail)

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = sf
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.flip_h = direction < 0.0
	_anim.offset = Vector2(-16 * direction, 0)  # cabeça da bola no centro
	add_child(_anim)
	_anim.play(&"fly")
	_anim.animation_finished.connect(queue_free)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)
	collision_mask = 1 | 2 | 4   # cenário + bloqueio de magia das plataformas
	body_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	# rastro segue a bola (e encolhe depois da explosão)
	if not _dead:
		_line.add_point(global_position + Vector2(-6.0 * direction, 0) * scale)
		if _line.get_point_count() > TRAIL_POINTS:
			_line.remove_point(0)
	elif _line.get_point_count() > 0:
		_line.remove_point(0)
	if _dead:
		return
	position.x += direction * speed * delta
	# acerta inimigos baixos (rato, slime): olha uma faixa vertical abaixo da bola
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("state") == "dead":
			continue
		var dx: float = e.global_position.x - global_position.x
		var dy: float = e.global_position.y - global_position.y   # pés do inimigo
		if absf(dx) < 26.0 and dy > -20.0 and dy < 150.0:
			e.take_damage(Game.fire_damage(), global_position.x)
			_explode()
			return
	_glow.modulate.a = 0.5 + 0.1 * sin(Time.get_ticks_msec() * 0.03)
	life -= delta
	if life <= 0.0:
		_explode()


func _on_hit(body: Node) -> void:
	if body == shooter or _dead:
		return
	if body.has_method("take_damage"):
		body.take_damage(Game.fire_damage(), global_position.x)
	_explode()


func _explode() -> void:
	Sfx.play("explode")
	_dead = true
	_trail.emitting = false
	set_deferred("monitoring", false)
	_anim.offset = Vector2.ZERO
	_anim.play(&"boom")
	var tw := create_tween()
	tw.tween_property(_glow, "scale", Vector2(3.5, 3.5), 0.15)
	tw.tween_property(_glow, "modulate:a", 0.0, 0.3)
