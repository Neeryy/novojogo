extends Node2D
## Galho caído no chão: chegue perto e aperte E para pegar e usar como arma.

var spr: Sprite2D
var hint: Label
var t := 0.0
var taken := false


func _ready() -> void:
	add_to_group("pickups")
	spr = Sprite2D.new()
	spr.texture = load("res://assets/items/branch.png")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(2, 2)
	spr.position = Vector2(0, -12)
	spr.rotation_degrees = randf_range(-6, 6)
	add_child(spr)
	hint = Label.new()
	hint.text = "E  pegar galho"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 5)
	hint.position = Vector2(-48, -64)
	hint.visible = false
	add_child(hint)


func _process(delta: float) -> void:
	if taken:
		return
	t += delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = p != null and absf(p.global_position.x - global_position.x) < 70.0 \
		and absf(p.global_position.y + 100.0 - global_position.y) < 90.0 and not p.get("has_branch")
	hint.visible = near
	spr.modulate = Color(1.25, 1.2, 1.0) if near and int(t * 3.0) % 2 == 0 else Color(1, 1, 1)
	if near:
		p.set("near_pickup", self)


func take() -> void:
	taken = true
	Sfx.play("pickup", 0.0, 0.05)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
