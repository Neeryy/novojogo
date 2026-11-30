extends Node
## Autoload "Game": configurações, 3 slots de salvamento, progresso (XP/nível/habilidades)
## e peças de interface (botões, painéis, telas de slots e de configurações).

const SLOT_COUNT := 3
const OLD_SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const GAME_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

var settings := {
	# áudio (0..1)
	"volume": 0.8, "music": 0.7, "sfx": 0.9, "ambience": 0.8,
	# tela
	"window_mode": 0,          # 0 janela, 1 tela cheia, 2 tela cheia sem borda
	"brightness": 1.0,         # 0.6 .. 1.4
	"shake": true,             # tremer a tela
	"flashes": true,           # clarão dos relâmpagos
	"rain": true,
	"show_fps": false,
	# gráficos
	"quality": 2,              # 0 baixo, 1 médio, 2 alto
	"vsync": true,
	"fps_limit": 0,            # 0 = sem limite
	"msaa": 0,                 # 0, 2, 4 (suaviza bordas)
	"lights": true,            # luzes dinâmicas das magias / gato
}
var pending_load: Dictionary = {}
var cutscene := false
## habilidades travadas no prólogo/tutorial: "jump", "double_jump", "attack", "run",
## "dash", "magic", "swap", "throw", "weapons", "slide"
var locked: Dictionary = {}
const INTRO_SCENE := "res://scenes/intro_video.tscn"
const PROLOGUE_SCENE := "res://scenes/prologo.tscn"
const FOREST2_SCENE := "res://scenes/floresta2.tscn"


func is_locked(action: String) -> bool:
	return bool(locked.get(action, false))


func lock_all_but(allowed: Array) -> void:
	locked = {}
	for a in ["jump", "double_jump", "attack", "run", "dash", "air_dash", "magic", "swap", "throw", "weapons", "slide", "transform"]:
		locked[a] = not allowed.has(a)
var flags: Dictionary = {}
var current_slot := 1
var playtime := 0.0               # segundos jogados neste slot

# ---------------- progresso ----------------
signal stats_changed
signal leveled_up(new_level: int)
var level := 1
var xp := 0
var coins := 0
var skill_points := 0
var skills := {"forca": 0, "arcano": 0, "vigor": 0}
var talents: Dictionary = {}      # habilidades da árvore nova (id -> nível)
var items_owned: Array = []       # armaduras e mantos comprados na loja
var equipped := {"armor": "", "cloak": ""}   # o que está vestido agora


## bônus dos equipamentos vestidos (catálogo em shop.gd)
func gear_stat(key: String) -> float:
	var total := 0.0
	for slot in equipped:
		var id: String = str(equipped[slot])
		if id != "":
			total += float(load("res://scripts/shop.gd").item(id).get(key, 0.0))
	return total
const SKILL_MAX := 5


func xp_needed() -> int:
	return int(round(12.0 * pow(level, 1.4)))


func add_xp(n: int) -> void:
	xp += n
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		skill_points += 1
		leveled_up.emit(level)
	stats_changed.emit()


func add_coins(n: int) -> void:
	coins += n
	stats_changed.emit()


func spend_point(skill: String) -> bool:
	if skill_points <= 0 or int(skills[skill]) >= SKILL_MAX:
		return false
	skill_points -= 1
	skills[skill] = int(skills[skill]) + 1
	stats_changed.emit()
	return true


func talent(id: String) -> int:
	return int(talents.get(id, 0))


func melee_damage(base: int) -> int:
	return base + int(skills.forca) + talent("d_forca") + (talent("d_furia") * 2)


func fire_damage() -> int:
	return 1 + int(int(skills.arcano) / 2.0) + talent("m_poder")


func mana_cost_mult() -> float:
	return maxf(0.3, 1.0 - 0.08 * int(skills.arcano) - 0.06 * talent("m_fluxo"))


func bonus_hp() -> int:
	return int(skills.vigor) + talent("c_vida") + int(gear_stat("hp")) + floori(heart_pieces / 4.0)


# ---------------- metroidvania: fragmentos, altar, portas, hitstop ----------------
var heart_pieces := 0                 # 4 fragmentos = +1 de vida máxima
var map_data := {}                    # mapa: {cena: {"cells": {"x,y": true}}} — o que já foi explorado
var respawn := {}                     # {"scene": caminho, "x": .., "y": ..} = último altar
var next_spawn := ""                  # nome do ponto de chegada ao passar por uma porta
const FOREST3_SCENE := "res://scenes/tela3.tscn"


## Coloca o jogador no lugar certo quando a fase começa:
## 1) chegando por uma porta (Game.next_spawn) 2) voltando de uma morte no último altar.
func place_player(fase: Node) -> void:
	var p := fase.get_node_or_null("Player") as Node2D
	if p == null or not pending_load.is_empty():
		return
	if next_spawn != "":
		for s in fase.get_tree().get_nodes_in_group("spawns"):
			if s.name == next_spawn:
				p.global_position = s.global_position
				if s.has_method("facing") and p.get("sprite"):
					p.sprite.flip_h = s.facing() < 0.0
				break
		next_spawn = ""
	elif str(respawn.get("scene", "")) == fase.scene_file_path:
		p.global_position = Vector2(float(respawn.x), float(respawn.y))


## Pausa curtinha quando um golpe acerta: dá peso (hitstop).
func hitstop(secs := 0.06, scale := 0.05) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = scale
	await get_tree().create_timer(secs, true, false, true).timeout
	Engine.time_scale = 1.0


## Tremida rápida da câmera (respeita a opção "tremer a tela").
func shake(power := 6.0, steps := 5) -> void:
	if not shake_on():
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := cam.create_tween()
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-power, power), randf_range(-power, power)) * k, 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)


## Tem o pulo duplo? (relíquia do chefe da Tela 3)
## Teste automático (MCP): estado do jogo.
## (teste) lista os blocos sólidos da tela atual: [x, y, largura, altura, nome, só_por_cima]
func dbg_plataformas() -> Array:
	var out: Array = []
	var cena := get_tree().current_scene
	if cena == null:
		return out
	var pilha: Array = [cena]
	while not pilha.is_empty():
		var n: Node = pilha.pop_back()
		for c in n.get_children():
			pilha.append(c)
		if n is CollisionShape2D and n.shape is RectangleShape2D and not n.disabled:
			var corpo := n.get_parent()
			if corpo is StaticBody2D or corpo is AnimatableBody2D:
				var s: Vector2 = (n.shape as RectangleShape2D).size * n.global_scale.abs()
				var c2: Vector2 = n.global_position
				out.append([roundi(c2.x - s.x * 0.5), roundi(c2.y - s.y * 0.5), roundi(s.x), roundi(s.y),
					str(corpo.name), n.one_way_collision])
	return out


## (teste) arquivo do projeto em base64 (pra mandar uma imagem pro Pixellab)
func dbg_b64(caminho: String) -> String:
	return Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(caminho))


func dbg_estado() -> Dictionary:
	return {"paused": get_tree().paused, "time_scale": Engine.time_scale, "fps": Engine.get_frames_per_second()}


func has_double_jump() -> bool:
	return bool(flags.get("has_double_jump", false))


func bonus_mana() -> float:
	return 15.0 * int(skills.vigor) + 10.0 * talent("m_reserva") + gear_stat("mana")


func reset_progress() -> void:
	level = 1
	xp = 0
	coins = 0
	skill_points = 0
	skills = {"forca": 0, "arcano": 0, "vigor": 0}
	talents = {}
	flags = {}
	locked = {}
	playtime = 0.0
	items_owned = []
	equipped = {"armor": "", "cloak": ""}
	heart_pieces = 0
	respawn = {}
	next_spawn = ""
	map_data = {}

var _panel_tex: Texture2D
var _btn: Texture2D
var _btn_hover: Texture2D
var _btn_pressed: Texture2D
var _fx_layer: CanvasLayer
var _bright_rect: ColorRect
var _fps_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel_tex = load("res://assets/ui/gen_panel2.png")
	_btn = load("res://assets/ui/gen_button2.png")
	_btn_hover = load("res://assets/ui/gen_button2_hover.png")
	_btn_pressed = load("res://assets/ui/gen_button2_pressed.png")
	_make_buses()
	_make_screen_fx()
	_migrate_old_save()
	_load_settings()
	get_tree().node_added.connect(_on_node_added)
	apply_settings()


const AUTOSAVE_EVERY := 180.0   # salvamento automático a cada 3 min de jogo
var _autosave_t := 0.0
var _saving_layer: CanvasLayer


## Salva sozinho (ex.: depois de abrir baú, depois de eventos). Não salva com o herói morto.
func autosave() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or ("hp" in p and p.hp <= 0):
		return
	_autosave_t = 0.0
	save_game("Salvamento automático...")


func _process(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl != null and not get_tree().paused:
		playtime += delta
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_EVERY:
			autosave()
	if _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


# ---------------- áudio: canais separados ----------------
func _make_buses() -> void:
	for b in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _route_audio() -> void:
	if not has_node("/root/Sfx"):
		return
	var s := get_node("/root/Sfx")
	for c in s.get_children():
		if c is AudioStreamPlayer:
			if c == s.get("music"):
				c.bus = "Music"
			elif c == s.get("rain"):
				c.bus = "Ambience"
			else:
				c.bus = "SFX"


# ---------------- brilho da tela + contador de FPS ----------------
func _make_screen_fx() -> void:
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 128
	add_child(_fx_layer)
	_bright_rect = ColorRect.new()
	_bright_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bright_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float brightness = 1.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	// brilho com curva suave (clareia as sombras mais que os claros)
	c = pow(c, vec3(1.0 / brightness));
	COLOR = vec4(c, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_bright_rect.material = mat
	_fx_layer.add_child(_bright_rect)
	_fps_label = make_label("", 16, Color(0.6, 1.0, 0.6))
	_fps_label.position = Vector2(8, 4)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fx_layer.add_child(_fps_label)


# ---------------- gráficos: ajusta tudo que nasce no jogo ----------------
func particle_mult() -> float:
	return [0.35, 0.7, 1.0][clampi(int(settings.quality), 0, 2)]


func _on_node_added(n: Node) -> void:
	if n is CPUParticles2D:
		if int(settings.quality) < 2 and not n.has_meta("q_done"):
			n.set_meta("q_done", true)
			n.amount = maxi(1, int(n.amount * particle_mult()))
	elif n is PointLight2D:
		n.visible = bool(settings.lights)


func shake_on() -> bool:
	return bool(settings.shake)


func flash_k() -> float:
	return 1.0 if bool(settings.flashes) else 0.15


func apply_settings() -> void:
	_route_audio()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(settings.volume))))
	for pair in [["Music", "music"], ["SFX", "sfx"], ["Ambience", "ambience"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, float(settings[pair[1]]))))
	# janela
	match int(settings.window_mode):
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# gráficos
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(settings.fps_limit)
	var vp := get_viewport()
	match int(settings.msaa):
		2: vp.msaa_2d = Viewport.MSAA_2X
		4: vp.msaa_2d = Viewport.MSAA_4X
		_: vp.msaa_2d = Viewport.MSAA_DISABLED
	for l in _all_of(get_tree().root, "PointLight2D"):
		l.visible = bool(settings.lights)
	# tela
	(_bright_rect.material as ShaderMaterial).set_shader_parameter("brightness", float(settings.brightness))
	_bright_rect.visible = absf(float(settings.brightness) - 1.0) > 0.01
	_fps_label.visible = bool(settings.show_fps)
	for r in get_tree().get_nodes_in_group("rain"):
		r.visible = settings.rain


func _all_of(n: Node, cls: String) -> Array:
	var out := []
	if n.is_class(cls):
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_of(c, cls))
	return out


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if data is Dictionary:
		for k in data:
			settings[k] = data[k]
		if data.has("fullscreen") and not data.has("window_mode"):
			settings.window_mode = 1 if data.fullscreen else 0


# ---------------- slots de salvamento ----------------
func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func _migrate_old_save() -> void:
	# o jogo antigo tinha um save só: vira o slot 1
	if FileAccess.file_exists(OLD_SAVE_PATH) and not FileAccess.file_exists(slot_path(1)):
		DirAccess.copy_absolute(OLD_SAVE_PATH, slot_path(1))
		DirAccess.remove_absolute(OLD_SAVE_PATH)


func has_save(slot := -1) -> bool:
	if slot == -1:
		for i in range(1, SLOT_COUNT + 1):
			if FileAccess.file_exists(slot_path(i)):
				return true
		return false
	return FileAccess.file_exists(slot_path(slot))


func slot_info(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	return data if data is Dictionary else {}


func delete_slot(slot: int) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(slot_path(slot))


func save_game(msg := "Salvando o jogo...") -> bool:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return false
	var data := {
		"x": p.global_position.x, "y": p.global_position.y,
		"hp": p.hp, "mana": p.mana, "lady": p.is_lady,
		"level": level, "xp": xp, "coins": coins, "points": skill_points,
		"skills": skills, "talents": talents, "flags": flags, "branch": p.has_branch,
		"items": items_owned, "equipped": equipped, "weapons": p.owned_weapons, "weapon": p.weapon_id,
		"playtime": playtime, "saved_at": Time.get_datetime_string_from_system(false, true),
		"hearts": heart_pieces, "respawn": respawn, "map": map_data,
		"place": {PROLOGUE_SCENE: "Prólogo", FOREST2_SCENE: "Floresta Alta", FOREST3_SCENE: "Raízes Antigas"}.get(get_tree().current_scene.scene_file_path, "Floresta da Lua"),
		"scene": get_tree().current_scene.scene_file_path,
	}
	var f := FileAccess.open(slot_path(current_slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	_autosave_t = 0.0
	show_saving(msg)
	return true


## Aviso "Salvando o jogo..." com a moeda girando no canto da tela.
func show_saving(text := "Salvando o jogo...") -> void:
	if is_instance_valid(_saving_layer):
		_saving_layer.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 250   # acima do menu de pausa e de qualquer painel
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	_saving_layer = layer
	var vs := get_viewport().get_visible_rect().size
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.08, 0.75)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14; sb.content_margin_right = 18
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	bg.add_theme_stylebox_override("panel", sb)
	bg.process_mode = Node.PROCESS_MODE_ALWAYS
	bg.position = vs - Vector2(330, 80)
	layer.add_child(bg)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	bg.add_child(box)
	var coin := TextureRect.new()
	coin.custom_minimum_size = Vector2(40, 40)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(coin)
	var lbl := make_label(text, 20, Color(1.0, 0.88, 0.5))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(lbl)
	var frames: Array[Texture2D] = []
	for i in 6:
		frames.append(load("res://assets/items/coin2_%d.png" % i))
	coin.texture = frames[0]
	bg.modulate.a = 0.0   # o fade age no painel inteiro
	var tw := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.bind_node(layer)
	tw.tween_property(bg, "modulate:a", 1.0, 0.2)
	# moeda girando enquanto o aviso aparece (roda mesmo com o jogo pausado)
	var spin := get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_loops(14)
	spin.bind_node(layer)
	for tex in frames:
		spin.tween_callback(func(): coin.texture = tex)
		spin.tween_interval(0.08)
	tw.tween_interval(1.4)
	tw.tween_callback(func(): lbl.text = "Jogo salvo!")
	tw.tween_interval(0.6)
	tw.tween_property(bg, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)


func load_game(slot := -1) -> bool:
	if slot == -1:
		slot = current_slot
	if not has_save(slot):
		return false
	var data := slot_info(slot)
	if data.is_empty():
		return false
	current_slot = slot
	pending_load = data
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	coins = int(data.get("coins", 0))
	skill_points = int(data.get("points", 0))
	var sk = data.get("skills", {})
	skills = {"forca": int(sk.get("forca", 0)), "arcano": int(sk.get("arcano", 0)), "vigor": int(sk.get("vigor", 0))}
	talents = data.get("talents", {})
	flags = data.get("flags", {})
	items_owned = data.get("items", [])
	var eq = data.get("equipped", {})
	equipped = {"armor": str(eq.get("armor", "")), "cloak": str(eq.get("cloak", ""))}
	playtime = float(data.get("playtime", 0.0))
	heart_pieces = int(data.get("hearts", 0))
	map_data = data.get("map", {})
	respawn = data.get("respawn", {})
	next_spawn = ""
	get_tree().paused = false
	locked = {}
	get_tree().change_scene_to_file(str(data.get("scene", GAME_SCENE)))
	return true


func new_game(slot := 1) -> void:
	current_slot = slot
	pending_load = {}
	reset_progress()
	get_tree().paused = false
	# novo jogo: vídeo de introdução -> prólogo
	get_tree().change_scene_to_file(INTRO_SCENE)


func go_to_menu() -> void:
	pending_load = {}
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


# ---------------- peças de interface ----------------
func make_panel(min_size: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = _panel_tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.patch_margin_left = 68
	p.patch_margin_top = 68
	p.patch_margin_right = 68
	p.patch_margin_bottom = 68
	p.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	p.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	p.custom_minimum_size = min_size
	p.size = min_size
	# depois que o conteúdo for montado, a moldura cresce para caber tudo
	# (e encolhe a tela inteira se não couber na janela)
	_fit_panel.call_deferred(p)
	p.child_entered_tree.connect(func(_c): _fit_panel.call_deferred(p))
	return p


func _fit_panel(p: NinePatchRect) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var need := p.custom_minimum_size
	for c in p.get_children():
		if c is Container and c.anchor_right == 1.0 and c.anchor_bottom == 1.0:
			var m: Vector2 = c.get_combined_minimum_size()
			m += Vector2(c.offset_left - c.offset_right, c.offset_top - c.offset_bottom)
			need = need.max(m)
	if need != p.custom_minimum_size:
		p.custom_minimum_size = need
		p.size = need
	# não deixa passar da tela: encolhe proporcionalmente
	var vp := p.get_viewport_rect().size - Vector2(24, 24)
	var k := minf(1.0, minf(vp.x / need.x, vp.y / need.y))
	p.pivot_offset = need / 2.0
	p.scale = Vector2(k, k)


func _style(tex: Texture2D) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = 40
	s.texture_margin_top = 20
	s.texture_margin_right = 40
	s.texture_margin_bottom = 20
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.content_margin_left = 40
	s.content_margin_right = 40
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func make_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.custom_minimum_size = Vector2(300, 60)
	b.add_theme_stylebox_override("normal", _style(_btn))
	b.add_theme_stylebox_override("hover", _style(_btn_hover))
	b.add_theme_stylebox_override("focus", _style(_btn_hover))
	b.add_theme_stylebox_override("pressed", _style(_btn_pressed))
	b.add_theme_stylebox_override("disabled", _style(_btn))
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.1))
	b.add_theme_constant_override("outline_size", 6)
	b.pressed.connect(func(): Sfx.play("ui_click", 0.0, 0.0))
	b.mouse_entered.connect(func(): if not b.disabled: Sfx.play("ui_hover", 0.0, 0.0))
	b.pressed.connect(cb)
	return b


func make_label(text: String, size: int, color := Color(0.85, 0.92, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.1))
	l.add_theme_constant_override("outline_size", maxi(4, size >> 2))
	return l


func _fmt_time(sec: float) -> String:
	var s := int(sec)
	return "%dh %02dmin" % [floori(s / 3600.0), floori((s % 3600) / 60.0)]


## Tela com os 3 slots. mode = "new" (escolher onde começar) ou "load" (continuar).
func make_slots_panel(mode: String, on_back: Callable) -> Control:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := make_panel(Vector2(820, 560))
	center.add_child(panel)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 56)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 44)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	v.add_child(make_label("NOVO JOGO — escolha um espaço" if mode == "new" else "CONTINUAR — escolha um jogo salvo", 26))
	var first_btn: Button = null
	for i in range(1, SLOT_COUNT + 1):
		var info := slot_info(i)
		var row := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.12, 0.75)
		sb.border_color = Color(0.45, 0.5, 0.7, 0.6)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", sb)
		v.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		var face := TextureRect.new()
		face.custom_minimum_size = Vector2(64, 64)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		h.add_child(face)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(txt)
		var t1 := make_label("", 20, Color(0.9, 0.92, 1.0))
		t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var t2 := make_label("", 15, Color(0.7, 0.75, 0.9))
		t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # quebra a linha em vez de sair da moldura
		t2.custom_minimum_size = Vector2(200, 0)
		t1.clip_text = true
		t1.custom_minimum_size = Vector2(200, 0)
		txt.add_child(t1)
		txt.add_child(t2)
		if info.is_empty():
			t1.text = "Espaço %d — vazio" % i
			t2.text = "Nenhum jogo salvo aqui"
			face.modulate = Color(1, 1, 1, 0.25)
			face.texture = load("res://assets/ui/portrait_man_hd.png")
		else:
			t1.text = "Espaço %d — Nível %d   ◆ %d moedas" % [i, int(info.get("level", 1)), int(info.get("coins", 0))]
			t2.text = "%s  ·  tempo: %s  ·  salvo em %s" % [str(info.get("place", "Floresta da Lua")),
				_fmt_time(float(info.get("playtime", 0.0))), str(info.get("saved_at", "—")).replace("T", " ")]
			face.texture = load("res://assets/ui/portrait_lady_hd.png" if info.get("lady", false) else "res://assets/ui/portrait_man_hd.png")
		var slot := i
		var b: Button
		if mode == "new":
			b = make_button("Começar" if info.is_empty() else "Substituir", func():
				if info.is_empty():
					new_game(slot)
				else:
					_confirm(center, "Apagar o jogo do espaço %d e começar de novo?" % slot, func(): new_game(slot)))
		else:
			b = make_button("Jogar", func(): load_game(slot))
			b.disabled = info.is_empty()
		b.custom_minimum_size = Vector2(170, 56)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # não estica quando o texto ao lado tem 2 linhas
		h.add_child(b)
		if not info.is_empty():
			var del := make_button("✕", func():
				_confirm(center, "Apagar para sempre o jogo do espaço %d?" % slot, func():
					delete_slot(slot)
					var parent := center.get_parent()
					var nw := make_slots_panel(mode, on_back)
					center.queue_free()
					parent.add_child(nw)))
			del.custom_minimum_size = Vector2(100, 56)   # a moldura do botão precisa de ~40 px de cada lado
			del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			del.tooltip_text = "Apagar"
			h.add_child(del)
		if first_btn == null and not b.disabled:
			first_btn = b
	var back := make_button("Voltar", on_back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	if first_btn:
		first_btn.call_deferred("grab_focus")
	return center


func _confirm(parent: Control, question: String, on_yes: Callable) -> void:
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0.6)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(cover)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(c)
	var p := make_panel(Vector2(560, 260))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 50
	v.offset_right = -50
	v.offset_top = 44
	v.offset_bottom = -40
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	p.add_child(v)
	var q := make_label(question, 20)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(q)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	var yes := make_button("Sim", func(): cover.queue_free(); on_yes.call())
	var no := make_button("Não", func(): cover.queue_free())
	yes.custom_minimum_size = Vector2(170, 56)
	no.custom_minimum_size = Vector2(170, 56)
	h.add_child(no)
	h.add_child(yes)
	no.call_deferred("grab_focus")


## Configurações com abas: Controles, Gráficos, Áudio, Tela.
func make_settings_panel(on_back: Callable) -> Control:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := make_panel(Vector2(820, 580))
	center.add_child(panel)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 56)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 44)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	v.add_child(make_label("CONFIGURAÇÕES", 30))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	v.add_child(scroll)
	var pages := {
		"Controles": _page_controls,
		"Gráficos": _page_graphics,
		"Áudio": _page_audio,
		"Tela": _page_screen,
	}
	var tab_btns := {}
	var show_page := func(pg: String):
		for c in body.get_children():
			c.queue_free()
		pages[pg].call(body)
		for k in tab_btns:
			tab_btns[k].modulate = Color(1, 1, 1) if k == pg else Color(0.6, 0.62, 0.75)
	for pg_name in pages:
		var nm: String = pg_name
		var tb := make_button(nm, func(): show_page.call(nm))
		tb.custom_minimum_size = Vector2(160, 52)
		tb.add_theme_font_size_override("font_size", 18)
		tabs.add_child(tb)
		tab_btns[nm] = tb
	show_page.call("Controles")
	var back := make_button("Voltar", on_back)
	back.custom_minimum_size = Vector2(240, 54)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	(tab_btns["Controles"] as Button).call_deferred("grab_focus")
	return center


func _changed() -> void:
	apply_settings()
	save_settings()


func _row(parent: Control, title: String, widget: Control, hint := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := make_label(title, 19)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(250, 0)
	h.add_child(l)
	widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(widget)
	parent.add_child(h)
	if hint != "":
		var hl := make_label(hint, 13, Color(0.6, 0.65, 0.8))
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		parent.add_child(hl)


func _slider(key: String, lo: float, hi: float, step: float, show_pct := true) -> HBoxContainer:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lab := make_label("", 17, Color(1.0, 0.85, 0.45))
	lab.custom_minimum_size = Vector2(70, 0)
	var upd := func(val: float):
		lab.text = ("%d%%" % int(round(val * 100.0))) if show_pct else str(val)
	upd.call(s.value)
	s.value_changed.connect(func(val):
		settings[key] = val
		upd.call(val)
		_changed())
	h.add_child(s)
	h.add_child(lab)
	return h


func _toggle(key: String) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(settings[key])
	c.text = "Ligado" if c.button_pressed else "Desligado"
	c.add_theme_font_size_override("font_size", 17)
	c.toggled.connect(func(on):
		settings[key] = on
		c.text = "Ligado" if on else "Desligado"
		_changed())
	return c


func _choice(key: String, names: Array, values: Array) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 17)
	for i in names.size():
		o.add_item(names[i], i)
	var sel := 0
	for i in values.size():
		if float(values[i]) == float(settings[key]):   # o JSON devolve números como decimal
			sel = i
	o.selected = sel
	o.item_selected.connect(func(i):
		settings[key] = values[i]
		_changed())
	return o


func _section(parent: Control, t: String) -> void:
	var l := make_label(t, 21, Color(1.0, 0.85, 0.45))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(l)


func _page_controls(p: Control) -> void:
	_section(p, "Os dois personagens")
	for c in [
		["Andar", "← →   ou   A  D"],
		["Correr", "segurar SHIFT"],
		["Pular  /  pulo duplo", "ESPAÇO  ↑  W   (aperte de novo no ar)"],
		["Dash (atravessa inimigos)", "K   (também no ar)"],
		["Deslizar no chão", "↓  ou  S"],
		["Pegar item / abrir baú", "E"],
		["Trocar de personagem", "TAB"],
		["Virar lobisomem / voltar (o rapaz)", "T"],
		["Árvore de habilidades", "H"],
		["Mapa", "M   (← → troca de área)"],
		["Pausa", "ESC"],
	]:
		_key_row(p, c[0], c[1])
	_section(p, "O rapaz")
	for c in [
		["Atacar (combo)", "J  X  Z   (aperte várias vezes)"],
		["Bola de fogo", "L"],
		["Raio de fogo", "segurar L e soltar"],
		["Arremessar a arma", "O"],
		["Trocar arma", "1 = mãos   2 = galho   3-5 = próximas"],
	]:
		_key_row(p, c[0], c[1])
	_section(p, "A dama (magias de luz)")
	for c in [
		["Esfera de luz", "J  X  Z"],
		["Explosão de luz em volta", "L"],
		["Coluna de luz do céu", "I  ou  U"],
		["Planar com o vestido", "segurar ESPAÇO depois do pulo duplo"],
	]:
		_key_row(p, c[0], c[1])


func _key_row(p: Control, action: String, keys: String) -> void:
	var h := HBoxContainer.new()
	var a := make_label(action, 17, Color(0.85, 0.88, 1.0))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	a.custom_minimum_size = Vector2(290, 0)
	h.add_child(a)
	var k := make_label(keys, 17, Color(1.0, 0.9, 0.6))
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(k)
	p.add_child(h)


func _page_graphics(p: Control) -> void:
	_section(p, "Qualidade")
	_row(p, "Qualidade geral", _choice("quality", ["Baixa", "Média", "Alta"], [0, 1, 2]),
		"Baixa = menos partículas (chuva, faíscas, magias). Melhor para PC fraco. Vale para o que aparecer daqui pra frente.")
	_row(p, "Luzes dinâmicas", _toggle("lights"), "Luz das magias e do gatinho iluminando o cenário.")
	_row(p, "Suavizar bordas (MSAA)", _choice("msaa", ["Desligado", "2x", "4x"], [0, 2, 4]))
	_section(p, "Desempenho")
	_row(p, "Sincronia vertical (V-Sync)", _toggle("vsync"), "Evita a imagem 'rasgar'. Desligue se sentir atraso nos comandos.")
	_row(p, "Limite de FPS", _choice("fps_limit", ["Sem limite", "30", "60", "120", "144"], [0, 30, 60, 120, 144]))


func _page_audio(p: Control) -> void:
	_section(p, "Volume")
	_row(p, "Geral", _slider("volume", 0.0, 1.0, 0.05))
	_row(p, "Música", _slider("music", 0.0, 1.0, 0.05))
	_row(p, "Efeitos (golpes, magias, passos)", _slider("sfx", 0.0, 1.0, 0.05))
	_row(p, "Ambiente (chuva, vento)", _slider("ambience", 0.0, 1.0, 0.05))
	var test := make_button("Testar som", func(): Sfx.play("coin", 0.0, 0.0))
	test.custom_minimum_size = Vector2(220, 50)
	test.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(test)


func _page_screen(p: Control) -> void:
	_section(p, "Janela")
	_row(p, "Modo", _choice("window_mode", ["Janela", "Tela cheia", "Tela cheia sem borda"], [0, 1, 2]))
	_row(p, "Brilho", _slider("brightness", 0.6, 1.4, 0.05), "100% = normal. Aumente se o jogo estiver escuro demais no seu monitor.")
	_section(p, "Efeitos de tela")
	_row(p, "Tremer a tela", _toggle("shake"), "Tremida nos golpes fortes e magias.")
	_row(p, "Clarão dos relâmpagos", _toggle("flashes"), "Desligue se a luz piscando incomodar.")
	_row(p, "Chuva", _toggle("rain"))
	_row(p, "Mostrar FPS", _toggle("show_fps"))
