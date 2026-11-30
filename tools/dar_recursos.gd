extends Node
## Ferramenta de teste: dá moedas, nível e pontos de habilidade em todos os saves.

const COINS := 1000
const LEVEL := 1000
const POINTS := 1000

func _ready() -> void:
	var n := 0
	for slot in range(0, 10):
		var path := "user://save_%d.json" % slot
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY:
			continue
		data["coins"] = int(data.get("coins", 0)) + COINS
		data["level"] = LEVEL
		data["points"] = int(data.get("points", 0)) + POINTS
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		n += 1
		print("save ", slot, ": moedas ", data["coins"], " nivel ", data["level"], " pontos ", data["points"])
	print("PRONTO saves alterados: ", n, " pasta: ", ProjectSettings.globalize_path("user://"))
	get_tree().quit()
