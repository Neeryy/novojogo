extends Node2D
## PRÓLOGO
## Parte 1 (x < 1450): só andar. Placa de aviso no começo (E para ler). No fim, o Encapuzado.
##   Depois que ele some, a passagem para a Parte 2 abre.
## Parte 2 (x > 1500): tutorial — correr (SHIFT), 1 pulo só, socos e chute (J). Único inimigo: gosma.
## Matando as gosmas e chegando no fim, vai para a Floresta da Lua (main.tscn).

const PART2_X := 1500.0
const EXIT_X := 4300.0

# [x onde aparece, flag, habilidade liberada, texto]
const LESSONS := [
	[1750.0, "pro_run", "run", "Segure  SHIFT  para CORRER"],
	[2350.0, "pro_jump", "jump", "Aperte  ESPAÇO  para PULAR"],
	[2950.0, "pro_attack", "attack", "Aperte  J  para atacar:\nsoco  →  soco  →  CHUTE  (aperte 3 vezes)"],
]

@onready var barrier: StaticBody2D = $Barreira
var tip_layer: CanvasLayer
var tip: Label
var _tip_t := 0.0
var _leaving := false

# trovões fortes enquanto anda na parte 1
const THUNDER_START := -800.0    # primeiro trovão por caminhada
const THUNDER_STEP := 750.0      # a cada tantos pixels andados, outro trovão
const THUNDER_GAP := 12.0        # no mínimo esse tanto de segundos entre um e outro
var _white: ColorRect
var _next_thunder_x := 0.0
var _thunder_cd := 0.0


## Relâmpago forte: tela fica branca (2 clarões), treme e o trovão estoura.
func big_thunder() -> void:
	var k := Game.flash_k()   # respeita Configurações > Tela > clarão dos relâmpagos
	var tw := create_tween()
	tw.tween_property(_white, "color:a", 0.95 * k, 0.03)
	tw.tween_property(_white, "color:a", 0.15 * k, 0.07)
	tw.tween_property(_white, "color:a", 0.85 * k, 0.04)
	tw.tween_interval(0.06)
	tw.tween_property(_white, "color:a", 0.0, 0.9).set_ease(Tween.EASE_OUT)
	Sfx.play("thunder", 6.0, 0.08)
	get_tree().create_timer(0.25).timeout.connect(func(): Sfx.play("thunder", 3.0, 0.15))
	_shake()


func _shake(power := 14.0, steps := 10) -> void:
	if not Game.shake_on():
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := create_tween()
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-power, power), randf_range(-power, power) * 0.7) * k, 0.035)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.05)


func _ready() -> void:
	_apply_locks()
	_fix_camera()
	tip_layer = CanvasLayer.new()
	tip_layer.layer = 15
	add_child(tip_layer)
	tip = Game.make_label("", 26, Color(1.0, 0.88, 0.55))
	tip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tip.offset_top = 150
	tip.offset_bottom = 240
	tip.modulate.a = 0.0
	tip_layer.add_child(tip)
	if Game.flags.get("met_hooded", false):
		_open_barrier(false)
	# começo do jogo: aparece da escuridão
	if not Game.flags.get("pro_started", false):
		Game.flags["pro_started"] = true
		# abre com um relâmpago fortíssimo: tela branca, trovão alto e a tela tremendo
		var cover := ColorRect.new()
		cover.color = Color(1, 1, 1, 1.0 * Game.flash_k())
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		tip_layer.add_child(cover)
		Sfx.play("thunder", 9.0, 0.0)
		get_tree().create_timer(0.3).timeout.connect(func(): Sfx.play("thunder", 6.0, 0.1))
		_shake.call_deferred(24.0, 26)
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_property(cover, "color:a", 0.25 * Game.flash_k(), 0.08)
		tw.tween_property(cover, "color:a", 0.95 * Game.flash_k(), 0.05)
		tw.tween_interval(0.1)
		tw.tween_property(cover, "color:a", 0.0, 1.4).set_ease(Tween.EASE_OUT)
		tw.tween_callback(cover.queue_free)
		_thunder_cd = THUNDER_GAP   # o próximo relâmpago só depois de um bom tempo
		tw.tween_interval(0.6)
		tw.tween_callback(func(): _show_tip("← →   ou   A  D   para andar", 4.0))
		# começa ajoelhado no chão
		# (espera ele tocar o chão, ainda com a tela preta)
		(func():
			var pl := get_tree().get_first_node_in_group("player")
			if pl and pl.has_method("start_kneeling"):
				pl.start_kneeling()).call_deferred()
	# clarão branco forte (por cima de tudo, menos dos textos)
	var fl := CanvasLayer.new()
	fl.layer = 14
	add_child(fl)
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.add_child(_white)
	_next_thunder_x = THUNDER_START


func _fix_camera() -> void:
	# a câmera do jogador vem com limite feito para a fase antiga (até x=1480)
	var cam := get_node_or_null("Player/Camera2D") as Camera2D
	if cam:
		cam.limit_left = -1520
		cam.limit_right = 4520


func _apply_locks() -> void:
	var allowed := []
	for l in LESSONS:
		if Game.flags.get(l[1], false):
			allowed.append(l[2])
	allowed.append("transform")   # TESTE: T liberado no prólogo (tirar depois)
	Game.lock_all_but(allowed)


func _process(delta: float) -> void:
	if _tip_t > 0.0:
		_tip_t -= delta
		tip.modulate.a = minf(1.0, tip.modulate.a + delta * 3.0)
	else:
		tip.modulate.a = maxf(0.0, tip.modulate.a - delta * 1.5)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	# parte 1: conforme anda, relâmpagos fortes
	_thunder_cd -= delta
	if p.global_position.x < PART2_X - 300.0 and p.global_position.x > _next_thunder_x and _thunder_cd <= 0.0:
		_next_thunder_x = p.global_position.x + THUNDER_STEP * randf_range(0.8, 1.3)
		_thunder_cd = THUNDER_GAP
		big_thunder()
	# o encapuzado sumiu: abre a passagem
	if barrier and Game.flags.get("met_hooded", false):
		_open_barrier(true)
	# lições da parte 2
	for l in LESSONS:
		if not Game.flags.get(l[1], false) and p.global_position.x > l[0]:
			Game.flags[l[1]] = true
			_apply_locks()
			Sfx.play("pickup", -4.0, 0.0)
			_show_tip(l[3], 6.0)
	# saída: só depois de derrotar as gosmas
	if not _leaving and p.global_position.x > EXIT_X:
		var alive := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.get("state") != "dead":
				alive += 1
		if alive > 0:
			if _tip_t <= 0.0:
				_show_tip("Derrote as gosmas antes de seguir", 2.5)
		else:
			_finish()


func _show_tip(text: String, secs: float) -> void:
	tip.text = text
	_tip_t = secs


func _open_barrier(announce: bool) -> void:
	if barrier == null:
		return
	barrier.queue_free()
	barrier = null
	if announce:
		_show_tip("O caminho está livre...  →", 3.5)


func _finish() -> void:
	_leaving = true
	Game.flags["prologue_done"] = true
	Game.locked = {}
	Game.cutscene = true
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	tip_layer.add_child(cover)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 1.2)
	tw.tween_callback(func():
		Game.cutscene = false
		Game.pending_load = {}
		get_tree().change_scene_to_file(Game.FOREST2_SCENE))   # 2ª tela: Floresta Alta
