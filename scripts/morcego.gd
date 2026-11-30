extends Node2D
## MORCEGO: dorme pendurado de cabeça pra baixo. Quando você chega perto ele acorda,
## dá um grito e mergulha em você; depois sobe e mergulha de novo.
## 2 de vida. Coloque a origem onde ele fica pendurado (embaixo de uma plataforma/galho).

@export var alcance := 340.0     # distância em que ele acorda
@export var velocidade := 230.0

const PX := 3.0
var hp := 2
var state := "sleep"            # sleep, wake, dive, retreat, hurt, dead
var t := 0.0
var _home := Vector2.ZERO
var _target := Vector2.ZERO
var _vel := Vector2.ZERO
var _state_t := 0.0
var _hit_cd := 0.0
var spr: Sprite2D
var _frames: Array[Texture2D] = []
var _hang: Texture2D


func _ready() -> void:
	add_to_group("enemies")
	_home = global_position
	z_index = 3
	_make_frames()
	spr = Sprite2D.new()
	spr.texture = _hang
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(PX, PX)
	spr.modulate = Color(0.85, 0.82, 1.0)
	add_child(spr)


## Desenha o morcego em pixel art: 2 quadros voando (asa em cima / embaixo) e 1 pendurado.
func _make_frames() -> void:
	var body := Color(0.16, 0.12, 0.20)
	var wing := Color(0.24, 0.17, 0.28)
	var edge := Color(0.36, 0.27, 0.40)
	var eye := Color(1.0, 0.3, 0.3)
	var up := [
		"W..............W",
		"WW............WW",
		"WWW...B..B...WWW",
		".WWW..BBBB..WWW.",
		"..WWWBBEEBBWWW..",
		"...WWBBBBBBWW...",
		"......BBBB......",
		".......BB.......",
	]
	var down := [
		"................",
		"......B..B......",
		"......BBBB......",
		".....BBEEBB.....",
		"..WWWBBBBBBWWW..",
		".WWWWWBBBBWWWWW.",
		"WWW...WBBW...WWW",
		"W.......BB.....W",
	]
	var hang := [
		".......BB.......",
		"......BBBB......",
		".....WBBBBW.....",
		".....WBBBBW.....",
		".....WBBBBW.....",
		".....WBEEBW.....",
		"......BBBB......",
		".......BB.......",
	]
	for pat in [up, down, hang]:
		var img := Image.create(16, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 16:
				var ch: String = pat[y][x]
				var c := Color(0, 0, 0, 0)
				match ch:
					"B": c = body
					"E": c = eye
					"W":
						c = wing
						if y == 0 or (y > 0 and pat[y - 1][x] == "."):
							c = edge
				img.set_pixel(x, y, c)
		var tex := ImageTexture.create_from_image(img)
		if pat == hang:
			_hang = tex
		else:
			_frames.append(tex)


func _process(delta: float) -> void:
	t += delta
	_hit_cd -= delta
	_state_t -= delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or state == "dead":
		return
	var chest := p.global_position + Vector2(0, -10)
	match state:
		"sleep":
			spr.texture = _hang
			spr.position.y = sin(t * 1.5) * 1.5
			if chest.distance_to(global_position) < alcance and not Game.cutscene:
				state = "wake"
				_state_t = 0.45
				Sfx.play("rat_attack", 2.0, 0.2)   # guincho
				_vel = Vector2(0, 60)
		"wake":
			_flap()
			global_position += _vel * delta
			if _state_t <= 0.0:
				_start_dive(chest)
		"dive":
			_flap()
			var want := (_target - global_position).normalized() * velocidade * 1.4
			_vel = _vel.lerp(want, 3.0 * delta)
			global_position += _vel * delta
			if _state_t <= 0.0 or global_position.distance_to(_target) < 20.0:
				state = "retreat"
				_state_t = 0.9
				_target = global_position + Vector2(randf_range(-160, 160), -170)
		"retreat", "hurt":
			_flap()
			var want2 := (_target - global_position).normalized() * velocidade * 0.8
			_vel = _vel.lerp(want2, 2.5 * delta)
			global_position += _vel * delta
			if _state_t <= 0.0:
				_start_dive(chest)
	# encostou no herói
	if state in ["dive", "retreat"] and _hit_cd <= 0.0 and chest.distance_to(global_position) < 46.0:
		_hit_cd = 0.8
		if p.has_method("take_damage"):
			p.take_damage(1, global_position.x)
	spr.flip_h = _vel.x < 0.0


func _start_dive(chest: Vector2) -> void:
	state = "dive"
	_state_t = 1.4
	_target = chest + Vector2(0, 10)


func _flap() -> void:
	spr.texture = _frames[int(t * 12.0) % 2]
	spr.position.y = 0.0


func take_damage(amount: int, from_x: float = INF) -> void:
	if state == "dead":
		return
	hp -= amount
	Sfx.play("rat_hurt", 0.0, 0.1)
	var tw := create_tween()
	spr.modulate = Color(3, 3, 3)
	tw.tween_property(spr, "modulate", Color(0.85, 0.82, 1.0), 0.15)
	var push := signf(global_position.x - from_x) if from_x != INF else 1.0
	if hp <= 0:
		state = "dead"
		remove_from_group("enemies")
		Sfx.play("rat_die", 0.0, 0.1)
		load("res://scripts/drop.gd").spawn(get_parent(), global_position, 1, 2)
		var tw2 := create_tween()
		tw2.tween_property(self, "global_position", global_position + Vector2(push * 60.0, 140.0), 0.5).set_ease(Tween.EASE_IN)
		tw2.parallel().tween_property(self, "rotation", push * 3.0, 0.5)
		tw2.tween_property(self, "modulate:a", 0.0, 0.3)
		tw2.tween_callback(queue_free)
		return
	state = "hurt"
	_state_t = 0.5
	_vel = Vector2(push * 320.0, -200.0)
	_target = global_position + Vector2(push * 140.0, -140.0)
