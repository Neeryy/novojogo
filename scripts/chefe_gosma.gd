extends CharacterBody2D
## CHEFE: GOSMA RAINHA
## Ataques (em ciclo):
##   PULO ESMAGADOR: salta em cima de você; ao cair solta 2 ondas no chão (pule por cima!)
##   CUSPE TRIPLO: cospe 3 bolotas de gosma em leque
##   CHAMADO (com metade da vida): chama 2 gosmas pequenas
## Com 30% de vida fica FURIOSA: mais rápida e cospe 5.
## Fica parada (active = false) até a arena começar a luta.

signal defeated

@export var max_hp := 40
var hp := 40
var active := false
var state := "idle"           # idle, prep, jump, spit, summon, hurt, dead
var _t := 0.0
var _cycle := 0
var _landed := true
var _contact_cd := 0.0
var gravity := 1500.0
var sprite: AnimatedSprite2D
var crown: Sprite2D
var _bar_layer: CanvasLayer
var _bar: ProgressBar
var _bar_back: ProgressBar
const K := 3.2                # tamanho (vezes a gosma normal)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 1 | 8
	hp = max_hp
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := SpriteFrames.new()
	for a in [["idle", 6, 6.0, true], ["walk", 8, 9.0, true], ["attack", 7, 10.0, false], ["hurt", 5, 12.0, false], ["die", 7, 6.0, false]]:
		sf.add_animation(a[0])
		sf.set_animation_speed(a[0], a[2])
		sf.set_animation_loop(a[0], a[3])
		for i in a[1]:
			sf.add_frame(a[0], load("res://assets/enemies/slime_%s_%d.png" % [a[0], i]))
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	sprite.sprite_frames = sf
	sprite.scale = Vector2(0.75, 0.75) * K
	sprite.position = Vector2(0, (-89.0 + 9.0) * K)
	sprite.modulate = Color(0.75, 1.0, 0.7)
	add_child(sprite)
	sprite.play("idle")
	sprite.animation_finished.connect(_on_anim_done)
	# coroa de espinhos (pixel art)
	var pat := ["X..X..X..X", "XX.XX.XX.X", "XXXXXXXXXX", "XWXXWXXWXX"]
	var img := Image.create(10, 4, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in 10:
			match pat[y][x]:
				"X": img.set_pixel(x, y, Color(0.85, 0.7, 0.25))
				"W": img.set_pixel(x, y, Color(0.9, 0.2, 0.25))
	crown = Sprite2D.new()
	crown.texture = ImageTexture.create_from_image(img)
	crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crown.scale = Vector2(5, 5)
	crown.position = Vector2(0, -34.0 * K - 10.0)
	add_child(crown)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(50, 34) * K
	cs.shape = r
	cs.position = Vector2(0, -17.0 * K)
	add_child(cs)


func start_fight() -> void:
	active = true
	_t = 1.2
	state = "idle"
	_make_bar()


func _make_bar() -> void:
	_bar_layer = CanvasLayer.new()
	_bar_layer.layer = 20
	add_child(_bar_layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-300, -90)
	box.custom_minimum_size = Vector2(600, 0)
	_bar_layer.add_child(box)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -95
	box.offset_bottom = -30
	box.add_child(Game.make_label("GOSMA RAINHA", 24, Color(0.75, 1.0, 0.6)))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(600, 18)
	box.add_child(holder)
	for i in 2:
		var b := ProgressBar.new()
		b.show_percentage = false
		b.max_value = max_hp
		b.value = hp
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.04, 0.08, 0.85) if i == 0 else Color(0, 0, 0, 0)
		bg.border_color = Color(0.5, 0.45, 0.3)
		bg.set_border_width_all(2 if i == 0 else 0)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(1.0, 0.95, 0.8) if i == 0 else Color(0.45, 0.85, 0.3)
		b.add_theme_stylebox_override("background", bg)
		b.add_theme_stylebox_override("fill", fg)
		holder.add_child(b)
		if i == 0:
			_bar_back = b
		else:
			_bar = b


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	_contact_cd -= delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if state == "dead" or not active or p == null:
		velocity.x = move_toward(velocity.x, 0.0, 2000 * delta)
		move_and_slide()
		return
	var furious := hp <= max_hp * 0.3
	_t -= delta
	match state:
		"idle":
			velocity.x = move_toward(velocity.x, 0.0, 2000 * delta)
			_face(p)
			if _t <= 0.0:
				_next_attack(p, furious)
		"prep":
			velocity.x = 0.0
			# agacha antes do pulo (aviso)
			sprite.scale.y = lerpf(sprite.scale.y, 0.75 * K * 0.75, 10.0 * delta)
			if _t <= 0.0:
				sprite.scale.y = 0.75 * K * 1.15
				state = "jump"
				_landed = false
				var dx := clampf(p.global_position.x - global_position.x, -520.0, 520.0)
				velocity = Vector2(dx / 0.95, -980.0)
				Sfx.play("slime_attack", 6.0, 0.05)
		"jump":
			sprite.scale.y = lerpf(sprite.scale.y, 0.75 * K, 6.0 * delta)
			if is_on_floor() and velocity.y >= 0.0 and not _landed:
				_land(furious)
		"spit", "summon", "hurt":
			velocity.x = move_toward(velocity.x, 0.0, 2000 * delta)
			if _t <= 0.0:
				state = "idle"
				_t = 0.6 if furious else 1.0
				sprite.play("idle")
	move_and_slide()
	# encostar nela machuca
	if _contact_cd <= 0.0 and state != "dead":
		var feet := p.global_position + Vector2(0, 81)
		if absf(feet.x - global_position.x) < 25.0 * K - 12.0 and feet.y > global_position.y - 34.0 * K - 10.0 and feet.y < global_position.y + 20.0:
			_contact_cd = 1.0
			if p.has_method("take_damage"):
				p.take_damage(1, global_position.x)
	crown.position.y = -34.0 * K * (sprite.scale.y / (0.75 * K)) - 52.0


func _face(p: Node2D) -> void:
	sprite.flip_h = p.global_position.x < global_position.x


func _next_attack(p: Node2D, furious: bool) -> void:
	_cycle += 1
	var half := hp <= max_hp * 0.5
	if half and _cycle % 3 == 0 and get_tree().get_nodes_in_group("boss_minions").size() < 3:
		_summon()
	elif _cycle % 2 == 1:
		state = "prep"
		_t = 0.35 if furious else 0.55
		sprite.play("idle")
	else:
		_spit(p, 5 if furious else 3)


func _land(furious: bool) -> void:
	_landed = true
	state = "idle"
	_t = 0.5 if furious else 0.9
	sprite.scale.y = 0.75 * K * 0.7
	Sfx.play("explode", -4.0, 0.1)
	Game.shake(12.0, 8)
	Sfx.dust(get_parent(), global_position, 1.0, false)
	for d in [-1.0, 1.0]:
		var w := Node2D.new()
		w.set_script(load("res://scripts/onda_choque.gd"))
		w.global_position = global_position + Vector2(d * 25.0 * K, 0)
		w.set("dir", d)
		if furious:
			w.set("speed", 520.0)
		get_parent().add_child(w)


func _spit(p: Node2D, n: int) -> void:
	state = "spit"
	_t = 1.1
	_face(p)
	sprite.play("attack")
	var GB = load("res://scripts/gosma_bala.gd")
	var base := p.global_position + Vector2(0, 50)
	get_tree().create_timer(0.35).timeout.connect(func():
		if state == "dead":
			return
		Sfx.play("slime_attack", 4.0, 0.1)
		for i in n:
			var off := (i - (n - 1) / 2.0) * 120.0
			GB.shoot(get_parent(), global_position + Vector2(0, -40.0 * K), base + Vector2(off, 0), 1.0, 1.4))


func _summon() -> void:
	state = "summon"
	_t = 1.2
	sprite.play("attack")
	Sfx.play("slime_die", 4.0, 0.0)
	var Enemy = load("res://scripts/enemy.gd")
	for d in [-1.0, 1.0]:
		var e := CharacterBody2D.new()
		e.set_script(Enemy)
		e.set("kind", "slime")
		e.set("patrol_distance", 200.0)
		e.global_position = global_position + Vector2(d * 140.0, -60.0)
		e.add_to_group("boss_minions")
		get_parent().add_child(e)


func take_damage(amount: int, _from_x: float = INF) -> void:
	if state == "dead" or not active:
		return
	hp -= amount
	var tw := create_tween()
	sprite.modulate = Color(3, 3, 3)
	tw.tween_property(sprite, "modulate", Color(1.0, 0.75, 0.7) if hp <= max_hp * 0.3 else Color(0.75, 1.0, 0.7), 0.15)
	Sfx.play("hit", 0.0, 0.1)
	if _bar:
		_bar.value = hp
		var tb := create_tween()
		tb.tween_interval(0.3)
		tb.tween_property(_bar_back, "value", float(hp), 0.4)
	if hp <= 0:
		_die()


func _die() -> void:
	state = "dead"
	remove_from_group("enemies")
	collision_layer = 0
	sprite.play("die")
	Sfx.play("slime_die", 8.0, 0.0)
	Game.hitstop(0.35, 0.1)
	Game.shake(16.0, 14)
	for m in get_tree().get_nodes_in_group("boss_minions"):
		if m.has_method("take_damage"):
			m.take_damage(99, global_position.x)
	load("res://scripts/drop.gd").spawn(get_parent(), global_position + Vector2(0, -60), 25, 30)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(self, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func():
		if _bar_layer:
			_bar_layer.queue_free()
		defeated.emit()
		visible = false)


func _on_anim_done() -> void:
	if sprite.animation in [&"attack", &"hurt"] and state != "dead":
		sprite.play("idle")
