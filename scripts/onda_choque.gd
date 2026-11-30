extends Node2D
## Onda de gosma que corre pelo chão (o chefe solta quando cai de um pulo).
## Pule por cima dela!

var dir := 1.0
var speed := 420.0
var life := 1.6
var t := 0.0
var _hit := false


func _ready() -> void:
	z_index = 3


func _process(delta: float) -> void:
	t += delta
	global_position.x += dir * speed * delta
	queue_redraw()
	if t > life:
		queue_free()
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and not _hit:
		var feet := p.global_position + Vector2(0, 81)
		if absf(feet.x - global_position.x) < 30.0 and absf(feet.y - global_position.y) < 34.0:
			_hit = true
			if p.has_method("take_damage"):
				p.take_damage(1, global_position.x - dir * 50.0)


func _draw() -> void:
	var a := clampf(1.0 - t / life, 0.0, 1.0)
	var h := 34.0 * (0.6 + 0.4 * sin(t * 30.0) * 0.5 + 0.2)
	for i in 4:
		var x := -dir * i * 10.0
		var hh := h * (1.0 - i * 0.22)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 10, 0), Vector2(x, -hh), Vector2(x + 10, 0)]),
			Color(0.45, 0.85, 0.35, a * (1.0 - i * 0.2)))
	draw_rect(Rect2(-14, -6, 28, 6), Color(0.75, 1.0, 0.6, a))
