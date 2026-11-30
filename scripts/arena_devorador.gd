extends Node2D
## ARENA DO DEVORADOR DA MATA (fim das Raízes Antigas)
## Roteiro: ele está DORMINDO no fundo da arena. Quando o herói chega perto:
##   portões fecham → música some → só o coração batendo → ele acorda e FALA
##   → urro + nome na tela → luta.
## Fase 2 (metade da vida): a arena APAGA, relâmpagos, só os olhos e o coração dele brilham.
## Vitória: últimas palavras, luz volta, baú + fragmento de vida, portões abrem.

@export var arena_l := 7000.0
@export var arena_r := 9300.0
@export var boss_path: NodePath = ^"Devorador"
@export var gate_l_path: NodePath = ^"PortaoEsq"
@export var gate_r_path: NodePath = ^"PortaoDir"

const FALAS_ACORDA := [
	["", "Hrrrrmmm..."],
	["???", "Quem... ousa... tocar na minha lâmina?"],
	["???", "Esta espada é o meu coração...\ne a corrente que me prende nesta forma."],
	["???", "Eu sinto... o cheiro da fera que dorme dentro de você."],
	["???", "Mil invernos eu dormi sob estas raízes.\nMil criaturas eu devorei."],
	["???", "Quer a espada?"],
	["???", "Então ARRANQUE-A... DO MEU CORPO!"],
]
const FALAS_POUPAR := [
	["Devorador", "Você... me poupou?"],
	["Devorador", "Há mil invernos ninguém me mostrava piedade..."],
	["Devorador", "Leve a minha lâmina, filho da noite.\nEu volto a dormir... e a floresta vai lembrar de você."],
]
const FALAS_MATAR := [
	["Devorador", "Então... é assim..."],
	["Devorador", "A lâmina é sua... mas a floresta... vai chorar..."],
]
const LB := 120.0   # altura das tarjas pretas de cinema
const FALA_FASE2 := "CHEGA DE BRINCAR!\nVenha... conhecer o ESCURO."
const FALAS_MORTE := [
	["Devorador", "Hrrk... impossível..."],
	["Devorador", "Termine logo com isso...\nou me deixe voltar a dormir..."],
]
@export var arvore_path: NodePath = ^"ArvoreSagrada"
var arvore
var _escolha := ""
var _escolha_ui: Control

var boss
var gate_l
var gate_r
var state := "esperando"     # esperando, intro, luta, fim
var _ui: CanvasLayer
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _box: PanelContainer
var _name: Label
var _text: Label
var _title: Label
var _sub: Label
var _flash: ColorRect
var _heart: AudioStreamPlayer
var _snore_t := 0.0
var _light: PointLight2D
var _lightning_t := 0.0
var _cm: CanvasModulate
var _cm_base := Color(1, 1, 1)
var _music_db := 0.0
var _skip := false
var _cine: Camera2D


func _ready() -> void:
	boss = get_node_or_null(boss_path)
	gate_l = get_node_or_null(gate_l_path)
	gate_r = get_node_or_null(gate_r_path)
	_cm = get_tree().current_scene.get_node_or_null("CanvasModulate") as CanvasModulate
	if _cm:
		_cm_base = _cm.color
	arvore = get_node_or_null(arvore_path)
	if Game.flags.get("boss_devorador", false):
		if boss:
			boss.queue_free()
		boss = null
		state = "fim"
		if arvore:
			arvore.estado_final(str(Game.flags.get("devorador_escolha", "poupou")) == "poupou", false)
		return
	# antes da luta o Devorador ainda É a árvore: fica escondido
	if boss and arvore:
		boss.visible = false
		arvore.global_position.x = boss.global_position.x
		arvore.espada_tocada.connect(_intro)
	_make_ui()
	_heart = AudioStreamPlayer.new()
	_heart.stream = _make_heartbeat()
	_heart.bus = "SFX"
	_heart.volume_db = -40.0
	add_child(_heart)
	if boss:
		boss.phase_two.connect(_on_phase_two)
		boss.defeated.connect(_on_defeated)
	# prepara os sons das magias aos poucos (evita travadinha na hora do golpe)
	var nomes := ["raiz", "carga", "disparo", "raio", "tronco", "pancada", "bicuda", "transformar"]
	for i in nomes.size():
		get_tree().create_timer(0.3 + i * 0.25).timeout.connect(func(): SonsChefe.stream(nomes[i]))


func _process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	if _light and is_instance_valid(_light):
		_light.global_position = p.global_position + Vector2(0, -40)
	match state:
		"esperando":
			# ronco: de vez em quando ele respira pesado (dá pra ouvir chegando perto)
			var d: float = 9999.0
			if boss:
				d = absf(p.global_position.x - boss.global_position.x)
			_snore_t -= delta
			if boss and _snore_t <= 0.0 and d < 1600.0:
				_snore_t = 3.2
				boss.growl("goblin_hurt", 0.25, lerpf(-2.0, -22.0, clampf(d / 1600.0, 0.0, 1.0)))
			# sem a árvore (cena antiga): começa ao entrar na arena
			if arvore == null and p.global_position.x > arena_l + 320.0 and p.global_position.x < arena_r - 200.0:
				_intro()
		"luta":
			if boss and boss.phase == 2:
				_lightning_t -= delta
				if _lightning_t <= 0.0:
					_lightning_t = randf_range(2.5, 5.5)
					_lightning()


# ===================== INTRODUÇÃO =====================
func _intro() -> void:
	state = "intro"
	Game.cutscene = true
	var p := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if p:
		p.velocity = Vector2.ZERO
	gate_l.close()
	gate_r.close()
	_lock_camera()
	# bicho pequeno que entrou junto na arena foge (não atrapalha a cena nem a luta)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == boss or not (e is Node2D):
			continue
		var ex: float = e.global_position.x
		if ex > arena_l - 500.0 and ex < arena_r + 40.0:   # inclui quem vinha correndo atrás de você
			e.queue_free()
	# música some, entra o coração
	if Sfx.get("music") and Sfx.music:
		_music_db = Sfx.music.volume_db
		create_tween().tween_property(Sfx.music, "volume_db", -60.0, 1.5)
	_heart.play()
	create_tween().tween_property(_heart, "volume_db", -6.0, 2.0)
	_letterbox(true)
	if arvore == null:
		# (cena antiga, sem a árvore) câmera desliza até a criatura dormindo
		_pan_to(boss.global_position.x, 2.0)
		await _wait(2.4)
		if _gone(): return
		Game.shake(5.0, 14)
		Sfx.play("branch_hit", -4.0, 0.0)
		await _wait(1.2)
		if _gone(): return
		boss.wake_up()
		await _wait(0.8)
		for f in FALAS_ACORDA:
			if _gone(): return
			await _say(f[0], f[1])
		if _gone(): return
		_hide_box()
	else:
		await _transformacao()
		if _gone(): return
	# URRO
	_heart.pitch_scale = 1.5
	boss.roar()
	_flash_screen(Color(0.6, 0.05, 0.05, 0.5), 0.6)
	await _wait(0.5)
	if _gone(): return
	await _title_card("O DEVORADOR DA MATA", "Aquele que dorme sob as raízes")
	if _gone(): return
	_letterbox(false)
	_pan_to(INF, 0.8)
	Game.cutscene = false
	state = "luta"
	boss.start_fight()
	_tocar_musica_chefe()


## Pegou a espada da Árvore Sagrada: a tela treme, a voz fala e a árvore vira o Devorador.
func _transformacao() -> void:
	_pan_to(boss.global_position.x, 1.0)
	Sfx.play("branch_hit", 0.0, 0.0)
	await _wait(0.6)
	if _gone(): return
	# a espada resiste: a terra treme e ela é arrancada pra cima
	Game.shake(10.0, 24)
	Sfx.play("thunder", -2.0, 0.0)
	_flash_screen(Color(0.7, 1.0, 0.75, 0.55), 0.7)
	arvore.arrancar_espada(boss.global_position + Vector2(0, -430))
	Vfx.play("onda_chao", boss.global_position + Vector2(0, -6), 4.0)
	await _wait(1.4)
	if _gone(): return
	for i in FALAS_ACORDA.size():
		if _gone(): return
		var f: Array = FALAS_ACORDA[i]
		if i >= FALAS_ACORDA.size() - 2:
			Game.shake(6.0 + i, 10)   # a voz vai ficando mais forte
			Sfx.play("branch_hit", -6.0, 0.2)
		await _say(f[0], f[1])
	if _gone(): return
	_hide_box()
	# TRANSFORMAÇÃO: a árvore treme, escurece e afunda; o Devorador sai de dentro dela
	_heart.pitch_scale = 1.3
	Sfx.play("thunder", 2.0, 0.0)
	SonsChefe.tocar(self, "transformar", 4.0)
	arvore.transformar(2.6)
	boss.visible = true
	boss.modulate = Color(0.0, 0.0, 0.0, 0.0)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(boss, "modulate", Color(0.25, 0.1, 0.1, 1.0), 1.2)
	tw.tween_property(boss, "modulate", Color(1, 1, 1, 1), 0.8)
	boss.wake_up()
	for i in 8:
		get_tree().create_timer(0.3 * i).timeout.connect(func():
			if is_inside_tree() and is_instance_valid(boss):
				Game.shake(9.0, 6)
				Vfx.play("poeira", boss.global_position + Vector2(randf_range(-160, 160), -20), randf_range(2.0, 3.2), randf() < 0.5)
				if i % 3 == 0:
					Vfx.play("impacto_chao", boss.global_position + Vector2(randf_range(-120, 120), -10), 2.2))
	await _wait(2.8)


# ===================== MÚSICA DO CHEFE =====================
## Coloque a música baixada em res://assets/music/ com um destes nomes:
const MUSICA_CHEFE := ["res://assets/music/chefe_devorador.ogg", "res://assets/music/chefe_devorador.mp3",
	"res://assets/music/chefe_devorador.wav"]
var _musica: AudioStreamPlayer


## Música: "Boss Battle #2 [Symphonic Metal]" de nene (OpenGameArt, CC0 = livre).
## Se existir chefe_devorador_intro.*, toca a abertura uma vez e depois o loop sem parar.
const MUSICA_INTRO := "res://assets/music/chefe_devorador_intro.wav"

func _tocar_musica_chefe() -> void:
	for caminho in MUSICA_CHEFE:
		if ResourceLoader.exists(caminho):
			var loop_s: AudioStream = load(caminho)
			_musica = AudioStreamPlayer.new()
			_musica.volume_db = -30.0
			_musica.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
			add_child(_musica)
			if ResourceLoader.exists(MUSICA_INTRO):
				_musica.stream = load(MUSICA_INTRO)
			else:
				_musica.stream = loop_s
			# terminou (abertura ou loop): toca o loop de novo, sem parar
			_musica.finished.connect(func():
				if _musica and is_instance_valid(_musica):
					_musica.stream = loop_s
					_musica.play())
			_musica.play()
			create_tween().tween_property(_musica, "volume_db", -4.0, 1.5)
			# o coração fica bem baixinho por baixo da música
			create_tween().tween_property(_heart, "volume_db", -22.0, 1.5)
			return


func _parar_musica_chefe() -> void:
	if _musica and is_instance_valid(_musica):
		var m := _musica
		_musica = null
		var tw := create_tween()
		tw.tween_property(m, "volume_db", -60.0, 2.5)
		tw.tween_callback(m.queue_free)


## Desloca a câmera do herói até x (INF = volta pro herói).
func _pan_to(x: float, secs: float) -> void:
	var cam := get_tree().current_scene.get_node_or_null("Player/Camera2D") as Camera2D
	if cam == null:
		return
	if _cine == null:
		_cine = Camera2D.new()
		add_child(_cine)
	if x != INF:
		_cine.zoom = cam.zoom
		_cine.limit_left = cam.limit_left
		_cine.limit_right = cam.limit_right
		_cine.limit_top = cam.limit_top
		_cine.limit_bottom = cam.limit_bottom
		_cine.global_position = cam.get_screen_center_position()
		_cine.make_current()
		var dest := Vector2(lerpf(_cine.global_position.x, x, 0.85), _cine.global_position.y)
		create_tween().tween_property(_cine, "global_position", dest, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		var tw := create_tween()
		tw.tween_property(_cine, "global_position", cam.get_screen_center_position(), secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(cam.make_current)


## Se o herói morrer no meio da luta a cena recarrega: devolve o volume da música.
func _exit_tree() -> void:
	if state != "esperando" and Sfx.get("music") and Sfx.music:
		Sfx.music.volume_db = _music_db


func _lock_camera() -> void:
	var cam := get_tree().current_scene.get_node_or_null("Player/Camera2D") as Camera2D
	if cam:
		cam.limit_left = int(arena_l - 40)
		cam.limit_right = int(arena_r + 40)


# ===================== FASE 2 =====================
func _on_phase_two() -> void:
	_flash_screen(Color(1, 1, 1, 0.8), 0.4)
	Sfx.play("thunder", 6.0, 0.0)
	_heart.pitch_scale = 2.0
	_heart.volume_db = -2.0
	if _cm:
		create_tween().tween_property(_cm, "color", Color(0.16, 0.14, 0.24), 1.2)
	boss.show_glow(true)
	_player_light(true)
	_lightning_t = 2.5
	_show_box("Devorador", FALA_FASE2)
	_type(FALA_FASE2)
	get_tree().create_timer(2.6).timeout.connect(_hide_box)


func _lightning() -> void:
	Sfx.play("thunder", -2.0, 0.15)
	_flash_screen(Color(0.85, 0.9, 1.0, 0.55), 0.25)
	if _cm:
		var tw := create_tween()
		tw.tween_property(_cm, "color", Color(0.75, 0.75, 0.95), 0.05)
		tw.tween_property(_cm, "color", Color(0.16, 0.14, 0.24), 0.5)


func _player_light(on: bool) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if on:
		if _light == null and p:
			_light = PointLight2D.new()
			_light.texture = _radial(256)
			_light.texture_scale = 2.6
			_light.energy = 0.0
			_light.color = Color(1.0, 0.92, 0.8)
			_light.global_position = p.global_position
			add_child(_light)
			create_tween().tween_property(_light, "energy", 0.9, 1.0)
	elif _light and is_instance_valid(_light):
		var l := _light
		_light = null
		var tw := create_tween()
		tw.tween_property(l, "energy", 0.0, 1.0)
		tw.tween_callback(l.queue_free)


func _radial(s: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = s
	t.height = s
	return t


# ===================== VITÓRIA =====================
func _on_defeated() -> void:
	state = "fim"
	_parar_musica_chefe()
	Game.flags["boss_devorador"] = true
	_heart.pitch_scale = 0.8
	create_tween().tween_property(_heart, "volume_db", -40.0, 3.0)
	await _wait(1.4)
	if not is_inside_tree(): return
	Game.cutscene = true
	_letterbox(true)
	for f in FALAS_MORTE:
		await _say(f[0], f[1])
	if not is_inside_tree(): return
	_hide_box()
	# ===== ESCOLHA: matar ou poupar =====
	_escolha = ""
	_menu_escolha()
	while _escolha == "":
		await get_tree().process_frame
		if not is_inside_tree(): return
	if _escolha_ui and is_instance_valid(_escolha_ui):
		_escolha_ui.queue_free()
	Game.flags["devorador_escolha"] = _escolha
	var poupou := _escolha == "poupou"
	if poupou:
		for f in FALAS_POUPAR:
			await _say(f[0], f[1])
	else:
		# golpe final
		Sfx.play("swing", 4.0, 0.0)
		_flash_screen(Color(1, 1, 1, 0.9), 0.4)
		Game.shake(14.0, 12)
		if boss and is_instance_valid(boss):
			Vfx.play("explosao", boss.global_position + Vector2(0, -160), 6.0)
		for f in FALAS_MATAR:
			await _say(f[0], f[1])
	if not is_inside_tree(): return
	_hide_box()
	if boss and is_instance_valid(boss):
		var tw: Tween = boss.create_tween()
		if poupou:
			# vira luz verde e volta pra dentro da terra
			tw.tween_property(boss, "modulate", Color(0.6, 1.4, 0.7, 0.0), 2.0)
		else:
			# vira pó
			tw.tween_property(boss, "modulate", Color(0.2, 0.25, 0.15, 0.0), 2.0)
		boss.show_glow(false)
	if arvore:
		arvore.estado_final(poupou, true)
	Game.shake(8.0, 10)
	if _cm:
		create_tween().tween_property(_cm, "color", _cm_base, 2.0)
	_player_light(false)
	await _wait(2.0)
	if not is_inside_tree(): return
	_heart.stop()
	if Sfx.get("music") and Sfx.music:
		create_tween().tween_property(Sfx.music, "volume_db", _music_db, 2.0)
	await _title_card("VITÓRIA", "Você poupou o Devorador da Mata" if poupou else "O Devorador da Mata foi derrotado")
	if not is_inside_tree(): return
	await _dar_espada()
	if not is_inside_tree(): return
	_letterbox(false)
	Game.cutscene = false
	gate_l.open()
	gate_r.open()
	var sc := get_tree().current_scene
	if sc.has_method("_fix_camera"):
		sc.call("_fix_camera")
	_spawn_loot()
	Game.autosave()


## Dois botões: MATAR / POUPAR.
func _menu_escolha() -> void:
	var cc := CenterContainer.new()
	cc.anchor_right = 1.0
	cc.anchor_bottom = 1.0
	cc.offset_top = -230
	_ui.add_child(cc)
	_escolha_ui = cc
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	cc.add_child(box)
	box.add_child(Game.make_label("O que você faz?", 30, Color(0.95, 0.9, 0.8)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 30)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(hb)
	var bm := Game.make_button("MATAR", func(): _escolha = "matou"; cc.queue_free())
	var bp := Game.make_button("POUPAR", func(): _escolha = "poupou"; cc.queue_free())
	hb.add_child(bm)
	hb.add_child(bp)
	box.add_child(Game.make_label("(nas duas escolhas você fica com a espada)", 16, Color(0.7, 0.7, 0.75)))
	bp.grab_focus()


## A espada desce do céu girando até o herói, que fica com ela.
func _dar_espada() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var luz := Sprite2D.new()
	var g := Image.create(16, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 16:
			var c := Color(0.92, 0.96, 1.0)
			if y < 14:
				c = Color(0.75, 0.6, 0.25) if (x > 3 and x < 12) else Color(0, 0, 0, 0)
			elif x < 6 or x > 9:
				c = Color(0, 0, 0, 0)
			elif x > 7:
				c = Color(0.55, 0.62, 0.75)
			if y == 14 and x > 0 and x < 15:
				c = Color(0.95, 0.82, 0.38)
			g.set_pixel(x, y, c)
	luz.texture = ImageTexture.create_from_image(g)
	luz.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	luz.scale = Vector2(3, 3)
	luz.flip_v = true
	luz.z_index = 10
	luz.global_position = p.global_position + Vector2(0, -600)
	get_parent().add_child(luz)
	Sfx.play("levelup", 0.0, 0.0)
	var tw := create_tween()
	tw.tween_property(luz, "rotation", TAU * 3.0, 1.4)
	tw.parallel().tween_property(luz, "global_position", p.global_position + Vector2(0, -40), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	luz.queue_free()
	_flash_screen(Color(0.85, 1.0, 0.85, 0.7), 0.5)
	Vfx.play("explosao", p.global_position + Vector2(0, -40), 2.5)
	if p.has_method("give_weapon"):
		p.give_weapon("espada")
	await _title_card("ESPADA DA MATA", "Agora você ataca com a espada  ( J )")


func _spawn_loot() -> void:
	var x: float = (arena_l + arena_r) * 0.5
	if boss and is_instance_valid(boss):
		x = boss.global_position.x
	x = clampf(x, arena_l + 300.0, arena_r - 300.0)
	var b := Node2D.new()
	b.set_script(load("res://scripts/chest.gd"))
	b.set("contents", Array(["coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin",
		"coin", "coin", "xp", "xp", "xp", "xp", "xp", "xp", "xp", "xp"], TYPE_STRING, "", null))
	b.set("chest_id", "t3_boss_devorador")
	b.position = Vector2(x, 280.0)
	get_parent().add_child(b)
	var f := Node2D.new()
	f.set_script(load("res://scripts/fragmento_vida.gd"))
	f.set("fragmento_id", "t3_f_devorador")
	f.position = Vector2(x + 140.0, 150.0)
	get_parent().add_child(f)
	if boss and is_instance_valid(boss):
		boss.queue_free()
		boss = null


# ===================== UI: tarjas, falas, título =====================
func _make_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 30
	add_child(_ui)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_flash)
	_bar_top = _bar(true)
	_bar_bot = _bar(false)
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = Color(0, 0, 0, 0)

	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 6
	sb.content_margin_bottom = 4
	_box.add_theme_stylebox_override("panel", sb)
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -470
	_box.offset_right = 470
	_box.offset_top = -LB
	_box.offset_bottom = 0
	_box.modulate.a = 0.0
	_ui.add_child(_box)
	var v := VBoxContainer.new()
	_box.add_child(v)
	_name = Game.make_label("", 18, Color(0.85, 0.25, 0.22))
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_name)
	_text = Game.make_label("", 24, Color(0.92, 0.88, 0.8))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(880, 60)
	v.add_child(_text)
	_title = Game.make_label("", 64, Color(0.8, 0.1, 0.1))
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.offset_left = -600
	_title.offset_right = 600
	_title.offset_top = -80
	_title.offset_bottom = 0
	_title.modulate.a = 0.0
	_ui.add_child(_title)
	_sub = Game.make_label("", 26, Color(0.75, 0.7, 0.65))
	_sub.set_anchors_preset(Control.PRESET_CENTER)
	_sub.offset_left = -600
	_sub.offset_right = 600
	_sub.offset_top = 0
	_sub.offset_bottom = 50
	_sub.modulate.a = 0.0
	_ui.add_child(_sub)


func _bar(top: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	r.anchor_top = 0.0 if top else 1.0
	r.anchor_bottom = 0.0 if top else 1.0
	r.offset_top = -LB if top else 0.0
	r.offset_bottom = 0.0 if top else LB
	_ui.add_child(r)
	return r


func _letterbox(on: bool) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bar_top, "offset_top", 0.0 if on else -LB, 0.6)
	tw.tween_property(_bar_top, "offset_bottom", LB if on else 0.0, 0.6)
	tw.tween_property(_bar_bot, "offset_top", -LB if on else 0.0, 0.6)
	tw.tween_property(_bar_bot, "offset_bottom", 0.0 if on else LB, 0.6)


func _show_box(who: String, _t: String) -> void:
	_name.text = who
	_text.text = ""
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.2)


func _hide_box() -> void:
	create_tween().tween_property(_box, "modulate:a", 0.0, 0.3)


## Escreve letra por letra (máquina de escrever). Retorna quando acabou.
func _type(t: String) -> void:
	_text.text = t
	_text.visible_characters = 0
	_skip = false
	var i := 0
	while i < t.length():
		if _skip:
			break
		i += 1
		_text.visible_characters = i
		var ch := t[i - 1]
		if ch != " " and ch != "\n" and i % 2 == 0:
			Sfx.play("step", -14.0, 0.25)
		var pausa := 0.035
		if ch in [".", "?", "!"]:
			pausa = 0.07 if (i < t.length() and t[i] == ".") else 0.25
		await get_tree().create_timer(pausa).timeout
		if not is_inside_tree():
			return
	_text.visible_characters = -1


var teste_pular_falas := false   # só para teste automático (MCP)

func _say(who: String, t: String) -> void:
	if teste_pular_falas:
		return
	_show_box(who, t)
	await _type(t)
	# espera o jogador apertar (ou passa sozinho depois de um tempo)
	var limite := 1.1 + t.length() * 0.02
	var tempo := 0.0
	_skip = false
	while tempo < limite and not _skip:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		tempo += get_process_delta_time()


func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if state in ["intro", "fim"] and k and k.pressed and not k.echo:
		if k.keycode in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_J, KEY_Z]:
			_skip = true


func _title_card(t: String, s: String) -> void:
	_title.text = t
	_sub.text = s
	_title.scale = Vector2(1.3, 1.3)
	_title.pivot_offset = Vector2(600, 40)
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(_title, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.6)
	tw.tween_property(_title, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 0.5)
	await tw.finished


func _flash_screen(c: Color, secs: float) -> void:
	_flash.color = c
	create_tween().tween_property(_flash, "color:a", 0.0, secs)


func _wait(s: float) -> void:
	if _gone():
		return
	await get_tree().create_timer(s).timeout


## A fase saiu da tela (morreu e recarregou, trocou de cena): para o roteiro.
func _gone() -> bool:
	return not is_inside_tree() or not is_instance_valid(boss)


# ===================== som do coração (gerado) =====================
func _make_heartbeat() -> AudioStreamWAV:
	var rate := 22050
	var n := rate      # 1 segundo = 1 batida (tum-TUM)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		for b in [[0.0, 0.7], [0.22, 1.0]]:
			var dt: float = t - b[0]
			if dt >= 0.0 and dt < 0.25:
				var env := exp(-dt * 18.0)
				var amp: float = b[1]
				v += sin(TAU * (48.0 + 30.0 * exp(-dt * 30.0)) * dt) * env * amp
		var s := int(clampf(v * 0.9, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w
