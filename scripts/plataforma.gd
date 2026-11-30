extends AnimatableBody2D
## Plataforma da floresta. Dá pra subir nela por baixo e descer com  ↓ + ESPAÇO.
## Escolha o tipo no Inspetor:
##   normal  = plataforma comum
##   pequena = metade do tamanho (pulo mais preciso)
##   movel   = anda de um lado pro outro (use "mover" pra dizer até onde e "tempo")
##   quebra  = racha quando você pisa e cai depois de um instante; volta sozinha

@export_enum("normal", "pequena", "movel", "quebra") var tipo: String = "normal"
@export var mover := Vector2(300, 0)   # (movel) quanto anda a partir de onde está. Ex.: (0, -300) = sobe
@export var tempo := 2.5               # (movel) segundos para ir de uma ponta até a outra
@export var tamanho := 1.0             # 1 = normal; 0.55 = pequena (ajustado sozinho no tipo "pequena")

const FULL_W := 320.0
var _start := Vector2.ZERO
var _broken := false
@onready var visual: Sprite2D = $Visual
@onready var shape: CollisionShape2D = $Shape
@onready var magic_shape: CollisionShape2D = $MagicBlock/Shape


func _ready() -> void:
	add_to_group("plataformas")
	collision_layer = 8     # camada 4: o jogador consegue descer através dela
	collision_mask = 0
	_start = position
	var k := tamanho
	if tipo == "pequena" and is_equal_approx(k, 1.0):
		k = 0.55
	elif tipo == "movel" and is_equal_approx(k, 1.0):
		k = 0.7
	if not is_equal_approx(k, 1.0):
		_resize(k)
	match tipo:
		"movel":
			_start_moving()
		"quebra":
			visual.modulate = Color(1.0, 0.75, 0.58)   # madeira podre/rachada
			_make_sensor(k)


func _resize(k: float) -> void:
	visual.scale = Vector2(k, k)
	visual.position = Vector2(-165.5 * k, -19.0 * k)
	var s := (shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
	s.size.x = FULL_W * k
	shape.shape = s
	var m := (magic_shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
	m.size = Vector2(FULL_W * k, 50.0 * k)
	magic_shape.shape = m
	magic_shape.position.y = 15.0 * k


func _start_moving() -> void:
	var tw := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_interval(0.5)
	tw.tween_property(self, "position", _start + mover, tempo).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(self, "position", _start, tempo).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------- plataforma que quebra ----------------
func _make_sensor(k: float) -> void:
	var a := Area2D.new()
	a.collision_layer = 0
	a.collision_mask = 2          # só o jogador
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(FULL_W * k - 20.0, 14.0)
	cs.shape = r
	cs.position = Vector2(0, -16)
	a.add_child(cs)
	add_child(a)
	a.body_entered.connect(func(b):
		if b.is_in_group("player") and not _broken and b.velocity.y >= -10.0:
			_crack())


func _crack() -> void:
	_broken = true
	Sfx.play("step_wood", 4.0, 0.2)
	var tw := create_tween()
	# treme um pouco avisando
	for i in 6:
		tw.tween_property(visual, "position:x", visual.position.x + 3.0, 0.05)
		tw.tween_property(visual, "position:x", visual.position.x - 3.0, 0.05)
	tw.tween_callback(func():
		Sfx.play("branch_hit", -2.0, 0.15)
		shape.set_deferred("disabled", true)
		magic_shape.set_deferred("disabled", true))
	tw.tween_property(visual, "modulate:a", 0.0, 0.25)
	tw.tween_interval(3.0)
	# volta
	tw.tween_callback(func():
		shape.set_deferred("disabled", false)
		magic_shape.set_deferred("disabled", false))
	tw.tween_property(visual, "modulate:a", 1.0, 0.4)
	tw.tween_callback(func(): _broken = false)
