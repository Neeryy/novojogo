extends Node2D
## Arma arremessada: voa girando, acerta o primeiro inimigo, quica e cai no chão.
## Quando para, vira um item que dá pra pegar de novo (tecla E).

var weapon_id := "branch"
var direction := 1.0
var damage := 3
var vel := Vector2.ZERO
var spr: Sprite2D
var hit := false
var landed := false
var t := 0.0
var ground_y := 99999.0


func _ready() -> void:
	z_index = 3
	spr = Sprite2D.new()
	spr.texture = load("res://assets/items/%s.png" % weapon_id)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(2, 2)
	add_child(spr)
	vel = Vector2(720.0 * direction, -180.0)
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 800))
	q.collision_mask = 1
	var r := get_world_2d().direct_space_state.intersect_ray(q)
	if r:
		ground_y = r.position.y - 6.0


func _physics_process(delta: float) -> void:
	t += delta
	if landed:
		return
	vel.y += 900.0 * delta
	global_position += vel * delta
	spr.rotation += 18.0 * delta * direction * (0.35 if hit else 1.0)
	if not hit:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.get("state") == "dead" or not e.has_method("take_damage"):
				continue
			var dx: float = e.global_position.x - global_position.x
			var dy: float = e.global_position.y - global_position.y
			if absf(dx) < 34.0 and dy > -30.0 and dy < 140.0:
				e.take_damage(damage, global_position.x - direction * 20.0)
				Sfx.play("branch_hit", 0.0, 0.1)
				hit = true
				vel = Vector2(-vel.x * 0.25, -260.0)   # ricocheteia pra cima
				break
	# bateu na parede: cai
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(signf(vel.x) * 20.0, 0))
	q.collision_mask = 1
	if get_world_2d().direct_space_state.intersect_ray(q):
		vel.x = -vel.x * 0.2
	if global_position.y >= ground_y and vel.y > 0.0:
		global_position.y = ground_y
		if absf(vel.y) > 200.0:
			vel = Vector2(vel.x * 0.4, -vel.y * 0.3)    # quica
			Sfx.play("land", -10.0, 0.1)
		else:
			_land()
	if t > 6.0:
		_land()


func _land() -> void:
	landed = true
	var p := Node2D.new()
	p.set_script(load("res://scripts/branch_pickup.gd"))
	p.position = get_parent().to_local(Vector2(global_position.x, ground_y + 6.0))
	get_parent().add_child(p)
	queue_free()
