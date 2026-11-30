extends CanvasLayer
## Autoload "SkillTree": árvore de habilidades (tecla H ou pelo menu de pausa).
## Uma árvore morta sob a lua cheia com TRÊS árvores dentro dela:
##   LUA (magias, no centro/copa), HUMANO (corpo a corpo e espada, galhos da esquerda)
##   e FERA (o lobisomem, galhos da direita com as veias verdes).
## Tudo nasce no tronco (Chamado da Lua). Para aprender uma habilidade é preciso ter
## nível suficiente e já ter aprendido a habilidade de onde o galho sai.
## Habilidades "em breve" aparecem apagadas até serem criadas no jogo.
## Para colocar uma habilidade nova: só adicionar uma linha em SKILLS.

const BG := "res://assets/ui/skilltree/arvore_fundo.png"        # 688 x 384
const ICON_DIR := "res://assets/ui/skilltree/"                    # icone_<nome>.png (64 x 64)
const OLD_ICONS := "res://assets/ui/skill_icons.png"              # folha antiga 8x8 de 32 px
const BG_SIZE := Vector2(688, 384)
const TIER_LEVEL := [1, 3, 6, 10, 15]                              # nível do personagem por andar
const MOON := Vector2(344, 54)                                     # centro da lua no fundo

const TREES := {
	"lua": {"name": "LUA", "color": Color(0.82, 0.9, 1.0)},
	"humano": {"name": "HUMANO", "color": Color(0.5, 0.72, 1.0)},
	"fera": {"name": "FERA", "color": Color(0.36, 1.0, 0.42)},
}

# id, nome, árvore, posição no fundo, de onde o galho sai, andar (0-4), máximo de pontos,
# ícone (nome do arquivo novo ou Vector2i da folha antiga), pronto?, descrição
const SKILLS := [
	["l_chamado", "Chamado da Lua", "lua", Vector2(344, 262), [], 0, 1, "", true,
		"A maldição da lua cheia. Aperte T para se transformar no lobisomem.\nTodas as três árvores nascem daqui."],
	# ---------- LUA: magias ----------
	["m_poder", "Chama da Lua", "lua", Vector2(292, 172), ["l_chamado"], 0, 3, "fogo", true,
		"Bola de fogo, raio de fogo e as magias de luz ficam mais fortes.\n+1 de dano mágico por ponto."],
	["l_raio", "Raio", "lua", Vector2(396, 172), ["l_chamado"], 1, 1, "raio", true,
		"NOVA MAGIA (tecla U): um relâmpago que cai do céu e pula de um inimigo para outro."],
	["m_fluxo", "Fluxo de Mana", "lua", Vector2(250, 112), ["m_poder"], 1, 3, Vector2i(6, 5), true,
		"As magias gastam menos mana.\n-6% de custo por ponto."],
	["m_reserva", "Reserva de Mana", "lua", Vector2(438, 112), ["l_raio"], 1, 3, Vector2i(4, 4), true,
		"Aumenta a mana máxima.\n+10 de mana por ponto."],
	["l_terra", "Terra", "lua", Vector2(344, 130), ["m_poder", "l_raio"], 2, 1, "terra", true,
		"NOVA MAGIA (tecla I): pilares de pedra explodem do chão e jogam os inimigos para cima."],
	["l_teleporte", "Teleporte", "lua", Vector2(296, 70), ["l_terra"], 3, 1, "teleporte", true,
		"NOVA MAGIA (tecla Y): some num portal de sombras e reaparece alguns passos à frente."],
	["l_imortal", "Imortalidade", "lua", Vector2(344, 34), ["l_teleporte"], 4, 1, "imortalidade", true,
		"SUPREMA: ao morrer, a lua devolve a vida uma vez, com a vida cheia.\nRecarrega ao descansar num altar."],
	# ---------- HUMANO: corpo a corpo e espada ----------
	["d_forca", "Golpe Forte", "humano", Vector2(242, 226), ["l_chamado"], 0, 3, Vector2i(3, 0), true,
		"Socos, chutes e armas batem mais forte.\n+1 de dano por ponto."],
	["c_vida", "Vitalidade", "humano", Vector2(150, 236), ["d_forca"], 1, 3, Vector2i(0, 7), true,
		"Corpo mais resistente.\n+1 de vida máxima por ponto."],
	["d_critico", "Golpe Crítico", "humano", Vector2(196, 160), ["d_forca"], 1, 3, Vector2i(6, 1), true,
		"Chance de causar dano em dobro.\n+10% de chance por ponto."],
	["h_espada", "Lâmina Errante", "humano", Vector2(140, 112), ["d_critico"], 2, 1, "espada", true,
		"NOVO GOLPE (↑ + J com a espada): um corte longo com a espada que atravessa vários inimigos."],
	["d_arremesso", "Arremesso Certeiro", "humano", Vector2(226, 92), ["d_critico"], 2, 2, Vector2i(0, 0), true,
		"A arma arremessada (tecla O) causa mais dano.\n+2 de dano por ponto."],
	["c_regen", "Regeneração", "humano", Vector2(72, 180), ["c_vida"], 2, 3, Vector2i(2, 7), true,
		"Recupera vida sozinho com o tempo.\n+1 de vida a cada 20 s, 15 s, 10 s."],
	["c_pocao", "Alquimia", "humano", Vector2(70, 100), ["c_regen"], 3, 2, Vector2i(7, 7), true,
		"As poções rendem mais.\n+1 de vida e +15 de mana por poção, por ponto."],
	# ---------- FERA: o lobisomem ----------
	["f_garras", "Garras da Noite", "fera", Vector2(446, 226), ["l_chamado"], 0, 3, "garras", true,
		"As garras e a mordida do lobisomem rasgam mais fundo.\n+1 de dano do lobisomem por ponto."],
	["d_furia", "Fúria", "fera", Vector2(492, 160), ["f_garras"], 1, 2, Vector2i(5, 0), true,
		"Raiva de batalha.\n+2 de dano corpo a corpo por ponto (homem e lobo)."],
	["f_sangue", "Magia de Sangue", "fera", Vector2(540, 236), ["f_garras"], 1, 1, "sangue", true,
		"NOVA MAGIA DA FERA: cada mordida rouba a vida do inimigo e cura o lobisomem."],
	["f_uivo", "Uivo Ancestral", "fera", Vector2(552, 106), ["d_furia"], 2, 1, "", true,
		"NOVO PODER (tecla U como lobisomem): um uivo que assusta e atordoa os inimigos em volta."],
	["f_galope", "Galope Selvagem", "fera", Vector2(614, 184), ["f_sangue"], 2, 1, "", true,
		"NOVO PODER: o galope de 4 patas fica mais rápido e derruba quem estiver no caminho."],
]

var root: Control
var bg_rect: TextureRect
var canvas: Control
var fx: Node2D
var pts_label: Label
var info_box: PanelContainer
var info_name: Label
var info_desc: Label
var info_req: Label
var tree_labels := {}
var icons := {}            # id -> Texture2D
var data := {}             # id -> Array (linha de SKILLS)
var selected := "l_chamado"
var _t := 0.0
var _flash := {}           # id -> tempo restante do brilho de aprender
var _origin := Vector2.ZERO
var _scale := 1.0
var _old_tex: Texture2D
var _fireflies: Array[CPUParticles2D] = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for s in SKILLS:
		data[s[0]] = s
	_old_tex = load(OLD_ICONS) if ResourceLoader.exists(OLD_ICONS) else null
	for s in SKILLS:
		icons[s[0]] = _load_icon(s[7])
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var black := ColorRect.new()
	black.color = Color(0.01, 0.01, 0.03, 1.0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	bg_rect = TextureRect.new()
	if ResourceLoader.exists(BG):
		bg_rect.texture = load(BG)
	bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg_rect)
	# vaga-lumes e brasas flutuando (azul no lado humano, verde no lado da fera)
	fx = Node2D.new()
	root.add_child(fx)
	_fireflies.append(_make_fireflies(Color(0.55, 0.75, 1.0)))
	_fireflies.append(_make_fireflies(Color(0.4, 1.0, 0.45)))
	_fireflies.append(_make_fireflies(Color(0.95, 0.97, 1.0)))
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(_draw_tree)
	root.add_child(canvas)
	for key in TREES:
		var l := Game.make_label(TREES[key].name, 30, TREES[key].color)
		l.size = Vector2(260, 40)
		root.add_child(l)
		tree_labels[key] = l
	var title := Game.make_label("ÁRVORE DE HABILIDADES", 22, Color(0.88, 0.92, 1.0, 0.85))
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 8
	title.offset_bottom = 38
	root.add_child(title)
	pts_label = Game.make_label("", 18, Color(1.0, 0.85, 0.4))
	pts_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(pts_label)
	_build_info()
	root.resized.connect(_layout)
	Game.stats_changed.connect(_refresh)


func _load_icon(ic) -> Texture2D:
	if ic is Vector2i:
		if _old_tex == null:
			return null
		var at := AtlasTexture.new()
		at.atlas = _old_tex
		at.region = Rect2(ic.x * 32, ic.y * 32, 32, 32)
		return at
	if str(ic) == "":
		return null
	var p := ICON_DIR + "icone_%s.png" % ic
	return load(p) if ResourceLoader.exists(p) else null


func _make_fireflies(c: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 26
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0, -1)
	p.spread = 60.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 14.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	var g := Gradient.new()
	g.set_color(0, Color(c, 0.0))
	g.add_point(0.25, Color(c, 0.9))
	g.add_point(0.75, Color(c, 0.6))
	g.set_color(g.get_point_count() - 1, Color(c, 0.0))
	p.color_ramp = g
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	fx.add_child(p)
	return p


func _build_info() -> void:
	info_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.06, 0.86)
	sb.border_color = Color(0.5, 0.55, 0.8, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 8
	info_box.add_theme_stylebox_override("panel", sb)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info_box)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	info_box.add_child(iv)
	info_name = Game.make_label("", 20, Color(1.0, 0.92, 0.7))
	info_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(info_name)
	info_desc = Game.make_label("", 14, Color(0.84, 0.87, 0.96))
	info_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(info_desc)
	info_req = Game.make_label("", 13, Color(1.0, 0.6, 0.5))
	info_req.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(info_req)
	var keys := Game.make_label("Setas/mouse: escolher   ·   ENTER/clique: aprender   ·   H/ESC: fechar", 12,
		Color(0.65, 0.7, 0.85))
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(keys)


# ---------------- posições na tela ----------------
func _layout() -> void:
	var vp := root.size
	if vp.x <= 0.0:
		return
	# o fundo cobre a tela inteira sem distorcer (corta um pouco das bordas se preciso)
	_scale = maxf(vp.x / BG_SIZE.x, vp.y / BG_SIZE.y)
	var sz := BG_SIZE * _scale
	_origin = (vp - sz) / 2.0
	bg_rect.position = _origin
	bg_rect.size = sz
	tree_labels["humano"].position = _p(Vector2(70, 268)) - Vector2(130, 0)
	tree_labels["fera"].position = _p(Vector2(618, 268)) - Vector2(130, 0)
	tree_labels["lua"].position = _p(Vector2(344, 284)) - Vector2(130, 0)
	pts_label.position = Vector2(vp.x - 520, 10)
	pts_label.size = Vector2(500, 26)
	info_box.size = Vector2(minf(720.0, vp.x - 40.0), 0)
	info_box.position = Vector2((vp.x - info_box.size.x) / 2.0, vp.y - 118)
	var cxs := [0.22, 0.78, 0.5]
	for i in _fireflies.size():
		var f := _fireflies[i]
		var cx: float = float(cxs[i]) * vp.x
		f.position = Vector2(cx, vp.y * 0.55)
		f.emission_rect_extents = Vector2(vp.x * (0.22 if i < 2 else 0.12), vp.y * 0.4)
	canvas.queue_redraw()


func _p(bg_pos: Vector2) -> Vector2:
	return _origin + bg_pos * _scale


# raio do medalhão na tela
func _radius(id: String) -> float:
	var r := 17.0
	if id == "l_chamado":
		r = 22.0
	elif int(data[id][5]) == 4:
		r = 20.0
	return r * _scale / 1.674


# ---------------- regras ----------------
func _learned(id: String) -> bool:
	return id == "l_chamado" or Game.talent(id) > 0


func _state(id: String) -> String:
	var s: Array = data[id]
	if id == "l_chamado":
		return "max"
	if not s[8]:
		return "soon"
	var lv := Game.talent(id)
	if lv >= int(s[6]):
		return "max"
	var parent_ok := false
	for par in s[4]:
		if _learned(par):
			parent_ok = true
	if not parent_ok or Game.level < int(TIER_LEVEL[int(s[5])]):
		return "locked"
	return "open"


func _buy(id: String) -> void:
	if id == "" or not data.has(id):
		return
	if _state(id) != "open" or Game.skill_points <= 0:
		Sfx.play("ui_click", -10.0, 0.0)
		_flash[id + "_no"] = 0.4
		return
	Game.skill_points -= 1
	Game.talents[id] = Game.talent(id) + 1
	Game.stats_changed.emit()
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("_apply_stats"):
		p._apply_stats()
		p._update_hud()
	_celebrate(id)
	_refresh()


func _celebrate(id: String) -> void:
	# energia corre pelo galho, o medalhão explode em faíscas e a tela treme
	Sfx.play("levelup", -6.0, 0.0)
	Sfx.play("thunder", -16.0, 0.1)
	_flash[id] = 1.0
	var c: Color = TREES[data[id][2]].color
	var burst := CPUParticles2D.new()
	burst.one_shot = true
	burst.amount = 60
	burst.lifetime = 0.9
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 60.0
	burst.initial_velocity_max = 220.0
	burst.gravity = Vector2(0, 160)
	burst.damping_min = 40.0
	burst.damping_max = 90.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 5.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.3, Color(c, 1.0))
	g.set_color(g.get_point_count() - 1, Color(c, 0.0))
	burst.color_ramp = g
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	burst.material = mat
	burst.position = _p(data[id][3])
	fx.add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)
	if Game.shake_on():
		var tw := root.create_tween()
		for i in 6:
			tw.tween_property(root, "position", Vector2(randf_range(-6, 6), randf_range(-5, 5)), 0.03)
		tw.tween_property(root, "position", Vector2.ZERO, 0.05)


func _select(id: String) -> void:
	if id == selected:
		return
	selected = id
	Sfx.play("ui_hover", 0.0, 0.0)
	_refresh_info()


# ---------------- visual ----------------
func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for k in _flash.keys():
		_flash[k] -= delta * 1.6
		if _flash[k] <= 0.0:
			_flash.erase(k)
	canvas.queue_redraw()


func _refresh() -> void:
	if pts_label == null:
		return
	pts_label.text = "Nível %d   ·   Pontos: %d" % [Game.level, Game.skill_points]
	_refresh_info()
	canvas.queue_redraw()


func _refresh_info() -> void:
	if not data.has(selected):
		return
	var s: Array = data[selected]
	var st := _state(selected)
	var c: Color = TREES[s[2]].color
	(info_box.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(c, 0.9)
	if selected == "l_chamado":
		info_name.text = s[1]
	else:
		info_name.text = "%s   (%d/%d)" % [s[1], Game.talent(selected), s[6]]
	info_name.add_theme_color_override("font_color", c.lightened(0.3))
	info_desc.text = s[9]
	match st:
		"soon":
			info_req.text = "Em breve: esta habilidade chega numa próxima parte do jogo."
		"max":
			info_req.text = "Já é sua." if selected == "l_chamado" else "Nível máximo!"
		"locked":
			if Game.level < int(TIER_LEVEL[int(s[5])]):
				info_req.text = "Precisa do nível %d." % TIER_LEVEL[int(s[5])]
			else:
				info_req.text = "Aprenda antes a habilidade de onde este galho sai."
		_:
			info_req.text = "Custa 1 ponto. ENTER para aprender." if Game.skill_points > 0 \
				else "Sem pontos: suba de nível para ganhar mais."


func _link_lit(a: String, b: String) -> bool:
	return _learned(a) and _learned(b) and data[b][8]


func _draw_tree() -> void:
	var font := ThemeDB.fallback_font
	# a lua pulsa (mais forte quanto mais habilidades da LUA você tem)
	var lua_n := 0
	for s in SKILLS:
		if s[2] == "lua" and s[0] != "l_chamado" and Game.talent(s[0]) > 0:
			lua_n += 1
	var pulse := 0.5 + 0.5 * sin(_t * 1.6)
	var mc := _p(MOON)
	for i in 6:
		var mr := (70.0 + i * 16.0 + pulse * 8.0) * _scale / 1.674
		canvas.draw_circle(mc, mr, Color(0.75, 0.88, 1.0, (0.035 + 0.012 * lua_n) * (1.0 - i / 6.0)))
	# galhos de energia: linhas entre cada habilidade e a de onde ela sai
	for s in SKILLS:
		for par in s[4]:
			var a := _p(data[par][3])
			var b := _p(s[3])
			var c: Color = TREES[s[2]].color
			if _link_lit(par, s[0]):
				canvas.draw_line(a, b, Color(c, 0.25), 9.0)
				canvas.draw_line(a, b, Color(c, 0.9), 3.0)
				# pontos de energia correndo do tronco para fora
				var L := a.distance_to(b)
				var n := maxi(2, int(L / 34.0))
				for k in n:
					var u := fmod(_t * 0.55 + float(k) / n, 1.0)
					canvas.draw_circle(a.lerp(b, u), 3.5, Color(c.lightened(0.5), 0.9 * sin(u * PI)))
			else:
				var avail := _learned(par) and _state(s[0]) == "open"
				var dc := Color(c, 0.55 + 0.3 * pulse) if avail else Color(0.55, 0.58, 0.7, 0.35)
				_dashed(a, b, dc, 2.5 if avail else 2.0)
	# medalhões
	for s in SKILLS:
		var id: String = s[0]
		var pos := _p(s[3])
		var st := _state(id)
		var c: Color = TREES[s[2]].color
		var r := _radius(id) * 1.674
		var lv := Game.talent(id)
		var learned := _learned(id)
		if _flash.has(id + "_no"):
			pos.x += sin(_t * 70.0) * 5.0 * float(_flash[id + "_no"])
		# brilho em volta
		if learned:
			for i in 4:
				canvas.draw_circle(pos, r + 4 + i * 5 + pulse * 2, Color(c, 0.12 - i * 0.025))
		elif st == "open":
			canvas.draw_circle(pos, r + 6 + pulse * 6, Color(c, 0.10 + 0.12 * pulse))
		canvas.draw_circle(pos, r + 3, Color(0, 0, 0, 0.85))
		canvas.draw_circle(pos, r, Color(0.05, 0.045, 0.08, 1.0))
		# ícone
		var tex: Texture2D = icons[id]
		if id == "l_chamado":
			canvas.draw_circle(pos, r * 0.55, Color(0.9, 0.95, 1.0))
			canvas.draw_circle(pos + Vector2(r * 0.25, -r * 0.18), r * 0.48, Color(0.05, 0.045, 0.08))
		elif tex:
			var mod := Color.WHITE
			if st == "soon":
				mod = Color(0.25, 0.25, 0.3)
			elif not learned:
				mod = Color(0.45, 0.46, 0.55) if st == "open" else Color(0.3, 0.3, 0.36)
			var isz := r * 1.7
			canvas.draw_texture_rect(tex, Rect2(pos - Vector2(isz, isz) / 2.0, Vector2(isz, isz)), false, mod)
		else:
			canvas.draw_string(font, pos + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r),
				Color(0.4, 0.4, 0.5))
		# aro
		var ring := Color(0.32, 0.33, 0.42)
		if learned:
			ring = c
		elif st == "open":
			ring = c.lerp(Color(0.32, 0.33, 0.42), 0.5 - 0.5 * pulse)
		elif st == "soon":
			ring = Color(0.2, 0.2, 0.26)
		canvas.draw_arc(pos, r, 0, TAU, 48, ring, 3.0)
		canvas.draw_arc(pos, r - 4, 0, TAU, 48, Color(1, 1, 1, 0.25 if learned else 0.06), 1.0)
		if int(s[5]) == 4:   # suprema: anel duplo
			canvas.draw_arc(pos, r + 6, 0, TAU, 48, Color(1.0, 0.86, 0.5, 0.75 if s[8] else 0.25), 2.0)
		# pontos (bolinhas) embaixo
		var mx := int(s[6])
		if id != "l_chamado" and mx > 1:
			for k in mx:
				var dp := pos + Vector2((k - (mx - 1) / 2.0) * 9.0, r + 9)
				canvas.draw_circle(dp, 3.0, Color(0, 0, 0, 0.8))
				canvas.draw_circle(dp, 2.2, c if k < lv else Color(0.3, 0.3, 0.38))
		# seleção: aro girando e o nome em cima
		if id == selected:
			var a0 := _t * 2.2
			for k in 4:
				var aa := a0 + k * TAU / 4.0
				canvas.draw_arc(pos, r + 9, aa, aa + 0.9, 12, Color(1, 1, 1, 0.95), 2.0)
			var nm: String = s[1]
			var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var tp := pos + Vector2(-tw / 2.0, -r - 14)
			for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				canvas.draw_string(font, tp + o * 2, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0))
			canvas.draw_string(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
		# explosão de luz ao aprender
		if _flash.has(id):
			var f: float = _flash[id]
			canvas.draw_circle(pos, r + (1.0 - f) * 60.0, Color(c.lightened(0.4), f * 0.5))
			canvas.draw_arc(pos, r + (1.0 - f) * 90.0, 0, TAU, 48, Color(1, 1, 1, f), 3.0)


func _dashed(a: Vector2, b: Vector2, c: Color, w: float) -> void:
	var L := a.distance_to(b)
	if L <= 0.0:
		return
	var d := (b - a) / L
	var x := 0.0
	while x < L:
		canvas.draw_line(a + d * x, a + d * minf(x + 7.0, L), c, w)
		x += 13.0


# ---------------- controle ----------------
func _node_at(mp: Vector2) -> String:
	for s in SKILLS:
		if mp.distance_to(_p(s[3])) <= _radius(s[0]) * 1.674 + 6.0:
			return s[0]
	return ""


func _move_sel(dir: Vector2) -> void:
	var from := _p(data[selected][3])
	var best := ""
	var best_score := INF
	for s in SKILLS:
		if s[0] == selected:
			continue
		var v := _p(s[3]) - from
		var along := v.dot(dir)
		if along <= 4.0:
			continue
		var side := absf(v.cross(dir))
		var score := along + side * 2.2
		if score < best_score:
			best_score = score
			best = s[0]
	if best != "":
		_select(best)


func toggle() -> void:
	if visible:
		hide_tree()
	else:
		show_tree()


func show_tree() -> void:
	if get_tree().get_first_node_in_group("player") == null:
		return
	visible = true
	get_tree().paused = true
	_layout()
	_refresh()
	root.modulate.a = 0.0
	root.pivot_offset = root.size / 2.0
	root.scale = Vector2(1.04, 1.04)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, 0.35)
	tw.tween_property(root, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	Sfx.play("thunder", -20.0, 0.0)


func hide_tree() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			var p := get_tree().get_first_node_in_group("player")
			if p == null or bool(p.get("dead")) or (Game.cutscene and not visible):
				return
			get_viewport().set_input_as_handled()
			toggle()
			return
		if not visible:
			return
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_ESCAPE:
				hide_tree()
			KEY_LEFT, KEY_A:
				_move_sel(Vector2.LEFT)
			KEY_RIGHT, KEY_D:
				_move_sel(Vector2.RIGHT)
			KEY_UP, KEY_W:
				_move_sel(Vector2.UP)
			KEY_DOWN, KEY_S:
				_move_sel(Vector2.DOWN)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_buy(selected)
		return
	if not visible:
		return
	if event is InputEventMouseMotion:
		var id := _node_at(event.position)
		if id != "":
			_select(id)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _node_at(event.position)
		if id != "":
			_select(id)
			_buy(id)
