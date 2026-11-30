extends Node2D
## Bolota de gosma cuspida: voa em arco, machuca se acertar o herói
## e estoura quando bate no chão/plataforma.

var vel := Vector2.ZERO
var gravity := 900.0
var size := 1.0
var t := 0.0
var spr: Sprite2D


static func shoot(parent: Node, from: Vector2, to: Vector2, flight_time := 0.9, s := 1.0) -> void:
	var b := Node2D.new()
	b.set_script(load("res://scripts/gosma_bala.gd"))
	b.global_position = from
	b.set("size", s)
	# arco que cai em cima do alvo
	var g := 900.0
	var v := Vector2((to.x - from.x) / flight_time, (to.y - from.y) / flight_time - 0.5 * g * flight_time)
	b.set("vel", v)
	parent.add_child(b)


func _ready() -> void:
	z_index = 4
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	var pat := [
		"..XXX..",
		".XWXXX.",
		"XWXXXXX",
		"XXXXXXD",
		"XXXXXXD",
		".XXXDD.",
		"..DDD..",
	]
	for y in 7:
		for x in 7:
			match pat[y][x]:
				"X": img.set_pixel(x, y, Color(0.45, 0.85, 0.30))
				"W": img.set_pixel(x, y, Color(0.85, 1.0, 0.7))
				"D": img.set_pixel(x, y, Color(0.20, 0.45, 0.15))
	spr = Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(4, 4) * size
	add_child(spr)


func _process(delta: float) -> void:
	t += delta
	vel.y += gravity * delta
	var next := global_position + vel * delta
	spr.rotation += delta * 6.0
	# bateu no chão / plataforma?
	var q := PhysicsRayQueryParameters2D.create(global_position, next + Vector2(0, 8))
	q.collision_mask = 1 | 8
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and vel.y > 0.0:
		global_position = hit.position
		_splat()
		return
	global_position = next
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and p.global_position.distance_to(global_position) < 40.0 * size + 10.0:
		if p.has_method("take_damage"):
			p.take_damage(1, global_position.x)
		_splat()
		return
	if t > 5.0:
		queue_free()


func _splat() -> void:
	Sfx.play("slime_hop", 6.0, 0.2)
	for i in 6:
		var c := ColorRect.new()
		c.size = Vector2(6, 6)
		c.color = Color(0.45, 0.85, 0.30)
		c.position = global_position
		c.z_index = 4
		get_parent().add_child(c)
		var d := Vector2(randf_range(-80, 80), randf_range(-90, -20))
		var tw := c.create_tween()
		tw.tween_property(c, "position", c.position + d, 0.25).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.35)
		tw.tween_callback(c.queue_free)
	queue_free()
