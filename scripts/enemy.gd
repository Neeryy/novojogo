extends CharacterBody2D
## Inimigo genérico (goblin / rato): patrulha, persegue o jogador, ataca, leva dano e morre.

@export_enum("goblin", "rat", "slime") var kind: String = "goblin"
@export var patrol_distance: float = 140.0   # quanto anda pra cada lado do ponto inicial
@export var big: bool = false                # versão grande: maior, mais vida, bate mais longe
@export var cospe: bool = false              # gosma cuspidora (verde): cospe gosma de longe
var base_col := Color(0.8, 0.82, 1.0)

var max_hp := 3
var hp := 3
var speed := 55.0
var chase_speed := 110.0
var sight := 300.0          # distância que enxerga o jogador
var attack_range := 70.0    # distância pra começar o ataque
var hit_range := 85.0       # alcance do golpe
var hit_frame := 4          # quadro do ataque em que o golpe acerta
var damage := 1
var gravity := 1500.0

var sprite: AnimatedSprite2D
var start_x := 0.0
var dir := 1.0
var state := "patrol"       # patrol, idle, chase, attack, hurt, dead
var idle_t := 0.0
var attack_cd := 0.0
var hit_done := false
var player: Node2D

# [quadros (quantidade ou lista), velocidade da animação, repete?]
const ANIMS := {
	"goblin": {"idle": [5, 6.0, true], "walk": [9, 7.0, true], "attack": [8, 11.0, false],
		"hurt": [6, 12.0, false], "die": [7, 9.0, false]},
	"rat": {"walk": [12, 12.0, true], "attack": [6, 11.0, false],
		"hurt": [4, 10.0, false], "die": [7, 9.0, false]},
	"slime": {"idle": [6, 6.0, true], "walk": [8, 7.0, true], "attack": [7, 10.0, false],
		"hurt": [5, 10.0, false], "die": [7, 9.0, false]},
}


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4          # camada dos inimigos
	collision_mask = 1 | 8       # só bate no cenário e nas plataformas (atravessa o jogador)
	start_x = global_position.x
	match kind:
		"rat":
			max_hp = 2; speed = 100.0; chase_speed = 115.0; attack_range = 55.0
			hit_range = 70.0; hit_frame = 4; sight = 260.0
		"slime":
			max_hp = 2; speed = 28.0; chase_speed = 55.0; attack_range = 60.0
			hit_range = 80.0; hit_frame = 4; sight = 220.0
		_:
			max_hp = 3; speed = 40.0; chase_speed = 85.0; hit_frame = 4
	hp = max_hp

	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(0.75, 0.75)       # mesma densidade de pixels do jogador
	sprite.position = Vector2(0, -89)        # pés na origem
	if kind == "slime":
		sprite.position.y += 9.0   # slime é redondinho: afunda um pouco na grama
	var sf := SpriteFrames.new()
	var info: Dictionary = ANIMS[kind]
	for a in info:
		sf.add_animation(a)
		sf.set_animation_speed(a, info[a][1])
		sf.set_animation_loop(a, info[a][2])
		var frames = info[a][0]
		if frames is int:
			frames = range(frames)
		for i in frames:
			sf.add_frame(a, load("res://assets/enemies/%s_%s_%d.png" % [kind, a, i]))
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	sprite.sprite_frames = sf
	sprite.modulate = Color(0.8, 0.82, 1.0)  # luz da lua
	add_child(sprite)
	sprite.animation_finished.connect(_on_anim_done)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	if kind == "rat":
		rect.size = Vector2(56, 30); shape.position = Vector2(0, -15)
	elif kind == "slime":
		rect.size = Vector2(50, 34); shape.position = Vector2(0, -17)
	else:
		rect.size = Vector2(34, 70); shape.position = Vector2(0, -35)
	if big:
		var k := 1.6
		max_hp = max_hp * 3
		hp = max_hp
		hit_range += 25.0
		attack_range += 20.0
		sight += 60.0
		speed *= 0.8
		sprite.scale *= k
		sprite.position.y *= k
		sprite.modulate = Color(0.95, 0.72, 1.0)   # gosma roxa (mais forte)
		rect.size *= k
		shape.position *= k
	if cospe:
		sprite.modulate = Color(0.6, 1.0, 0.55)    # gosma verde (cuspidora)
	base_col = sprite.modulate
	shape.shape = rect
	add_child(shape)
	_play("walk")


func _play(a: String) -> void:
	if a == "idle" and not sprite.sprite_frames.has_animation(&"idle"):
		a = "walk"
	if sprite.animation != StringName(a):
		sprite.play(a)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	attack_cd = maxf(0.0, attack_cd - delta)

	match state:
		"dead":
			velocity.x = move_toward(velocity.x, 0.0, 600 * delta)
		"hurt":
			velocity.x = move_toward(velocity.x, 0.0, 900 * delta)
		"attack":
			velocity.x = 0.0
			if not hit_done and sprite.frame >= hit_frame:
				hit_done = true
				_try_hit()
		_:
			_think(delta)

	# não anda para fora da beirada (plataformas): para na ponta e volta
	if is_on_floor() and absf(velocity.x) > 1.0 and state != "dead" and state != "hurt" \
			and not _ground_ahead(signf(velocity.x)):
		velocity.x = 0.0
		if state == "patrol":
			state = "idle"
			idle_t = 1.0
	move_and_slide()
	# passada acompanha a velocidade (sem "patinar"); parado = fica quieto
	if sprite.animation == &"walk":
		var vx := absf(velocity.x)
		if vx < 1.0:
			if sprite.is_playing():
				sprite.stop()   # parado: fica quieto
				sprite.frame = 0
		else:
			sprite.speed_scale = 1.0   # mesma passada da perseguição (que fica natural)
			if not sprite.is_playing():
				sprite.play(&"walk")   # garante que a animação está rodando (inclusive no início)
	else:
		sprite.speed_scale = 1.0
	# slime: "ploc" baixinho a cada pulinho, só se o jogador estiver perto
	if kind == "slime" and sprite.animation == &"walk" and sprite.is_playing():
		if sprite.frame == 0 and _last_frame != 0 and _near_player():
			Sfx.play("slime_hop", 0.0, 0.2)
		_last_frame = sprite.frame


var _last_frame := -1


## Tem chão logo à frente? (raio curto pra baixo, um pouco adiante dos pés)
func _ground_ahead(side: float) -> bool:
	var space := get_world_2d().direct_space_state
	var from := global_position + Vector2(side * 30.0, -6.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 40))
	q.collision_mask = 1 | 8
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()


func _think(delta: float) -> void:
	if Game.cutscene:   # durante conversa os inimigos esperam
		velocity.x = 0.0
		_play("idle")
		return
	# cuspidora: de longe, para e cospe gosma
	if cospe and player and is_instance_valid(player) and not player.get("dead"):
		var pdx := player.global_position.x - global_position.x
		var pdy := absf(player.global_position.y + 80.0 - global_position.y)
		if absf(pdx) < 480.0 and pdy < 280.0:
			state = "chase"
			dir = signf(pdx) if pdx != 0.0 else dir
			sprite.flip_h = dir < 0.0
			velocity.x = 0.0
			if attack_cd <= 0.0:
				_start_attack()
			else:
				_play("idle")
			return
	var see := false
	var dx := 0.0
	if player and is_instance_valid(player) and not player.get("dead"):
		dx = player.global_position.x - global_position.x
		var dy := absf(player.global_position.y + 80.0 - global_position.y)
		see = absf(dx) < sight and dy < 90.0
	if see:
		state = "chase"
		dir = signf(dx) if dx != 0.0 else dir
		sprite.flip_h = dir < 0.0
		if absf(dx) <= attack_range:
			velocity.x = 0.0
			if attack_cd <= 0.0:
				_start_attack()
			else:
				_play("idle")
		else:
			velocity.x = dir * chase_speed
			_play("walk")
		return
	# patrulha: anda até a ponta, para um pouco e volta
	if state == "chase":
		state = "patrol"
	if state == "idle":
		velocity.x = 0.0
		_play("idle")
		idle_t -= delta
		if idle_t <= 0.0:
			state = "patrol"
			dir = -dir
		return
	velocity.x = dir * speed
	sprite.flip_h = dir < 0.0
	_play("walk")
	if (dir > 0.0 and global_position.x > start_x + patrol_distance) \
			or (dir < 0.0 and global_position.x < start_x - patrol_distance) or is_on_wall():
		state = "idle"
		idle_t = 1.0


func _start_attack() -> void:
	state = "attack"
	hit_done = false
	if _near_player():
		Sfx.play(kind + "_attack", 0.0, 0.1)
	sprite.play("attack")


func _near_player() -> bool:
	return player != null and is_instance_valid(player) \
		and player.global_position.distance_to(global_position) < 700.0


func _try_hit() -> void:
	if player == null or not is_instance_valid(player):
		return
	if Game.cutscene:
		return   # durante conversa/cena o herói está parado: ninguém bate nele
	if cospe:
		var GB = load("res://scripts/gosma_bala.gd")
		GB.shoot(get_parent(), global_position + Vector2(dir * 20.0, -30.0), player.global_position + Vector2(0, 40), 0.85)
		Sfx.play("slime_attack", 0.0, 0.1)
		return
	var dx := player.global_position.x - global_position.x
	var dy := absf(player.global_position.y + 80.0 - global_position.y)
	# só acerta se o jogador estiver na frente e perto
	if dy < 90.0 and absf(dx) <= hit_range and signf(dx) == dir and player.has_method("take_damage"):
		player.take_damage(damage, global_position.x)


func take_damage(amount: int, from_x: float = INF) -> void:
	if state == "dead":
		return
	hp -= amount
	var push := 1.0
	if from_x != INF:
		push = signf(global_position.x - from_x)
		if push == 0.0:
			push = 1.0
	# pisca branco
	var tw := create_tween()
	sprite.modulate = Color(3, 3, 3)
	tw.tween_property(sprite, "modulate", base_col, 0.15)
	# "amassa" com o golpe e volta (dá peso no acerto)
	if not has_meta("_sc"):
		set_meta("_sc", sprite.scale)
	var sc: Vector2 = get_meta("_sc")
	var tw2 := create_tween()
	sprite.scale = Vector2(sc.x * 1.25, sc.y * 0.78)
	tw2.tween_property(sprite, "scale", sc, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("hit")
	if hp <= 0:
		Sfx.play(kind + "_die", 0.0, 0.05)
		# solta moedas e XP
		var loot: Array = {"rat": [2, 2], "slime": [1, 3], "goblin": [4, 4]}[kind]
		if big:
			loot = [loot[0] * 3, loot[1] * 3]
		load("res://scripts/drop.gd").spawn(get_parent(), global_position + Vector2(0, -30), loot[0] + randi() % 2, loot[1])
		state = "dead"
		velocity = Vector2(push * 300.0, -280.0)   # golpe final arremessa
		collision_layer = 0
		sprite.play("die")
		return
	Sfx.play({"goblin": "goblin_hurt", "rat": "rat_hurt", "slime": "slime_hurt"}[kind])
	state = "hurt"
	velocity = Vector2(push * 260.0, -140.0)
	dir = -push
	sprite.flip_h = dir < 0.0
	sprite.play("hurt")


func _on_anim_done() -> void:
	match sprite.animation:
		&"attack":
			state = "chase"
			attack_cd = {"goblin": 0.9, "rat": 0.7, "slime": 1.2}[kind]
			if cospe:
				attack_cd = 2.2
		&"hurt":
			state = "chase"
			attack_cd = maxf(attack_cd, 0.4)
		&"die":
			var tw := create_tween()
			tw.tween_interval(1.0)
			tw.tween_property(self, "modulate:a", 0.0, 0.6)
			tw.tween_callback(queue_free)
