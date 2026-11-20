extends Node2D
## Placa de aviso que dá pra ler: chega perto, aparece "E", aperta E e abre o texto.
## Usa a arte do Pixellab (tex_path); se ela não existir ainda, usa a placa desenhada no código.

@export var tex_path := "res://assets/props/placa_perigo.png"
@export var title := "AVISO"
@export_multiline var message := "Perigo adiante."
@export var sprite_scale := 1.0
@export var read_distance := 70.0

var _hint: Label
var _layer: CanvasLayer
var _reading := false
var _t := 0.0


func _ready() -> void:
	z_index = -1
	if ResourceLoader.exists(tex_path):
		var s := Sprite2D.new()
		s.texture = load(tex_path)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = false
		s.scale = Vector2(sprite_scale, sprite_scale)
		var sz := s.texture.get_size() * sprite_scale
		s.position = Vector2(-sz.x / 2.0, -sz.y)   # pés da placa na origem (no chão)
		add_child(s)
	else:
		var old := Node2D.new()
		old.set_script(load("res://scripts/sign.gd"))
		old.set("text", "PERIGO")
		add_child(old)
	_hint = Game.make_label("E", 18, Color(1.0, 0.85, 0.45))
	_hint.size = Vector2(40, 30)
	_hint.position = Vector2(-20, -150)
	_hint.z_index = 20
	_hint.visible = false
	add_child(_hint)


func _near() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return p != null and absf(p.global_position.x - global_position.x) < read_distance


func _process(delta: float) -> void:
	_t += delta
	_hint.visible = not _reading and _near()
	_hint.position.y = -150.0 + sin(_t * 4.0) * 3.0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _reading:
		if event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_J]:
			get_viewport().set_input_as_handled()
			_close()
		return
	if event.keycode == KEY_E and _near() and not Game.cutscene:
		get_viewport().set_input_as_handled()
		_open()


func _open() -> void:
	_reading = true
	Game.cutscene = true
	Sfx.play("ui_click", -4.0, 0.0)
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var panel := Game.make_panel(Vector2(620, 300))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 56
	v.offset_right = -56
	v.offset_top = 48
	v.offset_bottom = -44
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(Game.make_label(title, 28, Color(0.85, 0.2, 0.15)))
	var body := Game.make_label(message, 20, Color(0.88, 0.86, 0.8))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(480, 0)
	v.add_child(body)
	v.add_child(Game.make_label("E  para fechar", 14, Color(0.6, 0.62, 0.75)))
	center.modulate.a = 0.0
	create_tween().tween_property(center, "modulate:a", 1.0, 0.25)


func _close() -> void:
	_reading = false
	if is_instance_valid(_layer):
		_layer.queue_free()
	# solta o jogador no próximo quadro (pra o E não virar outra ação)
	(func(): Game.cutscene = false).call_deferred()
