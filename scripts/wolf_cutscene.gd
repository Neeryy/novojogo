extends CanvasLayer
## Cena da primeira transformação em lobisomem (vídeo em tela cheia).
## Pausa o jogo enquanto toca. ENTER / ESPAÇO / ESC pulam (depois de meio segundo).

signal finished

const VIDEO := "res://assets/werewolf/transformacao_lobisomem.ogv"
var _player: VideoStreamPlayer
var _cover: ColorRect
var _t := 0.0
var _done := false


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	# silencia música, chuva e efeitos do jogo enquanto o vídeo toca
	Sfx.music.stream_paused = true
	Sfx.rain.stop()
	Sfx.set_process(false)
	for c in Sfx.get_children():
		if c is AudioStreamPlayer and c != Sfx.music:
			c.stop()
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_player = VideoStreamPlayer.new()
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.expand = true
	_player.bus = "Master"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(VIDEO):
		_player.stream = load(VIDEO)
	add_child(_player)
	_player.finished.connect(_end)
	_cover = ColorRect.new()
	_cover.color = Color(0, 0, 0, 1)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	if _player.stream == null:
		_end.call_deferred()
		return
	_player.play()
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_cover, "color:a", 0.0, 0.25)


func _process(delta: float) -> void:
	_t += delta


func _input(event: InputEvent) -> void:
	if _done or _t < 0.5:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			_end()


func _end() -> void:
	if _done:
		return
	_done = true
	_player.stop()
	Sfx.music.stream_paused = false
	Sfx.set_process(true)
	get_tree().paused = false
	finished.emit()
	# o vídeo acaba no preto: some o preto e o lobisomem já aparece no jogo
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_cover, "color:a", 1.0, 0.05)
	tw.tween_property(self, "offset", Vector2.ZERO, 0.0)
	tw.tween_callback(func(): _player.visible = false)
	tw.tween_property(_cover, "color:a", 0.0, 0.45)
	tw.tween_callback(queue_free)
