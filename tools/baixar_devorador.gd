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


## Baixa animações do personagem com espada: {"prefixo": "id_anim"} -> assets/weapons/espada/<prefixo>_N.png
## e monta uma folha de contato em user://folha_<prefixo>.png
func baixar_espada(lista: Dictionary) -> void:
	total = 0
	const CB := "https://backblaze.pixellab.ai/file/pixellab-characters/d3f1e7b3-3e07-4cb8-862e-8c256dcbe961/94ded034-f361-45ae-ac7c-48a9bbd90881/animations/"
	var info := {}
	for p in lista:
		var n := 0
		for i in 16:
			var dest := "res://assets/weapons/espada/sw_espada_%s_%d.png" % [p, i]
			var velho := ProjectSettings.globalize_path("res://assets/weapons/espada/%s_%d.png" % [p, i])
			if FileAccess.file_exists(velho):
				DirAccess.rename_absolute(velho, ProjectSettings.globalize_path(dest))
				n += 1
				continue
			if not await _get_file(CB + "%s/east/%d.png" % [lista[p], i], dest):
				break
			n += 1
		info[p] = n
		var folha: Image = null
		for i in n:
			var im := Image.load_from_file(ProjectSettings.globalize_path("res://assets/weapons/espada/sw_espada_%s_%d.png" % [p, i]))
			if folha == null:
				folha = Image.create(im.get_width() * n, im.get_height(), false, Image.FORMAT_RGBA8)
				folha.fill(Color(0.25, 0.3, 0.35))
			im.convert(Image.FORMAT_RGBA8)
			folha.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(i * im.get_width(), 0))
		if folha:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/_folhas"))
			folha.save_png(ProjectSettings.globalize_path("res://tools/_folhas/%s.png" % p))
	set_meta("feito", info)


## baixa animações de qualquer personagem: lista {"prefixo": "id"} -> <pasta>/<prefixo>_N.png + folha
func baixar_char(char_id: String, pasta: String, lista: Dictionary) -> void:
	total = 0
	var cb := "https://backblaze.pixellab.ai/file/pixellab-characters/d3f1e7b3-3e07-4cb8-862e-8c256dcbe961/%s/animations/" % char_id
	var info := {}
	for p in lista:
		var n := 0
		for i in 16:
			if not await _get_file(cb + "%s/east/%d.png" % [lista[p], i], pasta.path_join("%s_%d.png" % [p, i])):
				break
			n += 1
		info[p] = n
		var folha: Image = null
		for i in n:
			var im := Image.load_from_file(ProjectSettings.globalize_path(pasta.path_join("%s_%d.png" % [p, i])))
			im.convert(Image.FORMAT_RGBA8)
			if folha == null:
				folha = Image.create(im.get_width() * n, im.get_height(), false, Image.FORMAT_RGBA8)
				folha.fill(Color(0.25, 0.3, 0.35))
			folha.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(i * im.get_width(), 0))
		if folha:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/_folhas"))
			folha.save_png(ProjectSettings.globalize_path("res://tools/_folhas/%s.png" % p))
	set_meta("feito", info)


## grade de imagens quaisquer (cada uma reduzida pra caber em 'cel' px) -> base64
func grade(caminhos: Array, cel := 160, por_linha := 6) -> String:
	var linhas := int(ceil(caminhos.size() / float(por_linha)))
	var out := Image.create(cel * por_linha, cel * linhas, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.25, 0.3, 0.35))
	for i in caminhos.size():
		var im := Image.load_from_file(ProjectSettings.globalize_path(caminhos[i]))
		if im == null:
			continue
		im.convert(Image.FORMAT_RGBA8)
		var s := minf(float(cel - 4) / im.get_width(), float(cel - 4) / im.get_height())
		im.resize(maxi(1, int(im.get_width() * s)), maxi(1, int(im.get_height() * s)), Image.INTERPOLATE_NEAREST)
		out.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i((i % por_linha) * cel + 2, (i / por_linha) * cel + 2))
	var p := ProjectSettings.globalize_path("res://tools/_folhas/grade.png")
	out.save_png(p)
	return Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(p))


## junta várias folhas (uma por linha), corta o topo vazio e reduz -> res://tools/_folhas/junta.png
func folha_junta(nomes: Array, corte_topo := 50, fator := 0.5) -> String:
	var linhas: Array = []
	var larg := 0
	for nm in nomes:
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://tools/_folhas/%s.png" % nm))
		if im == null:
			continue
		im = im.get_region(Rect2i(0, corte_topo, im.get_width(), im.get_height() - corte_topo))
		im.resize(int(im.get_width() * fator), int(im.get_height() * fator), Image.INTERPOLATE_NEAREST)
		linhas.append(im)
		larg = maxi(larg, im.get_width())
	var alt := 0
	for l in linhas:
		alt += l.get_height()
	var out := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	var y := 0
	for l in linhas:
		out.blit_rect(l, Rect2i(0, 0, l.get_width(), l.get_height()), Vector2i(0, y))
		y += l.get_height()
	var p := ProjectSettings.globalize_path("res://tools/_folhas/junta.png")
	out.save_png(p)
	return Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(p))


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
