extends Node2D
## ALTAR DA LUA — uma luz do céu cai em cima dele.
## Chegue perto e aperte E: o herói se ajoelha e ora. Aparecem as opções:
##   SALVAR            = salva o jogo e vira o lugar onde você volta quando morrer
##   RECUPERAR A VIDA  = vida e mana cheias, MAS os inimigos da área voltam
## tipo "bencao" = ALTAR DA BÊNÇÃO DA LUA (único): na primeira vez dá as MAGIAS.
## A origem fica no chão.

@export var altar_id := ""
@export_enum("descanso", "bencao") var tipo := "descanso"

const PX := 3.0
const ARTE := {"descanso": "res://assets/altar/altar_lua.png", "bencao": "res://assets/altar/altar_bencao.png"}
var crystal: Sprite2D
var glow: Sprite2D
var beam: Node2D
var hint: Label
var t := 0.0
var _lit := false
var _top := 90.0          # altura do altar (onde fica o cristal)
var _busy := false
var _menu: CanvasLayer
var _motes: Array = []


func _ready() -> void:
	add_to_group("pickups")
	add_to_group("altares")
	_lit = str(Game.respawn.get("id", "")) == altar_id and altar_id != ""
	_build()
	_build_beam()
	if str(Game.flags.get("_altar_cura", "")) == altar_id and altar_id != "":
		# acabou de recuperar a vida aqui: chega curado e protegido um instante
		Game.flags.erase("_altar_cura")
		_cura_ao_chegar.call_deferred()


func _cura_ao_chegar() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	pl.set("hp", pl.get("max_hp"))
	pl.set("mana", pl.get("max_mana"))
	pl.set("invuln", 2.5)
	if pl.has_method("_update_hud"):
		pl._update_hud()


func _bencao_feita() -> bool:
	return tipo == "bencao" and bool(Game.flags.get("has_magic", false))


# ---------------- visual ----------------
func _build() -> void:
	var arte_path: String = ARTE[tipo]
	if ResourceLoader.exists(arte_path):
		# arte do Pixellab
		var s := Sprite2D.new()
		s.texture = load(arte_path)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var k := (1.55 if tipo == "descanso" else 2.1)
		s.scale = Vector2(k, k)
		s.centered = false
		var tw := s.texture.get_width() * k
		# alinha o fundo do desenho com o chão (a arte tem espaço vazio em volta)
		var usado := s.texture.get_image().get_used_rect()
		var fundo := (usado.position.y + usado.size.y) * k
		s.position = Vector2(-tw * 0.5, -fundo + 4.0)
		add_child(s)
		_top = usado.size.y * k * (0.62 if tipo == "descanso" else 0.55)
	else:
		_build_pedra()
	# brilho
	glow = Sprite2D.new()
	glow.texture = _radial(32)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.scale = Vector2(5, 5)
	add_child(glow)
	# cristal da lua (flutua em cima)
	var c := Image.create(9, 15, false, Image.FORMAT_RGBA8)
	for y in 15:
		var half := int(4 - absf(y - 6) * (4.0 / 7.0)) if y <= 6 else int(4 - (y - 6) * 0.5)
		for x in range(4 - half, 5 + half):
			var col := Color(0.55, 0.75, 1.0)
			if tipo == "bencao":
				col = Color(0.85, 0.8, 1.0)
			if x < 4:
				col = Color(0.92, 0.97, 1.0)
			elif x > 4:
				col = Color(0.30, 0.45, 0.85) if tipo == "descanso" else Color(0.55, 0.35, 0.9)
			c.set_pixel(x, y, col)
	crystal = Sprite2D.new()
	crystal.texture = ImageTexture.create_from_image(c)
	crystal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crystal.scale = Vector2(PX, PX) * (1.6 if tipo == "bencao" else 1.0)
	add_child(crystal)
	hint = Label.new()
	hint.text = "E  orar" if tipo == "descanso" else "E  receber a bênção"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 5)
	hint.position = Vector2(-50, -_top - 110)
	hint.visible = false
	hint.z_index = 10
	add_child(hint)
	if tipo == "bencao":
		# selo da lua girando no chão (só o altar da bênção tem)
		var sig := Vfx.loop("sigilo", global_position + Vector2(0, -6), 2.2)
		if sig:
			sig.modulate = Color(0.75, 0.7, 1.0, 0.55)
			sig.reparent(self)
	_update_glow()


func _build_pedra() -> void:
	# pedra do altar desenhada no código (usada se ainda não tiver a arte)
	var w := 26
	var h := 30
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var stone := [Color(0.10, 0.10, 0.14), Color(0.17, 0.17, 0.22), Color(0.25, 0.25, 0.31), Color(0.35, 0.35, 0.42)]
	for y in h:
		for x in w:
			var inside := false
			if y >= 24:
				inside = true
			elif y >= 8:
				inside = x >= 5 and x < w - 5
			elif y >= 4:
				inside = x >= 2 and x < w - 2
			if not inside:
				continue
			var k := 1
			if x <= 6 or (y < 8 and x <= 3):
				k = 3
			elif x >= w - 7:
				k = 0
			elif (x * 7 + y * 13) % 11 == 0:
				k = 2
			if y == 4 or y == 24:
				k = mini(k + 1, 3)
			if (y == 15 or y == 16) and x > 8 and x < w - 8:
				k = 0
			img.set_pixel(x, y, stone[k])
	for x in w:
		if (x * 5) % 7 < 3:
			img.set_pixel(x, 23 if x < 5 or x > w - 6 else 7, Color(0.18, 0.32, 0.22))
	var base := Sprite2D.new()
	base.texture = ImageTexture.create_from_image(img)
	base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	base.centered = false
	base.scale = Vector2(PX, PX)
	base.position = Vector2(-w * PX * 0.5, -h * PX)
	add_child(base)
	_top = h * PX


func _radial(n: int) -> ImageTexture:
	var g := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			g.set_pixel(x, y, Color(1, 1, 1, floor(a * a * 4.0) / 4.0))
	return ImageTexture.create_from_image(g)


## Facho de luz do céu caindo no altar (com pontinhos de luz descendo).
func _build_beam() -> void:
	beam = Node2D.new()
	beam.z_index = 1
	add_child(beam)
	var alto := 900
	var largura := 46 if tipo == "descanso" else 70
	var img := Image.create(largura, alto / 6, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		var fy := float(y) / img.get_height()
		for x in largura:
			var fx := absf(x - largura * 0.5 + 0.5) / (largura * 0.5)
			var a := (1.0 - fx * fx) * (0.15 + 0.85 * fy)
			# faixas (fica com cara de pixel art)
			a = floor(a * 5.0) / 5.0 * 0.55
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(3, 6)
	s.position = Vector2(-largura * 1.5, -alto)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	beam.add_child(s)
	var ring := Sprite2D.new()   # clarão no chão
	ring.texture = _radial(32)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring.material = m
	ring.scale = Vector2(5.5 if tipo == "descanso" else 8.0, 1.4)
	ring.position = Vector2(0, -4)
	beam.add_child(ring)
	for i in (10 if tipo == "descanso" else 18):
		var p := ColorRect.new()
		p.size = Vector2(4, 4)
		p.material = m
		p.position = Vector2(randf_range(-largura, largura), -randf_range(0, alto))
		beam.add_child(p)
		_motes.append(p)
	_update_glow()


func _cor() -> Color:
	if tipo == "bencao":
		return Color(0.75, 0.65, 1.0) if not _bencao_feita() else Color(0.55, 0.5, 0.8)
	return Color(0.6, 0.82, 1.0) if _lit else Color(0.45, 0.58, 0.9)


func _update_glow() -> void:
	if glow == null:
		return
	var c := _cor()
	glow.modulate = Color(c.r, c.g, c.b, 0.9 if (_lit or tipo == "bencao") else 0.45)
	if beam:
		var forte := 2.0   # luz da lua: mais forte que a escuridão da floresta
		beam.modulate = Color(c.r * forte, c.g * forte, c.b * forte, 1.0 if (_lit or (tipo == "bencao" and not _bencao_feita())) else 0.7)


func _process(delta: float) -> void:
	t += delta
	var cy := -_top - 34.0 + sin(t * 2.0) * 5.0
	crystal.position = Vector2(0, cy)
	crystal.rotation = sin(t * 1.3) * 0.08
	glow.position = crystal.position
	glow.scale = Vector2.ONE * (5.0 + sin(t * 3.0) * 0.4 + (1.0 if _lit else 0.0)) * (1.4 if tipo == "bencao" else 1.0)
	for p in _motes:
		var r := p as ColorRect
		r.position.y += delta * 60.0
		r.modulate.a = 0.4 + 0.4 * sin(t * 3.0 + r.position.x)
		if r.position.y > -6.0:
			r.position.y = -randf_range(500.0, 900.0)
	if _busy:
		hint.visible = false
		return
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = pl != null and absf(pl.global_position.x - global_position.x) < 70.0 \
		and absf(pl.global_position.y + 81.0 - global_position.y) < 70.0
	hint.visible = near and not _bencao_feita()
	if tipo == "bencao" and _bencao_feita():
		hint.visible = near
		hint.text = "E  orar"
	if near:
		pl.set("near_pickup", self)


# ---------------- interação ----------------
## Chamado pelo jogador ao apertar E.
func open() -> void:
	if _busy:
		return
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	_busy = true
	# ajoelha no altar, como se estivesse orando
	pl.velocity = Vector2.ZERO
	if pl.has_method("orar"):
		pl.orar(true, global_position.x)
	Sfx.play("levelup", -8.0, 0.0)
	var tw := create_tween()
	glow.modulate = Color(0.9, 0.97, 1.0, 1.0)
	tw.tween_property(glow, "scale", Vector2(12, 12), 0.6)
	tw.tween_interval(0.5)
	if tipo == "bencao" and not _bencao_feita():
		tw.tween_callback(_dar_bencao)
	else:
		tw.tween_callback(_abrir_menu)


func _levantar() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("orar"):
		pl.orar(false)
	if _menu:
		_menu.queue_free()
		_menu = null
	_busy = false
	_update_glow()


func _abrir_menu() -> void:
	_menu = CanvasLayer.new()
	_menu.layer = 40
	add_child(_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.1, 0.2)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(dim)
	# menu do lado direito, pra ver o herói ajoelhado na luz
	var cc := CenterContainer.new()
	cc.anchor_left = 0.56
	cc.anchor_right = 1.0
	cc.anchor_top = 0.0
	cc.anchor_bottom = 0.8
	_menu.add_child(cc)
	var panel := Game.make_panel(Vector2(440, 300))
	cc.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 26
	box.offset_bottom = -26
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(Game.make_label("ALTAR DA LUA", 30, Color(0.75, 0.88, 1.0)))
	var b1 := Game.make_button("Salvar o jogo", _salvar)
	box.add_child(b1)
	box.add_child(Game.make_button("Recuperar a vida", _curar))
	var aviso := Game.make_label("(recuperar a vida faz os inimigos voltarem)", 15, Color(0.95, 0.7, 0.6))
	box.add_child(aviso)
	box.add_child(Game.make_button("Levantar", _levantar))
	b1.grab_focus()


func _marcar_volta() -> void:
	_lit = true
	Game.respawn = {"scene": get_tree().current_scene.scene_file_path, "id": altar_id,
		"x": global_position.x, "y": global_position.y - 82.0}
	for a in get_tree().get_nodes_in_group("altares"):
		if a != self and a.has_method("_apagar"):
			a._apagar()


func _apagar() -> void:
	_lit = false
	_update_glow()


func _salvar() -> void:
	_marcar_volta()
	Game.save_game("Salvando no altar...")
	var scene := get_tree().current_scene
	if scene and scene.has_method("show_tip"):
		scene.show_tip("Jogo salvo no Altar da Lua", 2.2)
	_levantar()


func _curar() -> void:
	Game.flags.erase("_imortal_usado")   # Imortalidade (LUA) recarrega no descanso
	# vida cheia, mas a floresta acorda de novo: recarrega a área com o herói aqui no altar
	_marcar_volta()
	if _menu:
		_menu.queue_free()
		_menu = null
	Sfx.play("levelup", -2.0, 0.0)
	var layer := CanvasLayer.new()
	layer.layer = 70
	get_tree().root.add_child(layer)
	var fade := ColorRect.new()
	fade.color = Color(0.75, 0.88, 1.0, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	var lb := Game.make_label("A luz da lua te cura...\nmas as criaturas da floresta despertam.", 24, Color(0.1, 0.1, 0.2))
	lb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lb.modulate.a = 0.0
	layer.add_child(lb)
	Game.flags["_altar_cura"] = altar_id
	var pl := get_tree().get_first_node_in_group("player")
	if pl:
		pl.set("hp", pl.get("max_hp"))
		pl.set("mana", pl.get("max_mana"))
	var tw := layer.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.7)
	tw.parallel().tween_property(lb, "modulate:a", 1.0, 0.7)
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		Game.cutscene = false
		get_tree().reload_current_scene())
	tw.tween_interval(0.2)
	tw.tween_property(fade, "color:a", 0.0, 0.8)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)


# ---------------- bênção da lua (magias) ----------------
func _dar_bencao() -> void:
	Game.flags["has_magic"] = true
	Game.locked["magic"] = false
	_marcar_volta()
	Game.shake(8.0, 16)
	Sfx.play("thunder", -6.0, 0.0)
	var cam := get_viewport().get_camera_2d()
	# a luz desce forte
	var tw := create_tween()
	tw.tween_property(beam, "scale", Vector2(2.2, 1.0), 0.4)
	tw.parallel().tween_property(beam, "modulate", Color(1.4, 1.3, 2.0, 1.0), 0.4)
	for i in 3:
		Vfx.play("sigilo", global_position + Vector2(0, -60.0 - i * 50.0), 2.0 + i * 0.6)
	var layer := CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)
	var flash := ColorRect.new()
	flash.color = Color(0.8, 0.75, 1.0, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.modulate.a = 0.0
	layer.add_child(box)
	box.add_child(Game.make_label("— uma voz vinda do céu —", 18, Color(0.75, 0.75, 1.0)))
	box.add_child(Game.make_label("\"Filho da noite... a Lua te escolheu.\"", 26))
	box.add_child(Game.make_label("BÊNÇÃO DA LUA", 56, Color(1.0, 0.9, 0.6)))
	box.add_child(Game.make_label("Agora você pode usar MAGIAS", 24))
	var t2 := layer.create_tween()
	t2.tween_property(flash, "color:a", 0.85, 0.15)
	t2.tween_property(flash, "color:a", 0.3, 0.6)
	t2.parallel().tween_property(box, "modulate:a", 1.0, 0.6)
	t2.tween_interval(3.6)
	t2.tween_property(box, "modulate:a", 0.0, 0.7)
	t2.parallel().tween_property(flash, "color:a", 0.0, 0.7)
	t2.tween_callback(layer.queue_free)
	t2.tween_callback(func():
		var b := create_tween()
		b.tween_property(beam, "scale", Vector2.ONE, 0.6)
		b.tween_callback(func():
			Game.save_game("A bênção foi guardada...")
			_levantar()))
	if cam:
		pass
