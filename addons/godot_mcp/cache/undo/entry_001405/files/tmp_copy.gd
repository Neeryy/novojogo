extends Node

func _ready() -> void:
	var src := "C:/Users/Cliente 2026/Downloads/lobisomem/grito_transformacao_longo.ogg"
	var dst := ProjectSettings.globalize_path("res://assets/werewolf/grito_transformacao_longo.ogg")
	var err := DirAccess.copy_absolute(src, dst)
	print("COPY_RESULT ", err)
	get_tree().quit()
