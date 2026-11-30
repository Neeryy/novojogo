extends Node
## Ferramenta: baixa os quadros do Devorador do Pixellab para res://assets/boss_devorador/<animação>/
## Rode a cena tools/baixar_devorador.tscn uma vez (F6). Ela fecha sozinha no fim.

const BASE := "https://backblaze.pixellab.ai/file/pixellab-characters/d3f1e7b3-3e07-4cb8-862e-8c256dcbe961/2aa09ef1-8a53-439e-9f9f-45fba97e5709/"
const ANIMS := {
	"idle": "06e3b464-37e1-43f7-b368-a36e885ad201",
	"walk": "a31d3fad-c7f0-4bb4-a68b-4c0598618d62",
	"claw": "80d5a06a-8bab-40a3-83d3-01ee9ef107bd",
	"combo": "2b5599ae-27d3-455b-a799-83f49eebec8a",
	"roar": "e2381fc0-bce0-470d-8fc2-61b8c4baecd6",
	"sleep": "da660531-ec86-4536-892d-269720dc7de2",
	"slam": "1cac86cf-fddb-475e-82d5-b0623009d870",
	"hurt": "302ba17d-7684-4d17-ae51-67d5dde81800",
	"death": "8f4e79eb-1e28-40b9-a40e-e84e0242d805",
}

var http: HTTPRequest
var total := 0


func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = 180.0
	add_child(http)
	print("BAIXAR: pronto")


func baixar() -> void:
	print("BAIXAR: iniciando")
	await _get_file(BASE + "rotations/east.png", "res://assets/boss_devorador/east.png")
	for a in ANIMS:
		var dir: String = "res://assets/boss_devorador/" + str(a)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		for i in 24:
			var ok: bool = await _get_file(BASE + "animations/%s/east/%d.png" % [ANIMS[a], i], dir + "/frame_%02d.png" % i)
			if not ok:
				break
	print("BAIXOU %d arquivos do Devorador" % total)
	set_meta("feito", total)


## Baixa só algumas animações: {"nome": "id", ...}
func baixar_estas(lista: Dictionary) -> void:
	total = 0
	for a in lista:
		var dir: String = "res://assets/boss_devorador/" + str(a)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		for i in 24:
			var ok: bool = await _get_file(BASE + "animations/%s/east/%d.png" % [lista[a], i], dir + "/frame_%02d.png" % i)
			if not ok:
				break
	set_meta("feito", total)


## Baixa arquivos soltos: {"res://destino.png": "https://url", ...}
func baixar_urls(lista: Dictionary) -> void:
	total = 0
	for dest in lista:
		await _get_file(str(lista[dest]), str(dest))
	set_meta("feito", total)


## Abre um .zip e salva os arquivos de áudio dentro de dest_dir. Guarda a lista em meta "zip".
func extrair_zip(zip_path: String, dest_dir: String) -> void:
	var z := ZIPReader.new()
	var lista: Array = []
	if z.open(ProjectSettings.globalize_path(zip_path)) == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest_dir))
		for nome in z.get_files():
			var ext := str(nome).get_extension().to_lower()
			if ext in ["ogg", "mp3", "wav"]:
				var dados := z.read_file(nome)
				var destino := dest_dir.path_join(str(nome).get_file())
				var f := FileAccess.open(ProjectSettings.globalize_path(destino), FileAccess.WRITE)
				if f:
					f.store_buffer(dados)
					f.close()
					lista.append("%s (%d bytes)" % [destino, dados.size()])
		z.close()
	set_meta("zip", lista)


func _get_file(url: String, dest: String) -> bool:
	var err := http.request(url)
	if err != OK:
		return false
	var res: Array = await http.request_completed
	var code: int = res[1]
	print("BAIXAR ", url.get_file(), " result=", res[0], " code=", code, " bytes=", (res[3] as PackedByteArray).size())
	if code != 200:
		return false
	var body: PackedByteArray = res[3]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest.get_base_dir()))
	var f := FileAccess.open(ProjectSettings.globalize_path(dest), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(body)
	f.close()
	total += 1
	return true
