extends Node
## Clima da fase: névoa em camadas (fundo e perto do chão) e relâmpagos com trovão.

@export var lightning_min: float = 7.0    # segundos mínimos entre relâmpagos
@export var lightning_max: float = 16.0

var _flash: ColorRect
var _t := 0.0


func _ready() -> void:
	# árvores da frente com a copa recortada: por cima aparece o céu distante com a lua
	var mid := get_parent().get_node_or_null("TreesMidParallax/Img") as Sprite2D
	if mid:
		mid.texture = load("res://assets/forest_dark/trees_mid3.png")
		mid.position = Vector2(-308, -122)
	# névoa de trás: entre as árvores do fundo e as da frente, andando devagar
	_fog("res://assets/forest_dark/fog_back.png", -13, 0.7, Vector2(-8, 0), 150.0, 3.0, 0.7)
	# névoa da frente: rente ao chão, na frente dos personagens, bem suave
	_fog("res://assets/forest_dark/fog_front.png", 4, 1.15, Vector2(14, 0), 230.0, 2.0, 0.55)
	# clarão do relâmpago (tela toda, por cima do cenário e embaixo do HUD)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(0.8, 0.85, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)
	_t = randf_range(3.0, 6.0)


func _fog(tex: String, z: int, scroll: float, speed: Vector2, y: float, sc: float, alpha: float) -> void:
	var p := Parallax2D.new()
	p.z_index = z
	p.scroll_scale = Vector2(scroll, 1.0)
	var t: Texture2D = load(tex)
	p.repeat_size = Vector2(t.get_width() * sc, 0)
	p.repeat_times = 6
	p.autoscroll = speed
	var s := Sprite2D.new()
	s.texture = t
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(sc, sc)
	s.position = Vector2(-t.get_width() * sc * 0.5, y)
	s.modulate.a = alpha
	p.add_child(s)
	get_parent().add_child.call_deferred(p)


func _process(delta: float) -> void:
	if not bool(Game.settings.get("rain", true)):
		return
	_t -= delta
	if _t <= 0.0:
		_t = randf_range(lightning_min, lightning_max)
		_strike()


func _strike() -> void:
	# dois clarões rápidos e depois o trovão
	var tw := create_tween()
	var k := Game.flash_k()   # configurações > Tela > clarão dos relâmpagos
	tw.tween_property(_flash, "color:a", 0.45 * k, 0.04)
	tw.tween_property(_flash, "color:a", 0.05 * k, 0.08)
	tw.tween_property(_flash, "color:a", 0.3 * k, 0.05)
	tw.tween_property(_flash, "color:a", 0.0, 0.6)
	get_tree().create_timer(randf_range(0.3, 0.9)).timeout.connect(func(): Sfx.play("thunder", 0.0, 0.1))
