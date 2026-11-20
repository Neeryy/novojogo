extends CanvasLayer
## Autoload "SkillTree": tela de habilidades (tecla H ou pelo menu de pausa).
## 3 caminhos: Força, Arcano e Vigor. Cada nível ganho dá 1 ponto.

const PATHS := [
	["forca", "FORÇA", "Golpes e galho batem mais forte.\n+1 de dano corpo a corpo por ponto.", Color(1.0, 0.55, 0.4)],
	["arcano", "ARCANO", "Magia mais forte e mais barata.\n-8% de custo de mana por ponto,\n+1 de dano a cada 2 pontos.", Color(0.6, 0.7, 1.0)],
	["vigor", "VIGOR", "Corpo mais resistente.\n+1 de vida e +15 de mana por ponto.", Color(0.55, 1.0, 0.65)],
]

var root: Control
var pts_label: Label
var rows := {}


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := Game.make_panel(Vector2(760, 470))
	center.add_child(panel)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 50)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(Game.make_label("HABILIDADES", 34, Color(0.85, 0.9, 1.0)))
	pts_label = Game.make_label("", 18, Color(1.0, 0.85, 0.4))
	v.add_child(pts_label)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for p in PATHS:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(200, 0)
		col.add_theme_constant_override("separation", 8)
		h.add_child(col)
		col.add_child(Game.make_label(p[1], 24, p[3]))
		var pips := Label.new()
		pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pips.add_theme_font_size_override("font_size", 26)
		pips.add_theme_color_override("font_color", p[3])
		col.add_child(pips)
		var desc := Label.new()
		desc.text = p[2]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(200, 92)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", Color(0.75, 0.78, 0.9))
		col.add_child(desc)
		var key: String = p[0]
		var b := Game.make_button("+1", func(): _spend(key))
		b.custom_minimum_size = Vector2(200, 56)
		col.add_child(b)
		rows[key] = {"pips": pips, "btn": b}
	var close := Game.make_button("Fechar (H)", hide_tree)
	close.custom_minimum_size = Vector2(260, 56)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)
	Game.stats_changed.connect(_refresh)


func toggle() -> void:
	if visible:
		hide_tree()
	else:
		show_tree()


func show_tree() -> void:
	if get_tree().get_first_node_in_group("player") == null:
		return
	visible = true
	get_tree().paused = true
	_refresh()


func hide_tree() -> void:
	visible = false
	get_tree().paused = false


func _spend(key: String) -> void:
	if Game.spend_point(key):
		Sfx.play("levelup", -10.0, 0.0)
		var p := get_tree().get_first_node_in_group("player")
		if p and p.has_method("_apply_stats"):
			p._apply_stats()
			p._update_hud()
	_refresh()


func _refresh() -> void:
	if pts_label == null:
		return
	pts_label.text = "Nível %d   ·   Pontos para gastar: %d" % [Game.level, Game.skill_points]
	for k in rows:
		var n := int(Game.skills[k])
		rows[k].pips.text = "◆".repeat(n) + "◇".repeat(Game.SKILL_MAX - n)
		rows[k].btn.disabled = Game.skill_points <= 0 or n >= Game.SKILL_MAX


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_H, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		hide_tree()
