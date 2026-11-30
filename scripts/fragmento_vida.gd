extends Node2D
## FRAGMENTO DE VIDA: um pedacinho de coração brilhando, flutuando.
## Junte 4 para ganhar +1 de vida máxima. Some depois de pego (fragmento_id).

@export var fragmento_id := ""

var t := 0.0
var spr: Sprite2D
var glow: Sprite2D
var _taken := false


func _ready() -> void:
	if fragmento_id != "" and Game.flags.get("frag_" + fragmento_id, false):
		queue_free()
		return
	z_index = 4
	add_to_group("fragmentos")
	# brilho
	glow = Sprite2D.new()
	var g := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x - 11.5, y - 11.5).length() / 12.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			g.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 4.0) / 4.0))
	glow.texture = ImageTexture.create_from_image(g)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.modulate = Color(1.0, 0.35, 0.4, 0.8)
	glow.scale = Vector2(4, 4)
	add_child(glow)
	# pedaço de coração (um quarto, com borda quebrada)
	var heart := [
		"..XX.XX..",
		".XWXXXXX.",
		"XWWXXXXXX",
		"XWXXXXXXX",
		"XXXXXXXXD",
		".XXXXXXD.",
		"..XXXXD..",
		"...XXD...",
		"....D....",
	]
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var ch: String = heart[y][x]
			if ch == "X":
				img.set_pixel(x, y, Color(0.85, 0.12, 0.22))
			elif ch == "W":
				img.set_pixel(x, y, Color(1.0, 0.7, 0.75))
			elif ch == "D":
				img.set_pixel(x, y, Color(0.45, 0.04, 0.12))
	# rachadura (é só um fragmento)
	for p in [Vector2i(4, 1), Vector2i(4, 2), Vector2i(5, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(4, 6)]:
		img.set_pixel(p.x, p.y, Color(0.2, 0.02, 0.06))
	spr = Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(4, 4)
	add_child(spr)


func _process(delta: float) -> void:
	if _taken:
		return
	t += delta
	spr.position.y = sin(t * 2.5) * 6.0
	glow.position.y = spr.position.y
	glow.scale = Vector2.ONE * (4.0 + sin(t * 4.0) * 0.4)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and p.global_position.distance_to(global_position + Vector2(0, 40)) < 70.0:
		_take(p)


func _take(p: Node) -> void:
	_taken = true
	if fragmento_id != "":
		Game.flags["frag_" + fragmento_id] = true
	Game.heart_pieces += 1
	var n := Game.heart_pieces % 4
	var msg := "Fragmento de vida  %d/4" % (4 if n == 0 else n)
	if n == 0:
		msg = "Coração completo!\n+1 de VIDA MÁXIMA"
		if p.has_method("_apply_stats"):
			p._apply_stats()
		p.set("hp", p.get("max_hp"))
		if p.has_method("_update_hud"):
			p._update_hud()
	Sfx.play("levelup", 0.0, 0.0)
	Game.hitstop(0.12, 0.1)
	var scene := get_tree().current_scene
	if scene and scene.has_method("show_tip"):
		scene.show_tip(msg, 3.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(spr, "scale", Vector2(9, 9), 0.4)
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(queue_free)
	Game.autosave()
