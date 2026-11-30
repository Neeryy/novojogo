extends Node2D
## Espinheiro (espinhos da floresta). Encostou = perde 1 de vida e volta
## para o último lugar seguro onde estava pisando.
## A origem fica no chão, no meio. "largura" = tamanho do espinheiro em pixels.

@export var largura := 300.0
@export var altura := 34.0

var _area: Area2D
var _cd := 0.0
var _seed := 0


func _ready() -> void:
	add_to_group("espinhos")
	z_index = 2
	_seed = int(global_position.x) * 7 + int(global_position.y)
	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2   # jogador
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura - 16.0, altura - 10.0)
	cs.shape = r
	cs.position = Vector2(0, -altura * 0.5 + 4.0)
	_area.add_child(cs)
	add_child(_area)
	queue_redraw()


func _process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	for b in _area.get_overlapping_bodies():
		if b.is_in_group("player") and not b.get("dead"):
			_cd = 1.0
			_hurt(b)
			return


func _hurt(p: Node2D) -> void:
	if p.has_method("take_damage"):
		p.take_damage(1, global_position.x)
	var scene := get_tree().current_scene
	if scene and scene.has_method("respawn_safe") and not p.get("dead"):
		scene.respawn_safe()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var half := largura * 0.5
	# base de galhos escuros
	draw_rect(Rect2(-half, -8, largura, 10), Color(0.10, 0.07, 0.12))
	# espinhos: três fileiras, do fundo (escuro) pra frente (claro)
	for row in 3:
		var col: Color = [Color(0.08, 0.07, 0.10), Color(0.14, 0.12, 0.15), Color(0.22, 0.19, 0.20)][row]
		var tip: Color = [Color(0.22, 0.20, 0.22), Color(0.42, 0.40, 0.38), Color(0.72, 0.70, 0.64)][row]
		var x := -half + rng.randf_range(0.0, 10.0)
		while x < half - 6.0:
			var w := rng.randf_range(8.0, 16.0)
			var h := altura * rng.randf_range(0.55, 1.0) * (0.75 + 0.12 * row)
			var lean := rng.randf_range(-6.0, 6.0)
			var base_y := 2.0 - row * 2.0
			var top := Vector2(x + w * 0.5 + lean, base_y - h)
			draw_colored_polygon(PackedVector2Array([Vector2(x, base_y), top, Vector2(x + w, base_y)]), col)
			# pontinha clara
			draw_colored_polygon(PackedVector2Array([top + Vector2(-2, 6), top, top + Vector2(2, 6)]), tip)
			x += w * rng.randf_range(0.7, 1.2)
