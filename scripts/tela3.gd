extends Node2D
## TELA 3 — RAÍZES ANTIGAS
## Entrada (volta pra Floresta Alta pela esquerda) com Altar da Lua.
## Corredor dos morcegos, parede rachada com fragmento de vida escondido,
## gosmas cuspidoras, poço de espinhos e um 2º altar antes do chefe.
## ARENA: a GOSMA RAINHA. Derrotou = ganha o PULO DUPLO (Pena do Corvo),
## que é o único jeito de subir o paredão da saída.
## Saída à direita: Floresta da Lua (main.tscn).

const ARENA_L := 4300.0
const ARENA_R := 5700.0
const TIPS := [
	[-1200.0, "t3_nome", "RAÍZES ANTIGAS"],
	[-700.0, "t3_altar", "Altares da Lua: aperte  E  para descansar.\nVocê volta pro último altar se cair em batalha."],
	[1350.0, "t3_rachada", "Essa parede lá em cima parece rachada..."],
	[5900.0, "t3_paredao", "Alto demais para um pulo só..."],
]

var tip_layer: CanvasLayer
var tip: Label
var _tip_t := 0.0
var _cover: ColorRect
var _fight := false
var boss: Node
@onready var gate_l: Node = $Arena/PortaoEsq
@onready var gate_r: Node = $Arena/PortaoDir


## MODO TESTE: true = o jogo já começa aqui, do lado do Altar 3, na porta da arena do Devorador.
## Para voltar ao normal: mude para false (e em Projeto > Configurações > Aplicação > Executar,
## volte a "Cena Principal" para res://scenes/menu.tscn).
const TESTE_COMECAR_NO_CHEFE := false


func _ready() -> void:
	var allowed := ["run", "jump", "attack", "transform", "dash", "slide"]
	if Game.has_double_jump() or TESTE_COMECAR_NO_CHEFE:
		allowed.append("double_jump")
	if Game.flags.get("has_air_dash", false) or TESTE_COMECAR_NO_CHEFE:
		allowed.append("air_dash")
	if Game.flags.get("has_magic", false):
		allowed.append("magic")   # bênção da lua
	Game.lock_all_but(allowed)
	var veio_de_fora: bool = Game.next_spawn != "" or str(Game.respawn.get("scene", "")) == scene_file_path
	Game.place_player(self)
	if TESTE_COMECAR_NO_CHEFE and not veio_de_fora:
		var pl := get_node_or_null("Player") as Node2D
		if pl:
			pl.global_position = Vector2(7120, 190)
		# modo teste: tira os bichos perto da porta da arena (senão eles pegam você parado)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Node2D and not e.is_in_group("boss") and absf(e.global_position.x - 7120.0) < 1400.0:
				e.queue_free()
		for t in TIPS:
			Game.flags[t[1]] = true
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
	create_tween().tween_property(_cover, "color:a", 0.0, 0.8)
	boss = get_node_or_null("Arena/GosmaRainha")
	if Game.flags.get("boss_gosma", false):
		if boss:
			boss.queue_free()
			boss = null
		if not Game.has_double_jump():   # venceu mas não pegou a pena: ela continua lá
			var r := Node2D.new()
			r.set_script(load("res://scripts/reliquia.gd"))
			r.global_position = Vector2((ARENA_L + ARENA_R) * 0.5, 150.0)
			add_child.call_deferred(r)
	elif boss:
		boss.defeated.connect(_on_boss_dead)


func _fix_camera() -> void:
	var cam := get_node_or_null("Player/Camera2D") as Camera2D
	if cam:
		cam.limit_left = -1520
		cam.limit_right = 9920
		cam.limit_top = -1100
		cam.limit_bottom = 374


func _make_decor() -> void:
	var decos := [["deco_39", 212], ["deco_45", 227], ["deco_43", 218], ["deco_35", 198], ["deco_36", 205],
		["deco_40", 215], ["deco_44", 220], ["deco_25", 205], ["deco_37", 207], ["deco_46", 232]]
	var holder := Node2D.new()
	holder.modulate = Color(0.40, 0.45, 0.56, 1)
	holder.z_index = -3
	add_child(holder)
	move_child(holder, get_node("Plataformas").get_index())
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var x := -1450.0
	while x < 9850.0:
		var d: Array = decos[rng.randi_range(0, decos.size() - 1)]
		var s := Sprite2D.new()
		s.texture = load("res://assets/forest/%s.png" % d[0])
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = false
		s.position = Vector2(x, float(d[1]))
		s.flip_h = rng.randf() < 0.5
		holder.add_child(s)
		x += rng.randf_range(150.0, 260.0)


func _process(delta: float) -> void:
	if _tip_t > 0.0:
		_tip_t -= delta
		tip.modulate.a = minf(1.0, tip.modulate.a + delta * 3.0)
	else:
		tip.modulate.a = maxf(0.0, tip.modulate.a - delta * 1.5)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	for t in TIPS:
		if not Game.flags.get(t[1], false) and p.global_position.x > t[0]:
			Game.flags[t[1]] = true
			show_tip(t[2], 4.5)
	# entrou na arena: fecha os portões e começa a luta
	if boss and not _fight and p.global_position.x > ARENA_L + 260.0 and p.global_position.x < ARENA_R - 100.0:
		_start_fight()


func _start_fight() -> void:
	_fight = true
	gate_l.close()
	gate_r.close()
	var cam := get_node_or_null("Player/Camera2D") as Camera2D
	if cam:
		cam.limit_left = int(ARENA_L - 40)
		cam.limit_right = int(ARENA_R + 40)
	Game.cutscene = true
	show_tip("GOSMA RAINHA\nSenhora das Raízes", 3.0)
	Sfx.play("thunder", 0.0, 0.0)
	Game.shake(10.0, 10)
	get_tree().create_timer(1.6).timeout.connect(func():
		Game.cutscene = false
		if boss:
			boss.start_fight())


func _on_boss_dead() -> void:
	Game.flags["boss_gosma"] = true
	gate_l.open()
	gate_r.open()
	_fix_camera()
	show_tip("A GOSMA RAINHA caiu!", 3.0)
	# a relíquia aparece no meio da arena
	var r := Node2D.new()
	r.set_script(load("res://scripts/reliquia.gd"))
	r.global_position = Vector2((ARENA_L + ARENA_R) * 0.5, 150.0)
	add_child(r)
	boss = null
	Game.autosave()


func show_tip(text: String, secs: float) -> void:
	tip.text = text
	_tip_t = secs


## Espinhos chamam isso: volta pro último chão seguro (aqui = início do trecho).
func respawn_safe() -> void:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if p == null or p.get("dead"):
		return
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_cover, "color:a", 1.0, 0.18)
	tw.tween_callback(func():
		# volta para antes do poço de espinhos mais próximo
		var best := Vector2(2700, 190)
		if p.global_position.x > 3900.0:
			best = Vector2(3950, 190)
		p.global_position = best
		p.velocity = Vector2.ZERO)
	tw.tween_interval(0.15)
	tw.tween_property(_cover, "color:a", 0.0, 0.3)
