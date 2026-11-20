extends Node
## Temporário: copia a cena da transformação e as batidas do coração de Downloads\lobisomem para o projeto.

func _ready() -> void:
	var src := "C:/Users/Cliente 2026/Downloads/lobisomem/"
	var dst := ProjectSettings.globalize_path("res://assets/werewolf/")
	for f in ["transformacao_lobisomem.ogv", "coracao.ogg"]:
		var err := DirAccess.copy_absolute(src + f, dst + f)
		print("COPIA ", f, " -> ", error_string(err))
	get_tree().quit()
