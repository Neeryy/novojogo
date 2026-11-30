class_name Weapons
extends RefCounted
## Catálogo de armas (espadas). Para adicionar uma espada nova:
##  1) gere no Pixellab um "state" do rapaz segurando a arma + animações
##     Idle, Walking, Running, Jumping e um ataque (só direção East);
##  2) salve os quadros em res://assets/weapons/<id>/sw_<id>_<anim>_<n>.png
##     (anim = idle, walk, run, jump, attack);
##  3) adicione uma entrada aqui embaixo. Pronto: o jogo monta tudo sozinho.

const LIST := {
	"branch": {
		"name": "Galho",
		"damage": 2,          # dano base (a Força soma em cima)
		"reach": 130.0,       # alcance do golpe em pixels
		"hit_delay": [0.19, 0.30],   # quando cada golpe do combo acerta (segundos)
		"attack_fps": 16.0,
		"custom_jump": false, # false = usa o pulo normal do personagem
		# golpes do combo: nome da animação (sw_branch_attack1_N, sw_branch_attack2_N)
		"combo": ["slash1", "attack2"],
		# parado brincando com a arma: quadros que ficam mais tempo (quadro: duração)
		"widle_hold": {4: 4.0, 5: 10.0, 6: 4.0},   # galho apoiado no ombro
		# arremesso (tecla O): quadro em que a arma sai da mão
		"throw_release": 4,
		"throw_damage": 3,
		"trail": Color(0.85, 0.7, 0.45),   # cor do rastro do golpe
		"hit_sound": "branch_hit",
	},
	# ---- armas da loja (ficam "em breve" até os quadros existirem) ----
	# golpe 1 = giro rápido (acerta no quadro 3), golpe 2 = de cima pra baixo (quadro 6)
	"espada": {"name": "Espada Curta", "damage": 3, "reach": 145.0, "hit_delay": [0.15, 0.15, 0.3],
		# 3º golpe = finalização pesada (se os quadros "finisher" existirem)
		# golpes recortados: [arquivos, primeiro quadro, último, quadro do impacto]
		"attack_fps": 20.0, 		# 3 cortes feitos em 3 partes cada (preparo / corte / volta): 2 pra baixo e 1 pra cima
		"combo": [
			# de cima pra baixo, em 5 partes: ergue, arma atrás da cabeça, sobe o arco, desce cortando, volta
			# os 3 cortes são UMA animação contínua cortada em 3 pedaços (cada um começa onde o outro acaba)
			# 1) entra em guarda e desce cortando
			# (velocidade: "fps" maior = golpe mais rápido; a preparação é a parte mais acelerada)
			{"parts": ["ea", "d3", "d4"], "hit": [2, 5], "dur": [0.5, 0.75, 0.9], "fps": 26.0,
				"rec": {"parts": ["d5"], "dur": [1.2], "starts": [1]}},
			# 2) sobe cortando
			{"parts": ["eb"], "hit": [0, 5], "starts": [1], "dur": [0.9], "fps": 26.0,
				"rec": {"parts": ["ry"], "dur": [1.2], "starts": [1]}},
			# 3) desce na diagonal e volta pra guarda
			{"parts": ["ec", "d5"], "hit": [0, 5], "starts": [1, 1], "dur": [0.9, 1.2], "fps": 26.0},
		], "throw_damage": 4,
		"combo_fx": ["slash", "slash", "slash"],
		"flow": true,
		# feitas em partes no Pixellab: [fps, repete?, [arquivo, primeiro quadro, último], ...]
		"montadas": {
			"wdown": [18.0, false, ["ny", 3, 8], ["pd", 1, 8]],   # ergue, vira a ponta pra baixo e mergulha
			"wland": [16.0, false, ["pl", 1, 8]],                 # bate no chão e levanta
			"wall_in": [14.0, false, ["nx", 5, 8]],               # pula e agarra na parede
			"wall": [6.0, true, ["wh", 1, 8]],                    # segurando na parede, respirando
		},   # os 3 cortes emendam no fim de cada pedaço (sem cortar a animação no meio)
		"guard_parts": ["pa", "c3b"], "guard_fps": 6.0,
		"cuts": {"wair": ["air", 2, 8, 5], "wup": ["u2", 3, 8, 6], "wthrust": ["t2", 3, 8, 6]},
		"cut_delay": {"air": 0.2, "up": 0.18, "thrust": 0.14},
		"trail": Color(0.8, 0.9, 1.0), "hit_sound": "branch_hit"},
	# machado: lento e pesado, desce no quadro 7 / 8
	"machado": {"name": "Machado de Guerra", "damage": 5, "reach": 140.0, "hit_delay": [0.5, 0.58],
		"attack_fps": 14.0, "combo": ["attack1", "attack2"], "throw_damage": 6,
		"trail": Color(1.0, 0.75, 0.5), "hit_sound": "branch_hit"},
	# lança: varrida (quadro 5) e estocada longa (quadro 7)
	"lanca": {"name": "Lança", "damage": 3, "reach": 185.0, "hit_delay": [0.3, 0.42],
		"attack_fps": 16.0, "combo": ["attack1", "attack2"], "throw_damage": 5,
		"trail": Color(0.85, 0.85, 0.7), "hit_sound": "branch_hit"},
	"arcabuz": {"name": "Arcabuz", "damage": 8, "reach": 900.0, "ranged": true,
		"attack_fps": 12.0, "combo": ["shoot"], "fire_delay": 0.42,
		"muzzle_px": Vector2(255, 66),   # boca do cano no quadro de mira (256 px)
		"reload_fps": 6.0, "reload_sounds": [0.35, 0.8, 1.05, 1.3],
		"trail": Color(1.0, 0.7, 0.3), "hit_sound": "thunder"},
}


static func has(id: String) -> bool:
	return LIST.has(id)


static func data(id: String) -> Dictionary:
	return LIST.get(id, {})


static func frame(id: String, anim: String, n: int) -> Texture2D:
	var p := "res://assets/weapons/%s/sw_%s_%s_%d.png" % [id, id, anim, n]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


static func count(id: String, anim: String) -> int:
	var n := 0
	while ResourceLoader.exists("res://assets/weapons/%s/sw_%s_%s_%d.png" % [id, id, anim, n]):
		n += 1
	return n
