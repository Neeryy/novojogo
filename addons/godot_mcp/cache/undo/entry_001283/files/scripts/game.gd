extends Node
## Autoload "Game": guarda configurações, salva/carrega o jogo e monta peças de interface
## (botões e painéis no estilo do jogo) usadas pelo menu principal e pelo menu de pausa.

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const GAME_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

var settings := {"volume": 0.8, "fullscreen": false, "rain": true}
var pending_load: Dictionary = {}   # dados para aplicar quando a fase abrir
var cutscene := false               # true = diálogo/cena: o jogador não se mexe
var flags: Dictionary = {}          # coisas da história que já aconteceram (ex.: "met_hooded")

# ---------------- progresso: XP, nível, moedas e habilidades ----------------
signal stats_changed
signal leveled_up(new_level: int)
var level := 1
var xp := 0
var coins := 0
var skill_points := 0
var skills := {"forca": 0, "arcano": 0, "vigor": 0}
const SKILL_MAX := 5


func xp_needed() -> int:
	return int(round(12.0 * pow(level, 1.4)))   # 12, 32, 56, 84...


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


func melee_damage(base: int) -> int:
	return base + int(skills.forca)          # Força: +1 de dano por ponto


func fire_damage() -> int:
	return 1 + int(int(skills.arcano) / 2.0)  # Arcano: +1 de dano a cada 2 pontos


func mana_cost_mult() -> float:
	return 1.0 - 0.08 * int(skills.arcano)    # Arcano: -8% de custo por ponto


func bonus_hp() -> int:
	return int(skills.vigor)                  # Vigor: +1 de vida por ponto


func bonus_mana() -> float:
	return 15.0 * int(skills.vigor)           # Vigor: +15 de mana por ponto


func reset_progress() -> void:
	level = 1
	xp = 0
	coins = 0
	skill_points = 0
	skills = {"forca": 0, "arcano": 0, "vigor": 0}
	flags = {}

var _panel_tex: Texture2D
var _btn: Texture2D
var _btn_hover: Texture2D
var _btn_pressed: Texture2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# imagens geradas (moldura de ferro com cristais e botões)
	# molduras de ferro velho com prata (Pixellab)
	_panel_tex = load("res://assets/ui/gen_panel2.png")
	_btn = load("res://assets/ui/gen_button2.png")
	_btn_hover = load("res://assets/ui/gen_button2_hover.png")
	_btn_pressed = load("res://assets/ui/gen_button2_pressed.png")
	_load_settings()
	apply_settings()


# ---------------- configurações ----------------
func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(settings.volume))))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen \
			else DisplayServer.WINDOW_MODE_WINDOWED)
	for r in get_tree().get_nodes_in_group("rain"):
		r.visible = settings.rain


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


# ---------------- salvar / carregar ----------------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return false
	var data := {
		"x": p.global_position.x, "y": p.global_position.y,
		"hp": p.hp, "mana": p.mana, "lady": p.is_lady,
		"level": level, "xp": xp, "coins": coins, "points": skill_points,
		"skills": skills, "flags": flags, "branch": p.has_branch,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (data is Dictionary):
		return false
	pending_load = data
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	coins = int(data.get("coins", 0))
	skill_points = int(data.get("points", 0))
	var sk = data.get("skills", {})
	skills = {"forca": int(sk.get("forca", 0)), "arcano": int(sk.get("arcano", 0)), "vigor": int(sk.get("vigor", 0))}
	flags = data.get("flags", {})
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)
	return true


func new_game() -> void:
	pending_load = {}
	reset_progress()
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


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
	return p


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


## Painel de configurações (usado no menu principal e na pausa). on_back fecha o painel.
func make_settings_panel(on_back: Callable) -> Control:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := make_panel(Vector2(500, 420))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 50
	box.offset_right = -50
	box.offset_top = 40
	box.offset_bottom = -40
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(make_label("Configurações", 30))

	var vol_row := HBoxContainer.new()
	var vl := make_label("Volume", 20)
	vl.custom_minimum_size = Vector2(140, 0)
	vol_row.add_child(vl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(settings.volume)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v): settings.volume = v; apply_settings(); save_settings())
	vol_row.add_child(slider)
	box.add_child(vol_row)

	var fs := CheckButton.new()
	fs.text = "Tela cheia"
	fs.button_pressed = bool(settings.fullscreen)
	fs.add_theme_font_size_override("font_size", 20)
	fs.toggled.connect(func(on): settings.fullscreen = on; apply_settings(); save_settings())
	box.add_child(fs)

	var rn := CheckButton.new()
	rn.text = "Chuva"
	rn.button_pressed = bool(settings.rain)
	rn.add_theme_font_size_override("font_size", 20)
	rn.toggled.connect(func(on): settings.rain = on; apply_settings(); save_settings())
	box.add_child(rn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var back := make_button("Voltar", on_back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	return center
