extends CharacterBody2D
## Jogador do metroidvania.
## Controles:
##   Setas ou A/D = andar      | SHIFT segurado = correr
##   ESPAÇO / W / seta cima = pular (aperte de novo no ar = pulo duplo)
##   J / X / Z = atacar (soco -> soco cruzado -> chute; pode apertar devagar)
##   K = dash (no chão desliza e passa por baixo de plataformas; no ar 1 vez por pulo)

@export var speed: float = 150.0            # velocidade andando
@export var run_speed: float = 270.0        # velocidade correndo
@export var crouch_speed: float = 55.0      # velocidade rastejando
@export var prone_fps: float = 14.0         # velocidade da animação de deitar
@export var crawl_fps: float = 4.0          # velocidade do rastejar (troca entre 2 poses)
@export var jump_velocity: float = -600.0   # força do pulo
@export var double_jump_velocity: float = -520.0 # força do pulo duplo
@export var gravity: float = 1500.0
@export var attack_move_factor: float = 0.3 # quanto anda enquanto ataca
@export var dash_speed: float = 480.0       # velocidade do dash
@export var dash_time: float = 0.55         # duração do dash no chão (segundos)
@export var air_dash_time: float = 0.4      # duração do dash no ar
@export var stand_dash_time: float = 0.4   # duração do dash em pé (K)
@export var cast_fps: float = 10.0          # velocidade da animação de soltar magia
@export var fireball_scale: float = 1.0     # tamanho da bola de fogo
@export var beam_charge_min: float = 0.5    # segurar L esse tempo = raio em vez de bola
@export var charge_full: float = 1.0        # tempo pra carregar o raio no máximo
@export var beam_time: float = 1.2          # duração do raio
@export var ghost_interval: float = 0.035
@export var lady_walk_fps: float = 10.0     # dama: velocidade da animação andando
@export var lady_run_fps: float = 12.0      # dama: velocidade da animação correndo
@export var lady_speed: float = 110.0       # dama: velocidade andando
@export var lady_run_speed: float = 210.0   # dama: velocidade correndo
@export var lady_tint: Color = Color(0.93, 0.94, 1.0)  # luz da lua mais fraca (pele clara)   # rastro do dash (menor = mais sombras)
@export var jab_fps: float = 12.0          # velocidade do 1º soco (mão da frente)
@export var cross_fps: float = 12.0        # velocidade do 2º soco (mão de trás)
@export var flip_fps: float = 8.0          # velocidade do mortal do pulo duplo
@export var turn_fps: float = 12.0         # velocidade da animação de virar de frente
@export var kick_fps: float = 10.0         # velocidade do chute
@export var combo_grace: float = 0.7        # tempo pra apertar o próximo golpe depois que um termina
@export var idle_turn_time: float = 6.0     # segundos parado até virar de frente
@export var turn_fade: float = 0.45         # duração da virada suave

@export var glide_fall_speed: float = 70.0  # dama planando: velocidade máxima de queda
@export var glide_fps: float = 6.0          # dama planando: velocidade da animação
var gliding := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var front: Sprite2D = $FrontIdle
@onready var collider: CollisionShape2D = $CollisionShape2D

const FIST_COMBO := [&"attack", &"punch2", &"kick"]
const BRANCH_COMBO := [&"branch1", &"branch2"]
var COMBO: Array = FIST_COMBO   # troca para o galho quando pega um

var full_shape: CapsuleShape2D
var low_shape: CapsuleShape2D
var is_low := false

var attacking := false
var combo_step := 0
var combo_queued := false
var combo_timer := 0.0
var landing := false
var crouching := false
var dashing := false
var dash_timer := 0.0
var dash_dir := 1.0
var can_double_jump := true
var can_air_dash := true
var flipping := false
var was_on_floor := true
var idle_timer := 0.0
var facing_front := false
var _breath_t := 0.0
var ghost_timer := 0.0
var casting := false
var cast_fired := false
const FireballScript := preload("res://scripts/fireball.gd")
const FireBeamScript := preload("res://scripts/fire_beam.gd")
const CHARGE_POS := Vector2(-14.0, -4.0)    # entre as mãos no quadro de carregar
const HAND_POS := Vector2(53.0, -12.5)      # mãos esticadas
var l_down := false
var charging := false
var charge_t := 0.0
var beaming := false
var beam_t := 0.0
var charge_orb: AnimatedSprite2D
var man_frames: SpriteFrames
var lady_frames: SpriteFrames
var is_lady := false
# vida
@export var max_hp: int = 5
var hp := 5
var dead := false
var invuln := 0.0
var hurt_t := 0.0
@export var max_mana: float = 100.0
@export var mana_regen: float = 6.0        # mana recuperada por segundo
@export var fireball_cost: float = 12.0
@export var beam_cost: float = 30.0
var mana := 100.0
var hp_bar: TextureProgressBar
var mp_bar: TextureProgressBar
var hud_face: TextureRect
var hud_hp_text: Label
var hearts: Array[TextureRect] = []
var heart_full: Texture2D
var heart_empty: Texture2D
var man_tint := Color.WHITE
var xp_bar: TextureProgressBar
var lvl_label: Label
var coin_label: Label
var base_max_hp := 5
var base_max_mana := 100.0
var has_branch := false     # pegou um galho: ataca com ele
var near_pickup: Node = null
var kneeling := false


func _ready() -> void:
	full_shape = collider.shape as CapsuleShape2D
	low_shape = CapsuleShape2D.new()
	low_shape.radius = 14.0
	low_shape.height = 40.0
	sprite.animation_finished.connect(_on_animation_finished)
	# velocidade dos golpes (quadros por segundo; menor = mais lento)
	sprite.sprite_frames.set_animation_speed(&"attack", jab_fps)
	sprite.sprite_frames.set_animation_speed(&"punch2", cross_fps)
	sprite.sprite_frames.set_animation_speed(&"kick", kick_fps)
	sprite.sprite_frames.set_animation_speed(&"flip", flip_fps)
	# animações novas: agachar, andar agachado, virar de frente e parado de frente
	# deitar no chão (feito no PixelLab) e rastejar (último quadro + balanço por código)
	_set_anim(&"crouch", "prone_", 9, prone_fps, false)
	_set_anim(&"crawl", "prone_", 2, crawl_fps, true, 7)
	# dash em pé: passo da corrida (impulso) e segura a passada aberta
	var sf := sprite.sprite_frames
	if not sf.has_animation(&"dash"):
		sf.add_animation(&"dash")
	sf.clear(&"dash")
	sf.set_animation_loop(&"dash", false)
	sf.set_animation_speed(&"dash", 10.0)
	sf.add_frame(&"dash", load("res://assets/player/run_4.png"), 1.0)
	sf.add_frame(&"dash", load("res://assets/player/run_5.png"), 20.0)
	_set_anim(&"cast", "cast_", 6, cast_fps, false)   # soltar bola de fogo
	_set_anim(&"turn", "turn_", 8, turn_fps, false)
	_set_anim(&"front", "turn_", 1, 1.0, true, 7)
	_set_anim(&"hurt", "hurt_", 6, 12.0, false)       # tomando dano (Pixellab)
	_set_anim(&"pickup", "pickup_", 5, 8.0, false)    # pegar algo do chão (tecla E)
	_set_anim(&"kneel", "kneel_", 9, 6.0, false)         # cai de joelhos
	_set_anim(&"grieve", "kneel_", 2, 1.5, true, 7)      # chorando
	sprite.play("idle")
	# a cor azulada da lua fica só no corpo (não nos efeitos de fogo)
	sprite.modulate = modulate
	man_tint = modulate
	modulate = Color.WHITE
	# esfera de energia que cresce nas mãos ao segurar L
	var orb := SpriteFrames.new()
	orb.set_animation_speed(&"default", 18.0)
	for i in 16:
		orb.add_frame(&"default", load("res://assets/effects/orb_%d.png" % i))
	charge_orb = AnimatedSprite2D.new()
	charge_orb.sprite_frames = orb
	charge_orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	charge_orb.z_index = 1
	charge_orb.visible = false
	add_child(charge_orb)
	charge_orb.play()
	# personagens: TAB troca entre o rapaz e a dama de azul
	man_frames = sprite.sprite_frames
	lady_frames = _build_lady_frames()
	add_to_group("player")
	# camada própria do jogador: só colide com o cenário. Assim ele não empurra
	# nem é empurrado pelos inimigos, e o dash atravessa eles naturalmente.
	collision_layer = 2
	collision_mask = 1
	base_max_hp = max_hp
	base_max_mana = max_mana
	_apply_stats()
	hp = max_hp
	mana = max_mana
	# continuar de um jogo salvo
	if not Game.pending_load.is_empty():
		var d: Dictionary = Game.pending_load
		Game.pending_load = {}
		global_position = Vector2(float(d.get("x", global_position.x)), float(d.get("y", global_position.y)))
		hp = int(d.get("hp", max_hp))
		mana = float(d.get("mana", max_mana))
		if bool(d.get("lady", false)):
			_swap_character()
		has_branch = bool(d.get("branch", false))
	if has_branch:
		set_branch(true)
	_build_hud()


func _build_hud() -> void:
	# painel do personagem: rosto + barra de vida (vermelha) + barra de mana (azul)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.position = Vector2(10, 8)
	layer.add_child(root)
	# moldura do rosto (mesma moldura de ferro com cristais dos menus)
	var frame := _ninepatch("res://assets/ui/gen_panel2.png", 68, Vector2(160, 160))
	hud_face = TextureRect.new()
	hud_face.texture = load("res://assets/ui/portrait_man_hd.png")
	hud_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixels nítidos
	hud_face.position = Vector2(32, 32)
	root.add_child(frame)
	root.add_child(hud_face)
	hud_face.size = Vector2(96, 96)   # 2x exato do recorte (48px): máxima nitidez
	hud_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_face.stretch_mode = TextureRect.STRETCH_SCALE
	# uma única placa de ferro com as duas barras juntas (vida em cima, mana embaixo) + XP fininha
	# mesma moldura do rosto (ferro + cristais), em escala menor, encaixada atrás do rosto
	const PS := 0.55
	var plate := _ninepatch("res://assets/ui/gen_panel2.png", 68, Vector2(300, 110) / PS)
	plate.scale = Vector2(PS, PS)
	plate.position = Vector2(140, 25)
	root.add_child(plate)
	root.move_child(plate, 0)   # fica atrás da moldura do rosto: as duas parecem uma peça só
	var bx := 140.0 + 42.0
	hp_bar = _bar("res://assets/ui/gen_bar_hp.png", Vector2(bx, 25 + 40), Vector2(214, 11))
	root.add_child(hp_bar)
	mp_bar = _bar("res://assets/ui/gen_bar_mp.png", Vector2(bx, 25 + 54), Vector2(214, 8))
	root.add_child(mp_bar)
	xp_bar = _bar("res://assets/ui/gen_bar_mp.png", Vector2(bx, 25 + 66), Vector2(214, 4))
	xp_bar.tint_progress = Color(0.55, 1.0, 0.7)
	root.add_child(xp_bar)
	# nível e moedas embaixo da placa
	lvl_label = Label.new()
	lvl_label.position = Vector2(176, 138)
	lvl_label.add_theme_font_size_override("font_size", 16)
	lvl_label.add_theme_color_override("font_color", Color(0.75, 0.95, 0.85))
	lvl_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	lvl_label.add_theme_constant_override("outline_size", 5)
	root.add_child(lvl_label)
	var coin_icon := TextureRect.new()
	coin_icon.texture = load("res://assets/items/coin2_hud.png")
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.size = Vector2(18, 18)
	coin_icon.position = Vector2(330, 140)
	root.add_child(coin_icon)
	coin_label = Label.new()
	coin_label.position = Vector2(352, 138)
	coin_label.add_theme_font_size_override("font_size", 16)
	coin_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	coin_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	coin_label.add_theme_constant_override("outline_size", 5)
	root.add_child(coin_label)
	Game.stats_changed.connect(_update_hud)
	Game.leveled_up.connect(_on_level_up)
	_update_hud()


func _bar(fill: String, pos: Vector2, sz: Vector2) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	b.texture_under = load("res://assets/ui/gen_bar_bg.png")
	b.texture_progress = load(fill)
	b.nine_patch_stretch = true
	b.position = pos
	b.size = sz
	b.min_value = 0.0
	b.step = 0.0
	return b


func _on_level_up(lv: int) -> void:
	# sobe de nível: vida e mana enchem, aviso dourado e som
	_apply_stats()
	hp = max_hp
	mana = max_mana
	_update_hud()
	Sfx.play("levelup", -2.0, 0.0)
	var lbl := Label.new()
	lbl.text = "NÍVEL %d!\n+1 ponto de habilidade (H)" % lv
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.0))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.position = Vector2(-140, -200)
	lbl.size = Vector2(280, 60)
	lbl.z_index = 20
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", -260.0, 1.6)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 1.6).set_delay(0.8)
	tw.tween_callback(lbl.queue_free)


func use_item(item: String) -> void:
	# itens que saem do baú (ou dos inimigos)
	match item:
		"hp":
			var heal := 2 + Game.talent("c_pocao")          # Alquimia
			hp = mini(max_hp, hp + heal)
			_float_text("+%d vida" % heal, Color(1.0, 0.45, 0.45))
		"mp":
			var mp := 40.0 + 15.0 * Game.talent("c_pocao")
			mana = minf(max_mana, mana + mp)
			_float_text("+%d mana" % int(mp), Color(0.5, 0.75, 1.0))
		"heart":
			Game.flags["hearts"] = int(Game.flags.get("hearts", 0)) + 1
			_apply_stats()
			hp = max_hp
			_float_text("+1 VIDA MÁXIMA!", Color(1.0, 0.85, 0.4))
			Sfx.play("levelup", -4.0, 0.0)
	_update_hud()


func _float_text(txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = Vector2(-100, -170)
	lbl.size = Vector2(200, 30)
	lbl.z_index = 20
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", -210.0, 1.0)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 1.0).set_delay(0.5)
	tw.tween_callback(lbl.queue_free)


func _apply_stats() -> void:
	max_hp = base_max_hp + Game.bonus_hp() + int(Game.flags.get("hearts", 0))
	max_mana = base_max_mana + Game.bonus_mana()


func _ninepatch(tex: String, m: int, sz: Vector2) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = load(tex)
	n.patch_margin_left = m
	n.patch_margin_top = m
	n.patch_margin_right = m
	n.patch_margin_bottom = m
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.size = sz
	return n


func _make_bar(fill: String, pos: Vector2) -> TextureProgressBar:
	# moldura do botão (ferro + cristais) com a barra colorida dentro
	var holder := NinePatchRect.new()
	holder.texture = load("res://assets/ui/gen_button2.png")
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.patch_margin_left = 40
	holder.patch_margin_right = 40
	holder.patch_margin_top = 20
	holder.patch_margin_bottom = 20
	holder.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	holder.position = pos
	holder.size = Vector2(250, 46)
	var b := TextureProgressBar.new()
	b.texture_under = load("res://assets/ui/gen_bar_bg.png")
	b.texture_progress = load(fill)
	b.nine_patch_stretch = true
	b.position = Vector2(38, 15)
	b.size = Vector2(174, 16)
	b.min_value = 0.0
	b.step = 0.0
	holder.add_child(b)
	return b


func _update_hud() -> void:
	if hp_bar == null:
		return
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	mp_bar.max_value = max_mana
	mp_bar.value = mana
	xp_bar.max_value = Game.xp_needed()
	xp_bar.value = Game.xp
	lvl_label.text = "Nv %d%s" % [Game.level, ("  (+%d pts)" % Game.skill_points) if Game.skill_points > 0 else ""]
	coin_label.text = str(Game.coins)
	# rosto vai ficando machucado conforme a vida cai (hurt1 leve, hurt2 médio, hurt3 grave)
	var base := "res://assets/ui/portrait_lady_hd" if is_lady else "res://assets/ui/portrait_man_hd"
	var r := float(hp) / maxf(1.0, float(max_hp))
	var lvl := 0
	if r <= 0.25: lvl = 3
	elif r <= 0.5: lvl = 2
	elif r <= 0.75: lvl = 1
	var path := base + ".png"
	while lvl > 0:
		if ResourceLoader.exists(base + "_hurt%d.png" % lvl):
			path = base + "_hurt%d.png" % lvl
			break
		lvl -= 1
	hud_face.texture = load(path)


func take_damage(amount: int, from_x: float = INF) -> void:
	if dead or invuln > 0.0 or dashing:   # no dash atravessa os inimigos sem levar dano
		return
	hp = maxi(0, hp - amount)
	_update_hud()
	Sfx.play("player_hurt")
	Sfx.charge_stop()
	var who := "woman" if is_lady else "man"
	if hp <= 0:
		Sfx.play("die_" + who, 0.0, 0.0)
	else:
		Sfx.play("hurt_" + who, 0.0, 0.04)
	var push := -_facing()
	if from_x != INF and global_position.x != from_x:
		push = signf(global_position.x - from_x)
	velocity = Vector2(push * 260.0, -260.0)
	hurt_t = 0.45
	picking = false
	_stop_kneel()
	if hp > 0:
		sprite.play("hurt")
	invuln = 1.2
	# cancela o que estava fazendo
	attacking = false
	casting = false
	charging = false
	beaming = false
	dashing = false
	charge_orb.visible = false
	_set_low(false)
	if hp <= 0:
		dead = true
		sprite.modulate = Color(1, 0.4, 0.4)
		get_tree().create_timer(1.5).timeout.connect(get_tree().reload_current_scene)


func _queue_hit() -> void:
	# o golpe acerta um pouquinho depois de começar a animação
	Sfx.play("swing", -2.0 if combo_step == 2 else 0.0)
	var reach := 120.0 if combo_step == 2 else 95.0
	var dmg := 1
	var delay := 0.12
	if weapon_id != "":
		var w: Dictionary = Weapons.data(weapon_id)
		reach = float(w.get("reach", 120.0))
		dmg = int(w.get("damage", 1))
		var hd = w.get("hit_delay", 0.15)
		delay = float(hd[mini(combo_step, hd.size() - 1)]) if hd is Array else float(hd)
	var step := combo_step
	if weapon_id != "":
		get_tree().create_timer(maxf(0.0, delay - 0.03)).timeout.connect(func():
			if attacking and combo_step == step:
				_slash_trail(step))
	get_tree().create_timer(delay).timeout.connect(func():
		if attacking and combo_step == step:
			_melee_hit(reach, dmg))


func _melee_hit(reach: float, dmg := 1) -> void:
	# golpe corpo a corpo: acerta inimigos na frente
	var f := _facing()
	var hit_any := false
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = e.global_position.x - global_position.x
		var dy: float = absf(e.global_position.y - (global_position.y + 70.0))
		if signf(dx) == f and absf(dx) <= reach and dy < 110.0:
			var total := Game.melee_damage(dmg)
			if randf() < 0.1 * Game.talent("d_critico"):   # Golpe Crítico: dano em dobro
				total *= 2
				_float_text("CRÍTICO!", Color(1.0, 0.6, 0.3))
			e.take_damage(total, global_position.x)
			hit_any = true
	if hit_any and weapon_id != "":
		Sfx.play(str(Weapons.data(weapon_id).get("hit_sound", "branch_hit")), -4.0, 0.1)


func _set_anim(anim: StringName, prefix: String, count: int, fps: float, loop: bool, first := 0) -> void:
	var sf := sprite.sprite_frames
	if sf.has_animation(anim):
		sf.clear(anim)
	else:
		sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for i in range(first, first + count):
		sf.add_frame(anim, load("res://assets/player/%s%d.png" % [prefix, i]))


func _process(delta: float) -> void:
	# respiração parado (de lado e de frente); os pés ficam no chão
	_breath_t += delta
	var k := 1.0 + 0.02 * (0.5 + 0.5 * sin(_breath_t * 2.4))
	var side_k := k if sprite.animation in [&"idle", &"front"] else 1.0
	sprite.scale = Vector2(0.5, 0.5 * side_k)
	sprite.position.x = 0.0
	sprite.position.y = 54.0 - 118.0 * sprite.scale.y
	front.scale = Vector2(0.5, 0.5 * k)
	front.position.y = 54.0 - 118.0 * front.scale.y
	_process_wolf()


func _facing() -> float:
	return -1.0 if sprite.flip_h else 1.0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if (dead or hurt_t > 0.0 or Game.cutscene) and key.pressed:
		return
	if key.pressed and not key.echo:
		# prólogo/tutorial: só deixa usar o que já foi liberado (Game.locked)
		var act := _key_action(key.keycode)
		if act != "" and Game.is_locked(act):
			return
		if transforming:
			return   # no meio da transformação não faz nada
		if is_wolf and act in ["attack", "dash", "magic", "swap", "throw", "weapons", "slide"]:
			return   # lobisomem ainda não tem essas animações
		match key.keycode:
			KEY_T:
				_try_transform()
			KEY_SPACE, KEY_UP, KEY_W:
				_try_jump()
			KEY_J, KEY_X, KEY_Z:
				_try_attack()
			KEY_K:
				_try_dash(false)
			KEY_L:
				l_down = true
				_try_cast()
			KEY_TAB:
				_swap_character()
			KEY_E:
				_try_pickup()
			KEY_O:
				_try_throw()
			KEY_I, KEY_U:
				if is_lady:
					_try_light("pillar")   # coluna de luz que cai do céu no inimigo
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_select_slot(key.keycode - KEY_1)
			KEY_DOWN, KEY_S:
				if is_on_floor():
					_try_dash(true)
	elif not key.pressed:
		if key.keycode == KEY_L:
			l_down = false
		if key.keycode in [KEY_SPACE, KEY_UP, KEY_W] and velocity.y < 0.0 and not flipping:
			velocity.y *= 0.5


func _key_action(k: int) -> String:
	match k:
		KEY_SPACE, KEY_UP, KEY_W: return "jump"
		KEY_J, KEY_X, KEY_Z: return "attack"
		KEY_K: return "dash"
		KEY_L, KEY_I, KEY_U: return "magic"
		KEY_TAB: return "swap"
		KEY_O: return "throw"
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: return "weapons"
		KEY_DOWN, KEY_S: return "slide"
		KEY_T: return "transform"
	return ""


func _try_jump() -> void:
	if attacking or dashing or is_low or casting:
		return
	if not is_on_floor() and Game.is_locked("double_jump"):
		return
	if is_on_floor():
		velocity.y = jump_velocity
		landing = false
		crouching = false
		Sfx.play("jump")
		Sfx.dust(get_parent(), _feet(), 1.0, false)
	elif can_double_jump:
		can_double_jump = false
		velocity.y = double_jump_velocity
		Sfx.play("air_step")
		Sfx.air_step(get_parent(), _feet())
		flipping = true
		sprite.play("flip")


var picking := false

func _try_pickup() -> void:
	# abaixa e pega algo do chão (galho)
	if picking or attacking or dashing or casting or not is_on_floor() or Game.cutscene:
		return
	if near_pickup == null or not is_instance_valid(near_pickup) \
			or absf(near_pickup.global_position.x - global_position.x) > 75.0:
		return
	if near_pickup.has_method("open"):   # baú: abre na hora
		near_pickup.open()
		near_pickup = null
		return
	picking = true
	landing = false
	_stop_kneel()
	sprite.flip_h = near_pickup.global_position.x < global_position.x
	if is_lady:
		_grab_branch()   # a dama ainda não tem animação de pegar
		picking = false
	else:
		sprite.play("pickup")


func _grab_branch() -> void:
	if near_pickup and is_instance_valid(near_pickup):
		near_pickup.take()
	near_pickup = null
	set_branch(true)


func set_branch(on: bool) -> void:
	has_branch = on
	if on and not owned_weapons.has("branch"):
		owned_weapons.append("branch")
	equip_weapon("branch" if on else "")


## armas que ele já tem: tecla 1 = mãos, 2 = primeira arma, 3 = segunda...
var owned_weapons: Array = [""]


func _select_slot(slot: int) -> void:
	if slot >= owned_weapons.size() or attacking or casting or picking:
		return
	var id: String = owned_weapons[slot]
	if id == weapon_id:
		return
	_stop_kneel()
	equip_weapon(id)
	Sfx.play("pickup", -6.0, 0.05)
	var lbl := Label.new()
	lbl.text = "Mãos" if id == "" else str(Weapons.data(id).get("name", id))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = Vector2(-80, -150)
	lbl.size = Vector2(160, 30)
	lbl.z_index = 20
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", -180.0, 0.9)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tw.tween_callback(lbl.queue_free)


var weapon_id := ""
var weapon_frames: SpriteFrames


func equip_weapon(id: String) -> void:
	# troca a arma: monta as animações do rapaz segurando ela (parado, andando,
	# correndo, pulando e o combo de golpes) a partir do catálogo Weapons
	if id != "" and (not Weapons.has(id) or Weapons.count(id, "idle") == 0):
		id = ""
	weapon_id = id
	combo_step = 0
	if id == "":
		weapon_frames = null
		COMBO = FIST_COMBO
	else:
		weapon_frames = _build_weapon_frames(id)
	_refresh_combo()
	if not is_lady:
		var anim := sprite.animation
		sprite.sprite_frames = _man_set()
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)


func _refresh_combo() -> void:
	# a dama ainda luta com os punhos; o rapaz usa os golpes da arma equipada
	if weapon_frames and not is_lady:
		COMBO = []
		var k := 1
		while weapon_frames.has_animation(StringName("w%d" % k)):
			COMBO.append(StringName("w%d" % k))
			k += 1
	else:
		COMBO = FIST_COMBO
	combo_step = 0


func _man_set() -> SpriteFrames:
	return weapon_frames if weapon_frames else man_frames


func _build_weapon_frames(id: String) -> SpriteFrames:
	var w: Dictionary = Weapons.data(id)
	var sf: SpriteFrames = man_frames.duplicate()
	for pair in [["idle", "idle"], ["walk", "walk"], ["run", "run"]]:
		var n := Weapons.count(id, pair[1])
		if n == 0 or not sf.has_animation(pair[0]):
			continue
		sf.clear(pair[0])
		for i in n:
			sf.add_frame(pair[0], Weapons.frame(id, pair[1], i))
	# pulo e queda: usa os quadros do ar do "Jumping" (subindo / caindo)
	var nj := Weapons.count(id, "jump")
	if nj >= 6 and bool(w.get("custom_jump", false)):   # por padrão usa o pulo normal
		for pair in [["jump", [2, 3]], ["fall", [4, 5]]]:
			if not sf.has_animation(pair[0]):
				continue
			var keep := sf.get_frame_count(pair[0])
			sf.clear(pair[0])
			for i in maxi(keep, 1):
				sf.add_frame(pair[0], Weapons.frame(id, "jump", pair[1][mini(int(float(i) * 2.0 / float(maxi(keep, 1))), 1)]))
	# pulo normal refeito segurando a arma (8 quadros = subir 3, cair 3, pousar 2);
	# o segundo pulo (cambalhota) continua o mesmo
	if Weapons.count(id, "rjump") >= 8:
		for part in [["jump", 0], ["fall", 3], ["land", 6]]:
			var an: StringName = StringName(part[0])
			if not sf.has_animation(an):
				continue
			var durs: Array = []
			for i in sf.get_frame_count(an):
				durs.append(sf.get_frame_duration(an, i))
			sf.clear(an)
			for i in durs.size():
				sf.add_frame(an, Weapons.frame(id, "rjump", int(part[1]) + i), durs[i])
	# combo de golpes
	var combo: Array = w.get("combo", [])
	for k in combo.size():
		var an := StringName("w%d" % (k + 1))
		if not sf.has_animation(an):
			sf.add_animation(an)
		sf.clear(an)
		sf.set_animation_loop(an, false)
		sf.set_animation_speed(an, float(w.get("attack_fps", 14.0)))
		var entry = combo[k]
		if entry is String:   # nome da animação: usa todos os quadros dela
			for i in Weapons.count(id, entry):
				sf.add_frame(an, Weapons.frame(id, entry, i))
		else:                 # lista de quadros do "attack"
			for fi in entry:
				sf.add_frame(an, Weapons.frame(id, "attack", int(fi)))
	# brincando com a arma quando fica parado muito tempo
	var nw := Weapons.count(id, "widle")
	if nw > 0:
		if not sf.has_animation(&"widle"):
			sf.add_animation(&"widle")
		sf.clear(&"widle")
		sf.set_animation_loop(&"widle", false)
		sf.set_animation_speed(&"widle", 7.0)
		var hold: Dictionary = w.get("widle_hold", {})
		for i in nw:
			sf.add_frame(&"widle", Weapons.frame(id, "widle", i), float(hold.get(i, 1.0)))
	# arremessar a arma
	var nt := Weapons.count(id, "throw")
	if nt > 0:
		if not sf.has_animation(&"wthrow"):
			sf.add_animation(&"wthrow")
		sf.clear(&"wthrow")
		sf.set_animation_loop(&"wthrow", false)
		sf.set_animation_speed(&"wthrow", 14.0)
		for i in nt:
			sf.add_frame(&"wthrow", Weapons.frame(id, "throw", i))
	return sf


func _slash_trail(step: int) -> void:
	# rastro em arco do golpe (deixa o movimento da arma mais fluido)
	var w: Dictionary = Weapons.data(weapon_id)
	var col: Color = w.get("trail", Color.WHITE)
	var f := _facing()
	var line := Line2D.new()
	line.width = 10.0
	line.default_color = col
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.85))
	line.gradient = g
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = mat
	# o arco termina exatamente onde o golpe alcança (mesmo alcance do dano)
	var r := float(w.get("reach", 120.0)) - 10.0
	var c := Vector2(10.0 * f, 30.0)
	# golpe 1 = corte reto pra frente; golpe 2 = de cima pra baixo
	var a0 := -0.7 if step == 0 else -1.5
	var a1 := 0.35 if step == 0 else 1.0
	for i in 9:
		var a := lerpf(a0, a1, i / 8.0)
		line.add_point(c + Vector2(cos(a) * r * f, sin(a) * r * 0.8))
	line.z_index = 2
	add_child(line)
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.18)
	tw.parallel().tween_property(line, "width", 2.0, 0.18)
	tw.tween_callback(line.queue_free)


var throwing := false

func _try_throw() -> void:
	# arremessa a arma nos inimigos (ela cai no chão e dá pra pegar de novo)
	if is_lady or weapon_id == "" or attacking or dashing or casting or picking or throwing:
		return
	if not sprite.sprite_frames.has_animation(&"wthrow"):
		return
	_stop_kneel()
	throwing = true
	attacking = true
	landing = false
	var id := weapon_id
	var w: Dictionary = Weapons.data(id)
	sprite.play("wthrow")
	Sfx.play("swing", 0.0, 0.05)
	var f := _facing()
	var rel := float(w.get("throw_release", 3)) / 14.0
	get_tree().create_timer(rel).timeout.connect(func():
		if dead:
			return
		var p := Node2D.new()
		p.set_script(load("res://scripts/thrown_weapon.gd"))
		p.set("weapon_id", id)
		p.set("direction", f)
		p.set("damage", Game.melee_damage(int(w.get("throw_damage", 2))) + 2 * Game.talent("d_arremesso"))
		p.global_position = to_global(Vector2(40.0 * f, -20.0))
		get_parent().add_child(p)
		owned_weapons.erase(id)
		if id == "branch":
			has_branch = false)


func _try_attack() -> void:
	if dashing or picking:
		return
	if is_lady:
		_try_light("bolt")   # a dama não bate: o botão de ataque solta magia de luz
		return
	_stop_kneel()
	if attacking:
		if combo_step < COMBO.size() - 1:
			combo_queued = true
		return
	attacking = true
	landing = false
	crouching = false
	combo_queued = false
	if combo_timer > 0.0 and combo_step < COMBO.size() - 1:
		combo_step += 1   # continua o combo mesmo apertando devagar
	else:
		combo_step = 0
	combo_timer = 0.0
	sprite.play(COMBO[combo_step])
	_queue_hit()


## Começa ajoelhado no chão (pose de quando fica parado muito tempo). Usado no início do prólogo.
## (fica pendente até ele estar parado no chão; aí já entra direto na pose final, sem a animação de cair)
var _kneel_pending := false

func start_kneeling() -> void:
	if is_lady:
		return
	_kneel_pending = true
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"grieve"):
		sprite.play("grieve")


func _build_lady_frames() -> SpriteFrames:
	# Copia todas as animações do rapaz (mesmo tempo e quantidade de quadros,
	# pra lógica do jogo não mudar) trocando as imagens pelas da dama.
	# Ela só tem parado/andando/correndo; o resto usa uma pose parecida por enquanto.
	var p := "res://assets/lady/lady_%s.png"
	var side: Texture2D = load(p % "idle_side")
	var front_tex: Texture2D = load(p % "idle_front")
	var walk: Array[Texture2D] = []
	var run: Array[Texture2D] = []
	# andar/correr feitos no Pixellab como personagem (esqueleto), igual ao rapaz
	for i in 8:
		walk.append(load(p % ("walkT_%d" % i)))
		run.append(load(p % ("runT_%d" % i)))
	var sf := SpriteFrames.new()
	for anim in man_frames.get_animation_names():
		if not sf.has_animation(anim):
			sf.add_animation(anim)
		sf.set_animation_loop(anim, man_frames.get_animation_loop(anim))
		sf.set_animation_speed(anim, man_frames.get_animation_speed(anim))
		match anim:
			&"walk":
				sf.set_animation_speed(anim, lady_walk_fps)
				for t in walk: sf.add_frame(anim, t)
			&"run":
				sf.set_animation_speed(anim, lady_run_fps)
				for t in run: sf.add_frame(anim, t)
			_:
				var n := man_frames.get_frame_count(anim)
				for i in n:
					var t: Texture2D = side
					if anim == &"front" or (anim == &"turn" and i == n - 1):
						t = front_tex
					elif anim in [&"jump", &"fall", &"flip"]:
						# pulo, queda e segundo pulo (vestido abrindo) próprios da dama
						t = load(p % ("%s_%d" % [anim, i]))
					elif anim in [&"dash", &"slide"]:
						t = run[2]
					sf.add_frame(anim, t, man_frames.get_frame_duration(anim, i))
	# planar: vestido cheio de ar (segurar ESPAÇO depois do segundo pulo)
	sf.add_animation(&"glide")
	sf.set_animation_loop(&"glide", true)
	sf.set_animation_speed(&"glide", glide_fps)
	for i in 4:
		sf.add_frame(&"glide", load(p % ("glide_%d" % i)))
	# escorregar no chão (passa por baixo das coisas) — feito no Pixellab
	if ResourceLoader.exists(p % "slide_0") and sf.has_animation(&"slide"):
		sf.clear(&"slide")
		var sd := [1.0, 1.0, 2.5, 2.5, 1.5, 1.0]
		for i in 6:
			sf.add_frame(&"slide", load(p % ("slide_%d" % i)), sd[i])
	# poses de magia de luz + brincando com o gatinho de luz
	for a in [["l_bolt", "bolt", 18.0, false], ["l_nova", "nova", 16.0, false],
			["l_pillar", "pillar", 14.0, false], ["l_cat", "cat", 6.0, false],
			["l_play", "play", 7.0, false], ["l_toss", "toss", 8.0, false],
			["l_pet", "pet", 4.0, false], ["l_hug", "hug", 4.0, false]]:
		if not ResourceLoader.exists(p % (a[1] + "_0")):
			continue
		var an := StringName(a[0])
		if not sf.has_animation(an):
			sf.add_animation(an)
		sf.clear(an)
		sf.set_animation_speed(an, a[2])
		sf.set_animation_loop(an, a[3])
		var i := 0
		while ResourceLoader.exists(p % ("%s_%d" % [a[1], i])):
			sf.add_frame(an, load(p % ("%s_%d" % [a[1], i])))
			i += 1
	return sf


func _swap_character() -> void:
	if attacking or casting or dashing or charging or beaming:
		return
	is_lady = not is_lady
	var anim := sprite.animation
	var fr := sprite.frame
	sprite.sprite_frames = lady_frames if is_lady else _man_set()
	_refresh_combo()
	sprite.modulate = lady_tint if is_lady else man_tint
	if not sprite.sprite_frames.has_animation(anim):
		anim = &"fall"   # o rapaz não tem a animação de planar
	sprite.play(anim)
	_update_hud()   # troca o rosto no painel
	sprite.frame = mini(fr, sprite.sprite_frames.get_frame_count(anim) - 1)


## magias de luz da dama: [custo de mana, dano base, quando solta (s), duração da pose (s)]
const LIGHT := {
	"bolt": [8.0, 2, 0.20, 0.50],
	"nova": [22.0, 2, 0.37, 0.56],
	"pillar": [30.0, 4, 0.36, 0.64],
}
const LightScript := preload("res://scripts/light_magic.gd")


func _try_light(kind: String) -> void:
	if casting or attacking or dashing or picking or not LIGHT.has(kind):
		return
	var info: Array = LIGHT[kind]
	var cost: float = float(info[0]) * Game.mana_cost_mult()
	if mana < cost:
		return
	_stop_kneel()
	mana -= cost
	_update_hud()
	casting = true
	landing = false
	var anim := StringName("l_" + kind)
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
	Sfx.play("ui_click" if kind == "bolt" else "levelup", -8.0, 0.1)
	var f := _facing()
	get_tree().create_timer(float(info[2])).timeout.connect(func():
		if dead:
			return
		var m := Node2D.new()
		m.set_script(LightScript)
		m.set("kind", kind)
		m.set("direction", f)
		m.set("damage", int(info[1]) + int(float(Game.skills.get("arcano", 0)) / 2.0) + Game.talent("m_poder"))
		match kind:
			"bolt":
				m.global_position = to_global(Vector2(45.0 * f, -10.0))
			"nova":
				m.global_position = global_position
			"pillar":
				m.global_position = Vector2(_pillar_target_x(f), global_position.y)
		get_parent().add_child(m))
	get_tree().create_timer(float(info[3])).timeout.connect(func():
		if casting and is_lady:
			casting = false
			sprite.play("idle"))


var cat_loops := 0

func _spawn_light_cat() -> void:
	# o gato nasce quando a luz aparece nas mãos dela (~0,6 s da animação)
	get_tree().create_timer(0.6).timeout.connect(func():
		if not is_lady or sprite.animation != &"l_cat":
			return
		var c := Node2D.new()
		c.set_script(load("res://scripts/light_cat.gd"))
		c.set("owner_player", self)
		c.position = position + Vector2(28.0, 84.0)
		get_parent().add_child(c))


func _pillar_target_x(f: float) -> float:
	# inimigo mais perto na frente dela (até 450 px); senão cai 200 px à frente
	var best := global_position.x + 200.0 * f
	var best_d := 451.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = e.global_position.x - global_position.x
		if signf(dx) == f and absf(dx) < best_d and e.get("state") != "dead":
			best_d = absf(dx)
			best = e.global_position.x
	return best


func _try_cast() -> void:
	if is_lady:
		_try_light("nova")   # dama: explosão de luz ao redor dela
		return
	if casting or attacking or dashing:
		return
	if mana < fireball_cost * Game.mana_cost_mult():
		return   # sem mana
	casting = true
	cast_fired = false
	landing = false
	flipping = false
	sprite.play("cast")


func _update_charge(delta: float) -> void:
	if not casting or sprite.animation != &"cast":
		return
	var f := _facing()
	# segurando L: para no quadro de carregar e a esfera cresce
	if not charging and not cast_fired and not beaming and l_down and sprite.frame == 3:
		charging = true
		charge_t = 0.0
		sprite.pause()
		Sfx.charge_start()
	if charging:
		charge_t += delta
		var k := clampf(charge_t / charge_full, 0.0, 1.0)
		Sfx.charge_level(k)
		charge_orb.visible = true
		charge_orb.position = Vector2(CHARGE_POS.x * f, CHARGE_POS.y)
		charge_orb.scale = Vector2.ONE * lerpf(0.12, 0.42, k) * (1.0 + 0.08 * sin(charge_t * 40.0))
		charge_orb.flip_h = f < 0.0
		if not l_down or charge_t > 3.0:
			charging = false
			charge_orb.visible = false
			Sfx.charge_stop()
			if charge_t >= beam_charge_min and mana >= beam_cost * Game.mana_cost_mult():
				_fire_beam(k)
			else:
				sprite.play("cast")   # soltou rápido: bola de fogo normal
				sprite.frame = 3
	if beaming:
		beam_t -= delta
		if beam_t <= 0.0:
			beaming = false
			sprite.play("cast")
			sprite.frame = 5


func _fire_beam(k: float) -> void:
	cast_fired = true
	Sfx.play("beam")
	mana = maxf(0.0, mana - beam_cost * Game.mana_cost_mult())
	_update_hud()
	beaming = true
	beam_t = beam_time + 0.3
	sprite.frame = 4
	sprite.pause()
	var f := _facing()
	var b := Node2D.new()
	b.set_script(FireBeamScript)
	b.set("direction", f)
	b.set("shooter", self)
	b.set("duration", beam_time)
	b.set("power", lerpf(0.55, 1.0, k))
	b.global_position = to_global(Vector2(HAND_POS.x * f, HAND_POS.y))
	get_parent().add_child(b)


func _fire() -> void:
	cast_fired = true
	Sfx.play("fireball")
	mana = maxf(0.0, mana - fireball_cost * Game.mana_cost_mult())
	_update_hud()
	var f := _facing()
	var fb := Area2D.new()
	fb.set_script(FireballScript)
	fb.set("direction", f)
	fb.set("shooter", self)
	fb.scale = Vector2.ONE * fireball_scale
	fb.global_position = to_global(Vector2(HAND_POS.x * f, HAND_POS.y))
	get_parent().add_child(fb)


func _try_dash(slide: bool) -> void:
	if dashing or attacking or casting:
		return
	var on_floor := is_on_floor()
	if not on_floor:
		if not can_air_dash:
			return
		can_air_dash = false
	dashing = true
	ghost_timer = 0.0
	on_floor = on_floor and slide
	if not on_floor:
		dash_timer = stand_dash_time if is_on_floor() else air_dash_time
	else:
		dash_timer = dash_time
	dash_dir = _facing()
	crouching = false
	landing = false
	flipping = false
	if on_floor:
		_set_low(true)
		sprite.play("slide")
		Sfx.play("slide")
	else:
		sprite.play("dash")  # dash em pé (chão e ar): passada da corrida
		Sfx.play("dash")
	if is_on_floor():
		Sfx.dust(get_parent(), _feet(), dash_dir, true)


func _set_low(low: bool) -> bool:
	# troca a colisão baixa/normal. Retorna false se não dá pra levantar (teto em cima).
	if low == is_low:
		return true
	if low:
		collider.shape = low_shape
		collider.position.y = 34.0
		is_low = true
		return true
	collider.shape = full_shape
	collider.position.y = 0.0
	if test_move(global_transform, Vector2(0, -0.5)):
		collider.shape = low_shape
		collider.position.y = 34.0
		return false
	is_low = false
	return true


var _regen_t := 0.0

func _regen(delta: float) -> void:
	# Regeneração (árvore de Cura): +1 de vida a cada 20 / 15 / 10 segundos
	var lv := Game.talent("c_regen")
	if lv <= 0 or dead or hp >= max_hp:
		_regen_t = 0.0
		return
	_regen_t += delta
	if _regen_t >= [20.0, 15.0, 10.0][mini(lv, 3) - 1]:
		_regen_t = 0.0
		hp += 1
		_update_hud()
		_float_text("+1", Color(0.5, 1.0, 0.6))


func _physics_process(delta: float) -> void:
	_regen(delta)
	var dir := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1.0
	var running := Input.is_key_pressed(KEY_SHIFT) and not Game.is_locked("run")
	var down := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	if Game.cutscene or transforming:   # conversando/transformando: fica parado
		dir = 0.0
		running = false
		down = false

	# mana volta aos poucos (não enquanto solta magia)
	if mana < max_mana and not casting:
		mana = minf(max_mana, mana + mana_regen * delta)
		if mp_bar:
			mp_bar.value = mana

	# dano: pisca, fica invencível um tempinho e é empurrado
	if invuln > 0.0:
		invuln -= delta
		sprite.visible = dead or int(invuln * 15.0) % 2 == 0
		if invuln <= 0.0:
			sprite.visible = true
	if hurt_t > 0.0 or dead:
		hurt_t -= delta
		dir = 0.0
		running = false
		down = false
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		velocity.y += gravity * delta
		move_and_slide()
		if sprite.animation == &"hurt" and sprite.is_playing():
			pass   # deixa a animação de dano terminar
		elif not is_on_floor():
			_play("fall")
		else:
			_play("idle")
		return

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0 and not attacking:
			combo_step = 0

	if dashing:
		dash_timer -= delta
		ghost_timer -= delta
		if ghost_timer <= 0.0:
			ghost_timer = ghost_interval
			_spawn_ghost()
		velocity.x = dash_dir * dash_speed
		if is_on_floor() or is_low:
			velocity.y += gravity * delta
		else:
			velocity.y = 0.0  # dash no ar vai reto
		if dash_timer <= 0.0:
			if _set_low(false):
				dashing = false
			else:
				dash_timer = 0.05  # ainda embaixo de algo: continua deslizando
	else:
		if not is_on_floor():
			velocity.y += gravity * delta

		var want_low := false   # sem agachar/deitar (removido)
		if is_low and not _set_low(false):
			want_low = true   # tem algo em cima: continua deitado
		crouching = want_low
		var spd := run_speed if running else speed
		if is_wolf:
			spd = wolf_run_speed if running else wolf_speed
		if is_lady:
			spd = lady_run_speed if running else lady_speed
		if crouching:
			spd = 0.0   # deitado fica parado (só vira de lado)
		var factor := attack_move_factor if (attacking and is_on_floor()) else 1.0
		if (casting or picking) and is_on_floor():
			factor = 0.0
		_update_charge(delta)
		if casting and not cast_fired and not charging and sprite.animation == &"cast" and sprite.frame >= 4:
			_fire()
		velocity.x = dir * spd * factor

		if dir != 0.0 and not attacking:
			sprite.flip_h = dir < 0.0

	# dama: depois do segundo pulo, segurar o pulo faz ela planar (cai devagar)
	gliding = is_lady and not is_on_floor() and not can_double_jump and not flipping \
			and not dashing and not attacking and not casting and velocity.y > 0.0 \
			and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))
	if gliding:
		velocity.y = minf(velocity.y, glide_fall_speed)

	move_and_slide()

	if is_on_floor():
		gliding = false
		can_double_jump = true
		can_air_dash = true
		flipping = false

	# segurança: se alguma outra animação cortou a magia, libera o personagem
	if casting and sprite.animation != &"cast" \
			and not (sprite.animation in [&"l_bolt", &"l_nova", &"l_pillar"]):   # poses de magia da dama
		casting = false
		if charging:
			Sfx.charge_stop()
		charging = false
		beaming = false
		charge_orb.visible = false
	if is_on_floor() and not was_on_floor:
		Sfx.play("land")
		Sfx.dust(get_parent(), _feet(), 1.0, true)
	if is_on_floor() and not was_on_floor and not attacking and not dashing and not casting:
		landing = true
		sprite.play("land")
	was_on_floor = is_on_floor()
	_update_steps(delta)

	_update_idle_turn(delta, dir, down)
	_update_animation(dir, running)


var _step_t := 0.0

func _feet() -> Vector2:
	return to_global(Vector2(0, 54))


func _update_steps(delta: float) -> void:
	# passos: som muda conforme o chão (grama no chão da floresta, madeira/pedra nas plataformas)
	var walking := is_on_floor() and not dashing and absf(velocity.x) > 10.0 \
		and sprite.animation in [&"walk", &"run"]
	if not walking:
		_step_t = 0.08
		return
	_step_t -= delta
	if _step_t > 0.0:
		return
	var run := sprite.animation == &"run"
	_step_t = 0.27 if run else 0.38
	var surf := "step_grass"
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < -0.5:
			var n := (c.get_collider() as Node)
			if n and n.name != &"Floor":
				surf = "step_wood"
			break
	Sfx.play(surf, 2.0 if run else 0.0, 0.12)
	if surf == "step_grass":
		# grama molhada: respingo de água em todo passo + de vez em quando uma folha seca
		Sfx.splash(get_parent(), _feet(), signf(velocity.x), run)


func _update_idle_turn(delta: float, dir: float, down: bool) -> void:
	if transforming:
		return
	var still: bool = is_on_floor() and dir == 0.0 and not down and not attacking and not casting \
		and not dashing and not landing and not flipping and not picking and absf(velocity.y) < 1.0 \
		and not Game.cutscene   # em diálogo fica de lado, sem virar nem ajoelhar
	if _kneel_pending:
		if dir != 0.0 or attacking or dashing:
			_kneel_pending = false   # o jogador mexeu antes de assentar
		else:
			landing = false
			if is_on_floor() and sprite.sprite_frames.has_animation(&"grieve"):
				_kneel_pending = false
				kneeling = true
				facing_front = false
				idle_timer = 0.0
				sprite.play("grieve")
			elif sprite.sprite_frames.has_animation(&"grieve"):
				sprite.play("grieve")
			return
	if not still:
		idle_timer = 0.0
		if facing_front:
			_show_front(false, true)
		_stop_kneel()
		return
	idle_timer += delta
	if weapon_id != "" and idle_timer >= idle_turn_time and not kneeling and not is_lady \
			and sprite.sprite_frames.has_animation(&"widle"):
		# parado com a arma: brinca com ela (gira, olha, apoia no ombro)
		kneeling = true
		sprite.play("widle")
		return
	if idle_timer >= idle_turn_time and not facing_front and not kneeling and (weapon_id == "" or is_lady):
		# dama: vira de frente e cria o gatinho de luz pra brincar
		if is_lady and sprite.sprite_frames.has_animation(&"l_pet"):
			# só as cenas com o gatinho branco: começa no carinho e depois alterna com o colo
			facing_front = true
			cat_loops = randi_range(3, 4)
			sprite.play("l_pet")
			return
		# parado muito tempo: ajoelha de cabeça baixa, chorando (se a animação existir)
		if not is_lady and not is_wolf and man_frames.has_animation(&"kneel") and man_frames.get_frame_count(&"kneel") > 0:
			kneeling = true
			sprite.play("kneel")
		else:
			_show_front(true, false)


func _stop_kneel() -> void:
	if kneeling:
		kneeling = false
		if sprite.animation in [&"kneel", &"grieve", &"widle"]:
			sprite.play("idle")


func _show_front(to_front: bool, _instant: bool) -> void:
	# usa a animação de virar (feita no PixelLab); ao se mexer volta de lado na hora
	facing_front = to_front
	front.modulate.a = 0.0
	sprite.modulate.a = 1.0
	if to_front:
		sprite.play("turn")


func _update_animation(dir: float, running: bool) -> void:
	if transforming:
		return
	if attacking or dashing or flipping or casting or picking or kneeling:
		return
	if gliding:
		_play("glide")
		return
	if landing:
		if dir != 0.0 or crouching:
			landing = false
		else:
			return
	if not is_on_floor():
		_play("jump" if velocity.y < 0.0 else "fall")
	elif crouching:
		if sprite.animation == &"crawl":
			# parou de rastejar: fica deitado parado (último quadro)
			sprite.animation = &"crouch"
			sprite.frame = 8
			sprite.pause()
		elif sprite.animation != &"crouch":
			sprite.play("crouch")
	elif dir != 0.0:
		_play("run" if running else "walk")
	elif not facing_front:
		_play("idle")


func _spawn_ghost() -> void:
	# sombra azulada que fica pra trás e some (efeito de velocidade)
	var g := Sprite2D.new()
	g.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	g.flip_h = sprite.flip_h
	g.global_position = sprite.global_position
	g.global_scale = sprite.global_scale
	g.modulate = Color(0.55, 0.75, 1.0, 0.5)
	g.z_index = z_index - 1
	get_parent().add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.25)
	tw.tween_callback(g.queue_free)


func _prone_ready() -> bool:
	# só rasteja depois de terminar de deitar
	return sprite.animation == &"crawl" or (sprite.animation == &"crouch" and not sprite.is_playing())


func _play(anim: StringName) -> void:
	if sprite.animation != anim:
		sprite.play(anim)


func _on_animation_finished() -> void:
	var a := sprite.animation
	if a == &"transform":
		_end_transform()
		return
	if a in COMBO:
		if combo_queued and combo_step < COMBO.size() - 1:
			combo_step += 1
			combo_queued = false
			sprite.play(COMBO[combo_step])
			_queue_hit()
		else:
			attacking = false
			combo_queued = false
			if combo_step < COMBO.size() - 1:
				combo_timer = combo_grace   # janela pra continuar o combo
			else:
				combo_step = 0
				combo_timer = 0.0
	elif a == &"cast":
		if not cast_fired:
			_fire()
		casting = false
	elif a == &"land":
		landing = false
	elif a == &"pickup":
		picking = false
		_grab_branch()
	elif a == &"kneel":
		sprite.play("grieve")
	elif a == &"wthrow":
		throwing = false
		attacking = false
		equip_weapon("")      # ficou de mãos vazias
		sprite.play("idle")
	elif a == &"widle":
		# terminou de brincar com a arma: volta a ficar parado e espera de novo
		kneeling = false
		idle_timer = 0.0
		sprite.play("idle")
	elif a == &"flip":
		flipping = false
	elif a in [&"l_cat", &"l_play", &"l_toss", &"l_pet", &"l_hug"]:
		# brincando com o gatinho: balança a luz pra ele, joga faísca pra cima,
		# faz carinho nele e pega ele no colo (essas duas já têm o gato no desenho)
		if facing_front and is_lady:
			# só as cenas com o gato: carinho e colo, cada uma repetindo a parte
			# do meio algumas vezes pra durar mais, e alternando entre as duas
			if a == &"l_pet" or a == &"l_hug":
				cat_loops -= 1
				if cat_loops > 0:
					sprite.play(a)
					sprite.frame = 3          # repete a parte com o gato, sem o início
					return
			var nxt := &"l_pet"
			if a == &"l_pet":
				nxt = &"l_hug"
			cat_loops = randi_range(3, 4)
			if not sprite.sprite_frames.has_animation(nxt):
				nxt = &"l_play"
			if not sprite.sprite_frames.has_animation(nxt):
				nxt = &"l_cat"
			sprite.play(nxt)
			if nxt == &"l_cat":
				sprite.frame = sprite.sprite_frames.get_frame_count(&"l_cat") - 1
	elif a == &"turn":
		if is_lady and sprite.sprite_frames.has_animation(&"l_cat"):
			sprite.play("l_cat")     # de frente, brincando com o gatinho de luz
			_spawn_light_cat()
		else:
			sprite.play("front")


# ================= LOBISOMEM (tecla T) =================
## Pelos pretos, olhos verdes e a mesma calça. Feito no Pixellab (estado "transformed into a h").
## T transforma (animação de 9 quadros); T de novo volta a ser o rapaz (mesma animação ao contrário).
const WOLF_DIR := "res://assets/werewolf/"
@export var wolf_speed: float = 165.0
@export var wolf_run_speed: float = 300.0
var is_wolf := false
var transforming := false
var _wolf_frames: SpriteFrames
var _to_wolf := true


func _wolf_set() -> SpriteFrames:
	# copia todas as animações do rapaz trocando os quadros pelos do lobisomem:
	# andar/correr = passada do lobisomem; o resto = ele parado (até ganhar animações próprias)
	if _wolf_frames:
		return _wolf_frames
	var stand: Texture2D = load(WOLF_DIR + "wolf_idle.png")
	var walk: Array[Texture2D] = []
	for i in 8:
		walk.append(load(WOLF_DIR + "wolf_walk_%d.png" % i))
	var sf := SpriteFrames.new()
	for anim in man_frames.get_animation_names():
		if not sf.has_animation(anim):
			sf.add_animation(anim)
		sf.set_animation_loop(anim, man_frames.get_animation_loop(anim))
		sf.set_animation_speed(anim, man_frames.get_animation_speed(anim))
		match anim:
			&"walk":
				sf.set_animation_speed(anim, 9.0)
				for t in walk: sf.add_frame(anim, t)
			&"run":
				sf.set_animation_speed(anim, 14.0)
				for t in walk: sf.add_frame(anim, t)
			_:
				for i in maxi(1, man_frames.get_frame_count(anim)):
					sf.add_frame(anim, stand)
	_add_transform_anim(sf)
	_wolf_frames = sf
	return sf


func _add_transform_anim(sf: SpriteFrames) -> void:
	if sf.has_animation(&"transform"):
		return
	sf.add_animation(&"transform")
	sf.set_animation_loop(&"transform", false)
	sf.set_animation_speed(&"transform", 7.0)
	# 0-3 sente a dor no peito, 4-6 grita jogando a cabeça pra trás, 7-8 desaba agachado
	var holds := [1.0, 1.0, 1.0, 1.2, 1.6, 2.2, 1.6, 1.4, 2.0]
	for i in 9:
		sf.add_frame(&"transform", load(WOLF_DIR + "transform_%d.png" % i), holds[i])


func _try_transform() -> void:
	if transforming or is_lady or not is_on_floor() or attacking or casting or dashing or picking:
		return
	if not ResourceLoader.exists(WOLF_DIR + "transform_0.png"):
		return
	_stop_kneel()
	if facing_front:
		_show_front(false, true)
	transforming = true
	_to_wolf = not is_wolf
	velocity.x = 0.0
	if _to_wolf and not Game.flags.get("wolf_cutscene", false) \
			and ResourceLoader.exists("res://assets/werewolf/transformacao_lobisomem.ogv"):
		# primeira vez: a cena do filme em tela cheia
		Game.flags["wolf_cutscene"] = true
		var cs = load("res://scripts/wolf_cutscene.gd").new()
		cs.finished.connect(_after_wolf_cutscene)
		get_tree().root.add_child(cs)
		return
	if _to_wolf:
		_add_transform_anim(sprite.sprite_frames)
		sprite.play("transform")
		_wolf_fx_dark()
		_agony_start()
	else:
		# volta a ser gente: estoura em fumaça, aparece agachado e vai levantando
		_wolf_fx_burst()
		_set_drool(false)
		sprite.sprite_frames = _man_set()
		_add_transform_anim(sprite.sprite_frames)
		sprite.play_backwards("transform")


func _end_transform() -> void:
	if _to_wolf and sprite.sprite_frames != _wolf_frames:
		_convulse()   # terminou de desabar: agora o corpo se contorce e vira lobo
		return
	transforming = false
	is_wolf = _to_wolf
	sprite.rotation = 0.0
	sprite.play("idle")


## Agachado no chão o corpo treme e se contorce (estalos, escuridão), depois explode no lobisomem.
func _convulse() -> void:
	sprite.pause()
	sprite.frame = 8
	var base_mod := sprite.modulate
	var tw := create_tween()
	for i in 16:
		var k := float(i) / 16.0
		tw.tween_callback(func():
			sprite.offset = Vector2(randf_range(-6, 6), randf_range(-4, 3)) * (0.5 + k)
			sprite.rotation = randf_range(-0.08, 0.08) * (0.5 + k)
			sprite.modulate = base_mod.lerp(Color(0.25, 0.2, 0.3), k * 0.8)
			if i % 4 == 0:
				Sfx.play("branch_hit", -2.0, 0.3)   # ossos estalando
				_shake(4.0 + 6.0 * k))
		tw.tween_interval(0.08)
	tw.tween_callback(func():
		sprite.offset = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.modulate = base_mod
		_agony_stop()
		_voice("goblin_hurt_2", 4.0, 0.5)   # rosnado grave de fera
		_wolf_fx_burst()
		sprite.sprite_frames = _wolf_set()
		sprite.play("idle")
		_set_drool(true)
		transforming = false
		is_wolf = true)


## Depois do filme da primeira vez: já aparece como lobisomem, com clarão e rosnado.
func _after_wolf_cutscene() -> void:
	sprite.rotation = 0.0
	sprite.offset = Vector2.ZERO
	sprite.sprite_frames = _wolf_set()
	sprite.play("idle")
	_set_drool(true)
	transforming = false
	is_wolf = true
	_wolf_fx_burst()
	_voice("goblin_hurt_2", 4.0, 0.5)


# ---------- dor da transformação: gritos com eco, coração acelerando, tela pulsando ----------
var _heart: AudioStreamPlayer
var _pulse_layer: CanvasLayer
var _pulse_rect: TextureRect
var _agony_on := false


func _fx_bus() -> String:
	# canal de áudio com eco/reverb só pros gritos e o coração
	var n := "WolfFX"
	if AudioServer.get_bus_index(n) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, n)
		AudioServer.set_bus_send(idx, "Master")
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.75
		rv.damping = 0.4
		rv.wet = 0.32
		rv.dry = 0.9
		AudioServer.add_bus_effect(idx, rv)
	return n


## Toca uma voz do jogo (assets/audio/sfx) com tom mudado e eco.
func _voice(snd: String, db := 0.0, pitch := 1.0, delay := 0.0) -> void:
	var path := "res://assets/audio/sfx/%s.ogg" % snd
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/sfx/%s_0.ogg" % snd
		if not ResourceLoader.exists(path):
			return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = _fx_bus()
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(func(): if is_instance_valid(p): p.play())
	else:
		p.play()


func _agony_start() -> void:
	_agony_on = true
	print("AGONY_DEBUG start grito=", ResourceLoader.exists("res://assets/werewolf/grito_transformacao_longo.ogg"), " coracao=", ResourceLoader.exists("res://assets/werewolf/coracao.ogg"))
	# grito longo "AAAAAAA" que começa quando ele joga a cabeça pra trás e vira rugido de fera no fim
	var gp := "res://assets/werewolf/grito_transformacao_longo.ogg"
	if ResourceLoader.exists(gp):
		var gs := AudioStreamPlayer.new()
		gs.stream = load(gp)
		gs.bus = _fx_bus()
		gs.volume_db = 3.0
		add_child(gs)
		gs.finished.connect(gs.queue_free)
		get_tree().create_timer(0.5).timeout.connect(func(): if is_instance_valid(gs): gs.play())
	# coração batendo cada vez mais rápido
	var hb := "res://assets/werewolf/coracao.ogg"
	if ResourceLoader.exists(hb):
		_heart = AudioStreamPlayer.new()
		var s: AudioStream = load(hb)
		if s is AudioStreamOggVorbis:
			s.loop = true
		_heart.stream = s
		_heart.bus = _fx_bus()
		_heart.volume_db = -2.0
		add_child(_heart)
		_heart.play()
		var tw := create_tween()
		tw.tween_property(_heart, "pitch_scale", 1.7, 3.2)
	# bordas da tela pulsando em vermelho
	_pulse_layer = CanvasLayer.new()
	_pulse_layer.layer = 50
	var g := Gradient.new()
	g.set_color(0, Color(0.5, 0.0, 0.03, 0.0))
	g.add_point(0.55, Color(0.5, 0.0, 0.03, 0.0))
	g.set_color(g.get_point_count() - 1, Color(0.55, 0.0, 0.04, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	_pulse_rect = TextureRect.new()
	_pulse_rect.texture = gt
	_pulse_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pulse_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_pulse_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pulse_rect.modulate.a = 0.0
	_pulse_layer.add_child(_pulse_rect)
	add_child(_pulse_layer)
	_pulse_beat(0.75)


func _pulse_beat(gap: float) -> void:
	if not _agony_on or not is_instance_valid(_pulse_rect):
		return
	var tw := create_tween()
	tw.tween_property(_pulse_rect, "modulate:a", 1.0, 0.06)
	tw.tween_property(_pulse_rect, "modulate:a", 0.25, gap * 0.7)
	_shake(2.0)
	get_tree().create_timer(gap).timeout.connect(func(): _pulse_beat(maxf(0.28, gap * 0.86)))


func _agony_stop() -> void:
	_agony_on = false
	if is_instance_valid(_heart):
		var tw := create_tween()
		tw.tween_property(_heart, "volume_db", -40.0, 0.4)
		tw.tween_callback(_heart.queue_free)
	if is_instance_valid(_pulse_layer):
		var tw2 := create_tween()
		tw2.tween_property(_pulse_rect, "modulate:a", 0.0, 0.5)
		tw2.tween_callback(_pulse_layer.queue_free)


func _shake(force: float) -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam == null or not Game.shake_on():
		return
	var tw := create_tween()
	for i in 4:
		tw.tween_property(cam, "offset", Vector2(randf_range(-force, force), randf_range(-force, force) * 0.7), 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)


# baba escorrendo da boca do lobisomem
var _drool: CPUParticles2D

func _set_drool(on: bool) -> void:
	if on and _drool == null:
		_drool = CPUParticles2D.new()
		var img := Image.create(2, 3, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_drool.texture = ImageTexture.create_from_image(img)
		_drool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_drool.amount = 6
		_drool.lifetime = 0.9
		_drool.direction = Vector2.DOWN
		_drool.spread = 6.0
		_drool.gravity = Vector2(0, 160)
		_drool.initial_velocity_min = 2.0
		_drool.initial_velocity_max = 10.0
		_drool.scale_amount_min = 0.8
		_drool.scale_amount_max = 1.4
		var g := Gradient.new()
		g.set_color(0, Color(0.85, 0.9, 0.85, 0.85))
		g.set_color(1, Color(0.7, 0.8, 0.75, 0.0))
		_drool.color_ramp = g
		_drool.z_index = 1
		add_child(_drool)
	if _drool:
		_drool.emitting = on
		_drool.visible = on


func _process_wolf() -> void:
	if not is_wolf or _drool == null:
		return
	var f := _facing()
	_drool.position = Vector2(42.0 * f, -6.0)
	_drool.emitting = sprite.animation == &"idle" or randf() < 0.5
	# andar curvado, como quem vai atacar
	var walking := sprite.animation in [&"walk", &"run"]
	sprite.rotation = lerpf(sprite.rotation, (0.16 if walking else 0.0) * f, 0.2)


func _wolf_fx_dark() -> void:
	# aura escura subindo do chão enquanto muda
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = 40
	p.lifetime = 1.0
	p.one_shot = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(22, 4)
	p.position = Vector2(0, 50)
	p.direction = Vector2.UP
	p.spread = 20.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 80.0
	p.gravity = Vector2(0, -20)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.03, 0.08, 0.9))
	g.set_color(1, Color(0.2, 0.9, 0.4, 0.0))   # some num brilho verde (olhos)
	p.color_ramp = g
	p.z_index = 2
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.8).timeout.connect(func():
		p.emitting = false
		get_tree().create_timer(1.2).timeout.connect(p.queue_free))


func _wolf_fx_burst() -> void:
	if not is_inside_tree():
		return
	Sfx.play("thunder", 2.0, 0.1)
	Sfx.play("explode", -4.0, 0.1)
	# clarão rápido em volta dele
	var flash := Sprite2D.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	flash.texture = ImageTexture.create_from_image(img)
	flash.modulate = Color(0.6, 1.0, 0.7, 0.9)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash.material = m
	flash.scale = Vector2(2, 2)
	flash.z_index = 3
	add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector2(9, 9), 0.35)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.35)
	tw.tween_callback(flash.queue_free)
	# tela treme
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam and Game.shake_on():
		var t2 := create_tween()
		for i in 12:
			t2.tween_property(cam, "offset", Vector2(randf_range(-10, 10), randf_range(-7, 7)) * (1.0 - i / 12.0), 0.035)
		t2.tween_property(cam, "offset", Vector2.ZERO, 0.05)
