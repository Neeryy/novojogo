extends Node2D
## O Encapuzado da Lanterna: aparece no fim da fase 1, conversa com o jogador
## (caixa com o rosto de quem fala + caixa com o texto) e desaparece na escuridão.

@export var talk_distance: float = 170.0
@export var flag: String = "met_hooded"

# quem fala: "npc" = encapuzado, "hero" = nosso personagem (rapaz ou dama)
const LINES := [
	["npc", "...Então você sobreviveu ao fogo."],
	["hero", "Quem é você? Como sabe disso?"],
	["npc", "Eu vi a sua vila queimar. Vi os rostos de quem segurava as tochas."],
	["npc", "Eles acham que ninguém escapou. Isso é a sua vantagem."],
	["hero", "Então me diga onde eles estão."],
	["npc", "Ainda não. Siga em frente... quando o caminho ficar escuro demais, eu estarei por perto."],
	["npc", "E não confie na luz da lua."],
]
const NPC_NAME := "???"
const NPC_FACE := "res://assets/ui/portrait_hooded_hd.png"

var sprite: AnimatedSprite2D
var glow: Sprite2D
var talking := false
var leaving := false
var line := 0
var shown := 0.0
var layer: CanvasLayer
var face: TextureRect
var name_label: Label
var text_label: Label
var hint: Label
var player: Node2D
var _t := 0.0


func _ready() -> void:
	if Game.flags.get(flag, false):
		queue_free()
		return
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	# parado novo (Pixellab): mesma pose de sempre, só a capa balança com o vento. Usa se existir.
	var pose_nova := ResourceLoader.exists("res://assets/npc/h2_vento_0.png")
	for anim in ["idle", "walk"]:
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 5.0 if anim == "idle" else 9.0)
		var prefixo := "h2_%s" % anim
		if anim == "idle" and pose_nova:
			prefixo = "h2_vento"
			sf.set_animation_speed(anim, 6.0)
		var i := 0
		while ResourceLoader.exists("res://assets/npc/%s_%d.png" % [prefixo, i]):
			var dur := 1.0
			var tex: Texture2D = load("res://assets/npc/%s_%d.png" % [prefixo, i])
			if prefixo == "h2_vento":
				tex = _encaixa(tex)
			sf.add_frame(anim, tex, dur)
			i += 1
		if i == 0:
			sf.add_frame(anim, load("res://assets/npc/h2_side.png"))
	# sumiço feito no Pixellab: lanterna aviva, apaga e a fumaça negra sobe pelo corpo
	if ResourceLoader.exists("res://assets/npc/h2_vanish_0.png"):
		sf.add_animation("vanish")
		sf.set_animation_speed("vanish", 7.0)
		sf.set_animation_loop("vanish", false)
		var vi := 0
		while ResourceLoader.exists("res://assets/npc/h2_vanish_%d.png" % vi):
			sf.add_frame("vanish", load("res://assets/npc/h2_vanish_%d.png" % vi), 2.0 if vi == 8 else 1.0)
			vi += 1
	sprite.sprite_frames = sf
	sprite.scale = Vector2(1.4, 1.4)
	sprite.position = Vector2(0, -88)   # pés na origem (quadro 192, pés na linha 159)
	sprite.flip_h = true                # olha para a esquerda (para quem chega)
	sprite.modulate = Color(0.85, 0.85, 1.0)
	add_child(sprite)
	sprite.play("idle")
	glow = Sprite2D.new()
	glow.texture = _glow_tex()
	glow.modulate = Color(1.0, 0.8, 0.35, 0.55)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.position = Vector2(-25, -78)
	glow.scale = Vector2(3, 3)
	add_child(glow)


## A pose nova veio num quadro de 128 px; as outras animações usam 192 px.
## Coloca a pose num quadro de 192 com os pés na mesma linha das outras (não "pula" ao trocar).
var _pes_ref := -1
var _pes_novo := -1
var _x_ref := 0
var _x_novo := 0

func _encaixa(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() >= 192:
		return tex
	if _pes_ref < 0:
		# referência: a pose parada antiga (mesmo desenho do 1º quadro da pose nova)
		var ref := (load("res://assets/npc/h2_idle_0.png") as Texture2D).get_image()
		if ref.is_compressed():
			ref.decompress()
		var ur := ref.get_used_rect()
		_pes_ref = ur.position.y + ur.size.y
		_x_ref = ur.position.x + ur.size.x / 2
		var un := img.get_used_rect()
		_pes_novo = un.position.y + un.size.y
		_x_novo = un.position.x + un.size.x / 2
	var out := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(_x_ref - _x_novo, _pes_ref - _pes_novo))
	_lanterna.append(_acha_chama(out))
	return ImageTexture.create_from_image(out)


## onde está a chama da lanterna em cada quadro da pose (o brilho acompanha a mão)
var _lanterna: Array[Vector2] = []

func _acha_chama(img: Image) -> Vector2:
	var soma := Vector2.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.85 and c.g > 0.6 and c.b < 0.5:
				soma += Vector2(x, y)
				n += 1
	if n == 0:
		return Vector2(-1, -1)
	return soma / n


## O rosto dele nunca aparece: o retrato da conversa ganha a sombra do capuz por cima
## (escuro no meio, sumindo nas bordas). Feito uma vez e guardado.
static var _retrato_cache: Texture2D

func _rosto_na_sombra() -> Texture2D:
	if _retrato_cache:
		return _retrato_cache
	if not ResourceLoader.exists(NPC_FACE):
		return null
	var img := (load(NPC_FACE) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var centro := Vector2(w * 0.5, h * 0.56)
	var raio := Vector2(w * 0.30, h * 0.36)
	for y in h:
		for x in w:
			var d := ((Vector2(x, y) - centro) / raio).length()
			var k := clampf(1.25 - d, 0.0, 1.0)       # 1 = sombra total no meio
			if k <= 0.0:
				continue
			var c := img.get_pixel(x, y)
			var s := lerpf(1.0, 0.04, smoothstep(0.0, 0.55, k))
			img.set_pixel(x, y, Color(c.r * s, c.g * s, c.b * s * 1.1, c.a))
	_retrato_cache = ImageTexture.create_from_image(img)
	return _retrato_cache


func _glow_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = floor(a * a * 4.0) / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_t += delta
	if glow and not leaving:
		var padrao := Vector2(-25.0 if sprite.flip_h else 25.0, -78.0)
		if not (sprite.animation == &"idle" and sprite.frame < _lanterna.size() and _lanterna[sprite.frame].x >= 0.0):
			glow.position = padrao
		elif sprite.animation == &"idle" and sprite.frame < _lanterna.size() and _lanterna[sprite.frame].x >= 0.0:
			var alvo := (_lanterna[sprite.frame] - Vector2(96, 96)) * sprite.scale
			if sprite.flip_h:
				alvo.x = -alvo.x
			glow.position = glow.position.lerp(sprite.position + alvo, minf(1.0, delta * 10.0))
		glow.modulate.a = 0.5 + 0.08 * sin(_t * 7.0) + 0.04 * sin(_t * 13.0)
	if talking:
		_type_text(delta)
		return
	if leaving:
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and not p.get("dead") and absf(p.global_position.x - global_position.x) < talk_distance \
			and absf(p.global_position.y + 80.0 - global_position.y) < 120.0:
		_start_talk(p)


func _start_talk(p: Node2D) -> void:
	player = p
	talking = true
	Game.cutscene = true
	sprite.flip_h = p.global_position.x < global_position.x
	_build_ui()
	line = 0
	shown = 0.0
	_show_speaker()


# ---------------- caixa de diálogo ----------------
func _frame(sz: Vector2) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = load("res://assets/ui/gen_panel2.png")
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.patch_margin_left = 68
	n.patch_margin_top = 68
	n.patch_margin_right = 68
	n.patch_margin_bottom = 68
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.size = sz
	return n


func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var vw := get_viewport().get_visible_rect().size
	var h := 190.0
	var y := vw.y - h - 24.0
	# moldura do rosto (quadrada)
	var pf := _frame(Vector2(h, h))
	pf.position = Vector2(40, y)
	root.add_child(pf)
	face = TextureRect.new()
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.position = Vector2(34, 34)
	face.size = Vector2(h - 68, h - 68)
	pf.add_child(face)
	# moldura do texto
	var tf := _frame(Vector2(vw.x - h - 100, h))
	tf.position = Vector2(40 + h + 20, y)
	root.add_child(tf)
	var m := MarginContainer.new()
	m.position = Vector2.ZERO
	m.size = tf.size
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 44)
	tf.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	name_label.add_theme_constant_override("outline_size", 6)
	v.add_child(name_label)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_font_size_override("font_size", 22)
	text_label.add_theme_color_override("font_color", Color(0.88, 0.9, 1.0))
	text_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	text_label.add_theme_constant_override("outline_size", 5)
	v.add_child(text_label)
	hint = Label.new()
	hint.text = "ESPAÇO / J  ▸"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.65, 0.68, 0.8))
	v.add_child(hint)
	# entra suave
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.35)


func _show_speaker() -> void:
	var who: String = LINES[line][0]
	if who == "npc":
		name_label.text = NPC_NAME
		name_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
		face.texture = _rosto_na_sombra()
	else:
		var lady := bool(player.get("is_lady"))
		name_label.text = "Você"
		name_label.add_theme_color_override("font_color", Color(0.7, 0.82, 1.0))
		face.texture = load("res://assets/ui/portrait_lady_hd.png" if lady else "res://assets/ui/portrait_man_hd.png")


func _type_text(delta: float) -> void:
	var full: String = LINES[line][1]
	if shown < full.length():
		shown = minf(full.length(), shown + delta * 38.0)
	text_label.text = full.substr(0, int(shown))
	hint.visible = shown >= full.length() and int(_t * 2.0) % 2 == 0


func _unhandled_input(event: InputEvent) -> void:
	if not talking or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not event.keycode in [KEY_SPACE, KEY_ENTER, KEY_J, KEY_X, KEY_Z]:
		return
	get_viewport().set_input_as_handled()
	var full: String = LINES[line][1]
	if shown < full.length():
		shown = full.length()
		return
	Sfx.play("ui_click", -4.0, 0.0)
	line += 1
	shown = 0.0
	if line >= LINES.size():
		_finish()
	else:
		_show_speaker()


# ---------------- saída misteriosa ----------------
func _finish() -> void:
	talking = false
	leaving = true
	var ui := layer
	var tw0 := create_tween()
	tw0.tween_property(ui.get_child(0), "modulate:a", 0.0, 0.3)
	tw0.tween_callback(ui.queue_free)
	if sprite.sprite_frames.has_animation("vanish"):
		_finish_pixellab()
		return
	# 1) a chama da lanterna se aviva... e se apaga
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(glow, "modulate:a", 0.95, 0.25)
	tw.tween_property(glow, "scale", Vector2(4.5, 4.5), 0.25)
	tw.tween_callback(func(): Sfx.play("dash", -6.0, 0.0))
	tw.tween_property(glow, "modulate:a", 0.0, 0.12)
	# 2) no escuro, ele vira só uma sombra e a névoa negra sobe e o engole
	tw.tween_callback(_smoke)
	tw.tween_property(sprite, "modulate", Color(0.05, 0.04, 0.08, 1.0), 0.2)
	tw.tween_interval(0.35)
	# 3) a silhueta tremeluz e some de vez
	for i in 6:
		tw.tween_property(sprite, "modulate:a", 0.15 if i % 2 == 0 else 0.7 - i * 0.1, 0.07)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		Game.flags[flag] = true
		Game.cutscene = false
		queue_free())


func _finish_pixellab() -> void:
	# animação do Pixellab + efeitos por cima (brilho real da lanterna, brasas, fumaça e sumiço)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		sprite.modulate = Color(1, 1, 1)
		sprite.play("vanish")
		Sfx.play("dash", -8.0, 0.0))
	# quadros 1-4: lanterna explode em luz (brilho grande e laranja)
	tw.tween_property(glow, "modulate", Color(1.0, 0.75, 0.3, 1.0), 0.15)
	tw.parallel().tween_property(glow, "scale", Vector2(6, 6), 0.4)
	tw.tween_interval(0.25)
	# quadro 5: a luz apaga de vez
	tw.tween_property(glow, "modulate:a", 0.0, 0.12)
	tw.parallel().tween_property(glow, "scale", Vector2(1, 1), 0.12)
	# quadros 5-8: fumaça negra (desenho) + nossa fumaça e brasas
	tw.tween_callback(_smoke)
	tw.tween_interval(0.75)
	tw.tween_callback(_smoke)
	tw.tween_interval(0.3)
	# some tremulando dentro da fumaça
	for i in 5:
		tw.tween_property(sprite, "modulate:a", 0.2 if i % 2 == 0 else 0.6 - i * 0.1, 0.07)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		Game.flags[flag] = true
		Game.cutscene = false
		queue_free())


func _smoke() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	for k in 2:
		var p := CPUParticles2D.new()
		p.texture = tex
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.one_shot = true
		p.explosiveness = 0.7
		p.amount = 60 if k == 0 else 25
		p.lifetime = 1.6
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(26, 70)
		p.position = Vector2(0, -80)
		p.direction = Vector2(0, -1)
		p.spread = 35.0
		p.initial_velocity_min = 15.0
		p.initial_velocity_max = 55.0
		p.gravity = Vector2(0, -25)
		p.scale_amount_min = 2.0
		p.scale_amount_max = 5.0
		var g := Gradient.new()
		if k == 0:   # fumaça negra
			g.set_color(0, Color(0.06, 0.05, 0.1, 0.9))
			g.set_color(1, Color(0.1, 0.1, 0.18, 0.0))
		else:        # brasas da lanterna
			g.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
			g.set_color(1, Color(1.0, 0.4, 0.1, 0.0))
			p.position = glow.position
			p.emission_rect_extents = Vector2(6, 6)
			p.scale_amount_max = 2.0
		p.color_ramp = g
		p.z_index = 3
		add_child(p)
		p.emitting = true
