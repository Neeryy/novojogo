extends CanvasLayer
## Autoload "Mapa": vai revelando o mapa conforme você anda (estilo Hollow Knight)
## e abre a tela do mapa com M.  ← → troca de área.  M / ESC fecha.
## O desenho vem da própria fase: chão, plataformas, paredões, espinhos,
## altares, baús, fragmentos de vida, passagens e chefe.

const CELL := 320.0          # tamanho do "quadradinho" revelado
const REVEAL := 1            # revela também os vizinhos (1 = 3x3 quadrados)
const AREAS := [
	["res://scenes/prologo.tscn", "Prólogo — Trilha da Tempestade"],
	["res://scenes/floresta2.tscn", "Floresta Alta"],
	["res://scenes/tela3.tscn", "Raízes Antigas"],
	["res://scenes/main.tscn", "Floresta da Lua"],
]

var _open := false
var _view := ""              # cena mostrada no mapa
var _scene := ""             # cena atual do jogo
var _draw: Control
var _t := 0.0
var _clip := Rect2()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.visible = false
	_draw.draw.connect(_on_draw)
	add_child(_draw)


func _process(delta: float) -> void:
	_t += delta
	var cs := get_tree().current_scene
	if cs == null:
		return
	var path := cs.scene_file_path
	if path != _scene:
		_scene = path
		if _is_area(path):
			_capture(cs)
	if not _is_area(path):
		if _open:
			_close()
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p:
		_reveal(path, p.global_position)
	if _open:
		_draw.queue_redraw()


func _is_area(path: String) -> bool:
	for a in AREAS:
		if a[0] == path:
			return true
	return false


func _area_data(path: String) -> Dictionary:
	if not Game.map_data.has(path):
		Game.map_data[path] = {"cells": {}, "geo": [], "marks": [], "spikes": [], "bounds": [0, 0, 0, 0]}
	return Game.map_data[path]


# ---------------- explorar ----------------
func _reveal(path: String, pos: Vector2) -> void:
	var cells: Dictionary = _area_data(path)["cells"]
	var cx := floori(pos.x / CELL)
	var cy := floori(pos.y / CELL)
	for dx in range(-REVEAL, REVEAL + 1):
		for dy in range(-REVEAL, REVEAL + 1):
			var k := "%d,%d" % [cx + dx, cy + dy]
			if not cells.has(k):
				cells[k] = true


## Lê o desenho da fase (uma vez por visita).
func _capture(root: Node) -> void:
	var d := _area_data(root.scene_file_path)
	var geo := []
	var minp := Vector2(INF, INF)
	var maxp := Vector2(-INF, -INF)
	for body in _all_bodies(root):
		if body is Area2D:
			continue
		var co := body as CollisionObject2D
		if co.collision_layer & (1 | 8) == 0:
			continue
		if co.get_parent() is CharacterBody2D or co is CharacterBody2D:
			continue
		for c in co.get_children():
			if c is CollisionShape2D and c.shape is RectangleShape2D and not c.disabled:
				var sz: Vector2 = (c.shape as RectangleShape2D).size * c.global_scale.abs()
				var center: Vector2 = c.global_position
				if sz.y > 2000.0:
					continue   # paredes invisíveis das bordas
				var kind := "p" if co.collision_layer & 8 else "s"
				if co.get_script() and str(co.get_script().resource_path).ends_with("parede_quebravel.gd"):
					kind = "b"
				geo.append([center.x - sz.x * 0.5, center.y - sz.y * 0.5, sz.x, sz.y, kind])
				if sz.x < 6000.0:
					minp = minp.min(center - sz * 0.5)
					maxp = maxp.max(center + sz * 0.5)
	# bordas da fase pelas paredes invisíveis
	var wl := root.get_node_or_null("WallLeft") as Node2D
	var wr := root.get_node_or_null("WallRight") as Node2D
	var left := wl.global_position.x if wl else minp.x
	var right := wr.global_position.x if wr else maxp.x
	d["bounds"] = [left, minf(minp.y, -200.0) - 120.0, right, 320.0]
	d["geo"] = geo
	var spikes := []
	for e in root.get_tree().get_nodes_in_group("espinhos"):
		var w := float(e.get("largura"))
		spikes.append([e.global_position.x - w * 0.5, e.global_position.y, w])
	d["spikes"] = spikes
	var marks := []
	for n in root.get_tree().get_nodes_in_group("altares"):
		marks.append(["altar", n.global_position.x, n.global_position.y, str(n.get("altar_id"))])
	for n in root.get_tree().get_nodes_in_group("baus"):
		marks.append(["bau", n.global_position.x, n.global_position.y, str(n.get("chest_id"))])
	for n in root.get_tree().get_nodes_in_group("fragmentos"):
		marks.append(["frag", n.global_position.x, n.global_position.y, str(n.get("fragmento_id"))])
	for n in root.get_tree().get_nodes_in_group("portas"):
		marks.append(["porta", n.global_position.x, n.global_position.y, str(n.get("texto"))])
	for n in root.get_tree().get_nodes_in_group("boss"):
		marks.append(["boss", n.global_position.x, n.global_position.y, ""])
	if marks.size() > 0 or not d.has("marks"):
		d["marks"] = marks


func _all_bodies(n: Node) -> Array:
	var out := []
	if n is CollisionObject2D:
		out.append(n)
	for c in n.get_children():
		if c.name == "Player":
			continue
		out.append_array(_all_bodies(c))
	return out


# ---------------- abrir / fechar ----------------
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	if _open:
		match k:
			KEY_M, KEY_ESCAPE:
				_close()
			KEY_LEFT, KEY_A:
				_switch(-1)
			KEY_RIGHT, KEY_D:
				_switch(1)
		get_viewport().set_input_as_handled()
		return
	if k == KEY_M and _is_area(_scene) and not get_tree().paused and not Game.cutscene:
		var p := get_tree().get_first_node_in_group("player")
		if p and not p.get("dead"):
			_open_map()
			get_viewport().set_input_as_handled()


func _open_map() -> void:
	_open = true
	_view = _scene
	_draw.visible = true
	get_tree().paused = true
	Sfx.play("ui_click", 0.0, 0.0)
	_draw.queue_redraw()


func _close() -> void:
	_open = false
	_draw.visible = false
	get_tree().paused = false
	Sfx.play("ui_back", 0.0, 0.0)


func _switch(dir: int) -> void:
	var known := []
	for a in AREAS:
		if Game.map_data.has(a[0]) and not (Game.map_data[a[0]]["cells"] as Dictionary).is_empty():
			known.append(a[0])
	if known.size() < 2:
		return
	var i := known.find(_view)
	_view = known[(i + dir + known.size()) % known.size()]
	Sfx.play("ui_hover", 4.0, 0.0)
	_draw.queue_redraw()


func _area_name(path: String) -> String:
	for a in AREAS:
		if a[0] == path:
			return a[1]
	return "?"


# ---------------- desenho ----------------
const C_BG := Color(0.03, 0.03, 0.06, 0.98)
const C_PAPER := Color(0.07, 0.07, 0.11)
const C_FOG := Color(0.05, 0.05, 0.08)
const C_SOLID := Color(0.55, 0.58, 0.72)
const C_PLAT := Color(0.42, 0.62, 0.50)
const C_BREAK := Color(0.75, 0.55, 0.40)
const C_SPIKE := Color(0.80, 0.30, 0.35)
const C_ROOM := Color(0.16, 0.15, 0.22)
const C_INK := Color(0.82, 0.74, 0.55)
const C_GOLD := Color(0.78, 0.62, 0.32)


## moldura: borda dupla dourada, cantos com losango e pequenas pontas
func _moldura(r: Rect2) -> void:
	_draw.draw_rect(r.grow(6.0), Color(0.02, 0.02, 0.04, 0.9))
	_draw.draw_rect(r, C_GOLD, false, 3.0)
	_draw.draw_rect(r.grow(-6.0), Color(C_GOLD, 0.5), false, 1.0)
	for c in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		_diamond(c, 11.0, Color(0.1, 0.08, 0.05))
		_diamond(c, 8.0, C_GOLD)
		_diamond(c, 3.0, Color(1.0, 0.9, 0.6))
	# pontinhas no meio de cada lado
	for m in [Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y),
			Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y)]:
		_diamond(m, 6.0, C_GOLD)


func _on_draw() -> void:
	var vs := _draw.get_viewport_rect().size
	_draw.draw_rect(Rect2(Vector2.ZERO, vs), C_BG)
	var title_font := ThemeDB.fallback_font
	var d := _area_data(_view)
	var b: Array = d["bounds"]
	var world := Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	if world.size.x <= 0.0 or world.size.y <= 0.0:
		return
	# moldura de arte (Pixellab): o mapa é desenhado no "papel" de dentro dela
	var tex_s := minf((vs.x - 40.0) / MOLD_TAM.x, (vs.y - 60.0) / MOLD_TAM.y)
	var mold := Rect2((vs - MOLD_TAM * tex_s) * 0.5 + Vector2(0, 16), MOLD_TAM * tex_s)
	var papel := Rect2(mold.position + MOLD_DENTRO.position * tex_s, MOLD_DENTRO.size * tex_s).grow(-6.0)
	if _moldura_tex:
		_draw.draw_texture_rect(_moldura_tex, mold, false)
	var avail := papel.size
	# zoom: a fase ocupa a altura toda e a tela segue o jogador na horizontal
	var k := minf(avail.y / world.size.y, 0.2)
	var size := world.size * k
	var frame := Rect2(Vector2(papel.position.x + (avail.x - minf(size.x, avail.x)) * 0.5, papel.position.y + (avail.y - size.y) * 0.5),
		Vector2(minf(size.x, avail.x), size.y))
	var focus := world.get_center()
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if _view == _scene and pl:
		focus = pl.global_position
	var ox := frame.position.x
	if size.x > avail.x:
		ox = frame.get_center().x - (focus.x - world.position.x) * k
		ox = clampf(ox, frame.end.x - size.x, frame.position.x)
	var origin := Vector2(ox, frame.position.y)
	var tf := func(p: Vector2) -> Vector2: return origin + (p - world.position) * k
	# moldura ornamentada (dupla, cantos com losangos dourados)
	_moldura(frame.grow(16.0))
	_draw.draw_rect(frame, C_PAPER)
	# textura de pergaminho escuro: pontinhos e manchas suaves
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 260:
		var pp := frame.position + Vector2(rng.randf() * frame.size.x, rng.randf() * frame.size.y)
		_draw.draw_rect(Rect2(pp, Vector2(2, 2)), Color(0.18, 0.16, 0.22, rng.randf_range(0.15, 0.4)))
	# salas exploradas: blocos cheios com contorno de tinta (estilo Hollow Knight)
	var cells0: Dictionary = d["cells"]
	for key in cells0:
		var pr: PackedStringArray = str(key).split(",")
		var ccx := int(pr[0])
		var ccy := int(pr[1])
		var rr := Rect2(tf.call(Vector2(ccx * CELL, ccy * CELL)), Vector2(CELL, CELL) * k)
		var ri := rr.intersection(frame)
		if ri.size.x <= 0.0:
			continue
		_draw.draw_rect(ri.grow(0.5), C_ROOM)
		for viz in [[Vector2i(-1, 0), rr.position, rr.position + Vector2(0, rr.size.y)],
				[Vector2i(1, 0), rr.position + Vector2(rr.size.x, 0), rr.end],
				[Vector2i(0, -1), rr.position, rr.position + Vector2(rr.size.x, 0)],
				[Vector2i(0, 1), rr.position + Vector2(0, rr.size.y), rr.end]]:
			if not cells0.has("%d,%d" % [ccx + viz[0].x, ccy + viz[0].y]):
				var a0: Vector2 = viz[1]
				var a1: Vector2 = viz[2]
				if frame.has_point(a0.lerp(a1, 0.5)):
					_draw.draw_line(a0, a1, C_INK, 3.0)
	if size.x > avail.x:
		var arrow_c := Color(1.0, 0.88, 0.55, 0.5)
		if origin.x < frame.position.x - 1.0:
			_text(ThemeDB.fallback_font, "◀", frame.position + Vector2(-34, frame.size.y * 0.5), 20, arrow_c)
		if origin.x + size.x > frame.end.x + 1.0:
			_text(ThemeDB.fallback_font, "▶", Vector2(frame.end.x + 34, frame.position.y + frame.size.y * 0.5), 20, arrow_c)
	_clip = frame   # o resto do desenho é recortado pela moldura
	# chão, plataformas, paredões
	for g in d["geo"]:
		var r := Rect2(tf.call(Vector2(g[0], g[1])), Vector2(g[2], g[3]) * k)
		r = r.intersection(_clip)
		if r.size.x <= 0.0:
			continue
		var col := C_SOLID
		if g[4] == "p":
			col = C_PLAT
			r.size.y = maxf(r.size.y, 3.0)
		elif g[4] == "b":
			col = C_BREAK
		_draw.draw_rect(r, col)
	for s in d["spikes"]:
		var a: Vector2 = tf.call(Vector2(s[0], s[1] - 30.0))
		var sr := Rect2(a, Vector2(s[2] * k, maxf(30.0 * k, 3.0))).intersection(_clip)
		if sr.size.x > 0.0:
			_draw.draw_rect(sr, C_SPIKE)
	# névoa: o que ainda não foi explorado fica escondido
	var cells: Dictionary = d["cells"]
	var cx0 := floori(world.position.x / CELL)
	var cx1 := floori(world.end.x / CELL)
	var cy0 := floori(world.position.y / CELL)
	var cy1 := floori(world.end.y / CELL)
	for cx in range(cx0, cx1 + 1):
		for cy in range(cy0, cy1 + 1):
			if cells.has("%d,%d" % [cx, cy]):
				continue
			var r := Rect2(tf.call(Vector2(cx * CELL, cy * CELL)), Vector2(CELL, CELL) * k)
			r = r.intersection(_clip)
			if r.size.x > 0.0:
				_draw.draw_rect(r.grow(0.5), C_FOG)
	# ícones (só onde já explorou)
	for m in d["marks"]:
		var wp := Vector2(float(m[1]), float(m[2]))
		if not cells.has("%d,%d" % [floori(wp.x / CELL), floori((wp.y - 40.0) / CELL)]):
			continue
		var sp: Vector2 = tf.call(wp)
		if not _clip.grow(-4.0).has_point(sp + Vector2(0, -6)):
			continue
		match str(m[0]):
			"altar":
				var lit := str(Game.respawn.get("id", "")) == str(m[3])
				_diamond(sp + Vector2(0, -9), 7.0, Color(0.55, 0.85, 1.0) if lit else Color(0.35, 0.5, 0.8))
			"bau":
				var opened := bool(Game.flags.get("chest_" + str(m[3]), false))
				var c := Color(0.45, 0.42, 0.38) if opened else Color(1.0, 0.8, 0.3)
				_draw.draw_rect(Rect2(sp + Vector2(-6, -10), Vector2(12, 9)), c)
				_draw.draw_rect(Rect2(sp + Vector2(-6, -10), Vector2(12, 9)), Color(0, 0, 0, 0.6), false, 1.0)
			"frag":
				if not Game.flags.get("frag_" + str(m[3]), false):
					_draw.draw_circle(sp, 6.0, Color(1.0, 0.3, 0.4))
					_draw.draw_circle(sp + Vector2(-2, -2), 2.0, Color(1.0, 0.75, 0.8))
			"porta":
				var right := wp.x > (world.position.x + world.end.x) * 0.5
				var tip := sp + Vector2(10 if right else -10, -14)
				_draw.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8 if right else 8, -7), tip + Vector2(-8 if right else 8, 7)]), Color(1.0, 0.88, 0.55))
			"boss":
				if not Game.flags.get("boss_gosma", false):
					_skull(sp + Vector2(0, -14), Color(0.95, 0.35, 0.35))
	# você está aqui (piscando)
	if _view == _scene:
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p:
			var pp: Vector2 = tf.call(p.global_position + Vector2(0, 40))
			var a := 0.6 + 0.4 * sin(_t * 6.0)
			# brilho + marcador em forma de lua crescente (símbolo do herói)
			_draw.draw_circle(pp, 18.0, Color(1.0, 0.9, 0.55, a * 0.18))
			_draw.draw_circle(pp, 11.0, Color(1.0, 0.9, 0.55, a * 0.3))
			_draw.draw_circle(pp, 7.0, Color(1.0, 0.95, 0.75))
			_draw.draw_circle(pp + Vector2(3, -2), 6.0, C_ROOM)
			_draw.draw_arc(pp, 9.0, 0, TAU, 24, Color(0.15, 0.1, 0.02), 2.0)
			_text(ThemeDB.fallback_font, "você", pp + Vector2(0, -24), 13, Color(1.0, 0.9, 0.6, a))
	# títulos e legenda
	_text(title_font, "MAPA", Vector2(vs.x * 0.5, 50), 34, Color(1.0, 0.88, 0.55))
	# enfeite do título: linhas com losangos dos dois lados
	for lado in [-1.0, 1.0]:
		var x0: float = vs.x * 0.5 + lado * 70.0
		var x1: float = vs.x * 0.5 + lado * 230.0
		_draw.draw_line(Vector2(x0, 50), Vector2(x1, 50), C_GOLD, 2.0)
		_diamond(Vector2(x1, 50), 5.0, C_GOLD)
		_diamond(Vector2(x0, 50), 3.0, C_GOLD)
	_text(title_font, "— " + _area_name(_view) + " —", Vector2(vs.x * 0.5, 92), 22, Color(0.85, 0.9, 1.0))
	var total := 0
	for cx in range(cx0, cx1 + 1):
		for cy in range(cy0, cy1 + 1):
			total += 1
	var found := 0
	for key in cells:
		var parts: PackedStringArray = str(key).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		if cx >= cx0 and cx <= cx1 and cy >= cy0 and cy <= cy1:
			found += 1
	var pct := int(round(100.0 * found / maxf(1.0, float(total))))
	var legend := "Explorado: %d%%     ◆ Altar    ■ Baú    ● Fragmento de vida    ▶ Passagem     ←  →  trocar área     M  fechar" % pct
	_text(title_font, legend, Vector2(vs.x * 0.5, vs.y - 40), 16, Color(0.7, 0.75, 0.9))


func _text(font: Font, s: String, center: Vector2, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := center - Vector2(w * 0.5, -size * 0.35)
	_draw.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.02, 0.02, 0.05))
	_draw.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _diamond(c: Vector2, r: float, col: Color) -> void:
	_draw.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _skull(c: Vector2, col: Color) -> void:
	_draw.draw_circle(c, 7.0, col)
	_draw.draw_rect(Rect2(c + Vector2(-4, 4), Vector2(8, 5)), col)
	_draw.draw_circle(c + Vector2(-3, 0), 2.0, Color(0.05, 0.03, 0.05))
	_draw.draw_circle(c + Vector2(3, 0), 2.0, Color(0.05, 0.03, 0.05))
