extends StaticBody2D
## Portão de raízes com espinhos que brota do chão e fecha a arena do chefe.
## close() fecha (cresce), open() abre (afunda). Começa aberto.

@export var altura := 420.0
@export var largura := 56.0

var _shape: CollisionShape2D
var _spr: Sprite2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, altura)
	_shape.shape = r
	_shape.position = Vector2(0, -altura * 0.5)
	_shape.disabled = true
	add_child(_shape)
	var px := 4.0
	var w := int(largura / px)
	var h := int(altura / px)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = int(global_position.x)
	n.frequency = 0.15
	for y in h:
		for x in w:
			var twist := sin(y * 0.25 + x * 0.9) * 1.5
			var v := n.get_noise_2d(x * 2.0 + twist, y * 0.5)
			var c := Color(0.12, 0.08, 0.10)
			if v > 0.15:
				c = Color(0.24, 0.16, 0.15)
			if v > 0.42:
				c = Color(0.36, 0.25, 0.20)
			if x == 0 or x == w - 1:
				c = Color(0.06, 0.04, 0.06)
			img.set_pixel(x, y, c)
	# espinhos pros lados
	for y in range(2, h - 2, 5):
		for s in [0, 1]:
			var x0 := 0 if s == 0 else w - 1
			var dx := -1 if s == 0 else 1
			for i in 3:
				var xx := x0 + dx * i
				if xx >= 0 and xx < w:
					img.set_pixel(xx, y - i, Color(0.75, 0.70, 0.62))
	_spr = Sprite2D.new()
	_spr.texture = ImageTexture.create_from_image(img)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.centered = false
	_spr.scale = Vector2(px, 0.0)
	_spr.position = Vector2(-largura * 0.5, 0)
	_spr.modulate = Color(0.85, 0.8, 0.95)
	_spr.z_index = 4
	add_child(_spr)


func close() -> void:
	_shape.set_deferred("disabled", false)
	Sfx.play("branch_hit", 4.0, 0.0)
	Game.shake(6.0, 6)
	var tw := create_tween()
	tw.tween_property(_spr, "scale:y", 4.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_spr, "position:y", -altura, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func open() -> void:
	_shape.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(_spr, "scale:y", 0.0, 0.6)
	tw.parallel().tween_property(_spr, "position:y", 0.0, 0.6)
