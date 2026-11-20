extends Sprite2D
## Barraca do mercador (imagem do Pixellab), um pouco escurecida para combinar com a noite.

func _ready() -> void:
	texture = load("res://assets/props/stall.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = Color(0.78, 0.76, 0.85)
