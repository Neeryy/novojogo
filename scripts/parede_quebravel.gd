extends StaticBody2D
## Parede rachada: parece parte do cenário, mas quebra com golpes (3 acertos).
## Atrás dela costuma ter um segredo. Fica quebrada depois de salvar (parede_id).
## A origem fica no chão, no meio da parede.

@export var largura := 80.0
@export var altura := 260.0
@export var parede_id := ""
@export var golpes := 3

var hp := 3
var state := "alive"
var _spr: Sprite2D


func _ready() -> void:
	if parede_id != "" and Game.flags.get("parede_" + parede_id, false):
		queue_free()
		return
	add_to_group("enemies")      # assim os golpes do herói acertam a parede
	hp = golpes
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, altura)
	cs.shape = r
	cs.position = Vector2(0, -altura * 0.5)
	add_child(cs)
	_build_visual()


func _build_visual() -> void:
	# mesma terra do chão, com rachaduras (dica de que dá pra quebrar)
	_spr = Terra.sprite_bloco(largura, altura, int(global_position.x), true)
	add_child(_spr)


func _build_visual_antigo() -> void:
	var px := 4.0
	var w := int(largura / px)
	var h := int(altura / px)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = int(global_position.x)
	n.frequency = 0.2
	var cols := [Color(0.08, 0.08, 0.11), Color(0.13, 0.13, 0.17), Color(0.19, 0.19, 0.24), Color(0.27, 0.27, 0.32)]
	for y in h:
		var row := y / 5
		for x in w:
			var bx := (x + (3 if row % 2 == 1 else 0)) % 8
			var c: Color = cols[clampi(int((n.get_noise_2d(x, y) * 0.5 + 0.5) * 2.0) + 1, 1, 3)]
			if y % 5 == 0 or bx == 0:
				c = cols[0]                                      # rejunte das pedras
			img.set_pixel(x, y, c)
	# rachaduras (dica de que dá pra quebrar)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(global_position.x) + 3
	for k in 3:
		var cx := rng.randi_range(3, w - 4)
		var cy := rng.randi_range(4, h - 6)
		for i in rng.randi_range(6, 12):
			cx = clampi(cx + rng.randi_range(-1, 1), 1, w - 2)
			cy = clampi(cy + 1, 1, h - 2)
			img.set_pixel(cx, cy, Color(0.03, 0.03, 0.05))
			img.set_pixel(cx + 1, cy, Color(0.36, 0.36, 0.42))
	# musgo em cima
	for x in w:
		if (x * 7) % 5 < 3:
			img.set_pixel(x, 0, Color(0.20, 0.36, 0.24))
	_spr = Sprite2D.new()
	_spr.texture = ImageTexture.create_from_image(img)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.centered = false
	_spr.scale = Vector2(px, px)
	_spr.position = Vector2(-largura * 0.5, -altura)
	_spr.modulate = Color(0.8, 0.82, 1.0)
	add_child(_spr)


func take_damage(_amount: int, _from_x: float = INF) -> void:
	if state == "dead":
		return
	hp -= 1
	Sfx.play("branch_hit", 0.0, 0.1)
	Game.shake(5.0, 4)
	var tw := create_tween()
	_spr.position.x = -largura * 0.5 + 4.0
	tw.tween_property(_spr, "position:x", -largura * 0.5, 0.12)
	_chunks(4)
	if hp <= 0:
		_break()


func _break() -> void:
	state = "dead"
	remove_from_group("enemies")
	if parede_id != "":
		Game.flags["parede_" + parede_id] = true
	Sfx.play("explode", -2.0, 0.1)
	Game.shake(10.0, 8)
	_chunks(18)
	var scene := get_tree().current_scene
	if scene and scene.has_method("show_tip"):
		scene.show_tip("Uma passagem escondida!", 2.5)
	queue_free()


## Pedacinhos de pedra voando.
func _chunks(count: int) -> void:
	for i in count:
		var c := ColorRect.new()
		c.size = Vector2(8, 8)
		c.color = [Color(0.19, 0.19, 0.24), Color(0.27, 0.27, 0.32), Color(0.12, 0.12, 0.16)][i % 3]
		c.position = global_position + Vector2(randf_range(-largura * 0.5, largura * 0.5), -randf_range(20.0, altura - 20.0))
		c.z_index = 6
		get_parent().add_child(c)
		var v := Vector2(randf_range(-260, 260), randf_range(-380, -120))
		var tw := c.create_tween().set_parallel()
		var end := c.position + v * 0.6 + Vector2(0, 260)
		tw.tween_property(c, "position:x", end.x, 0.7)
		tw.tween_property(c, "position:y", c.position.y - 60.0, 0.25).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(c, "position:y", end.y, 0.45).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.45)
		tw.chain().tween_callback(c.queue_free)
