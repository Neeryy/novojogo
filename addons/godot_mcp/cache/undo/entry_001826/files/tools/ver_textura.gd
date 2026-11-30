extends Node2D
## Ferramenta temporária: mostra texturas grandes na tela pra conferir (pode apagar).

const LISTA := ["res://assets/npc/h2_pose_0.png", "res://assets/npc/h2_pose_2.png", "res://assets/npc/h2_pose_4.png", "res://assets/npc/h2_pose_6.png"]


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 0, 1)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-100, -100)
	add_child(bg)
	# ruído no fundo só pra o print ficar grande (a ferramenta salva em arquivo)
	var img := Image.create(400, 220, false, Image.FORMAT_RGB8)
	for y in 220:
		for x in 400:
			img.set_pixel(x, y, Color(randf() * 0.3 + 0.7, 0, randf() * 0.3 + 0.7))
	var nz := Sprite2D.new()
	nz.texture = ImageTexture.create_from_image(img)
	nz.centered = false
	nz.scale = Vector2(3, 3)
	add_child(nz)
	var x := 10.0
	# teste: o Encapuzado de verdade, com a pose nova, no canto direito
	var npc := Node2D.new()
	npc.set_script(load("res://scripts/hooded_npc.gd"))
	npc.set("flag", "_teste_ver_textura")
	npc.position = Vector2(1000, 500)
	npc.scale = Vector2(1.6, 1.6)
	add_child(npc)
	for p in LISTA:
		var s := Sprite2D.new()
		s.texture = load(p)
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(2, 2)
		s.position = Vector2(x, 10)
		add_child(s)
		x += s.texture.get_width() * 2 + 20
	# régua: linha a cada 10 px da imagem
	for i in 20:
		var l := ColorRect.new()
		l.color = Color(1, 1, 0) if i % 5 == 0 else Color(0, 1, 1)
		l.size = Vector2(8, 2)
		l.position = Vector2(0, 10 + i * 30)
		add_child(l)
