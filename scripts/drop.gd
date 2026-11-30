extends Node2D
## Moeda ou orbe de XP que sai dos inimigos: pula, cai no chão e é puxado para o jogador.

## coin = moeda, xp = orbe de XP, hp = poção de vida, mp = poção de mana, heart = +1 vida máxima
@export_enum("coin", "xp", "hp", "mp", "heart") var kind: String = "coin"
const ITEM_TEX := {"hp": "res://assets/items/item_hp_potion.png",
	"mp": "res://assets/items/item_mp_potion.png", "heart": "res://assets/items/item_heart.png"}
@export var value: int = 1

var vel := Vector2.ZERO
var ground_y := 280.0
var on_ground := false
var t := 0.0
var magnet := false
var spr: Node2D


func _ready() -> void:
	vel = Vector2(randf_range(-110, 110), randf_range(-320, -220))
	if kind == "coin":
		var a := AnimatedSprite2D.new()
		var sf := SpriteFrames.new()
		sf.set_animation_speed(&"default", 9.0)
		for i in 6:
			sf.add_frame(&"default", load("res://assets/items/coin2_%d.png" % i))
		a.sprite_frames = sf
		a.play()
		spr = a
	elif ITEM_TEX.has(kind):
		var it := Sprite2D.new()
		it.texture = load(ITEM_TEX[kind])
		spr = it
	else:
		var s := Sprite2D.new()
		s.texture = load("res://assets/items/xp_orb2.png")
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = mat
		spr = s
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(2, 2) if kind == "xp" else Vector2(1.3, 1.3) if ITEM_TEX.has(kind) else Vector2(1, 1)
	add_child(spr)
	z_index = 3
	# acha o chão logo abaixo
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -40), global_position + Vector2(0, 600))
	q.collision_mask = 1 | 8   # chão e plataformas
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit:
		ground_y = hit.position.y - 10.0


func _physics_process(delta: float) -> void:
	t += delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and t > 0.45:
		var target := p.global_position + Vector2(0, 20)
		var d := global_position.distance_to(target)
		if d < 150.0:
			magnet = true
		if magnet:
			global_position = global_position.move_toward(target, (380.0 + t * 300.0) * delta)
			if d < 22.0:
				_collect()
			return
	if not on_ground:
		vel.y += 900.0 * delta
		global_position += vel * delta
		if global_position.y >= ground_y:
			global_position.y = ground_y
			if absf(vel.y) > 120.0:
				vel = Vector2(vel.x * 0.5, -vel.y * 0.35)   # quiquezinho
			else:
				on_ground = true
	else:
		spr.position.y = -2.0 * absf(sin(t * 3.0))       # flutua de leve
	if kind == "xp":
		# RGB: troca de cor sem parar e pisca
		var c := Color.from_hsv(fmod(t * 0.9 + get_instance_id() % 7 * 0.13, 1.0), 0.85, 1.0)
		c.a = 0.55 + 0.45 * absf(sin(t * 9.0))
		spr.modulate = c
		spr.scale = Vector2.ONE * (2.0 + 0.25 * sin(t * 9.0))
	if t > 25.0:
		queue_free()


func _collect() -> void:
	if kind == "coin":
		Game.add_coins(value)
		Sfx.play("coin", -6.0, 0.1)
	elif ITEM_TEX.has(kind):
		var p := get_tree().get_first_node_in_group("player")
		if p and p.has_method("use_item"):
			p.use_item(kind)
		Sfx.play("pickup", -2.0, 0.05)
	else:
		Game.add_xp(value)
		Sfx.play("xp", -8.0, 0.15)
	queue_free()


static func spawn_item(parent: Node, pos: Vector2, item: String) -> void:
	var d := Node2D.new()
	d.set_script(load("res://scripts/drop.gd"))
	d.kind = item
	d.position = pos
	parent.add_child.call_deferred(d)


static func spawn(parent: Node, pos: Vector2, coins: int, xp: int) -> void:
	var script := load("res://scripts/drop.gd")
	for i in coins:
		var d := Node2D.new()
		d.set_script(script)
		d.kind = "coin"
		d.position = pos
		parent.add_child.call_deferred(d)
	for i in xp:
		var d := Node2D.new()
		d.set_script(script)
		d.kind = "xp"
		d.value = 2
		d.position = pos
		parent.add_child.call_deferred(d)
