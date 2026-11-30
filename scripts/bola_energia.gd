extends Node2D
## GOLPE ESPECIAL: BOLA DE ENERGIA GIGANTE.
## O chefe cria a bola nas mãos (carregar), ela CRESCE, e depois ele joga (lancar).
## Persegue um pouquinho o herói. Explode no chão, na parede, ou se acertar.

@export var dano := 2
@export var raio_max := 70.0
var vel := Vector2.ZERO
var estado := "carga"     # carga, voando, explodindo
var _r := 6.0
var _t := 0.0
var _life := 0.0
var _boom := 0.0
var _chao_y := 280.0
var _orbit: Array = []


var _spr: Node2D   # a bola em si: arte do Pixellab VFX (Energy orb, verde)


func _exit_tree() -> void:
	if _spr and is_instance_valid(_spr):
		_spr.queue_free()


func _ready() -> void:
	z_index = 8
	_spr = Vfx.loop("bola", global_position, 0.5)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	for i in 10:
		_orbit.append([randf() * TAU, randf_range(0.8, 1.6), randf_range(2.0, 5.0)])


## Cresce até o tamanho máximo em "secs" segundos.
func carregar(secs: float) -> void:
	estado = "carga"
	var tw := create_tween()
	tw.tween_property(self, "_r", raio_max, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func lancar(alvo: Vector2, chao_y: float, rapidez := 520.0) -> void:
	estado = "voando"
	_chao_y = chao_y
	vel = (alvo - global_position).normalized() * rapidez
	Sfx.play("explode", -4.0, 0.0)
	Game.shake(6.0, 5)


func _process(delta: float) -> void:
	_t += delta
	if _spr and is_instance_valid(_spr):
		_spr.global_position = global_position
		var k := _r * 2.0 / 30.0   # a bola da arte tem ~30 px de diâmetro
		_spr.scale = Vector2(k, k)
		_spr.visible = estado != "explodindo"
	var p := get_tree().get_first_node_in_group("player") as Node2D
	match estado:
		"voando":
			_life += delta
			# persegue de leve no primeiro segundo
			if p and _life < 1.1:
				var want := (p.global_position - global_position).normalized() * vel.length()
				vel = vel.lerp(want, delta * 1.3)
			global_position += vel * delta
			if p and p.global_position.distance_to(global_position) < _r + 30.0:
				if p.has_method("take_damage"):
					p.take_damage(dano, global_position.x)
				_explode()
			elif global_position.y + _r * 0.5 > _chao_y or _life > 4.0:
				_explode()
			else:
				var cam := get_viewport().get_camera_2d()
				if cam:
					var c := cam.get_screen_center_position()
					if absf(global_position.x - c.x) > 1400.0:
						queue_free()
		"explodindo":
			_boom += delta
			if _boom > 0.5:
				queue_free()
	queue_redraw()


func _explode() -> void:
	if estado == "explodindo":
		return
	estado = "explodindo"
	_boom = 0.0
	Vfx.play("explosao", global_position, _r / 18.0)
	Vfx.play("onda_chao", Vector2(global_position.x, minf(global_position.y + _r * 0.5, _chao_y)), _r / 25.0)
	Game.shake(14.0, 10)
	Game.hitstop(0.06, 0.1)
	Sfx.play("explode", 6.0, 0.1)
	Sfx.play("thunder", -4.0, 0.2)
	# quem estiver perto da explosão também toma
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and p.global_position.distance_to(global_position) < _r * 1.6 and p.has_method("take_damage"):
		p.take_damage(1, global_position.x)


func _draw() -> void:
	if estado == "explodindo":
		return
	# só um brilho suave em volta (a bola é a arte do Pixellab)
	var r := _r * (1.0 + 0.06 * sin(_t * 25.0))
	draw_circle(Vector2.ZERO, r * 1.5, Color(0.25, 0.9, 0.3, 0.10))
	draw_circle(Vector2.ZERO, r * 1.15, Color(0.35, 1.0, 0.4, 0.12))
