extends Node
## Ferramenta temporária: recebe arquivos (base64) do navegador e salva em res://assets/vfx/
## Só escuta em 127.0.0.1 (este computador). Usada para trazer os efeitos do Pixellab VFX Creator.

const PORTA := 8765
var server := TCPServer.new()
var clientes: Array = []
var salvos := 0


func _ready() -> void:
	var err := server.listen(PORTA, "127.0.0.1")
	print("RECEPTOR VFX ouvindo: ", err)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/vfx"))


func _exit_tree() -> void:
	server.stop()


func _process(_d: float) -> void:
	while server.is_connection_available():
		var c := server.take_connection()
		clientes.append({"c": c, "buf": PackedByteArray()})
	for item in clientes.duplicate():
		var c: StreamPeerTCP = item.c
		c.poll()
		var n := c.get_available_bytes()
		if n > 0:
			var r: Array = c.get_partial_data(n)
			if r[0] == OK:
				item.buf.append_array(r[1])
		if _pronto(item):
			_responder(item)
			c.disconnect_from_host()
			clientes.erase(item)
		elif c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			clientes.erase(item)


func _pronto(item: Dictionary) -> bool:
	var txt: String = (item.buf as PackedByteArray).get_string_from_ascii()
	var fim := txt.find("\r\n\r\n")
	if fim < 0:
		return false
	var cab := txt.substr(0, fim).to_lower()
	var tam := 0
	for linha in cab.split("\r\n"):
		if linha.begins_with("content-length:"):
			tam = int(linha.split(":")[1].strip_edges())
	return (item.buf as PackedByteArray).size() >= fim + 4 + tam


func _responder(item: Dictionary) -> void:
	var buf: PackedByteArray = item.buf
	var txt := buf.get_string_from_ascii()
	var fim := txt.find("\r\n\r\n")
	var primeira := txt.substr(0, txt.find("\r\n"))
	var corpo := txt.substr(fim + 4)
	var ok := "ok"
	if primeira.begins_with("POST"):
		var caminho := primeira.split(" ")[1]
		var nome := caminho.get_slice("f=", 1).uri_decode().get_file()
		if nome != "" and (nome.ends_with(".png") or nome.ends_with(".json")):
			var dados := Marshalls.base64_to_raw(corpo.strip_edges()) if nome.ends_with(".png") else corpo.to_utf8_buffer()
			var f := FileAccess.open(ProjectSettings.globalize_path("res://assets/vfx/" + nome), FileAccess.WRITE)
			if f:
				f.store_buffer(dados)
				f.close()
				salvos += 1
				ok = "salvo " + nome
	var resp := "HTTP/1.1 200 OK\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: POST, OPTIONS\r\nAccess-Control-Allow-Headers: *\r\nAccess-Control-Allow-Private-Network: true\r\nContent-Type: text/plain\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [ok.length(), ok]
	(item.c as StreamPeerTCP).put_data(resp.to_ascii_buffer())
