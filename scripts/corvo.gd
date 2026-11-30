extends Node2D
## Corvo das sombras: atravessa a arena voando em você (ataque do Devorador).
## 1 de vida. Encostou = machuca.

var dir := 1.0
var speed := 300.0
var alvo_y := 0.0
var t := 0.0
var hp := 1
var state := "fly"
var spr: Sprite2D
var _frames: Array[Texture2D] = []


func _ready() -> void:
	add_to_group("enemies")
	z_index = 5
	var a := [
		"..........",
		"B........B",
		"BB......BB",
		".BBB.EBBB.",
		"..BBBBBB..",
		"....BBY...",
		"....BB....",
	]
	var b := [
		"..........",
		"..........",
		"....EBB...",
		".BBBBBBBB.",
		"BBB.BBY.BB",
		"B...BB...B",
		"..........",
	]
	for pat in [a, b]:
		var img := Image.create(10, 7, false, Image.FORMAT_RGBA8)
		for y in 7:
			for x in 10:
				match pat[y][x]:
					"B": img.set_pixel(x, y, Color(0.07, 0.06, 0.10))
					"E": img.set_pixel(x, y, Color(0.9, 0.15, 0.15))
					"Y": img.set_pixel(x, y, Color(0.55, 0.5, 0.35))
		_frames.append(ImageTexture.create_from_image(img))
	spr = Sprite2D.new()
	spr.texture = _frames[0]
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(4, 4)
	spr.flip_h = dir < 0.0
	add_child(spr)


func _process(delta: float) -> void:
	if state == "dead":
		return
	t += delta
	spr.texture = _frames[int(t * 10.0) % 2]
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		alvo_y = lerpf(alvo_y, p.global_position.y - 20.0, 1.5 * delta)
	global_position.x += dir * speed * delta
	global_position.y = lerpf(global_position.y, alvo_y + sin(t * 6.0) * 30.0, 3.0 * delta)
	if p and p.global_position.distance_to(global_position) < 42.0:
		if p.has_method("take_damage"):
			p.take_damage(1, global_position.x)
		_die()
	if t > 6.0:
		queue_free()


func take_damage(_a: int, _f: float = INF) -> void:
	_die()


func _die() -> void:
	if state == "dead":
		return
	state = "dead"
	remove_from_group("enemies")
	Sfx.play("rat_die", 0.0, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "global_position", global_position + Vector2(dir * 40.0, 120.0), 0.4)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)
