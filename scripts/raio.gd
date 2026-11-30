extends Node2D
## RAIO do Devorador: primeiro um aviso brilhando no chão, depois o raio cai do céu.
## Uso: var r = Node2D.new(); r.set_script(load("res://scripts/raio.gd")); r.position = Vector2(x, chao_y)
##      r.set("aviso", 0.7); r.set("dano", 1); parent.add_child(r)

@export var aviso := 0.7
@export var dano := 1
@export var largura := 55.0

var _t := 0.0
var _fase := "aviso"   # aviso, raio, fim
var _pts: PackedVector2Array
var _alpha := 1.0


var _sigilo: Node2D


func _ready() -> void:
	z_index = 6
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Sfx.play("swing", -10.0, 0.3)
	# aviso: círculo mágico verde no chão (Pixellab VFX)
	_sigilo = Vfx.loop("sigilo", global_position + Vector2(0, 6), 0.85)
	if _sigilo:
		_sigilo.modulate.a = 0.0
		create_tween().tween_property(_sigilo, "modulate:a", 0.9, aviso * 0.6)


func _exit_tree() -> void:
	if _sigilo and is_instance_valid(_sigilo):
		_sigilo.queue_free()


func _process(delta: float) -> void:
	_t += delta
	match _fase:
		"aviso":
			if _t >= aviso:
				_strike()
		"raio":
			_alpha -= delta * 3.5
			if int(_t * 30.0) % 3 == 0:
				_make_bolt()
			if _alpha <= 0.0:
				queue_free()
	queue_redraw()


func _make_bolt() -> void:
	_pts = PackedVector2Array()
	var y := -1100.0
	var x := randf_range(-40.0, 40.0)
	while y < 0.0:
		_pts.append(Vector2(x, y))
		y += randf_range(40.0, 90.0)
		x = clampf(x + randf_range(-35.0, 35.0), -60.0, 60.0)
	_pts.append(Vector2(0, 0))


func _strike() -> void:
	_fase = "raio"
	_t = 0.0
	_make_bolt()
	if _sigilo and is_instance_valid(_sigilo):
		_sigilo.queue_free()
		_sigilo = null
	Vfx.play("raio", global_position + Vector2(0, -8), 4.0, randf() < 0.5, 7)
	Vfx.play("onda_chao", global_position + Vector2(0, -4), 2.2)
	Sfx.play("thunder", -2.0, 0.2)
	SonsChefe.tocar(self, "raio", 2.0)
	Game.shake(9.0, 6)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and absf(p.global_position.x - global_position.x) < largura and p.has_method("take_damage"):
		p.take_damage(dano, global_position.x)
	# faíscas
	for i in 8:
		var c := ColorRect.new()
		c.size = Vector2(6, 6)
		c.color = Color(0.7, 1.0, 0.6)
		c.position = global_position + Vector2(randf_range(-10, 10), -6)
		c.z_index = 7
		get_parent().add_child(c)
		var tw := c.create_tween()
		tw.tween_property(c, "position", c.position + Vector2(randf_range(-90, 90), randf_range(-90, -10)), 0.35)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.35)
		tw.tween_callback(c.queue_free)


func _draw() -> void:
	if _fase == "aviso":
		# fiapo de luz descendo do céu (o círculo no chão é o efeito do Pixellab)
		var k := _t / aviso
		draw_rect(Rect2(-2, -1100, 4, 1100), Color(0.5, 1.0, 0.6, 0.05 + 0.10 * k))
	elif _fase == "raio" and _pts.size() > 1:
		# só a parte de cima do raio (a de baixo é a arte do Pixellab): some antes do chão
		var top := PackedVector2Array()
		for pt in _pts:
			if pt.y < -380.0:
				top.append(pt)
		if top.size() > 1:
			draw_polyline(top, Color(0.45, 1.0, 0.3, 0.45 * _alpha), 14.0)
			draw_polyline(top, Color(0.85, 1.0, 0.6, 0.9 * _alpha), 5.0)
