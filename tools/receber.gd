extends Node
## Ferramenta temporária: recebe quadros PNG enviados pela página do Pixellab
## (POST http://127.0.0.1:8765/?p=assets/xxx/arquivo.png) e salva no projeto.

var server := TCPServer.new()
var clients: Array = []   # [peer, buffer]
var saved := 0

func _ready() -> void:
	var err := server.listen(8765, "127.0.0.1")
	print("receptor ouvindo: ", err)

func _process(_d: float) -> void:
	while server.is_connection_available():
		clients.append([server.take_connection(), PackedByteArray()])
	for c in clients.duplicate():
		var peer: StreamPeerTCP = c[0]
		peer.poll()
		var st := peer.get_status()
		if st != StreamPeerTCP.STATUS_CONNECTED:
			clients.erase(c)
			continue
		var n := peer.get_available_bytes()
		if n > 0:
			var r = peer.get_data(n)
			c[1].append_array(r[1])
		_try_handle(c)

func _try_handle(c: Array) -> void:
	var buf: PackedByteArray = c[1]
	var txt := buf.get_string_from_ascii()
	var he := _find(buf, "\r\n\r\n".to_ascii_buffer())
	if he < 0:
		return
	var head := buf.slice(0, he).get_string_from_utf8()
	var lines := head.split("\r\n")
	var first := lines[0].split(" ")
	var method := first[0]
	var path := first[1] if first.size() > 1 else "/"
	var clen := 0
	for l in lines:
		if l.to_lower().begins_with("content-length:"):
			clen = int(l.split(":")[1].strip_edges())
	var body_start := he + 4
	if buf.size() - body_start < clen:
		return
	var body := buf.slice(body_start, body_start + clen)
	var peer: StreamPeerTCP = c[0]
	var msg := "ok"
	if method == "GET":
		var gp := ""
		var gq := path.find("?p=")
		if gq >= 0:
			gp = path.substr(gq + 3).uri_decode()
		var data := FileAccess.get_file_as_bytes("res://" + gp)
		var h := "HTTP/1.1 200 OK\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Private-Network: true\r\nContent-Type: image/png\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % data.size()
		peer.put_data(h.to_ascii_buffer())
		peer.put_data(data)
		peer.disconnect_from_host()
		clients.erase(c)
		return
	if method == "POST":
		var p := ""
		var q := path.find("?p=")
		if q >= 0:
			p = path.substr(q + 3).uri_decode()
		if p == "" or ".." in p:
			msg = "bad path"
		else:
			var full := "res://" + p
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(full.get_base_dir()))
			var f := FileAccess.open(full, FileAccess.WRITE)
			f.store_buffer(body)
			f.close()
			saved += 1
			msg = "saved " + str(saved)
			print("salvo ", full, " ", body.size())
	var resp := "HTTP/1.1 200 OK\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: POST, OPTIONS\r\nAccess-Control-Allow-Headers: *\r\nAccess-Control-Allow-Private-Network: true\r\nContent-Type: text/plain\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [msg.length(), msg]
	peer.put_data(resp.to_ascii_buffer())
	peer.disconnect_from_host()
	clients.erase(c)

func _find(hay: PackedByteArray, needle: PackedByteArray) -> int:
	for i in range(0, hay.size() - needle.size() + 1):
		var ok := true
		for j in needle.size():
			if hay[i + j] != needle[j]:
				ok = false
				break
		if ok:
			return i
	return -1
