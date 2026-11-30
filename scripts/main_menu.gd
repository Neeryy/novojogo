extends Control
## Tela de título animada -> (aperta uma tecla) -> menu desce do alto -> Novo Jogo / Continuar /
## Configurações / Sair. Novo Jogo e Continuar abrem a tela dos 3 espaços de salvamento.

var bg: TextureRect
var bg_mat: ShaderMaterial
var title_box: VBoxContainer
var press_label: Label
var menu_panel: Control
var sub_ui: Control
var _flash: ColorRect
var state := "title"
var t := 0.0

const BG_SHADER := """
shader_type canvas_item;
uniform float flash = 0.0;      // 1 = relâmpago acontecendo (mostra o raio do desenho)
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	// capa do rapaz balançando no vento
	float cape = step(0.255, uv.x) * step(uv.x, 0.40) * step(0.50, uv.y) * step(uv.y, 0.75);
	float w = cape * smoothstep(0.27, 0.40, uv.x);
	uv.x -= sin(TIME * 5.0 + uv.y * 70.0 + uv.x * 45.0) * 0.0045 * w;
	uv.y += cos(TIME * 4.0 + uv.x * 60.0) * 0.003 * w;
	// nuvens ondulando devagar
	float sky = 1.0 - smoothstep(0.30, 0.50, uv.y);
	uv.x += sin(TIME * 0.35 + uv.y * 25.0) * 0.0025 * sky;
	vec4 c = texture(TEXTURE, uv);
	// o raio pintado só aparece no clarão
	bool bolt = c.r > 0.82 && c.g > 0.82 && c.b > 0.85 && UV.x > 0.36 && UV.x < 0.62 && UV.y < 0.6;
	if (bolt) {
		c.rgb = mix(vec3(0.20, 0.22, 0.38), c.rgb, flash);
	}
	// janelinhas do castelo piscando (luz de vela)
	bool window = c.r > 0.65 && c.g > 0.5 && c.b < 0.45 && UV.x > 0.6;
	if (window) {
		vec2 cell = floor(UV * vec2(344.0, 192.0) / 3.0);
		float f = 0.7 + 0.3 * sin(TIME * (3.0 + hash(cell) * 5.0) + hash(cell) * 20.0);
		c.rgb *= f + 0.15;
	}
	// clarão geral
	c.rgb += vec3(0.35, 0.38, 0.5) * flash * 0.5;
	COLOR = c;
}
"""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# fundo animado (um pouco maior que a tela para dar espaço ao movimento de câmera)
	bg = TextureRect.new()
	bg.texture = load("res://assets/ui/menu_bg2.png")
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = BG_SHADER
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	add_child(bg)
	bg.resized.connect(func(): bg.pivot_offset = bg.size * Vector2(0.35, 0.6))
	_ken_burns()

	_make_fog(0.55, 14.0, 0.22)
	_make_fog(0.7, -22.0, 0.16)
	_make_motes()

	var rain := Node2D.new()
	rain.set_script(load("res://scripts/rain.gd"))
	rain.set("ground_y", 2000.0)
	rain.set("amount", 110)          # no menu: chuva bem mais fina e discreta
	rain.set("drop_alpha", 0.16)
	add_child(rain)
	var drops: CPUParticles2D = rain.get("rain")
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 0.75
	drops.color = Color(0.7, 0.75, 0.95)
	var cam := Camera2D.new()
	cam.position = get_viewport_rect().size / 2.0
	add_child(cam)
	cam.make_current()

	_flash = ColorRect.new()
	_flash.color = Color(0.8, 0.85, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_strike_loop()

	# título
	title_box = VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 10)
	add_child(title_box)
	var title := Game.make_label("Floresta da Lua", 72, Color(0.78, 0.9, 1.0))
	title_box.add_child(title)
	title_box.add_child(Game.make_label("— uma aventura na noite —", 22, Color(0.72, 0.62, 1.0)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 150)
	title_box.add_child(gap)
	press_label = Game.make_label("Pressione qualquer tecla", 24, Color(1.0, 0.9, 0.6))
	title_box.add_child(press_label)
	title_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_property(title_box, "modulate:a", 1.0, 1.4)


func _process(delta: float) -> void:
	t += delta
	if state == "title" and press_label:
		press_label.modulate.a = 0.35 + 0.65 * absf(sin(t * 2.2))


# ---------------- fundo: câmera passeando, névoa e partículas ----------------
func _ken_burns() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(bg, "scale", Vector2(1.08, 1.08), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(bg, "position", Vector2(-18, -6), 14.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bg, "scale", Vector2(1.02, 1.02), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(bg, "position", Vector2(0, 0), 14.0).set_trans(Tween.TRANS_SINE)


func _make_fog(y_frac: float, speed: float, alpha: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 160
	tex.seamless = true
	tex.noise = noise
	var vp := get_viewport_rect().size
	# uma faixa só, sem emendas: a névoa rola por dentro da textura (shader) e as
	# bordas de cima e de baixo somem suavemente, então não aparece nenhuma "linha"
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(vp.x + 40, vp.y * 0.5)
	r.position = Vector2(-20, vp.y * (y_frac - 0.1))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode blend_add;
uniform float speed = 0.01;
uniform float strength = 0.2;
uniform vec3 tint = vec3(0.55, 0.6, 0.85);
void fragment() {
	vec2 uv = UV;
	uv.x = fract(uv.x * 0.6 + TIME * speed);
	float n = texture(TEXTURE, uv).r;
	float n2 = texture(TEXTURE, vec2(fract(UV.x * 0.9 - TIME * speed * 0.6), UV.y * 0.8 + 0.1)).r;
	float fog = smoothstep(0.35, 0.85, (n + n2) * 0.5);
	// some nas bordas de cima, de baixo e das laterais
	float fade = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.55, UV.y);
	fade *= smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	COLOR = vec4(tint * fog * fade * strength, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("speed", speed / vp.x)
	mat.set_shader_parameter("strength", alpha * 2.2)
	r.material = mat
	add_child(r)


func _make_motes() -> void:
	# vaga-lumes / brasas subindo devagar
	var p := CPUParticles2D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(img)
	var vp := get_viewport_rect().size
	p.position = Vector2(vp.x / 2.0, vp.y + 10)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(vp.x / 2.0, 10)
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.direction = Vector2.UP
	p.spread = 20.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 50.0
	p.gravity = Vector2(6, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.5, 0.0))
	g.add_point(0.2, Color(1.0, 0.85, 0.5, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.7, 0.8, 1.0, 0.0))
	p.color_ramp = g
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)


func _strike_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(5.0, 11.0)).timeout
		if not is_inside_tree():
			return
		var k := Game.flash_k()
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.5 * k, 0.04)
		tw.parallel().tween_method(func(v): bg_mat.set_shader_parameter("flash", v), 0.0, 1.0, 0.04)
		tw.tween_property(_flash, "color:a", 0.05 * k, 0.08)
		tw.tween_property(_flash, "color:a", 0.35 * k, 0.05)
		tw.tween_property(_flash, "color:a", 0.0, 0.7)
		tw.parallel().tween_method(func(v): bg_mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.7)
		await get_tree().create_timer(randf_range(0.3, 0.9)).timeout
		Sfx.play("thunder", 0.0, 0.1)


# ---------------- título -> menu ----------------
func _input(event: InputEvent) -> void:
	if state != "title":
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_open_menu()


func _open_menu() -> void:
	state = "menu"
	Sfx.play("ui_click", 0.0, 0.0)
	var vp := get_viewport_rect().size
	# título sobe e o "pressione" some
	var tw := create_tween()
	tw.tween_property(press_label, "modulate:a", 0.0, 0.2)
	tw.parallel().tween_property(title_box, "position:y", -vp.y * 0.24, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# painel do menu desce do alto e quica no lugar
	menu_panel = _build_menu()
	add_child(menu_panel)
	await get_tree().process_frame
	var final_y := vp.y * 0.5 - menu_panel.size.y * 0.5 + 60.0
	menu_panel.position = Vector2(vp.x * 0.5 - menu_panel.size.x * 0.5, -menu_panel.size.y - 40.0)
	var tw2 := create_tween()
	tw2.tween_interval(0.15)
	tw2.tween_property(menu_panel, "position:y", final_y, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw2.tween_callback(func(): (menu_panel.get_meta("first") as Button).grab_focus())
	# cada botão entra um pouco depois do outro
	var btns: Array = menu_panel.get_meta("buttons")
	for i in btns.size():
		var b: Button = btns[i]
		b.modulate.a = 0.0
		var bt := b.create_tween()
		bt.tween_interval(0.55 + i * 0.09)
		bt.tween_property(b, "modulate:a", 1.0, 0.25)


func _build_menu() -> Control:
	var panel := Game.make_panel(Vector2(410, 380))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 50
	box.offset_right = -50
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var b_new := Game.make_button("Novo Jogo", func(): _open_sub(Game.make_slots_panel("new", _close_sub)))
	var b_load := Game.make_button("Continuar", func(): _open_sub(Game.make_slots_panel("load", _close_sub)))
	b_load.disabled = not Game.has_save()
	var b_cfg := Game.make_button("Configurações", func(): _open_sub(Game.make_settings_panel(_close_sub)))
	var b_quit := Game.make_button("Sair", func(): get_tree().quit())
	var btns := [b_new, b_load, b_cfg, b_quit]
	for b in btns:
		box.add_child(b)
	panel.set_meta("buttons", btns)
	panel.set_meta("first", b_load if not b_load.disabled else b_new)
	return panel


func _open_sub(ui: Control) -> void:
	if sub_ui:
		sub_ui.queue_free()
	sub_ui = ui
	menu_panel.visible = false
	title_box.visible = false
	add_child(sub_ui)
	sub_ui.modulate.a = 0.0
	create_tween().tween_property(sub_ui, "modulate:a", 1.0, 0.2)


func _close_sub() -> void:
	if sub_ui:
		sub_ui.queue_free()
		sub_ui = null
	menu_panel.visible = true
	title_box.visible = true
	(menu_panel.get_meta("first") as Button).grab_focus()
