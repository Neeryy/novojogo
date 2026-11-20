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
