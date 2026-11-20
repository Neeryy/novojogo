extends Control
## Tela principal: Novo Jogo, Continuar (carregar), Configurações, Sair.

var main_box: Control
var settings_ui: Control
var _flash: ColorRect


func _strike_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(5.0, 11.0)).timeout
		if not is_inside_tree():
			return
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.5, 0.04)
		tw.tween_property(_flash, "color:a", 0.05, 0.08)
		tw.tween_property(_flash, "color:a", 0.35, 0.05)
		tw.tween_property(_flash, "color:a", 0.0, 0.7)
		await get_tree().create_timer(randf_range(0.3, 0.9)).timeout
		Sfx.play("thunder", 0.0, 0.1)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/menu_bg2.png")   # reino distante, colinas e o vulto de preto (Pixellab)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# chuva também no menu
	var rain := Node2D.new()
	rain.set_script(load("res://scripts/rain.gd"))
	rain.set("ground_y", 2000.0)
	add_child(rain)
	var cam := Camera2D.new()
	cam.position = get_viewport_rect().size / 2.0
	add_child(cam)
	cam.make_current()

	# clarão de relâmpago + trovão de vez em quando
	_flash = ColorRect.new()
	_flash.color = Color(0.8, 0.85, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_strike_loop()

	main_box = CenterContainer.new()
	main_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(main_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	main_box.add_child(col)

	var title := Game.make_label("Floresta da Lua", 64, Color(0.75, 0.9, 1.0))
	col.add_child(title)
	var sub := Game.make_label("— uma aventura na noite —", 20, Color(0.7, 0.6, 1.0))
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	col.add_child(gap)

	var panel := Game.make_panel(Vector2(410, 380))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 50
	box.offset_right = -50
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var b_new := Game.make_button("Novo Jogo", Game.new_game)
	box.add_child(b_new)
	var b_load := Game.make_button("Continuar", func(): Game.load_game())
	b_load.disabled = not Game.has_save()
	box.add_child(b_load)
	box.add_child(Game.make_button("Configurações", _open_settings))
	box.add_child(Game.make_button("Sair", func(): get_tree().quit()))
	b_new.grab_focus()


func _open_settings() -> void:
	main_box.visible = false
	settings_ui = Game.make_settings_panel(_close_settings)
	add_child(settings_ui)


func _close_settings() -> void:
	settings_ui.queue_free()
	main_box.visible = true
