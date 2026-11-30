extends Node2D
## Baú: chegue perto e aperte E. A tampa abre, brilha e as coisas pulam pra fora.
## No editor escolha o que tem dentro em "contents":
##   "coin" = moeda, "xp" = orbe de XP, "hp" = poção de vida,
##   "mp" = poção de mana, "heart" = +1 vida máxima, "branch" = galho (arma)
## Ex.: ["coin", "coin", "coin", "hp", "xp", "xp"]

@export var contents: Array[String] = ["coin", "coin", "coin", "coin", "hp", "xp", "xp"]
@export var chest_id: String = ""      # se tiver um id, fica aberto depois de salvar o jogo

var spr: AnimatedSprite2D
var hint: Label
var glow: Sprite2D
var opened := false
var t := 0.0


func _ready() -> void:
	add_to_group("pickups")
	add_to_group("baus")
	spr = AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := SpriteFrames.new()
	sf.set_animation_loop(&"default", false)
	sf.set_animation_speed(&"default", 12.0)
	var novo := ResourceLoader.exists("res://assets/props/bau_fechado.png") and ResourceLoader.exists("res://assets/props/bau_aberto.png")
	if novo:
		# baú novo do Pixellab: fechado -> aberto (com ouro brilhando)
		var fechado: Texture2D = load("res://assets/props/bau_fechado.png")
		sf.add_frame(&"default", fechado)
		sf.add_frame(&"default", load("res://assets/props/bau_aberto.png"))
		sf.set_animation_speed(&"default", 8.0)
		spr.sprite_frames = sf
		spr.scale = Vector2(1.05, 1.05)
		# alinha o fundo do desenho com o chão (a arte tem espaço vazio embaixo)
		var usado := fechado.get_image().get_used_rect()
		var fundo := usado.position.y + usado.size.y
		spr.position = Vector2(0, -(fundo - fechado.get_height() * 0.5) * spr.scale.y + 2.0)
	else:
		for i in 4:
			sf.add_frame(&"default", load("res://assets/props/chest_%d.png" % i))
		spr.sprite_frames = sf
		spr.scale = Vector2(2.4, 2.4)
		spr.position = Vector2(0, -44)         # base do baú na origem (no chão)
	spr.modulate = Color(0.85, 0.85, 1.0)  # luz da lua
	add_child(spr)
	hint = Label.new()
	hint.text = "E  abrir"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 5)
	hint.position = Vector2(-26, -112)
	hint.visible = false
	add_child(hint)
	if chest_id != "" and Game.flags.get("chest_" + chest_id, false):
		opened = true
		spr.frame = spr.sprite_frames.get_frame_count(&"default") - 1


func _process(delta: float) -> void:
	t += delta
	if opened:
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = p != null and absf(p.global_position.x - global_position.x) < 80.0 \
		and absf(p.global_position.y + 100.0 - global_position.y) < 100.0
	hint.visible = near
	spr.modulate = Color(1.1, 1.05, 0.95) if near and int(t * 3.0) % 2 == 0 else Color(0.85, 0.85, 1.0)
	if near:
		p.set("near_pickup", self)


func open() -> void:
	if opened:
		return
	opened = true
	hint.visible = false
	if chest_id != "":
		Game.flags["chest_" + chest_id] = true
	get_tree().create_timer(1.5).timeout.connect(Game.autosave)   # salva depois que os itens caem
	Sfx.play("pickup", 0.0, 0.0)
	spr.modulate = Color(0.85, 0.85, 1.0)
	# tremidinha antes de abrir
	var tw := create_tween()
	for i in 3:
		tw.tween_property(spr, "position:x", 2.0, 0.04)
		tw.tween_property(spr, "position:x", -2.0, 0.04)
	tw.tween_property(spr, "position:x", 0.0, 0.03)
	tw.tween_callback(func(): spr.play())
	tw.tween_interval(0.25)
	tw.tween_callback(_burst_light)
	tw.tween_callback(_spill)


func _burst_light() -> void:
	Sfx.play("levelup", -6.0, 0.0)
	glow = Sprite2D.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 4.0) / 4.0))
	glow.texture = ImageTexture.create_from_image(img)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.modulate = Color(1.0, 0.85, 0.4, 0.9)
	glow.position = Vector2(0, -50)
	glow.scale = Vector2(1, 1)
	add_child(glow)
	var tw := glow.create_tween()
	tw.tween_property(glow, "scale", Vector2(4.5, 3.0), 0.3)
	tw.tween_property(glow, "modulate:a", 0.25, 0.4)


func _spill() -> void:
	# as coisas saem uma de cada vez, pulando do baú
	var Drop = load("res://scripts/drop.gd")
	var delay := 0.0
	for item in contents:
		var it: String = item
		get_tree().create_timer(delay).timeout.connect(func():
			if it == "branch":
				var b := Node2D.new()
				b.set_script(load("res://scripts/branch_pickup.gd"))
				b.position = position + Vector2(randf_range(-60, 60), 0)
				get_parent().add_child(b)
			elif it == "coin" or it == "xp":
				Drop.spawn(get_parent(), position + Vector2(0, -50), 1 if it == "coin" else 0, 1 if it == "xp" else 0)
			else:
				Drop.spawn_item(get_parent(), position + Vector2(0, -50), it))
		delay += 0.12
