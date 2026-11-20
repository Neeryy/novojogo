extends Control
## Vídeo de introdução do Novo Jogo. Depois dele começa o prólogo.
## Segure ENTER / ESPAÇO / ESC para pular.

const VIDEO := "res://assets/video/intro.ogv"
var player: VideoStreamPlayer
var skip_label: Label
var hold := 0.0
var done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	player = VideoStreamPlayer.new()
	player.set_anchors_preset(Control.PRESET_FULL_RECT)
	player.expand = true
	player.bus = "Master"   # som do vídeo independente da música do jogo
	# silencia a música/chuva/efeitos do jogo enquanto o vídeo toca
	Sfx.music.stream_paused = true
	Sfx.rain.stop()
	Sfx.set_process(false)
	for c in Sfx.get_children():
		if c is AudioStreamPlayer and c != Sfx.music:
			c.stop()
	if ResourceLoader.exists(VIDEO):
		player.stream = load(VIDEO)
	add_child(player)
	player.finished.connect(_go)
	skip_label = Game.make_label("Segure ENTER para pular", 16, Color(0.8, 0.82, 0.95))
	skip_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_label.modulate.a = 0.0
	add_child(skip_label)
	# botão fixo no canto para pular o vídeo
	var skip_btn := Game.make_button("Pular  ▸▸", _go)
	skip_btn.custom_minimum_size = Vector2(190, 56)
	skip_btn.add_theme_font_size_override("font_size", 20)
	skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_btn.offset_left = -230
	skip_btn.offset_top = -86
	skip_btn.offset_right = -30
	skip_btn.offset_bottom = -30
	skip_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip_btn.modulate.a = 0.85
	skip_btn.focus_mode = Control.FOCUS_NONE   # ESPAÇO/ENTER continuam sendo o "segurar para pular"
	add_child(skip_btn)
	skip_label.offset_left = -560
	skip_label.offset_top = -72
	skip_label.offset_right = -250
	skip_label.offset_bottom = -42
	if player.stream == null:
		_go.call_deferred()
		return
	player.play()


func _process(delta: float) -> void:
	if done:
		return
	if _held:
		hold += delta
		skip_label.modulate.a = 1.0
		skip_label.text = "Pulando" + ".".repeat(int(hold * 4.0) % 4)
		if hold >= 1.0:
			_go()
	else:
		hold = 0.0
		skip_label.text = "Segure ENTER para pular"
		skip_label.modulate.a = maxf(0.0, skip_label.modulate.a - delta * 0.5)


var _held := false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not done:
		var k: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if k in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_KP_ENTER]:
			_held = event.pressed
		if event.pressed:
			skip_label.modulate.a = 1.0


func _go() -> void:
	if done:
		return
	done = true
	player.stop()
	# devolve o som do jogo
	Sfx.music.stream_paused = false
	Sfx.set_process(true)
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.6)
	tw.tween_callback(func(): get_tree().change_scene_to_file(Game.PROLOGUE_SCENE))
