extends StaticBody2D
## Paredão de terra com grama (sólido, não quebra). Dá pra subir em cima dele
## e agarrar/pular nas laterais (pulo na parede).
## Usa a mesma arte do chão principal (ver terra.gd).
## A origem fica no chão, no meio. Use para criar degraus altos.

@export var largura := 240.0
@export var altura := 250.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, altura)
	cs.shape = r
	cs.position = Vector2(0, -altura * 0.5)
	add_child(cs)
	add_child(Terra.sprite_bloco(largura, altura, int(global_position.x) + 1))
