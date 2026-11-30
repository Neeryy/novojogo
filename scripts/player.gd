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
const WOLF_COMBO := [&"wc1", &"wc2", &"wc3"]   # garra, garra, mordida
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
	# o herói sempre passa NA FRENTE de baús, altares, placas, árvores e outros objetos
	z_index = 9
	z_as_relative = false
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
	_apply_cloak()   # manto com capuz vestido (loja): usa os quadros com manto
	add_to_group("player")
	# camada própria do jogador: só colide com o cenário. Assim ele não empurra
	# nem é empurrado pelos inimigos, e o dash atravessa eles naturalmente.
	collision_layer = 2
	collision_mask = 1 | 8   # cenário + plataformas que dá pra atravessar (camada 4 = valor 8)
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
		for wid in d.get("weapons", []):
			if not owned_weapons.has(str(wid)):
				owned_weapons.append(str(wid))
		_load_weapon = str(d.get("weapon", ""))
	# armas ganhas na história (ex.: a espada da Árvore) ficam guardadas nas flags
	for wid in Game.flags.get("armas_ganhas", []):
		if not owned_weapons.has(str(wid)):
			owned_weapons.append(str(wid))
	if has_branch:
		set_branch(true)
	if _load_weapon != "" and owned_weapons.has(_load_weapon):
		equip_weapon(_load_weapon)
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
	if is_wolf:
		base = "res://assets/ui/portrait_wolf_hd"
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
	# manto: chance de desviar / armadura: chance de bloquear
	if not is_wolf and randf() < Game.gear_stat("dodge"):
		_gear_popup("Desviou!", Color(0.7, 0.8, 1.0))
		invuln = 0.4
		return
	if not is_wolf and randf() < Game.gear_stat("block"):
		_gear_popup("Bloqueou!", Color(1.0, 0.9, 0.5))
		Sfx.play("branch_hit", -4.0, 0.1)
		invuln = 0.4
		return
	hp = maxi(0, hp - amount)
	_update_hud()
	Sfx.play("player_hurt")
	Sfx.charge_stop()
	var who := "woman" if is_lady else "man"
	if hp <= 0 and Poderes.imortal(self):
		return   # Imortalidade (LUA): a lua devolve a vida uma vez
	if hp <= 0:
		Sfx.play("die_" + who, 0.0, 0.0)
	else:
		Sfx.play("hurt_" + who, 0.0, 0.04)
	var push := -_facing()
	if from_x != INF and global_position.x != from_x:
		push = signf(global_position.x - from_x)
	velocity = Vector2(push * 260.0, -260.0)
	hurt_t = 0.3   # tranco curto: logo volta a controlar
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
	if COMBO == WOLF_COMBO:
		_wolf_queue_hit()
		return
	if weapon_id != "" and bool(Weapons.data(weapon_id).get("ranged", false)):
		_gun_queue_shot()
		return
	# o golpe acerta um pouquinho depois de começar a animação
	Sfx.play("swing", -2.0 if combo_step == 2 else 0.0)
	var reach := 120.0 if combo_step == 2 else 95.0
	var dmg := 1
	var delay := 0.12
	if weapon_id != "":
		var w: Dictionary = Weapons.data(weapon_id)
		reach = float(w.get("reach", 120.0))
		dmg = int(w.get("damage", 1)) + (2 if combo_step == 2 else 0)   # golpe final bate mais forte
		var hd = w.get("hit_delay", 0.15)
		delay = float(hd[mini(combo_step, hd.size() - 1)]) if hd is Array else float(hd)
		if combo_step < COMBO.size() and _hit_times.has(COMBO[combo_step]):
			delay = float(_hit_times[COMBO[combo_step]])
	var step := combo_step
	var kind := _atk_kind
	if kind == "" and weapon_id != "":
		var fxl: Array = Weapons.data(weapon_id).get("combo_fx", [])
		if step < fxl.size() and fxl[step] == "thrust":
			kind = "thrust"
	if kind != "" and weapon_id != "":
		delay = float(Weapons.data(weapon_id).get("cut_delay", {}).get(kind, delay))
		if kind == "thrust":
			reach *= 1.35
			dmg += 1
	# depois que o golpe acerta, dá pra cancelar (pulo / dash / próximo golpe)
	_atk_free = delay + 0.04   # janela curta: emenda golpe, pulo ou dash logo depois do acerto
	# passinho pra frente: o golpe tem peso e avança
	if is_on_floor():
		_lunge_t = 0.08 if step < 2 else 0.12
	if weapon_id == "":
		get_tree().create_timer(maxf(0.0, delay - 0.04)).timeout.connect(func():
			if attacking and combo_step == step:
				var f := _facing()
				Vfx.play("corte", global_position + Vector2(f * (70.0 if step < 2 else 85.0), 10.0), 1.1 if step < 2 else 1.5, f < 0.0, -1, 1.6))
	if weapon_id != "":
		get_tree().create_timer(maxf(0.0, delay - 0.03)).timeout.connect(func():
			if attacking and combo_step == step:
				if kind == "thrust":
					_thrust_fx()
				else:
					_slash_trail(step if kind == "" else kind))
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
		# chefes são enormes: o alcance conta a partir da "pele" dele, não do centro
		var r := reach + (165.0 if e.is_in_group("boss") else 0.0)
		var dy_max := 230.0 if e.is_in_group("boss") else 110.0
		if signf(dx) == f and absf(dx) <= r and dy < dy_max:
			var total := Game.melee_damage(dmg)
			if randf() < 0.1 * Game.talent("d_critico"):   # Golpe Crítico: dano em dobro
				total *= 2
				_float_text("CRÍTICO!", Color(1.0, 0.6, 0.3))
			e.take_damage(total, global_position.x)
			hit_any = true
			# faísca do impacto (Pixellab VFX) onde o golpe pegou
			var hit_at := Vector2(e.global_position.x - f * 30.0, minf(e.global_position.y, global_position.y + 20.0))
			if e.is_in_group("boss"):
				hit_at.y = global_position.y + randf_range(-10.0, 30.0)
			Vfx.play("impacto", hit_at, 1.6 if combo_step == 2 else 1.2, f < 0.0)
			Vfx.play("faisca", hit_at, 1.3, f < 0.0, 10, 1.5)
	if hit_any and weapon_id != "":
		Sfx.play(str(Weapons.data(weapon_id).get("hit_sound", "branch_hit")), -4.0, 0.1)
	if hit_any:
		# peso no golpe: congela um instante e treme (o 3º golpe do combo é mais forte)
		var strong := combo_step == 2
		Game.hitstop(0.09 if strong else 0.05)
		Game.shake(7.0 if strong else 3.5, 5 if strong else 3)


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
		if is_wolf and key.keycode == KEY_U:
			Poderes.uivo(self)   # Uivo Ancestral (FERA)
			return
		if is_wolf and act in ["dash", "magic", "swap", "throw", "weapons", "slide"]:
			return   # lobisomem ainda não tem essas animações
		match key.keycode:
			KEY_T:
				_try_transform()
			KEY_SPACE, KEY_UP, KEY_W:
				# ↓ (ou S) + ESPAÇO em cima de uma plataforma = desce por ela
				if key.keycode == KEY_SPACE and (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) \
						and _on_platform():
					_drop_through()
				else:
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
				elif not (casting or attacking or dashing):
					if key.keycode == KEY_U:
						Poderes.raio(self)    # Raio (LUA)
					else:
						Poderes.terra(self)   # Terra (LUA)
			KEY_Y:
				if not is_lady and not (casting or attacking):
					Poderes.teleporte(self)   # Teleporte (LUA)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_select_slot(key.keycode - KEY_1)
			KEY_DOWN, KEY_S:
				# deslizar no chão; em cima de plataforma o ↓ fica livre para o  ↓ + ESPAÇO  (descer)
				if is_on_floor() and not _on_platform():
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
		KEY_L, KEY_I, KEY_U, KEY_Y: return "magic"
		KEY_TAB: return "swap"
		KEY_O: return "throw"
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: return "weapons"
		KEY_DOWN, KEY_S: return "slide"
		KEY_T: return "transform"
	return ""


func _try_jump() -> void:
	if _can_cancel_attack():
		_cancel_attack()   # golpe já acertou: pode pular no meio
	if attacking or dashing or is_low or casting:
		_jump_buf = 0.15   # guarda o pulo: sai assim que o golpe/dash acabar
		return
	if wall_cling:
		_wall_jump()
		return
	if not is_on_floor() and _coyote <= 0.0 and (Game.is_locked("double_jump") or not can_double_jump or is_wolf):
		_jump_buf = 0.13   # no ar sem pulo sobrando: pula assim que encostar no chão
		return
	if is_wolf and _wolf_frames and sprite.sprite_frames == _wolf_frames:
		if _wolf_prepping and sprite.animation == &"jump_prep":
			return
		_wolf_prepping = false
		idle_timer = 0.0
		_stop_kneel()   # se estava uivando, para e pula
		if absf(velocity.x) > wolf_speed + 20.0 or not _wolf_frames.has_animation(&"jump_prep"):
			_wolf_launch(absf(velocity.x) > wolf_speed + 20.0)   # correndo: salta na hora
		else:
			_wolf_prepping = true   # parado/andando: agacha e dá o bote
			kneeling = false
			landing = false
			sprite.play("jump_prep")
		return
	if is_on_floor() or _coyote > 0.0:   # coyote: pula mesmo um tiquinho depois de sair da beirada
		_coyote = 0.0
		_jump_buf = 0.0
		velocity.y = jump_velocity
		landing = false
		crouching = false
		Sfx.play("jump")
		Sfx.dust(get_parent(), _feet(), 1.0, false)
	elif can_double_jump:
		can_double_jump = false
		_jump_buf = 0.0
		velocity.y = double_jump_velocity
		Sfx.play("air_step")
		Sfx.air_step(get_parent(), _feet())
		flipping = true
		sprite.play("flip")


var teste_dir := 0.0   # só para testes automáticos (fica 0 no jogo normal)

# ---------------- orar no altar ----------------
var orando := false

## Ajoelha (ou levanta) no altar. x = onde está o altar (pra virar pra ele).
func orar(on: bool, x := INF) -> void:
	orando = on
	Game.cutscene = on
	attacking = false
	dashing = false
	wall_cling = false
	if on:
		velocity = Vector2.ZERO
		if x != INF and absf(x - global_position.x) > 4.0:
			sprite.flip_h = x < global_position.x
		_stop_kneel()
		var sf := sprite.sprite_frames
		if sf.has_animation(&"kneel") and sf.get_frame_count(&"kneel") > 0:
			sprite.play("kneel")
		elif sf.has_animation(&"grieve"):
			sprite.play("grieve")
		else:
			sprite.play("idle")
	else:
		sprite.play("idle")

# ---------------- parede: gruda, escorrega e pula ----------------
var wall_cling := false
var _wall_t := 0.0          # tempo que ainda segura firme antes de escorregar
var _wall_n := 0.0          # +1 = parede à esquerda (empurra pra direita), -1 = parede à direita
var _walljump_t := 0.0
@export var wall_hold_time := 1.3     # segura parado na parede (segundos)
@export var wall_slide_speed := 130.0 # velocidade escorregando depois
@export var walljump_push := 430.0    # força pro lado no pulo da parede


func _update_wall(delta: float, dir: float) -> void:
	if _walljump_t > 0.0:
		_walljump_t -= delta
	var livre := not is_on_floor() and not dashing and not attacking and not casting and not transforming \
		and not gliding and not Game.cutscene and hurt_t <= 0.0
	if not livre:
		wall_cling = false
		return
	if not wall_cling:
		# gruda: está no ar, encostado numa parede e empurrando contra ela (e não subindo rápido)
		if is_on_wall_only() and _walljump_t <= 0.0 and velocity.y > -160.0:
			var n := get_wall_normal().x
			if absf(n) > 0.5 and dir != 0.0 and signf(dir) == -signf(n):
				wall_cling = true
				_wall_n = signf(n)
				_wall_t = wall_hold_time
				flipping = false
				landing = false
				can_double_jump = true   # pegar na parede devolve o pulo duplo
				can_air_dash = true
				Sfx.play("land", -8.0, 0.1)
				Vfx.play("poeira", global_position + Vector2(-_wall_n * 22.0, 10.0), 1.0, _wall_n > 0.0)
		if not wall_cling:
			return
	# apertou pro lado contrário: solta da parede
	if dir != 0.0 and signf(dir) == signf(_wall_n):
		wall_cling = false
		return
	sprite.flip_h = _wall_n > 0.0   # olha pra parede
	velocity.x = -_wall_n * 40.0   # encosta (senão o Godot acha que soltou)
	if _wall_t > 0.0:
		_wall_t -= delta
		velocity.y = 0.0
	else:
		velocity.y = minf(velocity.y, wall_slide_speed)
		if Engine.get_physics_frames() % 9 == 0:
			Vfx.play("poeira", global_position + Vector2(-_wall_n * 22.0, 30.0), 0.7, _wall_n > 0.0)


func _wall_jump() -> void:
	wall_cling = false
	_jump_buf = 0.0
	_walljump_t = 0.18
	velocity = Vector2(_wall_n * walljump_push, jump_velocity)
	sprite.flip_h = _wall_n < 0.0
	can_double_jump = true
	landing = false
	Sfx.play("jump")
	Vfx.play("poeira", global_position + Vector2(-_wall_n * 22.0, 20.0), 1.2, _wall_n > 0.0)


## animação de lançar magia (raio / terra), feita no Pixellab. Devolve em quantos segundos
## a magia deve sair (quadro do empurrão / do soco). 0 = sem animação, solta na hora.
const MAGIA_DIR := "res://assets/player_magia/"
const MAGIA_ANIM := {"raio": ["mx2", 6, 12.0], "terra": ["mx1", 5, 11.0]}   # [arquivos, quadro do efeito, fps]

func _magia_anim(tipo: String) -> float:
	if is_lady or is_wolf or not MAGIA_ANIM.has(tipo) or not is_on_floor():
		return 0.0
	var info: Array = MAGIA_ANIM[tipo]
	var an := StringName("cast_" + tipo)
	var sf := sprite.sprite_frames
	if not sf.has_animation(an):
		if not ResourceLoader.exists(MAGIA_DIR + "%s_8.png" % info[0]):
			return 0.0
		sf.add_animation(an)
		sf.set_animation_loop(an, false)
		sf.set_animation_speed(an, float(info[2]))
		for i in range(1, 9):
			sf.add_frame(an, load(MAGIA_DIR + "%s_%d.png" % [info[0], i]))
	_stop_kneel()
	casting = true
	attacking = false
	velocity.x = 0.0
	sprite.play(an)
	return float(int(info[1]) - 1) / float(info[2])


func _ensure_wall_anim() -> void:
	# pose de agarrado: usa o 1º quadro da queda (não precisa de arte nova)
	var sf := sprite.sprite_frames
	if sf == null or sf.has_animation(&"wall"):
		return
	# animação nova feita no Pixellab (sem arma): agarra na parede e fica segurando, respirando
	const PW := "res://assets/player_parede/"
	if ResourceLoader.exists(PW + "pw1_8.png") and ResourceLoader.exists(PW + "pw2_8.png"):
		sf.add_animation(&"wall_in")
		sf.set_animation_loop(&"wall_in", false)
		sf.set_animation_speed(&"wall_in", 14.0)
		for i in range(4, 9):
			sf.add_frame(&"wall_in", load(PW + "pw1_%d.png" % i))
		sf.add_animation(&"wall")
		sf.set_animation_loop(&"wall", true)
		sf.set_animation_speed(&"wall", 6.0)
		for i in range(1, 9):
			sf.add_frame(&"wall", load(PW + "pw2_%d.png" % i))
		return
	var src := &"fall" if sf.has_animation(&"fall") and sf.get_frame_count(&"fall") > 0 else &"jump"
	if not sf.has_animation(src) or sf.get_frame_count(src) == 0:
		return
	sf.add_animation(&"wall")
	sf.set_animation_loop(&"wall", true)
	sf.set_animation_speed(&"wall", 1.0)
	sf.add_frame(&"wall", sf.get_frame_texture(src, 0))


var picking := false

func _try_pickup() -> void:
	# abaixa e pega algo do chão (galho)
	if picking or attacking or dashing or casting or not is_on_floor() or Game.cutscene:
		return
	if near_pickup == null or not is_instance_valid(near_pickup):
		return
	var alcance := 75.0
	if "alcance_e" in near_pickup:
		alcance = float(near_pickup.get("alcance_e"))   # objetos grandes (árvore) aceitam o E de mais longe
	if absf(near_pickup.global_position.x - global_position.x) > alcance:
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
var _load_weapon := ""


## texto flutuante rápido (desviou / bloqueou)
func _gear_popup(t: String, c: Color) -> void:
	var lbl := Label.new()
	lbl.text = t
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", c)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = Vector2(-80, -170)
	lbl.size = Vector2(160, 30)
	lbl.z_index = 20
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", -200.0, 0.7)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.7).set_delay(0.3)
	tw.tween_callback(lbl.queue_free)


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


## (teste) bate e congela a tela no meio do golpe pra dar pra fotografar
func dbg_golpe_lento(espera := 0.11) -> void:
	_try_attack()
	await get_tree().create_timer(espera, true, false, true).timeout
	Engine.time_scale = 0.01
	await get_tree().create_timer(4.0, true, false, true).timeout
	Engine.time_scale = 1.0


## (teste) solta uma magia e congela a tela depois de 'espera' segundos
func dbg_magia_lenta(tipo: String, espera := 0.2) -> void:
	if tipo == "terra":
		Poderes.terra(self)
	else:
		Poderes.raio(self)
	await get_tree().create_timer(espera, true, false, true).timeout
	Engine.time_scale = 0.01
	await get_tree().create_timer(4.0, true, false, true).timeout
	Engine.time_scale = 1.0


## (teste) quantos quadros cada golpe tem na animação atual
func dbg_golpes() -> Dictionary:
	var sf := sprite.sprite_frames
	var d := {"mesmo_set": sf == weapon_frames}
	for a in COMBO:
		d[str(a)] = sf.get_frame_count(a) if sf.has_animation(a) else -1
	return d


## Ganha uma arma para sempre (história/chefe) e já equipa.
func give_weapon(id: String) -> void:
	if not owned_weapons.has(id):
		owned_weapons.append(id)
	var ganhas: Array = Game.flags.get("armas_ganhas", [])
	if not ganhas.has(id):
		ganhas.append(id)
	Game.flags["armas_ganhas"] = ganhas
	equip_weapon(id)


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
		if combo[k] is String and Weapons.count(id, combo[k]) == 0:
			break   # golpe ainda sem quadros: o combo para antes dele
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
		elif entry is Array and entry.size() > 0 and entry[0] is String:
			_add_cut(sf, an, id, entry)
		elif entry is Dictionary:
			sf.set_animation_speed(an, float(entry.get("fps", 18.0)))
			_hit_times[an] = _add_parts(sf, an, id, entry)
			if entry.has("rec"):   # volta pra guarda se parar o combo aqui
				var ran := StringName(str(an) + "r")
				if not sf.has_animation(ran):
					sf.add_animation(ran)
				sf.clear(ran)
				sf.set_animation_loop(ran, false)
				sf.set_animation_speed(ran, float(entry.get("fps", 18.0)))
				var rd: Dictionary = entry["rec"]
				_add_parts(sf, ran, id, rd)
		else:                 # lista de quadros do "attack"
			for fi in entry:
				sf.add_frame(an, Weapons.frame(id, "attack", int(fi)))
	# golpes especiais recortados: {"wair": ["air", primeiro, último, quadro_do_impacto], ...}
	var cuts: Dictionary = w.get("cuts", {})
	for cn in cuts:
		var ce: Array = cuts[cn]
		if Weapons.count(id, ce[0]) == 0:
			continue
		var can := StringName(cn)
		if not sf.has_animation(can):
			sf.add_animation(can)
		sf.clear(can)
		sf.set_animation_loop(can, false)
		sf.set_animation_speed(can, float(w.get("attack_fps", 14.0)))
		_add_cut(sf, can, id, ce)
	# parado em guarda (respirando, trocando o peso de perna)
	var gparts: Array = w.get("guard_parts", [])
	if gparts.size() > 0 and Weapons.count(id, gparts[0]) > 0 and sf.has_animation(&"idle"):
		sf.clear(&"idle")
		sf.set_animation_speed(&"idle", float(w.get("guard_fps", 6.0)))
		sf.set_animation_loop(&"idle", true)
		for pi in gparts.size():
			var gn := Weapons.count(id, gparts[pi])
			# pula o quadro 0 de cada parte (é igual ao último da parte anterior / ao fim do ciclo)
			for i in range(1, gn):
				sf.add_frame(&"idle", Weapons.frame(id, gparts[pi], i))
	var guard: Array = w.get("guard_idle", [])
	if guard.size() >= 3 and Weapons.count(id, guard[0]) > 0 and sf.has_animation(&"idle"):
		sf.clear(&"idle")
		sf.set_animation_speed(&"idle", 7.0)
		for i in range(int(guard[1]), mini(int(guard[2]), Weapons.count(id, guard[0]) - 1) + 1):
			sf.add_frame(&"idle", Weapons.frame(id, guard[0], i))
	# esquiva rolando (K no chão) e estocada pra baixo no ar (↓ + J pulando)
	# [animação, arquivos, fps, primeiro quadro, último quadro (-1 = até o fim)]
	# a estocada usa só a parte do golpe (sem a parte em pé do começo)
	# animações montadas de pedaços: {"nome": [fps, loop, [arquivo, primeiro, último], ...]}
	# (parede com espada, estocada pra baixo nova feita em partes)
	var montadas: Dictionary = w.get("montadas", {})
	for mn in montadas:
		var spec: Array = montadas[mn]
		var man := StringName(mn)
		if not sf.has_animation(man):
			sf.add_animation(man)
		sf.clear(man)
		sf.set_animation_speed(man, float(spec[0]))
		sf.set_animation_loop(man, bool(spec[1]))
		for k in range(2, spec.size()):
			var pe: Array = spec[k]
			var tot := Weapons.count(id, pe[0])
			for i in range(int(pe[1]), mini(int(pe[2]), tot - 1) + 1):
				sf.add_frame(man, Weapons.frame(id, pe[0], i))
	# (o rolamento com espada "wroll" foi tirado: o dash fica o normal, sem arma na mão)
	for extra in [["wdown", "airdown", 14.0, 3, 7], ["wland", "airdown", 14.0, 7, 8]]:
		if montadas.has(extra[0]):
			continue
		var ne := Weapons.count(id, extra[1])
		if ne == 0:
			continue
		var ean := StringName(extra[0])
		if not sf.has_animation(ean):
			sf.add_animation(ean)
		sf.clear(ean)
		sf.set_animation_loop(ean, false)
		sf.set_animation_speed(ean, float(extra[2]))
		var ult: int = ne - 1 if int(extra[4]) < 0 else mini(int(extra[4]), ne - 1)
		for i in range(int(extra[3]), ult + 1):
			sf.add_frame(ean, Weapons.frame(id, extra[1], i))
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
	# recarregar (arcabuz): pólvora, bala e vareta
	var nr := Weapons.count(id, "reload")
	if nr > 0:
		if not sf.has_animation(&"wreload"):
			sf.add_animation(&"wreload")
		sf.clear(&"wreload")
		sf.set_animation_loop(&"wreload", false)
		sf.set_animation_speed(&"wreload", float(w.get("reload_fps", 7.0)))
		for i in nr:
			sf.add_frame(&"wreload", Weapons.frame(id, "reload", i))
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


var _hit_times := {}   # animação do golpe -> segundos até o impacto (calculado dos quadros)

## Golpe feito em partes (começo / meio / fim), cada parte começa no último quadro da anterior.
## entry = {"parts": ["c1a", "c1b", "c1c"], "hit": [parte, quadro], "dur": [preparo, corte, volta]}
## O quadro 0 de cada parte repete o último da anterior, então é pulado (menos na 1ª).
## Devolve o tempo até o quadro do impacto.
func _add_parts(sf: SpriteFrames, an: StringName, id: String, entry: Dictionary) -> float:
	var parts: Array = entry.get("parts", [])
	var hit: Array = entry.get("hit", [1, 4])
	var dur: Array = entry.get("dur", [0.6, 0.8, 1.0])
	var fps := float(entry.get("fps", 18.0))
	var t := 0.0
	var t_hit := 0.0
	for pi in parts.size():
		var nome: String = parts[pi]
		var n := Weapons.count(id, nome)
		var ends: Array = entry.get("ends", [])
		if pi < ends.size() and int(ends[pi]) >= 0:
			n = mini(n, int(ends[pi]) + 1)   # corta quadros finais ruins
		var starts: Array = entry.get("starts", [])
		var ini := (1 if pi > 0 else 0)
		if pi < starts.size():
			ini = maxi(ini, int(starts[pi]))   # pula quadros iniciais ruins
		for i in range(ini, n):
			if pi == int(hit[0]) and i == int(hit[1]):
				t_hit = t
			var d := float(dur[mini(pi, dur.size() - 1)])
			sf.add_frame(an, Weapons.frame(id, nome, i), d)
			t += d / fps
	return t_hit


## Recorte de animação com tempo de golpe estilo Blasphemous:
## antes do impacto = preparação (um pouco mais lenta), impacto = estalo rápido,
## depois = recuperação que segura a pose. entry = [arquivo, primeiro, último, quadro_do_impacto]
func _add_cut(sf: SpriteFrames, an: StringName, id: String, entry: Array) -> void:
	var nome: String = entry[0]
	var tot := Weapons.count(id, nome)
	var a := int(entry[1]) if entry.size() > 1 else 0
	var b := mini(int(entry[2]) if entry.size() > 2 else tot - 1, tot - 1)
	var hit := int(entry[3]) if entry.size() > 3 else -1
	for i in range(a, b + 1):
		var d := 1.0
		if hit >= 0:
			if i < hit - 1:
				d = 1.15    # preparação
			elif i <= hit:
				d = 0.55    # o corte em si: rapidinho
			elif i == b:
				d = 1.6     # segura a pose final um instante
			else:
				d = 0.9
		sf.add_frame(an, Weapons.frame(id, nome, i), d)


# ---------- corte em pixel art (estilo Blasphemous) ----------
const SLASH_PIX := 2.0          # cada "pixel" do corte = 2 unidades locais (x1.5 do herói = 3px na tela)
static var _slash_cache := {}

## monta os 3 quadros do corte: cheio -> afinando -> só fiapos
func _slash_frames(key: String, r_px: int, a0: float, a1: float, col: Color) -> Array:
	if _slash_cache.has(key):
		return _slash_cache[key]
	var sz := r_px * 2 + 6
	var cx := sz / 2.0
	var cy := sz / 2.0
	var claro := col.lerp(Color.WHITE, 0.55)
	var escuro := col.darkened(0.35)
	var frames: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for k in 3:
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var ts: float = [0.0, 0.35, 0.7][k]          # o começo do arco vai sumindo
		var esp: float = [0.55, 0.34, 0.15][k]       # espessura máxima (fração do raio)
		for y in sz:
			for x in sz:
				var dx := x + 0.5 - cx
				var dy := (y + 0.5 - cy) / 0.8
				var rad := sqrt(dx * dx + dy * dy)
				if rad > r_px or rad < r_px * 0.4:
					continue
				var ang := atan2(dy, dx)
				var t := (ang - a0) / (a1 - a0)
				if t < ts or t > 1.0:
					continue
				var u := (t - ts) / (1.0 - ts)
				# grosso perto da ponta da lâmina (frente do corte), fino no rabo
				var prof := pow(u, 0.6) * pow(1.0 - u, 0.25) * 1.5
				var th := maxf(prof * esp * r_px, 1.0)
				var dentro := r_px - rad
				if dentro > th:
					continue
				var c: Color
				if dentro < 1.0:
					c = escuro if u < 0.5 else claro          # borda de fora
				elif dentro < th * 0.55:
					c = Color.WHITE                           # miolo branco
				else:
					c = claro if dentro < th * 0.8 else col   # cauda pra dentro
				if k == 2 and rng.randf() < 0.45:
					continue                                  # quebra em fiapos
				img.set_pixel(x, y, c)
		# respingos de luz soltos atrás do corte nos últimos quadros
		if k > 0:
			for i in 6 + k * 4:
				var aa := lerpf(a0, a1, rng.randf_range(ts, 1.0))
				var rr := r_px * rng.randf_range(0.75, 1.08)
				var px := int(cx + cos(aa) * rr)
				var py := int(cy + sin(aa) * rr * 0.8)
				if px >= 0 and py >= 0 and px < sz and py < sz:
					img.set_pixel(px, py, claro if rng.randf() < 0.5 else Color.WHITE)
		frames.append(ImageTexture.create_from_image(img))
	_slash_cache[key] = frames
	return frames


## estocada: risco de luz reto em pixel art saindo da ponta da espada + poeira no pé
func _thrust_fx() -> void:
	var f := _facing()
	var key := "thrust"
	if not _slash_cache.has(key):
		var frames: Array = []
		for k in 3:
			var wpx := 64
			var img := Image.create(wpx, 9, false, Image.FORMAT_RGBA8)
			var ini: int = [0, 20, 40][k]
			var grosso: float = [4.0, 2.5, 1.2][k]
			for x in range(ini, wpx):
				var u := float(x - ini) / float(wpx - ini)
				var meia: int = int(round((1.0 - u) * grosso * 2.5)) if u > 0.6 else int(grosso * (0.5 + u))
				for dy in range(-meia, meia + 1):
					var c := Color.WHITE if absi(dy) < maxi(meia - 1, 1) else Color(0.7, 0.85, 1.0)
					if k == 2 and (x + dy) % 3 == 0:
						continue
					img.set_pixel(x, 4 + dy, c)
			frames.append(ImageTexture.create_from_image(img))
		_slash_cache[key] = frames
	var fr: Array = _slash_cache[key]
	var spr := Sprite2D.new()
	spr.texture = fr[0]
	spr.centered = false
	spr.offset = Vector2(0, -4.5)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(SLASH_PIX * f, SLASH_PIX)
	spr.position = Vector2(10.0 * f, 8.0 / scale.y)
	spr.z_index = 3
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = m
	add_child(spr)
	var tw := spr.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(func(): spr.texture = fr[1])
	tw.tween_interval(0.05)
	tw.tween_callback(func(): spr.texture = fr[2])
	tw.tween_property(spr, "modulate:a", 0.0, 0.08)
	tw.tween_callback(spr.queue_free)
	Vfx.play("faisca", to_global(spr.position + Vector2(64.0 * SLASH_PIX * f, 0)), 1.0, f < 0.0, -1, 2.0)


## tipo do corte -> ângulos do arco (radianos; 0 = pra frente, + = pra baixo)
const SLASH_ARCS := {
	# o efeito corre AO CONTRÁRIO do balanço (pedido do Gabriel):
	0: [1.2, -1.9],       # corte 1 desce de cima -> efeito sobe
	1: [-2.0, 1.3],       # corte 2 sobe -> efeito desce
	2: [1.5, -1.3],       # corte 3 desce na diagonal -> efeito sobe na diagonal
	"up": [1.4, -2.6],    # corte subindo
	"air": [-2.3, 1.6],   # giro no ar
}

func _slash_trail(step) -> void:
	var w: Dictionary = Weapons.data(weapon_id)
	var col: Color = w.get("trail", Color(0.75, 0.85, 1.0))
	var f := _facing()
	var arc: Array = SLASH_ARCS.get(step, SLASH_ARCS[0])
	var a0: float = arc[0]
	var a1: float = arc[1]
	if a1 < a0:   # arco "ao contrário": desenha igual e espelha na vertical
		a0 = -arc[0]
		a1 = -arc[1]
	var big := 1.25 if (step is int and step == 2) else 1.0
	var r_px := int(float(w.get("reach", 120.0)) * 0.6 * big / scale.x / SLASH_PIX)
	var frames := _slash_frames("%s_%d_%s" % [str(step), r_px, col.to_html()], r_px, a0, a1, col)
	var spr := Sprite2D.new()
	spr.texture = frames[0]
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(SLASH_PIX * f, SLASH_PIX * (-1.0 if arc[1] < arc[0] else 1.0))
	spr.position = Vector2(-6.0 * f, -6.0 / scale.y)
	spr.modulate = Color(1, 1, 1, 0.92)
	spr.z_index = 3
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = m
	add_child(spr)
	var tw := spr.create_tween()
	tw.tween_interval(0.065)
	tw.tween_callback(func(): spr.texture = frames[1])
	tw.tween_interval(0.05)
	tw.tween_callback(func(): spr.texture = frames[2])
	tw.tween_property(spr, "modulate:a", 0.0, 0.08)
	tw.tween_callback(spr.queue_free)
	var ponta := spr.position + Vector2(cos(a1) * r_px * SLASH_PIX * f, sin(a1) * r_px * SLASH_PIX * 0.8 * spr.scale.y / SLASH_PIX)
	Vfx.play("faisca", to_global(ponta), 0.9, f < 0.0, -1, 2.0)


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


var _atk_kind := ""        # "" = combo normal; "air" / "up" / "thrust" = golpes especiais
var _dash_recent := 0.0    # janela pra emendar a estocada logo depois da esquiva


## começa um golpe especial (fora do combo)
func _start_special(an: StringName, kind: String) -> void:
	var idir := _input_dir()
	if idir != 0.0:
		sprite.flip_h = idir < 0.0
	_atk_kind = kind
	_atk_t = 0.0
	_atk_free = 99.0
	attacking = true
	landing = false
	crouching = false
	kneeling = false
	combo_queued = false
	combo_step = 0
	combo_timer = 0.0
	sprite.play(an)
	_queue_hit()
	if kind == "up" and is_on_floor():
		velocity.y = minf(velocity.y, -180.0)   # pulinho no corte subindo
	if kind == "air":
		velocity.y = minf(velocity.y, -60.0)    # segura no ar um instante (sensação de peso)


func _try_attack() -> void:
	if picking:
		return
	if dashing and not (sprite.sprite_frames.has_animation(&"wthrust") and is_on_floor() and not is_wolf):
		return
	_atk_kind = ""
	if is_lady:
		_try_light("bolt")   # a dama não bate: o botão de ataque solta magia de luz
		return
	_stop_kneel()
	var sfr := sprite.sprite_frames
	var cima := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	# ↑ + J no chão com a espada: corte subindo (e a Lâmina Errante, se aprendeu, solta a onda junto)
	if not attacking and cima and is_on_floor() and not is_wolf and sfr.has_animation(&"wup"):
		Poderes.lamina(self)
		_start_special(&"wup", "up")
		return
	# Lâmina Errante (HUMANO): ↑ + ataque com a espada solta uma onda cortante
	if not attacking and cima and Poderes.lamina(self):
		return
	# J logo depois/durante a esquiva: estocada avançando (Sacred Thrust do Blasphemous)
	if not attacking and (dashing or _dash_recent > 0.0) and is_on_floor() and not is_wolf and sfr.has_animation(&"wthrust"):
		dashing = false
		_start_special(&"wthrust", "thrust")
		velocity.x = _facing() * 620.0
		_lunge_t = 0.18
		return
	# J no ar (sem ↓): corte girando no ar
	if not attacking and not is_on_floor() and not is_wolf and not (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) \
			and sfr.has_animation(&"wair"):
		_start_special(&"wair", "air")
		return
	# estocada pra baixo no ar (↓ + J com a espada): cai cravando e quica em quem acertar
	if not attacking and not plunging and not is_on_floor() and not is_wolf and not is_lady \
			and (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) \
			and sprite.sprite_frames.has_animation(&"wdown"):
		_start_plunge()
		return
	if attacking and str(sprite.animation).length() == 3 and str(sprite.animation).ends_with("r") and str(sprite.animation).begins_with("w"):
		_cancel_attack()   # estava só voltando pra guarda: bate de novo na hora
		if combo_step >= COMBO.size() - 1:
			combo_step = -1
			combo_timer = 1.0
	if attacking:
		var ranged := weapon_id != "" and bool(Weapons.data(weapon_id).get("ranged", false))
		if combo_step < COMBO.size() - 1 and _can_cancel_attack() and COMBO != WOLF_COMBO and not ranged and not _flow_combo():
			_cancel_attack()   # o golpe já acertou: emenda o próximo na hora (combo fluido)
			combo_timer = 1.0  # garante que avança pro próximo golpe (não recomeça do 1º)
		else:
			if combo_step < COMBO.size() - 1:
				combo_queued = true
			return
	# vira pro lado que está apertando antes de bater
	var idir := _input_dir()
	if idir != 0.0:
		sprite.flip_h = idir < 0.0
	_atk_t = 0.0
	_atk_free = 99.0
	if is_wolf and _wolf_frames and _wolf_frames.has_animation(&"wc1"):
		if COMBO != WOLF_COMBO:
			COMBO = WOLF_COMBO
			combo_step = 0
	elif COMBO == WOLF_COMBO:
		_refresh_combo()
	attacking = true
	landing = false
	crouching = false
	kneeling = false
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
	if _can_cancel_attack():
		_cancel_attack()   # golpe já acertou: dá pra sair de dash
	if dashing or attacking or casting:
		return
	var on_floor := is_on_floor()
	if not on_floor:
		if not can_air_dash or Game.is_locked("air_dash"):
			return   # dash no ar ainda não liberado (só no chão)
		can_air_dash = false
	dashing = true
	_dash_recent = 0.45
	ghost_timer = 0.0
	on_floor = on_floor and slide
	if not on_floor:
		dash_timer = stand_dash_time if is_on_floor() else air_dash_time
	else:
		dash_timer = dash_time
	# dash vai pra onde você está apertando (não só pra onde está olhando)
	var idir := _input_dir()
	dash_dir = idir if idir != 0.0 else _facing()
	sprite.flip_h = dash_dir < 0.0
	Vfx.play("poeira", _feet() + Vector2(-dash_dir * 20.0, -14.0), 1.4, dash_dir < 0.0, -1, 1.4)
	crouching = false
	landing = false
	flipping = false
	if on_floor:
		_set_low(true)
		sprite.play("slide")
		Sfx.play("slide")
	elif is_on_floor() and not is_lady and not is_wolf and sprite.sprite_frames.has_animation(&"wroll"):
		sprite.play("wroll")   # com a espada: esquiva rolando (invencível durante o dash)
		Sfx.play("slide")
	else:
		sprite.play("dash")  # dash em pé (chão e ar): passada da corrida
		Sfx.play("dash")
	if is_on_floor():
		Sfx.dust(get_parent(), _feet(), dash_dir, true)


## Está em pé numa plataforma atravessável (camada 4)?
func _on_platform() -> bool:
	if not is_on_floor():
		return false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if c.get_normal().y < -0.5 and o is CollisionObject2D and o.get_collision_layer_value(4):
			return true
	return false


var _drop_t := 0.0

# ---------------- COMBATE FLUIDO ----------------
var _coyote := 0.0       # ainda pode pular logo depois de sair da beirada
var _jump_buf := 0.0     # apertou pular um pouquinho antes de poder: pula assim que der
var _atk_t := 0.0        # tempo desde que o golpe começou
var _atk_free := 99.0    # depois desse tempo o golpe já acertou e pode ser cancelado
var _lunge_t := 0.0      # passinho pra frente a cada golpe


# ---------------- ESTOCADA PRA BAIXO NO AR ----------------
var plunging := false
var _plunge_hit: Array = []

func _start_plunge() -> void:
	plunging = true
	_plunge_hit.clear()
	landing = false
	flipping = false
	velocity = Vector2(velocity.x * 0.3, -180.0)   # sobe um tiquinho antes de despencar
	sprite.play("wdown")
	Sfx.play("swing", 0.0, 0.05)


func _update_plunge(delta: float) -> void:
	# acelera pra baixo até a velocidade máxima, quase sem andar pro lado
	velocity.y = minf(velocity.y + gravity * 2.2 * delta, 1100.0)
	velocity.x = move_toward(velocity.x, _input_dir() * 90.0, 600.0 * delta)
	move_and_slide()
	# acerta quem estiver logo abaixo da ponta da espada
	if velocity.y > 200.0:
		var ponta := global_position + Vector2(0, 95)
		for e in get_tree().get_nodes_in_group("enemies"):
			if not (e is Node2D) or _plunge_hit.has(e) or e.get("state") == "dead":
				continue
			var largura := 60.0 + (170.0 if e.is_in_group("boss") else 0.0)
			var altura := 80.0 + (200.0 if e.is_in_group("boss") else 0.0)
			if absf(e.global_position.x - ponta.x) < largura and absf(e.global_position.y - ponta.y) < altura:
				_plunge_hit.append(e)
				var w: Dictionary = Weapons.data(weapon_id)
				e.take_damage(Game.melee_damage(int(w.get("damage", 3))) + 2, global_position.x)
				Vfx.play("impacto", e.global_position + Vector2(0, -20), 1.5)
				Sfx.play(str(w.get("hit_sound", "branch_hit")), -2.0, 0.1)
				Game.hitstop(0.07)
				Game.shake(6.0, 4)
				velocity.y = -520.0   # quica no inimigo (dá pra emendar outro ataque no ar)
				can_double_jump = true
				can_air_dash = true
				plunging = false
				sprite.play("jump")
				return
	if is_on_floor():
		plunging = false
		Game.shake(5.0, 4)
		Vfx.play("poeira", _feet(), 1.8)
		Sfx.play("land", 0.0, 0.05)
		landing = true
		# crava no chão (ajoelhado com a espada) e levanta
		if sprite.sprite_frames.has_animation(&"wland"):
			sprite.play("wland")
		else:
			sprite.play("land" if sprite.sprite_frames.has_animation(&"land") else "idle")


## O golpe já acertou? Então pulo, dash ou o próximo golpe cortam o resto da animação.
## combo feito como uma animação contínua: o próximo golpe espera o pedaço atual terminar
## (assim a espada faz o caminho inteiro, sem pular quadros)
func _flow_combo() -> bool:
	return weapon_id != "" and not is_lady and COMBO != WOLF_COMBO and bool(Weapons.data(weapon_id).get("flow", false)) \
		and str(sprite.animation) in ["w1", "w2", "w3"]


func _can_cancel_attack() -> bool:
	return attacking and _atk_t >= _atk_free


func _cancel_attack() -> void:
	attacking = false
	combo_queued = false
	combo_timer = maxf(combo_timer, combo_grace)


func _input_dir() -> float:
	var d := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		d -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		d += 1.0
	return d


## Desce da plataforma: para de colidir com as plataformas por um instante.
func _drop_through() -> void:
	if dashing or attacking or casting:
		return
	_stop_kneel()
	set_collision_mask_value(4, false)
	position.y += 4.0
	velocity.y = 120.0
	_drop_t = 0.28
	landing = false
	crouching = false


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
	_dash_recent = maxf(0.0, _dash_recent - delta)
	_regen(delta)
	_atk_t += delta
	# apertou o próximo golpe cedo: sai assim que o golpe atual acertar (não espera a animação toda)
	if combo_queued and not _flow_combo() and _can_cancel_attack() and COMBO != WOLF_COMBO and combo_step < COMBO.size() - 1 \
			and not (weapon_id != "" and bool(Weapons.data(weapon_id).get("ranged", false))):
		_cancel_attack()
		_try_attack()
	if _jump_buf > 0.0:
		_jump_buf -= delta
	_coyote = 0.12 if is_on_floor() else maxf(0.0, _coyote - delta)
	if _drop_t > 0.0:
		_drop_t -= delta
		if _drop_t <= 0.0:
			set_collision_mask_value(4, true)   # volta a pisar nas plataformas
	var dir := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1.0
	if teste_dir != 0.0:
		dir = teste_dir   # teste automático (MCP): finge que está segurando ← ou →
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

	if plunging:
		_update_plunge(delta)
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
			spd = (wolf_run_speed * (1.25 if Game.talent("f_galope") > 0 else 1.0)) if running else wolf_speed
		if is_lady:
			spd = lady_run_speed if running else lady_speed
		if crouching:
			spd = 0.0   # deitado fica parado (só vira de lado)
		var factor := (0.5 if weapon_id != "" else attack_move_factor) if (attacking and is_on_floor()) else 1.0
		if (casting or picking) and is_on_floor():
			factor = 0.0
		_update_charge(delta)
		if casting and not cast_fired and not charging and sprite.animation == &"cast" and sprite.frame >= 4:
			_fire()
		velocity.x = dir * spd * factor
		if _walljump_t > 0.0:
			velocity.x = _wall_n * walljump_push   # logo depois do pulo na parede: é empurrado pra longe dela
		if _lunge_t > 0.0:
			_lunge_t -= delta
			velocity.x += _facing() * (340.0 if weapon_id != "" else 240.0)   # o golpe avança um passo (espada pesa mais)
		if _wolf_prepping:
			velocity.x = 0.0   # agachado tomando impulso pro bote

		if dir != 0.0 and not attacking:
			sprite.flip_h = dir < 0.0

	# dama: depois do segundo pulo, segurar o pulo faz ela planar (cai devagar)
	gliding = is_lady and not is_on_floor() and not can_double_jump and not flipping \
			and not dashing and not attacking and not casting and velocity.y > 0.0 \
			and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))
	if gliding:
		velocity.y = minf(velocity.y, glide_fall_speed)

	_update_wall(delta, dir)
	move_and_slide()
	if wall_cling and (is_on_floor() or not is_on_wall()):
		wall_cling = false   # chegou no chão ou a parede acabou

	if is_on_floor():
		gliding = false
		can_double_jump = true
		can_air_dash = true
		flipping = false
	# pulo guardado (apertou um pouquinho antes de poder): sai agora
	if _jump_buf > 0.0 and not attacking and not dashing and not casting and (is_on_floor() or (can_double_jump and not Game.is_locked("double_jump") and not is_wolf)):
		_jump_buf = 0.0
		_try_jump()

	# segurança: se alguma outra animação cortou a magia, libera o personagem
	if casting and sprite.animation != &"cast" \
			and not (sprite.animation in [&"l_bolt", &"l_nova", &"l_pillar", &"cast_raio", &"cast_terra"]):   # poses de magia (dama / raio / terra)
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
		if is_wolf and _wolf_leap and sprite.sprite_frames.has_animation(&"land_r"):
			sprite.play("land_r")
		else:
			sprite.play("land")
	if is_wolf and not is_on_floor() and was_on_floor:
		_wolf_leap = absf(velocity.x) > wolf_speed + 20.0   # saiu do chão correndo de 4 patas
	if is_wolf and is_on_floor():
		_wolf_leap = false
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
	if transforming or orando:
		return
	var still: bool = is_on_floor() and dir == 0.0 and not down and not attacking and not casting \
		and not dashing and not landing and not flipping and not picking and absf(velocity.y) < 1.0 \
		and not Game.cutscene and not _wolf_prepping   # em diálogo fica de lado, sem virar nem ajoelhar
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
		if is_wolf and sprite.sprite_frames.has_animation(&"howl"):
			kneeling = true   # parado muito tempo: uiva pra lua
			sprite.play("howl")
			_wolf_howl_sound()
			return
		# com o manto: põe o capuz, some e reaparece tirando o capuz
		if cloak_on and not is_lady and not is_wolf and sprite.sprite_frames.has_animation(&"hood"):
			_hood_start()
			return
		if not is_lady and not is_wolf and man_frames.has_animation(&"kneel") and man_frames.get_frame_count(&"kneel") > 0:
			kneeling = true
			sprite.play("kneel")
		else:
			_show_front(true, false)


func _stop_kneel() -> void:
	if _hood_state != 0:
		_hood_cancel()
	if kneeling:
		kneeling = false
		if sprite.animation in [&"kneel", &"grieve", &"widle", &"howl", &"hood"]:
			sprite.play("idle")


# ================= MANTO COM CAPUZ =================
## Vestido na loja: todas as animações do rapaz trocam pelos quadros com manto
## (res://assets/player_manto/, feitos no Pixellab). Parado muito tempo com o manto:
## põe o capuz, some (fica invisível) e reaparece tirando o capuz.
const CLOAK_DIR := "res://assets/player_manto/"
var cloak_on := false
var _cloak_orig := {}        # caminho do quadro com manto -> quadro original
const CLOAK_FULL := {&"walk": "cwalk_", &"run": "crun_"}
var _cloak_saved := {}       # animação -> [quadros originais, velocidade]
var _hood_state := 0         # 0 nada, 1 pondo o capuz/invisível, 2 tirando o capuz
var _hood_tween: Tween
var invisible := false       # sumiu com o capuz (inimigos podem checar)


func refresh_gear() -> void:
	# chamado pela loja ao comprar/equipar
	var want := str(Game.equipped.get("cloak", "")) != ""
	if want != cloak_on:
		cloak_on = want
		_apply_cloak(true)


func _apply_cloak(rebuild := false) -> void:
	cloak_on = str(Game.equipped.get("cloak", "")) != ""
	if man_frames == null:
		return
	_cloak_swap(man_frames, cloak_on)
	# andar e correr com manto foram refeitos inteiros (o manto balança/voa):
	# trocam a animação toda e ajustam a velocidade pra durar o mesmo ciclo
	for anim in CLOAK_FULL:
		var pre: String = CLOAK_FULL[anim]
		var n := 0
		while ResourceLoader.exists(CLOAK_DIR + "%s%d.png" % [pre, n]):
			n += 1
		if n == 0 or not man_frames.has_animation(anim):
			continue
		if cloak_on and not _cloak_saved.has(anim):
			var old: Array = []
			for i in man_frames.get_frame_count(anim):
				old.append([man_frames.get_frame_texture(anim, i), man_frames.get_frame_duration(anim, i)])
			_cloak_saved[anim] = [old, man_frames.get_animation_speed(anim)]
			man_frames.clear(anim)
			for i in n:
				man_frames.add_frame(anim, load(CLOAK_DIR + "%s%d.png" % [pre, i]))
			man_frames.set_animation_speed(anim, float(_cloak_saved[anim][1]) * float(n) / float(maxi(1, old.size())))
		elif not cloak_on and _cloak_saved.has(anim):
			man_frames.clear(anim)
			for fr in _cloak_saved[anim][0]:
				var t: Texture2D = fr[0]
				if t and _cloak_orig.has(t.resource_path):
					t = load(_cloak_orig[t.resource_path])   # volta pro quadro sem manto
				man_frames.add_frame(anim, t, fr[1])
			man_frames.set_animation_speed(anim, _cloak_saved[anim][1])
			_cloak_saved.erase(anim)
	# capuz: 9 quadros (puxa o capuz por cima da cabeça)
	if cloak_on and ResourceLoader.exists(CLOAK_DIR + "hood_0.png"):
		if not man_frames.has_animation(&"hood"):
			man_frames.add_animation(&"hood")
		man_frames.clear(&"hood")
		man_frames.set_animation_loop(&"hood", false)
		man_frames.set_animation_speed(&"hood", 8.0)
		for i in 9:
			man_frames.add_frame(&"hood", load(CLOAK_DIR + "hood_%d.png" % i), 1.4 if i == 8 else 1.0)
	if rebuild and not is_lady and not is_wolf:
		equip_weapon(weapon_id)   # remonta as animações da arma por cima das novas


func _cloak_swap(sf: SpriteFrames, on: bool) -> void:
	for anim in sf.get_animation_names():
		for i in sf.get_frame_count(anim):
			var tex := sf.get_frame_texture(anim, i)
			if tex == null:
				continue
			var p := tex.resource_path
			var np := ""
			if on and (p.begins_with("res://assets/player/") or p.begins_with(WOLF_DIR + "transform_")):
				var alt := CLOAK_DIR + p.get_file()
				if ResourceLoader.exists(alt):
					np = alt
					_cloak_orig[alt] = p
			elif not on and _cloak_orig.has(p):
				np = _cloak_orig[p]
			if np != "":
				sf.set_frame(anim, i, load(np), sf.get_frame_duration(anim, i))


func _hood_start() -> void:
	kneeling = true
	_hood_state = 1
	sprite.play("hood")


func _hood_vanish() -> void:
	# capuz posto: o corpo vai sumindo, tremeluzindo como sombra
	if _hood_tween:
		_hood_tween.kill()
	var base := man_tint
	_hood_tween = create_tween()
	_hood_tween.tween_property(sprite, "modulate", Color(base.r * 0.6, base.g * 0.6, base.b * 0.9, 0.55), 0.25)
	_hood_tween.tween_property(sprite, "modulate:a", 0.75, 0.08)
	_hood_tween.tween_property(sprite, "modulate:a", 0.25, 0.18)
	_hood_tween.tween_property(sprite, "modulate:a", 0.45, 0.06)
	_hood_tween.tween_property(sprite, "modulate:a", 0.0, 0.45)
	_hood_tween.tween_callback(func(): invisible = true)
	_hood_tween.tween_interval(2.6)
	_hood_tween.tween_callback(func(): invisible = false)
	_hood_tween.tween_property(sprite, "modulate:a", 0.35, 0.35)
	_hood_tween.tween_property(sprite, "modulate:a", 0.15, 0.08)
	_hood_tween.tween_property(sprite, "modulate", base, 0.4)
	_hood_tween.tween_callback(func():
		if _hood_state == 1:
			_hood_state = 2
			sprite.play_backwards("hood"))   # tira o capuz
	_hood_smoke()


func _hood_smoke() -> void:
	# fumaça escura subindo do manto enquanto some
	var p := CPUParticles2D.new()
	p.amount = 26
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.35
	p.position = Vector2(0, 10)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(14, 36)
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	var g := Gradient.new()
	g.set_color(0, Color(0.12, 0.13, 0.17, 0.75))
	g.set_color(1, Color(0.12, 0.13, 0.17, 0.0))
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _hood_cancel() -> void:
	# mexeu no meio: aparece na hora
	_hood_state = 0
	invisible = false
	if _hood_tween:
		_hood_tween.kill()
		_hood_tween = null
	sprite.modulate = man_tint


func _show_front(to_front: bool, _instant: bool) -> void:
	# usa a animação de virar (feita no PixelLab); ao se mexer volta de lado na hora
	facing_front = to_front
	front.modulate.a = 0.0
	sprite.modulate.a = 1.0
	if to_front:
		sprite.play("turn")


func _update_animation(dir: float, running: bool) -> void:
	if transforming or orando:
		return
	if attacking or dashing or flipping or casting or picking or kneeling or _wolf_prepping:
		return
	if gliding:
		_play("glide")
		return
	if landing:
		if dir != 0.0 or crouching:
			landing = false
		else:
			return
	if wall_cling:
		_ensure_wall_anim()
		if sprite.sprite_frames.has_animation(&"wall"):
			if sprite.animation == &"wall_in" and sprite.is_playing():
				pass   # ainda está agarrando na parede (animação de entrada)
			elif sprite.animation != &"wall" and sprite.animation != &"wall_in" and sprite.sprite_frames.has_animation(&"wall_in"):
				sprite.play("wall_in")
			else:
				_play("wall")
			return
	if not is_on_floor():
		var jn := "jump" if velocity.y < 0.0 else "fall"
		if is_wolf and _wolf_leap and sprite.sprite_frames.has_animation(StringName(jn + "_r")):
			jn += "_r"
		_play(jn)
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
	if a == &"wreload":
		attacking = false
		_gun_loaded = true
		combo_step = 0
		sprite.play("idle")
		return
	if a in COMBO and _gun_is_ranged():
		combo_queued = false
		combo_step = 0
		if not _gun_loaded and sprite.sprite_frames.has_animation(&"wreload"):
			sprite.play("wreload")   # depois do tiro: carrega de novo (pólvora, bala, vareta)
			_gun_reload_fx()
		else:
			attacking = false
			_gun_loaded = true
		return
	if a in COMBO or a in [&"wair", &"wup", &"wthrust"]:
		if combo_queued and combo_step < COMBO.size() - 1:
			combo_step += 1
			combo_queued = false
			_atk_t = 0.0
			_atk_free = 99.0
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
			# parou de apertar: em vez de pular pra pose parada, faz a volta pra guarda
			var rec := StringName(str(a) + "r")
			if a in COMBO and sprite.sprite_frames.has_animation(rec) and is_on_floor():
				attacking = true
				_atk_t = 0.0
				_atk_free = 0.0          # a volta pode ser cancelada na hora (andar, pular, bater de novo)
				if combo_step < COMBO.size() - 1:
					combo_timer = combo_grace + 2.0
				sprite.play(rec)
	elif str(a).begins_with("w") and str(a).ends_with("r") and str(a).length() == 3:
		attacking = false   # terminou a volta pra guarda
	elif a == &"cast":
		if not cast_fired:
			_fire()
		casting = false
	elif a == &"cast_raio" or a == &"cast_terra":
		casting = false
		sprite.play("idle")
	elif a == &"land" or a == &"land_r" or a == &"wland":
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
	elif a == &"jump_prep":
		_wolf_prepping = false
		if is_on_floor() and is_wolf:
			_wolf_launch(false)
	elif a == &"howl":
		kneeling = false
		idle_timer = 0.0
		sprite.play("idle")
	elif a == &"hood":
		if _hood_state == 1:
			_hood_vanish()          # capuz posto: some
		elif _hood_state == 2:
			_hood_state = 0         # tirou o capuz: volta ao normal e espera de novo
			kneeling = false
			idle_timer = 0.0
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
var is_wolf := false:
	set(v):
		is_wolf = v
		if hud_face:
			_update_hud()   # troca o rosto do HUD (homem <-> lobisomem)
var transforming := false
var _wolf_frames: SpriteFrames
var _to_wolf := true
var _wolf_new_anims := false   # já tem as animações novas do Pixellab (pasta anims)
var _wolf_leap := false        # pulou correndo de 4 patas
var _wolf_prepping := false    # agachado tomando impulso pro bote
@export var wolf_jump_velocity: float = -880.0   # bote parado: pulo bem alto
@export var wolf_leap_velocity: float = -820.0   # salto correndo de 4 patas
@export var wolf_leap_boost: float = 1.25        # o salto correndo vai mais longe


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
	_wolf_new_anims = _wolf_add_new_anims(sf)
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
	if cloak_on:
		_cloak_swap(sf, true)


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
	on = false   # a baba agora já vem desenhada nas animações do lobisomem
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
	if absf(velocity.x) > 240.0 and is_on_floor():
		Poderes.galope(self)   # Galope Selvagem: correndo derruba quem encostar
	var f := _facing()
	_drool.position = Vector2(42.0 * f, -6.0)
	_drool.emitting = sprite.animation == &"idle" or randf() < 0.5
	# andar curvado, como quem vai atacar
	var walking := sprite.animation in [&"walk", &"run"] and not _wolf_new_anims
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


# ---------- animações novas do lobisomem (Pixellab, pasta assets/werewolf/anims) ----------
## Cada animação: pasta, quadros usados (início, fim — o fim não entra), quadros por segundo,
## repete?, e quanto tempo cada quadro fica (1 = normal, 2 = o dobro...).
## Quadros a mais no fim do "hold" valem para o último.
const WOLF_ANIMS := {
	"idle": ["idle", 0, 99, 8.0, true, []],
	"howl": ["howl", 0, 99, 8.0, false, [1, 1, 1, 1, 1, 1, 1, 1, 1, 1.4, 1.8, 2.2, 2.2, 2.2, 1.8, 1.4, 1, 1, 1, 1, 1]],
	"walk": ["walk", 0, 99, 11.0, true, []],
	"run": ["galope", 0, 99, 16.0, true, []],
	"wc1": ["combo", 2, 6, 16.0, false, [2.4, 1.6, 0.8, 1.6]],
	"wc2": ["combo", 6, 10, 16.0, false, [1.8, 1.6, 0.8, 1.6]],
	"wc3": ["bite", 0, 99, 16.0, false, [1.2, 1.0, 1.0, 1.0, 1.0, 0.7, 2.6, 1.2, 1.0]],
	"jump_prep": ["beastjump", 0, 6, 18.0, false, [1.0, 1.2, 1.6, 0.8, 0.8, 0.8]],
	"jump": ["beastjump", 6, 10, 10.0, false, []],
	"fall": ["beastjump", 10, 13, 6.0, true, []],
	"land": ["beastjump", 13, 20, 16.0, false, [1.4, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]],
	"jump_r": ["leap", 5, 9, 14.0, false, []],
	"fall_r": ["leap", 9, 12, 6.0, true, []],
	"land_r": ["leap", 14, 17, 14.0, false, []],
}
## tempo até a garra/mordida acertar (segundos depois de começar o golpe), alcance e dano extra
const WOLF_HITS := [[0.16, 115.0, 0], [0.12, 115.0, 0], [0.38, 100.0, 1]]
const WOLF_ANIM_DIR := "res://assets/werewolf/anims/"


func _wolf_load_frames(folder: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var i := 0
	while ResourceLoader.exists(WOLF_ANIM_DIR + "%s/frame_%03d.png" % [folder, i]):
		out.append(load(WOLF_ANIM_DIR + "%s/frame_%03d.png" % [folder, i]))
		i += 1
	return out


func _wolf_add_new_anims(sf: SpriteFrames) -> bool:
	var cache := {}
	var any := false
	for anim_name in WOLF_ANIMS:
		var d: Array = WOLF_ANIMS[anim_name]
		var folder: String = d[0]
		if not cache.has(folder):
			cache[folder] = _wolf_load_frames(folder)
		var frames: Array = cache[folder]
		if frames.is_empty():
			continue
		var a := StringName(anim_name)
		if sf.has_animation(a):
			sf.clear(a)
		else:
			sf.add_animation(a)
		sf.set_animation_speed(a, float(d[3]))
		sf.set_animation_loop(a, bool(d[4]))
		var hold: Array = d[5]
		var first := clampi(int(d[1]), 0, frames.size() - 1)
		var last := clampi(int(d[2]), first + 1, frames.size())
		for i in range(first, last):
			var k := i - first
			var h := 1.0
			if not hold.is_empty():
				h = float(hold[mini(k, hold.size() - 1)])
			sf.add_frame(a, frames[i], h)
		any = true
	return any


func _wolf_queue_hit() -> void:
	var step := combo_step
	var info: Array = WOLF_HITS[mini(step, WOLF_HITS.size() - 1)]
	Sfx.play("swing", -6.0 if step < 2 else -2.0, 0.15)
	get_tree().create_timer(float(info[0])).timeout.connect(func():
		if attacking and combo_step == step and COMBO == WOLF_COMBO:
			if step == 2:
				_voice("goblin_hurt_2", -2.0, 0.6)   # rosnado da mordida
			_shake(3.0 if step < 2 else 6.0)
			_melee_hit(float(info[1]), 1 + Game.talent("f_garras") + int(info[2]))
			if step == 2:
				Poderes.sangue(self))   # Magia de Sangue: a mordida cura


func _wolf_howl_sound() -> void:
	var p := "res://assets/werewolf/uivo.ogg"
	if ResourceLoader.exists(p):
		var a := AudioStreamPlayer.new()
		a.stream = load(p)
		a.volume_db = -4.0
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)


func _wolf_launch(leap: bool) -> void:
	velocity.y = wolf_leap_velocity if leap else wolf_jump_velocity
	if leap:
		velocity.x *= wolf_leap_boost
	_wolf_leap = leap
	landing = false
	crouching = false
	Sfx.play("jump", 0.0, 0.1)
	Sfx.dust(get_parent(), _feet(), 1.6, false)
	_shake(2.0)
	sprite.play("jump_r" if leap and sprite.sprite_frames.has_animation(&"jump_r") else "jump")


# ---------- arcabuz (arma de fogo) ----------
var _gun_loaded := true


func _gun_is_ranged() -> bool:
	return weapon_id != "" and bool(Weapons.data(weapon_id).get("ranged", false))


## ponto da boca do cano, a partir do pixel dela no quadro de 256 px do tiro
func _gun_muzzle() -> Vector2:
	var w: Dictionary = Weapons.data(weapon_id)
	var px: Vector2 = w.get("muzzle_px", Vector2(250, 150))
	var f := _facing()
	return to_global(Vector2((px.x - 128.0) * 0.5 * f, -5.0 + (px.y - 128.0) * 0.5))


func _gun_queue_shot() -> void:
	var w: Dictionary = Weapons.data(weapon_id)
	get_tree().create_timer(float(w.get("fire_delay", 0.35))).timeout.connect(func():
		if attacking and _gun_is_ranged():
			_gun_fire())


func _gun_fire() -> void:
	var w: Dictionary = Weapons.data(weapon_id)
	_gun_loaded = false
	var f := _facing()
	var muzzle := _gun_muzzle()
	# alvo: o inimigo mais perto na linha do cano
	var best: Node2D = null
	var best_d := float(w.get("reach", 900.0))
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = e.global_position.x - global_position.x
		var dy: float = absf(e.global_position.y - (global_position.y + 70.0))
		if signf(dx) == f and absf(dx) <= best_d and dy < 120.0:
			best_d = absf(dx)
			best = e
	var end := muzzle + Vector2(f * float(w.get("reach", 900.0)), 0)
	if best:
		end = Vector2(best.global_position.x, muzzle.y)
		var total := Game.melee_damage(int(w.get("damage", 8)))
		best.take_damage(total, global_position.x)
		_gun_impact(end)
	# som, tremida e coice
	Sfx.play("thunder", -3.0, 0.15)
	Sfx.play("branch_hit", 2.0, 0.2)
	_shake(9.0)
	velocity.x -= f * 140.0
	_gun_flash(muzzle, f)
	_gun_tracer(muzzle, end)
	_gun_smoke(muzzle, f)


func _gun_flash(at: Vector2, f: float) -> void:
	# clarão de fogo saindo da boca do cano
	var flash := Node2D.new()
	flash.global_position = at
	flash.z_index = 6
	get_parent().add_child(flash)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 10:
		var a := lerpf(-0.55, 0.55, i / 9.0)
		var r := 46.0 if i % 2 == 0 else 22.0
		pts.append(Vector2(cos(a) * r * f, sin(a) * r * 0.9))
	pts.append(Vector2.ZERO)
	poly.polygon = pts
	poly.color = Color(1.0, 0.75, 0.25)
	poly.material = mat
	flash.add_child(poly)
	var core := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		cp.append(Vector2(cos(a) * 12.0 + 8.0 * f, sin(a) * 9.0))
	core.polygon = cp
	core.color = Color(1, 1, 0.85)
	core.material = mat
	flash.add_child(core)
	var light := PointLight2D.new()
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.8, 0.4, 1))
	gr.set_color(1, Color(1, 0.5, 0.1, 0))
	g.gradient = gr
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	light.texture = g
	light.energy = 2.2
	light.texture_scale = 2.2
	flash.add_child(light)
	# faíscas
	var sp := CPUParticles2D.new()
	sp.one_shot = true
	sp.amount = 28
	sp.lifetime = 0.45
	sp.explosiveness = 1.0
	sp.direction = Vector2(f, 0)
	sp.spread = 22.0
	sp.initial_velocity_min = 260.0
	sp.initial_velocity_max = 620.0
	sp.gravity = Vector2(0, 500)
	sp.scale_amount_min = 1.5
	sp.scale_amount_max = 3.0
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 0.8))
	sg.set_color(1, Color(1, 0.4, 0.1, 0))
	sp.color_ramp = sg
	sp.material = mat
	flash.add_child(sp)
	sp.emitting = true
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector2(1.35, 1.2), 0.07)
	tw.parallel().tween_property(poly, "modulate:a", 0.0, 0.16).set_delay(0.06)
	tw.parallel().tween_property(core, "modulate:a", 0.0, 0.14).set_delay(0.05)
	tw.parallel().tween_property(light, "energy", 0.0, 0.25)
	tw.tween_interval(0.5)
	tw.tween_callback(flash.queue_free)


func _gun_smoke(at: Vector2, f: float) -> void:
	# fumaça de pólvora que sobe devagar
	var sm := CPUParticles2D.new()
	sm.global_position = at
	sm.z_index = 5
	sm.one_shot = true
	sm.amount = 22
	sm.lifetime = 1.8
	sm.explosiveness = 0.85
	sm.direction = Vector2(f, -0.3)
	sm.spread = 35.0
	sm.initial_velocity_min = 40.0
	sm.initial_velocity_max = 140.0
	sm.damping_min = 60.0
	sm.damping_max = 110.0
	sm.gravity = Vector2(0, -28)
	var stex := GradientTexture2D.new()
	var sgr := Gradient.new()
	sgr.set_color(0, Color(1, 1, 1, 1))
	sgr.set_color(1, Color(1, 1, 1, 0))
	stex.gradient = sgr
	stex.fill = GradientTexture2D.FILL_RADIAL
	stex.fill_from = Vector2(0.5, 0.5)
	stex.fill_to = Vector2(1.0, 0.5)
	stex.width = 32
	stex.height = 32
	sm.texture = stex
	sm.scale_amount_min = 0.6
	sm.scale_amount_max = 1.3
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.0))
	sm.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.83, 0.8, 0.75))
	g.set_color(1, Color(0.5, 0.5, 0.52, 0.0))
	sm.color_ramp = g
	get_parent().add_child(sm)
	sm.emitting = true
	sm.finished.connect(sm.queue_free)


func _gun_tracer(a: Vector2, b: Vector2) -> void:
	var line := Line2D.new()
	line.width = 3.0
	line.add_point(a)
	line.add_point(b)
	line.default_color = Color(1.0, 0.85, 0.5, 0.9)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = mat
	line.z_index = 5
	get_parent().add_child(line)
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.12)
	tw.tween_callback(line.queue_free)


func _gun_impact(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.global_position = at
	p.z_index = 6
	p.one_shot = true
	p.amount = 18
	p.lifetime = 0.4
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 600)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.9, 0.6))
	g.set_color(1, Color(0.7, 0.1, 0.1, 0))
	p.color_ramp = g
	get_parent().add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _gun_reload_fx() -> void:
	# sons da recarga: pólvora, vareta socando, pederneira armando
	var w: Dictionary = Weapons.data(weapon_id)
	var times: Array = w.get("reload_sounds", [0.25, 0.7, 1.0, 1.3])
	for i in times.size():
		get_tree().create_timer(float(times[i])).timeout.connect(func():
			if sprite.animation == &"wreload":
				Sfx.play("pickup" if i % 2 == 0 else "branch_hit", -8.0, 0.25))
