extends Node2D
## FLORESTA ALTA (2ª tela, continua o prólogo) — fase longa de exploração.
## Inimigos: gosmas (normais e grandes/roxas). Plataformas normais, pequenas,
## que se movem e que quebram; espinheiros no chão; cantos secretos atrás de folhagens
## e baús escondidos (moedas e XP).
## Novidades liberadas aqui: DASH no chão (K) e descer da plataforma (↓ + ESPAÇO).
## Chegando no fim (lado direito), a porta PortaRaizes leva para as Raízes Antigas (tela3).

const NEXT_SCENE := "res://scenes/tela3.tscn"   # (só usado por _finish, que hoje não é chamado)

# [x onde aparece, flag, texto]
const TIPS := [
	[-1000.0, "f2_tip_dash", "Aperte  K  para dar um DASH no chão\n(passa por dentro das gosmas)"],
	[-150.0, "f2_tip_slide", "Aperte  ↓  (ou S) para DESLIZAR no chão\ne passar por baixo dos troncos caídos"],
	[1050.0, "f2_tip_esp", "Cuidado com os ESPINHEIROS!\nUse as plataformas para atravessar"],
	[3500.0, "f2_tip_torre", "A torre de galhos sobe até as copas...\nAlto demais? Aperte  T  e vire LOBISOMEM: ele pula muito mais alto"],
	[7300.0, "f2_tip_bosque", "Bosque das Gosmas"],
]

var tip_layer: CanvasLayer
var tip: Label
var _tip_t := 0.0
var _leaving := false
var _safe_pos := Vector2.ZERO
var _safe_t := 0.0
var _respawning := false
var _cover: ColorRect


## MODO TESTE DA ESPADA: true = o jogo abre direto aqui, já com a espada e tudo liberado
## (pulo duplo, dash no ar e magias), perto das gosmas pra testar o combate.
## Para voltar ao normal: mude para false e, em Projeto > Configurações > Aplicação > Executar,
## volte a "Cena Principal" para res://scenes/menu.tscn.
const TESTE_ESPADA := true


func _ready() -> void:
	if TESTE_ESPADA and Game.next_spawn == "" and Game.pending_load.is_empty():
		Game.flags["has_double_jump"] = true
		Game.flags["has_air_dash"] = true
		Game.flags["has_magic"] = true
		for t in ["l_raio", "l_terra", "l_teleporte", "h_espada", "f_sangue", "f_uivo", "f_galope"]:
			Game.talents[t] = 1
		var pl := get_node_or_null("Player")
		if pl:
			pl.call_deferred("give_weapon", "espada")
	# o que ele já sabe do prólogo + o dash no chão (o dash no ar continua travado)
	var allowed := ["run", "jump", "attack", "transform", "dash", "slide"]
	if TESTE_ESPADA:
		allowed.append_array(["double_jump", "air_dash", "magic", "weapons", "swap", "throw"])
	if Game.has_double_jump():
		allowed.append("double_jump")   # ganho no chefe das Raízes Antigas
	if Game.flags.get("has_air_dash", false):
		allowed.append("air_dash")      # também ganho na Gosma Rainha
	if Game.flags.get("has_magic", false):
		allowed.append("magic")         # bênção da lua
	Game.lock_all_but(allowed)
	Game.place_player(self)
	_fix_camera()
	_make_decor()
	tip_layer = CanvasLayer.new()
	tip_layer.layer = 15
	add_child(tip_layer)
	tip = Game.make_label("", 26, Color(1.0, 0.88, 0.55))
	tip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tip.offset_top = 150
	tip.offset_bottom = 240
	tip.modulate.a = 0.0
	tip_layer.add_child(tip)
	_cover = ColorRect.new()
	_cover.color = Color(0, 0, 0, 1)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	tip_layer.add_child(_cover)
	var tw := create_tween()
	tw.tween_property(_cover, "color:a", 0.0, 1.0)
	if not Game.flags.get("f2_visto", false):
		Game.flags["f2_visto"] = true
		tw.tween_callback(func(): show_tip("FLORESTA ALTA\nExplore tudo e ache os baús escondidos", 5.0))
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		_safe_pos = p.global_position


## Plantas e pedrinhas no chão, de ponta a ponta (sempre iguais: semente fixa).
func _make_decor() -> void:
	var decos := [["deco_39", 212], ["deco_45", 227], ["deco_43", 218], ["deco_35", 198], ["deco_36", 205],
		["deco_40", 215], ["deco_44", 220], ["deco_25", 205], ["deco_37", 207], ["deco_46", 232]]
	var holder := Node2D.new()
	holder.name = "Decor"
	holder.modulate = Color(0.45, 0.5, 0.62, 1)
	holder.z_index = -3
	add_child(holder)
	move_child(holder, get_node("Plataformas").get_index())
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var x := -1450.0
	while x < 10450.0:
		var d: Array = decos[rng.randi() % decos.size()]
		var s := Sprite2D.new()
		s.texture = load("res://assets/forest/%s.png" % d[0])
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = false
		s.position = Vector2(x, float(d[1]))
		s.flip_h = rng.randf() < 0.5
		holder.add_child(s)
		x += rng.randf_range(140.0, 240.0)


func _fix_camera() -> void:
	var cam := get_node_or_null("Player/Camera2D") as Camera2D
	if cam:
		cam.limit_left = -1520
		cam.limit_right = 10520
		cam.limit_top = -1500     # deixa a câmera subir até as copas
		cam.limit_bottom = 374


func _process(delta: float) -> void:
	if _tip_t > 0.0:
		_tip_t -= delta
		tip.modulate.a = minf(1.0, tip.modulate.a + delta * 3.0)
	else:
		tip.modulate.a = maxf(0.0, tip.modulate.a - delta * 1.5)
	var p := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if p == null:
		return
	# dicas
	for t in TIPS:
		if not Game.flags.get(t[1], false) and p.global_position.x > t[0]:
			Game.flags[t[1]] = true
			Sfx.play("pickup", -4.0, 0.0)
			show_tip(t[2], 5.0)
	if not Game.flags.get("f2_tip_drop", false) and p.has_method("_on_platform") and p._on_platform():
		Game.flags["f2_tip_drop"] = true
		show_tip("Em cima da plataforma:\nsegure  ↓  e aperte  ESPAÇO  para descer", 5.0)
	_track_safe(p, delta)
	# a saída agora é a passagem (Porta) no fim da fase, que leva às Raízes Antigas


## Guarda o último lugar seguro (chão firme, longe dos espinhos, plataforma que não quebra/mexe).
var _last_p := Vector2.INF

func _track_safe(p: CharacterBody2D, delta: float) -> void:
	var jumped := p.global_position.distance_to(_last_p) > 12.0   # foi movido de repente (não andando)
	_last_p = p.global_position
	if _respawning or jumped or not p.is_on_floor() or absf(p.velocity.y) > 1.0:
		_safe_t = 0.0
		return
	# tem que ter chão firme logo embaixo dos pés
	var q := PhysicsRayQueryParameters2D.create(p.global_position, p.global_position + Vector2(0, 110))
	q.collision_mask = 1 | 8
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_safe_t = 0.0
		return
	_safe_t += delta
	if _safe_t < 0.25:
		return
	for i in p.get_slide_collision_count():
		var o := p.get_slide_collision(i).get_collider()
		if o is Node and o.is_in_group("plataformas") and str(o.get("tipo")) in ["movel", "quebra"]:
			return
	for e in get_tree().get_nodes_in_group("espinhos"):
		var ex: float = e.global_position.x
		var hw: float = float(e.get("largura")) * 0.5 + 90.0
		if absf(p.global_position.x - ex) < hw and absf(p.global_position.y + 81.0 - e.global_position.y) < 60.0:
			return
	_safe_pos = p.global_position


## Chamado pelos espinhos: tela escurece rápido e o herói volta pro lugar seguro.
func respawn_safe() -> void:
	if _respawning:
		return
	_respawning = true
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_cover, "color:a", 1.0, 0.18)
	tw.tween_callback(func():
		var p := get_tree().get_first_node_in_group("player") as CharacterBody2D
		if p and not p.get("dead"):
			p.global_position = _safe_pos
			p.velocity = Vector2.ZERO)
	tw.tween_interval(0.15)
	tw.tween_property(_cover, "color:a", 0.0, 0.3)
	tw.tween_callback(func(): _respawning = false)


func show_tip(text: String, secs: float) -> void:
	tip.text = text
	_tip_t = secs


func _finish() -> void:
	_leaving = true
	Game.flags["floresta2_done"] = true
	Game.locked = {}
	Game.cutscene = true
	var tw := create_tween()
	tw.tween_property(_cover, "color:a", 1.0, 1.2)
	tw.tween_callback(func():
		Game.cutscene = false
		Game.pending_load = {}
		get_tree().change_scene_to_file(NEXT_SCENE))
