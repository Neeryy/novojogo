extends Node2D
## Magias de luz da dama:
##  "bolt"   = esfera de luz que voa pra frente e explode no primeiro inimigo
##  "nova"   = explosão de luz em volta dela (acerta todos por perto)
##  "pillar" = coluna de luz que cai do céu em cima do inimigo mais próximo à frente

var kind := "bolt"
var direction := 1.0
var damage := 2
var t := 0.0
var done := false
var _hit := {}

const GOLD := Color(1.0, 0.92, 0.6)
const WHITE := Color(1.0, 1.0, 0.95)


static func _dot() -> Texture2D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


static func _glow(size: int) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = floor(a * a * 5.0) / 5.0      # degraus = cara de pixel art
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _add_mat(n: CanvasItem) -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	n.material = m
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	z_index = 4
	match kind:
		"bolt": _make_bolt()
		"nova": _make_nova()
		"pillar": _make_pillar()


# ---------------- esfera de luz ----------------
var core: Sprite2D

func _make_bolt() -> void:
	core = Sprite2D.new()
	core.texture = _glow(24)
	core.scale = Vector2(2.2, 2.2)
	core.modulate = WHITE
	_add_mat(core)
	add_child(core)
	var halo := Sprite2D.new()
	halo.texture = _glow(32)
	halo.scale = Vector2(3.5, 3.5)
	halo.modulate = Color(GOLD, 0.55)
	_add_mat(halo)
	core.add_child(halo)
	halo.scale = Vector2(1.6, 1.6)
	var trail := CPUParticles2D.new()
	trail.texture = _dot()
	trail.amount = 30
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.direction = Vector2(-direction, 0)
	trail.spread = 25.0
	trail.initial_velocity_min = 20.0
	trail.initial_velocity_max = 60.0
	trail.gravity = Vector2.ZERO
	trail.scale_amount_min = 1.0
	trail.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(WHITE, 1.0))
	g.set_color(1, Color(GOLD, 0.0))
	trail.color_ramp = g
	_add_mat(trail)
	add_child(trail)


# ---------------- explosão em volta ----------------
func _make_nova() -> void:
	var ring := Sprite2D.new()
	ring.texture = _glow(64)
	ring.modulate = Color(GOLD, 0.9)
	ring.scale = Vector2(0.3, 0.3)
	_add_mat(ring)
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(5.0, 3.2), 0.35).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.45)
	_burst(70, 260.0, 0.6)
	_damage_radius(170.0, 110.0)


# ---------------- coluna do céu ----------------
func _make_pillar() -> void:
	var col := Sprite2D.new()
	col.texture = _glow(32)
	col.modulate = Color(WHITE, 0.0)
	col.scale = Vector2(1.6, 18.0)
	col.position = Vector2(0, -250)
	_add_mat(col)
	add_child(col)
	var tw := col.create_tween()
	tw.tween_property(col, "modulate:a", 0.35, 0.25)            # aviso fraquinho
	tw.tween_property(col, "modulate:a", 1.0, 0.06)              # cai!
	tw.parallel().tween_property(col, "scale:x", 3.2, 0.06)
	tw.tween_callback(func():
		Sfx.play("thunder", -10.0, 0.0)
		_burst(50, 220.0, 0.5)
		_damage_radius(70.0, 140.0))
	tw.tween_property(col, "scale:x", 0.2, 0.35)
	tw.parallel().tween_property(col, "modulate:a", 0.0, 0.35)


func _burst(n: int, vel: float, life: float) -> void:
	var p := CPUParticles2D.new()
	p.texture = _dot()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = life
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	p.gravity = Vector2(0, 120)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var g := Gradient.new()
	g.set_color(0, WHITE)
	g.set_color(1, Color(GOLD, 0.0))
	p.color_ramp = g
	_add_mat(p)
	add_child(p)
	p.emitting = true


func _damage_radius(rx: float, ry: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(e) or not e.has_method("take_damage"):
			continue
		var d: Vector2 = e.global_position - (global_position + Vector2(0, 80))
		if absf(d.x) <= rx and absf(d.y) <= ry:
			_hit[e] = true
			e.take_damage(damage, global_position.x)


func _process(delta: float) -> void:
	t += delta
	if kind == "bolt" and not done:
		position.x += direction * 520.0 * delta
		core.rotation += delta * 6.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.has_method("take_damage") or e.get("state") == "dead":
				continue
			var dx: float = e.global_position.x - global_position.x
			var dy: float = e.global_position.y - global_position.y
			if absf(dx) < 30.0 and dy > -20.0 and dy < 150.0:
				e.take_damage(damage, global_position.x)
				_explode()
				return
		if t > 1.4:
			_explode()
	if t > 3.0:
		queue_free()


func _explode() -> void:
	done = true
	if core:
		var tw := core.create_tween()
		tw.tween_property(core, "scale", Vector2(5, 5), 0.15)
		tw.parallel().tween_property(core, "modulate:a", 0.0, 0.2)
	_burst(35, 180.0, 0.45)
	t = 2.4
