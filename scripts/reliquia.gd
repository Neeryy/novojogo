extends Node2D
## RELÍQUIA: dá uma habilidade nova para sempre (por enquanto: pulo duplo).
## Fica flutuando com um brilho forte. Encostou = ganha a habilidade com uma tela especial.

@export_enum("double_jump") var habilidade := "double_jump"

const INFO := {
	"double_jump": ["PENA DO CORVO", "PULO DUPLO  +  DASH NO AR", "Aperte  ESPAÇO  de novo no ar para pular mais uma vez\nAperte  K  no ar para disparar pra frente"],
}
var t := 0.0
var spr: Sprite2D
var glow: Sprite2D
var _taken := false


func _ready() -> void:
	if Game.flags.get("has_" + habilidade, false):
		queue_free()
		return
	z_index = 4
	glow = Sprite2D.new()
	var g := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			g.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 5.0) / 5.0))
	glow.texture = ImageTexture.create_from_image(g)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.modulate = Color(0.6, 0.85, 1.0, 0.9)
	glow.scale = Vector2(6, 6)
	add_child(glow)
	# pena (pixel art)
	var feather := [
		"......WB",
		".....WBB",
		"....WBBB",
		"...WBBB.",
		"..WBBB..",
		".WBBB...",
		"WBBB....",
		"BBB.....",
		"S.......",
	]
	var img := Image.create(8, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 8:
			match feather[y][x]:
				"W": img.set_pixel(x, y, Color(0.75, 0.9, 1.0))
				"B": img.set_pixel(x, y, Color(0.12, 0.14, 0.28))
				"S": img.set_pixel(x, y, Color(0.9, 0.85, 0.6))
	spr = Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(5, 5)
	add_child(spr)


func _process(delta: float) -> void:
	if _taken:
		return
	t += delta
	spr.position.y = sin(t * 2.0) * 8.0
	spr.rotation = sin(t * 1.5) * 0.15
	glow.position.y = spr.position.y
	glow.scale = Vector2.ONE * (6.0 + sin(t * 3.0) * 0.6)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and p.global_position.distance_to(global_position + Vector2(0, 40)) < 80.0:
		_take()


func _take() -> void:
	_taken = true
	Game.flags["has_" + habilidade] = true
	Game.locked.erase(habilidade)
	Game.locked[habilidade] = false
	if habilidade == "double_jump":   # a pena da Gosma Rainha também dá o dash no ar
		Game.flags["has_air_dash"] = true
		Game.locked["air_dash"] = false
	Sfx.play("levelup", 2.0, 0.0)
	Game.shake(8.0, 8)
	var info: Array = INFO[habilidade]
	# tela de habilidade nova
	var layer := CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)
	var flash := ColorRect.new()
	flash.color = Color(0.7, 0.85, 1.0, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.modulate.a = 0.0
	layer.add_child(box)
	box.add_child(Game.make_label(str(info[0]), 22, Color(0.7, 0.8, 1.0)))
	box.add_child(Game.make_label(str(info[1]), 54, Color(1.0, 0.9, 0.55)))
	box.add_child(Game.make_label(str(info[2]), 22))
	box.position -= Vector2(0, 40)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := layer.create_tween()
	tw.tween_property(flash, "color:a", 0.8, 0.1)
	tw.tween_property(flash, "color:a", 0.25, 0.4)
	tw.parallel().tween_property(box, "modulate:a", 1.0, 0.4)
	tw.tween_interval(3.2)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(flash, "color:a", 0.0, 0.6)
	tw.tween_callback(layer.queue_free)
	var tw2 := create_tween().set_parallel()
	tw2.tween_property(spr, "scale", Vector2(12, 12), 0.5)
	tw2.tween_property(self, "modulate:a", 0.0, 0.5)
	tw2.chain().tween_callback(queue_free)
	Game.autosave()
