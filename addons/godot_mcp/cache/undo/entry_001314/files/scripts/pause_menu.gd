extends CanvasLayer
## Menu de pausa (ESC): Continuar, Salvar, Carregar, Configurações, Sair para a tela principal.

var root: Control
var main_box: Control
var settings_ui: Control
var msg: Label
var msg_t := 0.0


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	main_box = CenterContainer.new()
	main_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(main_box)
	var panel := Game.make_panel(Vector2(420, 590))
	main_box.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 50
	box.offset_right = -50
	box.offset_top = 36
	box.offset_bottom = -36
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(Game.make_label("Pausa", 34))
	box.add_child(Game.make_button("Continuar", close))
	box.add_child(Game.make_button("Habilidades", func(): close(); SkillTree.show_tree()))
	box.add_child(Game.make_button("Salvar", _save))
	box.add_child(Game.make_button("Carregar", _load))
	box.add_child(Game.make_button("Configurações", _open_settings))
	box.add_child(Game.make_button("Sair para o menu", Game.go_to_menu))

	msg = Game.make_label("", 22, Color(0.6, 1.0, 0.7))
	msg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	msg.offset_top = -90
	msg.offset_bottom = -50
	root.add_child(msg)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if settings_ui:
			_close_settings()
		elif root.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			msg.text = ""


func open() -> void:
	root.visible = true
	get_tree().paused = true
	(main_box.get_child(0).get_child(0).get_child(1) as Button).grab_focus()


func close() -> void:
	if settings_ui:
		_close_settings()
	root.visible = false
	get_tree().paused = false


func _toast(t: String) -> void:
	msg.text = t
	msg_t = 2.0


func _save() -> void:
	_toast(("Jogo salvo no espaço %d!" % Game.current_slot) if Game.save_game() else "Não foi possível salvar")


func _load() -> void:
	# mostra os 3 espaços pra escolher qual carregar
	main_box.visible = false
	settings_ui = Game.make_slots_panel("load", _close_settings)
	root.add_child(settings_ui)


func _open_settings() -> void:
	main_box.visible = false
	settings_ui = Game.make_settings_panel(_close_settings)
	root.add_child(settings_ui)


func _close_settings() -> void:
	settings_ui.queue_free()
	settings_ui = null
	main_box.visible = true
