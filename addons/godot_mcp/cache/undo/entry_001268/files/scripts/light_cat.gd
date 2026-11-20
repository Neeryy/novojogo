extends Node2D
## Gatinho de luz que a dama cria quando fica parada: pula, rola e brinca na frente dela.
## Some (vira faísca) assim que ela volta a se mexer.

var owner_player: Node2D
var spr: AnimatedSprite2D
var t := 0.0
var leaving := false
var hop_x := 0.0

# 0 = vazio, 1 = contorno, 2 = corpo, 3 = brilho, 4 = olho
const CAT_A := [
	"..1.....1..",
	".121...121.",
	".1222222221",
	"1223242232.",
	"122222222..",
	".1222222...",
	"..12222221.",
	"..1222222.1",
	"..12..12..1",
	"..1...1....",
]
const CAT_B := [
	"...........",
	"..1.....1..",
	".121...121.",
	".1222222221",
	"1223242232.",
	"122222222.1",
	".12222222.1",
	".122222221.",
	".12.12.12..",
	"...........",
]


static func _tex(rows: Array) -> Texture2D:
	var img := Image.create(11, 10, false, Image.FORMAT_RGBA8)
	var pal := {"1": Color(1.0, 0.8, 0.35, 0.9), "2": Color(1.0, 0.97, 0.82, 0.95),
		"3": Color(1, 1, 1, 1), "4": Color(0.35, 0.25, 0.1, 1)}
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	z_index = 3
	spr = AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", 5.0)
	sf.add_frame(&"default", _tex(CAT_A))
	sf.add_frame(&"default", _tex(CAT_B))
	spr.sprite_frames = sf
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(3, 3)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = m
	add_child(spr)
	spr.play()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	_sparkle(14)


func _process(delta: float) -> void:
	t += delta
	if leaving:
		return
	if owner_player == null or not is_instance_valid(owner_player) \
			or owner_player.get("sprite").animation != &"l_cat":
		_leave()
		return
	# pula de um lado pro outro na frente dela
	hop_x = sin(t * 0.9) * 46.0
	spr.flip_h = cos(t * 0.9) < 0.0
	var hop := absf(sin(t * 3.2)) * 18.0
	position = owner_player.position + Vector2(hop_x, 62.0 - hop)
	spr.rotation = 0.0 if fmod(t, 7.0) < 6.2 else (fmod(t, 7.0) - 6.2) * TAU / 0.8   # cambalhota de vez em quando
	if randf() < delta * 3.0:
		_sparkle(2)


func _leave() -> void:
	leaving = true
	_sparkle(16)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)


func _sparkle(n: int) -> void:
	var p := CPUParticles2D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(img)
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = n
	p.lifetime = 0.7
	p.spread = 180.0
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 60.0
	p.gravity = Vector2(0, -30)
	p.color = Color(1.0, 0.9, 0.55)
	p.local_coords = false
	add_child(p)
	p.emitting = true
