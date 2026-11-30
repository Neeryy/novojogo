extends Area2D
## Passagem para outra tela. Encostou = a tela escurece e você aparece
## no ponto de chegada (Chegada) com o nome "chegada" da outra cena.
## A origem fica no chão; "tamanho" é largura x altura da passagem.

@export_file("*.tscn") var cena := ""
@export var chegada := ""             # nome do nó Chegada na outra cena
@export var tamanho := Vector2(80, 260)
@export var texto := ""               # aparece quando chega perto (ex.: "→ Raízes Antigas")

var _going := false
var _label: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	add_to_group("portas")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = tamanho
	cs.shape = r
	cs.position = Vector2(0, -tamanho.y * 0.5)
	add_child(cs)
	body_entered.connect(_on_body)
	# névoa escura na passagem
	var fog := Sprite2D.new()
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 16:
			var a := clampf(1.0 - absf(x - 7.5) / 8.0, 0.0, 1.0) * clampf(y / 6.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.02, 0.02, 0.05, floor(a * 4.0) / 5.0))
	fog.texture = ImageTexture.create_from_image(img)
	fog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fog.scale = Vector2(tamanho.x / 16.0 * 1.6, tamanho.y / 32.0)
	fog.position = Vector2(0, -tamanho.y * 0.5)
	fog.z_index = 5
	add_child(fog)
	if texto != "":
		_label = Label.new()
		_label.text = texto
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
		_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		_label.add_theme_constant_override("outline_size", 5)
		_label.position = Vector2(-70, -tamanho.y - 30)
		_label.z_index = 6
		add_child(_label)


func _on_body(b: Node) -> void:
	if _going or not b.is_in_group("player") or cena == "" or b.get("dead"):
		return
	_going = true
	Game.next_spawn = chegada
	Game.cutscene = true
	var layer := CanvasLayer.new()
	layer.layer = 40
	get_tree().root.add_child(layer)
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	var tw := layer.create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.45)
	tw.tween_callback(func():
		Game.cutscene = false
		Game.pending_load = {}
		get_tree().change_scene_to_file(cena))
	tw.tween_interval(0.1)
	tw.tween_property(cover, "color:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)
