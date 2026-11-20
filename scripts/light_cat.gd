extends Node2D
## Gatinho de luz (personagem feito no Pixellab) que a dama cria quando fica parada.
## Ele nasce num brilho na frente dela, e brinca: fica parado balançando o rabo,
## anda de um lado pro outro, dá botes e (se existir a animação) rola no chão.
## Some em faíscas assim que ela volta a se mexer.

const SCALE := 1.6
const FEET_Y := 22.0          # nos quadros (64x64) as patas ficam 22 px abaixo do centro
const RANGE := 70.0           # até onde ele passeia em volta dela

var owner_player: Node2D
var spr: AnimatedSprite2D
var light: PointLight2D
var halo: Sprite2D
var t := 0.0
var leaving := false
var state := "idle"
var state_t := 0.0
var target_x := 0.0
var face := 1.0
var hidden_in_her := false


func _ready() -> void:
	z_index = 3
	spr = AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	for a in [["idle", 7.0, true], ["walk", 10.0, true], ["pounce", 12.0, false], ["roll", 10.0, false]]:
		var i := 0
		while ResourceLoader.exists("res://assets/cat/cat_%s_%d.png" % [a[0], i]):
			if i == 0:
				sf.add_animation(a[0])
				sf.set_animation_speed(a[0], a[1])
				sf.set_animation_loop(a[0], a[2])
			sf.add_frame(a[0], load("res://assets/cat/cat_%s_%d.png" % [a[0], i]))
			i += 1
	spr.sprite_frames = sf
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(SCALE, SCALE)
	spr.position = Vector2(0, -FEET_Y * SCALE)
	spr.animation_finished.connect(_on_anim_done)
	# brilho em volta dele + luz de verdade
	halo = Sprite2D.new()
	halo.texture = _glow_tex()
	halo.modulate = Color(1.0, 0.85, 0.45, 0.35)
	halo.scale = Vector2(2.6, 2.0)
	halo.position = Vector2(0, -26)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = m
	add_child(halo)
	add_child(spr)
	light = PointLight2D.new()
	light.texture = _glow_tex()
	light.color = Color(1.0, 0.88, 0.55)
	light.energy = 0.0
	light.texture_scale = 4.0
	light.position = Vector2(0, -26)
	add_child(light)
	# nasce: brilho que cresce, faíscas e o gato aparece do nada
	spr.modulate = Color(3, 3, 3, 0)
	spr.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(light, "energy", 1.4, 0.25)
	tw.parallel().tween_property(spr, "scale", Vector2(SCALE, SCALE), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "modulate", Color(1.4, 1.4, 1.3, 1), 0.35)
	tw.tween_property(spr, "modulate", Color(1.15, 1.15, 1.1, 1), 0.4)
	tw.parallel().tween_property(light, "energy", 0.7, 0.4)
	_sparkle(24)
	_set_state("idle")


static func _glow_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 5.0) / 5.0))
	return ImageTexture.create_from_image(img)


func _set_state(s: String) -> void:
	if not spr.sprite_frames.has_animation(s):
		s = "idle"
	state = s
	state_t = 0.0
	if s == "walk":
		var base: float = owner_player.position.x if owner_player else position.x
		target_x = base + randf_range(-RANGE, RANGE)
		if absf(target_x - position.x) < 25.0:
			target_x = position.x + (40.0 if randf() < 0.5 else -40.0)
		face = signf(target_x - position.x)
	elif s == "pounce" or s == "roll":
		# vira pro lado dela antes do bote
		if owner_player:
			face = signf(owner_player.position.x - position.x) if randf() < 0.6 else -face
	spr.flip_h = face < 0.0
	spr.play(s)


func _next_state() -> void:
	# quando ela balança a luz, o gato quer pegar: dá mais botes na direção dela
	if owner_player and owner_player.get("sprite").animation == &"l_play" and randf() < 0.6:
		var dx: float = owner_player.position.x - position.x
		if absf(dx) > 45.0:
			_set_state("walk")
			target_x = owner_player.position.x - signf(dx) * 30.0
			face = signf(target_x - position.x)
			spr.flip_h = face < 0.0
		else:
			_set_state("pounce")
		return
	var r := randf()
	if r < 0.35:
		_set_state("walk")
	elif r < 0.6:
		_set_state("pounce")
	elif r < 0.8 and spr.sprite_frames.has_animation("roll"):
		_set_state("roll")
	else:
		_set_state("idle")


func _on_anim_done() -> void:
	if state == "pounce" or state == "roll":
		_sparkle(6)
		_set_state("idle")


func _process(delta: float) -> void:
	t += delta
	state_t += delta
	if leaving:
		return
	if owner_player == null or not is_instance_valid(owner_player) \
			or not (owner_player.get("sprite").animation in [&"l_cat", &"l_play", &"l_toss", &"l_pet", &"l_hug"]):
		_leave()
		return
	# carinho / colo: o gato já está desenhado junto com ela, então este some
	# num brilho e volta do lado dela quando a cena termina
	var together: bool = owner_player.get("sprite").animation in [&"l_pet", &"l_hug"]
	if together and not hidden_in_her:
		hidden_in_her = true
		_sparkle(10)
		create_tween().tween_property(self, "modulate:a", 0.0, 0.15)
	elif not together and hidden_in_her:
		hidden_in_her = false
		position.x = owner_player.position.x + (30.0 if randf() < 0.5 else -30.0)
		_sparkle(10)
		create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
		_set_state("idle")
	if hidden_in_her:
		return
	position.y = owner_player.position.y + 84.0
	halo.modulate.a = 0.3 + 0.08 * sin(t * 4.0)
	match state:
		"idle":
			if state_t > randf_range(1.6, 3.0):
				_next_state()
		"walk":
			position.x = move_toward(position.x, target_x, 55.0 * delta)
			if absf(position.x - target_x) < 1.0:
				_set_state("idle")
		"pounce":
			# o bote avança um pouquinho pra frente
			if spr.frame >= 3 and spr.frame <= 6:
				position.x += face * 70.0 * delta
	# nunca se afasta demais dela
	position.x = clampf(position.x, owner_player.position.x - RANGE - 20.0, owner_player.position.x + RANGE + 20.0)
	if randf() < delta * 2.5:
		_sparkle(1)


func _leave() -> void:
	leaving = true
	_sparkle(20)
	var tw := create_tween()
	tw.tween_property(spr, "modulate", Color(3, 3, 3, 0), 0.3)
	tw.parallel().tween_property(spr, "scale", Vector2(SCALE * 0.3, SCALE * 1.4), 0.3)
	tw.parallel().tween_property(light, "energy", 0.0, 0.3)
	tw.parallel().tween_property(halo, "modulate:a", 0.0, 0.3)
	tw.tween_interval(0.6)
	tw.tween_callback(queue_free)


func _sparkle(n: int) -> void:
	var p := CPUParticles2D.new()
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.set_pixel(1, 0, Color(1, 1, 1, 0.6)); img.set_pixel(0, 1, Color(1, 1, 1, 0.6))
	img.set_pixel(1, 1, Color.WHITE)
	img.set_pixel(2, 1, Color(1, 1, 1, 0.6)); img.set_pixel(1, 2, Color(1, 1, 1, 0.6))
	p.texture = ImageTexture.create_from_image(img)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = maxi(1, n)
	p.lifetime = 0.9
	p.spread = 180.0
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 70.0
	p.gravity = Vector2(0, -35)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 0.9, 1))
	g.set_color(1, Color(1.0, 0.8, 0.4, 0))
	p.color_ramp = g
	p.local_coords = false
	p.position = Vector2(randf_range(-14, 14), -26 + randf_range(-12, 12))
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
