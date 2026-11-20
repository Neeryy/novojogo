extends CanvasLayer
## Autoload "SkillTree": árvore de habilidades (tecla H ou pelo menu de pausa).
## Três caminhos: MAGIA, DANO e CURA. Cada caminho tem 5 andares; para liberar um
## andar é preciso ter nível suficiente e pelo menos 1 ponto no andar de baixo.
## Habilidades marcadas "em breve" já aparecem na árvore (para o jogador ver o que vem
## por aí), mas só ficam disponíveis quando forem criadas no jogo.

const ICONS := "res://assets/ui/skill_icons.png"   # folha 8x8 de ícones de 32 px
const TIER_LEVEL := [1, 3, 6, 10, 15]                # nível do personagem para cada andar

# id, nome, andar (0-4), coluna dentro do caminho (-1 esquerda, 0 meio, 1 direita),
# máximo de pontos, ícone (coluna, linha), pronto?, descrição
const PATHS := [
	{
		"key": "magia", "name": "MAGIA", "color": Color(0.62, 0.66, 1.0),
		"skills": [
			["m_poder", "Poder Arcano", 0, 0, 3, Vector2i(0, 4), true,
				"Bola de fogo, raio e as magias de luz da dama ficam mais fortes.\n+1 de dano mágico por ponto."],
			["m_fluxo", "Fluxo de Mana", 1, -1, 3, Vector2i(6, 5), true,
				"As magias gastam menos mana.\n-6% de custo por ponto."],
			["m_reserva", "Reserva de Mana", 1, 1, 3, Vector2i(4, 4), true,
				"Aumenta a mana máxima.\n+10 de mana por ponto."],
			["m_gelo", "Estilhaço de Gelo", 2, -1, 1, Vector2i(0, 2), false,
				"NOVA MAGIA: dispara cristais de gelo que congelam os inimigos por alguns segundos."],
			["m_raio", "Corrente Elétrica", 2, 1, 1, Vector2i(7, 4), false,
				"NOVA MAGIA: um raio que pula de um inimigo para outro."],
			["m_meteoro", "Chuva de Meteoros", 3, 0, 1, Vector2i(0, 1), false,
				"NOVA MAGIA: meteoros de fogo caem do céu na área à frente."],
			["m_supremo", "Tempestade Arcana", 4, 0, 1, Vector2i(6, 4), false,
				"SUPREMA: por alguns segundos todas as magias custam zero de mana e ficam o dobro mais fortes."],
		],
	},
	{
		"key": "dano", "name": "DANO", "color": Color(1.0, 0.5, 0.38),
		"skills": [
			["d_forca", "Golpe Forte", 0, 0, 3, Vector2i(3, 0), true,
				"Socos, chutes e armas batem mais forte.\n+1 de dano por ponto."],
			["d_furia", "Fúria", 1, -1, 2, Vector2i(5, 0), true,
				"Raiva de batalha.\n+2 de dano corpo a corpo por ponto."],
			["d_critico", "Golpe Crítico", 1, 1, 3, Vector2i(6, 1), true,
				"Chance de causar dano em dobro.\n+10% de chance por ponto."],
			["d_arremesso", "Arremesso Certeiro", 2, -1, 2, Vector2i(0, 0), true,
				"A arma arremessada (tecla O) causa mais dano.\n+2 de dano por ponto."],
			["d_giro", "Corte Giratório", 2, 1, 1, Vector2i(2, 0), false,
				"NOVO GOLPE: gira com a arma acertando todos os inimigos em volta."],
			["d_investida", "Investida", 3, 0, 1, Vector2i(7, 0), false,
				"NOVO GOLPE: o dash vira um ataque que corta tudo no caminho."],
			["d_execucao", "Execução", 4, 0, 1, Vector2i(4, 1), false,
				"SUPREMO: um golpe final devastador que derruba inimigos com pouca vida na hora."],
		],
	},
	{
		"key": "cura", "name": "CURA", "color": Color(0.5, 1.0, 0.62),
		"skills": [
			["c_vida", "Vitalidade", 0, 0, 3, Vector2i(0, 7), true,
				"Corpo mais resistente.\n+1 de vida máxima por ponto."],
			["c_regen", "Regeneração", 1, -1, 3, Vector2i(2, 7), true,
				"Recupera vida sozinho com o tempo.\n+1 de vida a cada 20 s, 15 s, 10 s."],
			["c_pocao", "Alquimia", 1, 1, 2, Vector2i(7, 7), true,
				"As poções rendem mais.\n+1 de vida e +15 de mana por poção, por ponto."],
			["c_luz", "Luz Curativa", 2, -1, 1, Vector2i(4, 3), false,
				"NOVA MAGIA DA DAMA: uma luz que cura a vida dos dois personagens."],
			["c_escudo", "Escudo de Luz", 2, 1, 1, Vector2i(3, 7), false,
				"NOVA MAGIA: uma bolha de luz que bloqueia o próximo golpe."],
			["c_aura", "Aura Sagrada", 3, 0, 1, Vector2i(4, 7), false,
				"Enquanto estiver parado, uma aura recupera vida e mana devagar."],
			["c_renascer", "Renascer", 4, 0, 1, Vector2i(1, 7), false,
				"SUPREMA: ao morrer, volta à vida uma vez com metade da vida."],
		],
	},
]

const NODE := 60.0          # tamanho do círculo de cada habilidade
const COL_W := 330.0        # largura de cada caminho
const ROW_H := 84.0         # distância entre andares
const ROOT_Y := 360.0       # altura (dentro da árvore) do primeiro andar

var root: Control
var canvas: Control         # onde as linhas são desenhadas
var pts_label: Label
var info_name: Label
var info_desc: Label
var info_req: Label
var buy_btn: Button
var nodes := {}             # id -> {btn, pips, data, path}
var selected := ""
var icons_tex: Texture2D


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	icons_tex = load(ICONS)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := Game.make_panel(Vector2(1120, 636))
	center.add_child(panel)
	# título e pontos
	var title := Game.make_label("ÁRVORE DE HABILIDADES", 28, Color(0.88, 0.92, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(70, 26)
	title.size = Vector2(600, 36)
	panel.add_child(title)
	pts_label = Game.make_label("", 18, Color(1.0, 0.85, 0.4))
	pts_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pts_label.position = Vector2(560, 32)
	pts_label.size = Vector2(490, 26)
	panel.add_child(pts_label)
	# área da árvore
	canvas = Control.new()
	canvas.position = Vector2(65, 80)
	canvas.size = Vector2(990, 430)
	canvas.draw.connect(_draw_links)
	panel.add_child(canvas)
	for pi in PATHS.size():
		_build_path(pi)
	# caixa de informações embaixo
	var info := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.1, 0.85)
	sb.border_color = Color(0.5, 0.55, 0.8, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	info.add_theme_stylebox_override("panel", sb)
	info.position = Vector2(65, 516)
	info.size = Vector2(760, 86)
	info.custom_minimum_size = Vector2(760, 86)
	panel.add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	info.add_child(iv)
	info_name = Game.make_label("", 20, Color(1.0, 0.9, 0.6))
	info_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(info_name)
	info_desc = Game.make_label("", 14, Color(0.82, 0.85, 0.95))
	info_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(info_desc)
	info_req = Game.make_label("", 13, Color(1.0, 0.55, 0.5))
	info_req.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(info_req)
	buy_btn = Game.make_button("Aprender", func(): _buy(selected))
	buy_btn.position = Vector2(840, 516)
	buy_btn.custom_minimum_size = Vector2(215, 40)
	buy_btn.size = Vector2(215, 40)
	buy_btn.add_theme_font_size_override("font_size", 18)
	panel.add_child(buy_btn)
	var close := Game.make_button("Fechar (H)", hide_tree)
	close.position = Vector2(840, 562)
	close.custom_minimum_size = Vector2(215, 40)
	close.size = Vector2(215, 40)
	close.add_theme_font_size_override("font_size", 18)
	panel.add_child(close)
	Game.stats_changed.connect(_refresh)


# ---------------- montagem ----------------
func _node_pos(pi: int, tier: int, col: int) -> Vector2:
	# andar 0 embaixo (raiz) e o supremo em cima, como uma árvore crescendo
	var cx := pi * COL_W + COL_W / 2.0
	var y := ROOT_Y - tier * ROW_H
	return Vector2(cx + col * 92.0, y)


func _build_path(pi: int) -> void:
	var p: Dictionary = PATHS[pi]
	var head := Game.make_label(p.name, 24, p.color)
	head.position = Vector2(pi * COL_W, ROOT_Y + 46)   # nome do caminho embaixo da raiz
	head.size = Vector2(COL_W, 30)
	canvas.add_child(head)
	for s in p.skills:
		var pos := _node_pos(pi, s[2], s[3])
		var b := TextureButton.new()
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		var at := AtlasTexture.new()
		at.atlas = icons_tex
		at.region = Rect2(s[5].x * 32, s[5].y * 32, 32, 32)
		b.texture_normal = at
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.size = Vector2(NODE, NODE)
		b.position = pos - Vector2(NODE, NODE) / 2.0
		b.focus_mode = Control.FOCUS_ALL
		var id: String = s[0]
		b.pressed.connect(func(): _select(id); _buy(id))
		b.mouse_entered.connect(func(): _select(id))
		b.focus_entered.connect(func(): _select(id))
		canvas.add_child(b)
		var pips := Game.make_label("", 13, Color(1.0, 0.9, 0.55))
		pips.position = pos + Vector2(-50, NODE / 2.0 - 2)
		pips.size = Vector2(100, 18)
		canvas.add_child(pips)
		var nm := Game.make_label(s[1], 12, Color(0.8, 0.84, 0.95))
		nm.position = pos + Vector2(-70, -NODE / 2.0 - 18)
		nm.size = Vector2(140, 16)
		canvas.add_child(nm)
		nodes[id] = {"btn": b, "pips": pips, "data": s, "path": pi, "name": nm}


# ---------------- regras ----------------
func _tier_unlocked(pi: int, tier: int) -> bool:
	if Game.level < TIER_LEVEL[tier]:
		return false
	if tier == 0:
		return true
	for s in PATHS[pi].skills:
		if s[2] == tier - 1 and Game.talent(s[0]) > 0:
			return true
	return false


func _state(id: String) -> String:
	var n: Dictionary = nodes[id]
	var s: Array = n.data
	var lv := Game.talent(id)
	if not s[6]:
		return "soon"
	if lv >= int(s[4]):
		return "max"
	if not _tier_unlocked(n.path, s[2]):
		return "locked"
	return "open"


func _buy(id: String) -> void:
	if id == "" or not nodes.has(id):
		return
	if _state(id) != "open" or Game.skill_points <= 0:
		Sfx.play("ui_click", -10.0, 0.0)
		return
	Game.skill_points -= 1
	Game.talents[id] = Game.talent(id) + 1
	Game.stats_changed.emit()
	Sfx.play("levelup", -8.0, 0.0)
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("_apply_stats"):
		p._apply_stats()
		p._update_hud()
	# brilho no círculo comprado
	var b: Control = nodes[id].btn
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.3, 1.3), 0.08)
	tw.tween_property(b, "scale", Vector2.ONE, 0.15)
	_refresh()


func _select(id: String) -> void:
	selected = id
	_refresh_info()
	canvas.queue_redraw()


# ---------------- visual ----------------
func _refresh() -> void:
	if pts_label == null:
		return
	pts_label.text = "Nível %d   ·   Pontos para gastar: %d" % [Game.level, Game.skill_points]
	for id in nodes:
		var n: Dictionary = nodes[id]
		var st := _state(id)
		var lv := Game.talent(id)
		var mx := int(n.data[4])
		n.pips.text = ("◆".repeat(lv) + "◇".repeat(mx - lv)) if st != "soon" else "em breve"
		match st:
			"soon":
				n.btn.modulate = Color(0.28, 0.28, 0.35)
			"locked":
				n.btn.modulate = Color(0.45, 0.45, 0.55) if lv == 0 else Color(1, 1, 1)
			"max":
				n.btn.modulate = Color(1.15, 1.1, 0.9)
			_:
				n.btn.modulate = Color(1, 1, 1) if lv > 0 else Color(0.8, 0.82, 0.9)
		n.name.modulate = Color(1, 1, 1, 0.5 if st == "soon" else 1.0)
	_refresh_info()
	canvas.queue_redraw()


func _refresh_info() -> void:
	if selected == "" or not nodes.has(selected):
		info_name.text = "Escolha uma habilidade"
		info_desc.text = "Passe o mouse ou use as setas para ver os detalhes. Clique ou ENTER para aprender."
		info_req.text = ""
		buy_btn.disabled = true
		return
	var n: Dictionary = nodes[selected]
	var s: Array = n.data
	var st := _state(selected)
	info_name.text = "%s   (%d/%d)" % [s[1], Game.talent(selected), s[4]]
	info_desc.text = s[7]
	match st:
		"soon":
			info_req.text = "Ainda não disponível — esta habilidade chega numa próxima parte do jogo."
		"max":
			info_req.text = "Nível máximo!"
		"locked":
			var tier: int = s[2]
			if Game.level < TIER_LEVEL[tier]:
				info_req.text = "Precisa do nível %d." % TIER_LEVEL[tier]
			else:
				info_req.text = "Aprenda antes uma habilidade do andar de baixo deste caminho."
		_:
			info_req.text = "Custa 1 ponto." if Game.skill_points > 0 else "Sem pontos — suba de nível para ganhar mais."
	buy_btn.disabled = st != "open" or Game.skill_points <= 0


func _draw_links() -> void:
	# galhos ligando cada habilidade às do andar de baixo, coloridos se já liberados
	for pi in PATHS.size():
		var p: Dictionary = PATHS[pi]
		var col: Color = p.color
		for s in p.skills:
			if s[2] == 0:
				continue
			var a := _node_pos(pi, s[2], s[3])
			for s2 in p.skills:
				if s2[2] != s[2] - 1:
					continue
				var b := _node_pos(pi, s2[2], s2[3])
				var lit: bool = Game.talent(s2[0]) > 0 and s[6]
				var c := col if lit else Color(0.3, 0.32, 0.42)
				canvas.draw_line(b + Vector2(0, -NODE / 2.0), a + Vector2(0, NODE / 2.0 + 16), Color(0, 0, 0, 0.6), 7.0)
				canvas.draw_line(b + Vector2(0, -NODE / 2.0), a + Vector2(0, NODE / 2.0 + 16), c, 3.0)
		# moldura redonda de cada habilidade
		for s in p.skills:
			var pos := _node_pos(pi, s[2], s[3])
			var lv := Game.talent(s[0])
			var ring := col if lv > 0 else Color(0.35, 0.37, 0.5)
			if not s[6]:
				ring = Color(0.22, 0.22, 0.28)
			canvas.draw_circle(pos, NODE / 2.0 + 4, Color(0.03, 0.03, 0.08, 0.95))
			canvas.draw_arc(pos, NODE / 2.0 + 4, 0, TAU, 40, ring, 3.0)
			if s[2] == 4:   # supremas ganham um anel duplo dourado
				canvas.draw_arc(pos, NODE / 2.0 + 9, 0, TAU, 40, Color(1.0, 0.82, 0.4, 0.6 if s[6] else 0.25), 2.0)
			if s[0] == selected:
				canvas.draw_arc(pos, NODE / 2.0 + 12, 0, TAU, 40, Color(1, 1, 1, 0.9), 2.0)
	# andares: nível necessário na lateral
	for tier in 5:
		var y := ROOT_Y - tier * ROW_H
		canvas.draw_string(ThemeDB.fallback_font, Vector2(-58, y + 5), "Nv %d" % TIER_LEVEL[tier],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.65, 0.8, 0.8))


# ---------------- abrir / fechar ----------------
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
	_refresh()
	var first: Control = nodes["m_poder"].btn
	first.call_deferred("grab_focus")


func hide_tree() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	# a tecla H é tratada só aqui (abre e fecha); ESC fecha
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_H:
		var p := get_tree().get_first_node_in_group("player")
		if p == null or bool(p.get("dead")) or (Game.cutscene and not visible):
			return
		get_viewport().set_input_as_handled()
		toggle()
	elif event.keycode == KEY_ESCAPE and visible:
		get_viewport().set_input_as_handled()
		hide_tree()
