extends Marker2D
## Ponto de chegada de uma porta. O nome deste nó é o "chegada" que a porta da outra
## cena procura. Coloque perto do chão (o herói aparece aqui).

@export var olhando_para_direita := true


func _ready() -> void:
	add_to_group("spawns")


func facing() -> float:
	return 1.0 if olhando_para_direita else -1.0
