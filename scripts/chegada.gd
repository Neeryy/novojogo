extends Marker2D
## Ponto de chegada de uma porta. O nome deste nó é o "chegada" que a porta da outra
## cena procura. Coloque perto do chão (o herói aparece aqui).

@export var olhando_para_direita := true


func _ready() -> void:
	add_to_group("spawns")
	# cenas sem script próprio (ex.: Floresta da Lua) não chamam Game.place_player:
	# a própria chegada coloca o herói aqui quando é o destino da porta.
	if Game.next_spawn == name and Game.pending_load.is_empty():
		_colocar.call_deferred()


func _colocar() -> void:
	if Game.next_spawn != name:
		return   # a cena já posicionou o herói
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		p.global_position = global_position
		if p.get("sprite"):
			p.sprite.flip_h = facing() < 0.0
	Game.next_spawn = ""


func facing() -> float:
	return 1.0 if olhando_para_direita else -1.0
