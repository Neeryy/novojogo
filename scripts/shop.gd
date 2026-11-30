extends CanvasLayer
## Loja do vendedor. O mercador chama Shop.open_shop(get_tree()).
## Abas: ARMAS, ARMADURAS e MANTOS. Comprar gasta moedas; equipar troca na hora.
## Para colocar um item novo: só adicionar uma linha em ITEMS
## (e o ícone em res://assets/ui/shop/<id>.png).

const ICON_DIR := "res://assets/ui/shop/"

# id: tipo, nome, preço, descrição, bônus
#   weapon: o id tem que existir em Weapons.LIST (fica "em breve" até os quadros existirem)
#   armor:  "hp" = vida extra, "block" = chance de bloquear um golpe (0..1)
#   cloak:  "mana" = mana extra, "dodge" = chance de desviar de um golpe (0..1)
const ITEMS := {
	"espada": {"type": "weapon", "name": "Espada Curta", "price": 25,
		"desc": "Lâmina leve e rápida. Golpes curtos, mas certeiros."},
	"machado": {"type": "weapon", "name": "Machado de Guerra", "price": 40,
		"desc": "Pesado e lento, mas parte escudos e ossos."},
	"lanca": {"type": "weapon", "name": "Lança", "price": 50,
		"desc": "Alcança os inimigos de longe antes que eles cheguem perto."},
	"arcabuz": {"type": "weapon", "name": "Arcabuz", "price": 90,
		"desc": "Arma de fogo antiga. Um tiro devastador, mas demora para carregar."},
	"gibao": {"type": "armor", "name": "Gibão de Couro", "price": 15, "hp": 1,
		"desc": "Couro curtido e costurado à mão. Melhor que nada."},
	"cota": {"type": "armor", "name": "Cota de Malha", "price": 45, "hp": 2,
		"desc": "Anéis de ferro trançados. Aguenta garras e dentes."},
	"placas": {"type": "armor", "name": "Armadura de Placas", "price": 90, "hp": 3, "block": 0.12,
		"desc": "Aço de cavaleiro caído. Às vezes o golpe nem passa."},
	"manto_andarilho": {"type": "cloak", "name": "Manto do Andarilho", "price": 20, "mana": 15,
		"desc": "Manto de lã com capuz. Protege da chuva e guarda o calor."},
	"manto_noite": {"type": "cloak", "name": "Manto da Noite", "price": 60, "mana": 25, "dodge": 0.1,
		"desc": "Tecido escuro como a lua nova. Some nas sombras e engana os olhos."},
}
const TABS := [["weapon", "ARMAS"], ["armor", "ARMADURAS"], ["cloak", "MANTOS"]]

static var _open: CanvasLayer

var tab := "weapon"
var list: VBoxContainer
var coins_label: Label
var msg_label: Label
var tab_btns := {}


static func open_shop(tree: SceneTree) -> void:
	if _open and is_instance_valid(_open):
		return
	var s: CanvasLayer = load("res://scripts/shop.gd").new()
	_open = s
	tree.root.add_child(s)


static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := Game.make_panel(Vector2(900, 620))
	center.add_child(panel)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 70)
	m.add_theme_constant_override("margin_top", 56)
	m.add_theme_constant_override("margin_bottom", 56)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Game.make_label("LOJA DO ANDARILHO", 28, Color(1.0, 0.85, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	coins_label = Game.make_label("", 22, Color(1.0, 0.82, 0.3))
	top.add_child(coins_label)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for t in TABS:
		var key: String = t[0]
		var b := Game.make_button(t[1], func(): _set_tab(key))
		b.custom_minimum_size = Vector2(230, 50)
		b.add_theme_font_size_override("font_size", 18)
		tabs.add_child(b)
		tab_btns[key] = b
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	msg_label = Game.make_label("", 16, Color(0.8, 0.9, 1.0))
	v.add_child(msg_label)
	var close := Game.make_button("Sair (ESC)", close_shop)
	close.custom_minimum_size = Vector2(220, 46)
	close.add_theme_font_size_override("font_size", 18)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)
	_set_tab("weapon")
	Sfx.play("coin", -4.0, 0.0)


func _set_tab(t: String) -> void:
	tab = t
	for k in tab_btns:
		tab_btns[k].modulate = Color(1, 1, 1) if k == t else Color(0.6, 0.62, 0.72)
	_refresh()


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _available(id: String) -> bool:
	var it := item(id)
	if it.type == "weapon":
		return Weapons.has(id) and Weapons.count(id, "idle") > 0
	return true


func _owned(id: String) -> bool:
	var it := item(id)
	if it.type == "weapon":
		var p := _player()
		return p != null and (p.get("owned_weapons") as Array).has(id)
	return Game.items_owned.has(id)


func _equipped(id: String) -> bool:
	var it := item(id)
	if it.type == "weapon":
		var p := _player()
		return p != null and str(p.get("weapon_id")) == id
	return str(Game.equipped.get(it.type, "")) == id


func _stats_text(it: Dictionary) -> String:
	var parts: Array = []
	if it.has("hp"):
		parts.append("+%d de vida" % int(it.hp))
	if it.has("block"):
		parts.append("%d%% de bloquear" % int(float(it.block) * 100))
	if it.has("mana"):
		parts.append("+%d de mana" % int(it.mana))
	if it.has("dodge"):
		parts.append("%d%% de desviar" % int(float(it.dodge) * 100))
	if it.type == "weapon" and Weapons.has(it.get("_id", "")):
		var w := Weapons.data(it._id)
		parts.append("dano %d" % int(w.get("damage", 1)))
	return "   ·   ".join(parts)


func _refresh() -> void:
	coins_label.text = "◆ %d moedas" % Game.coins
	for c in list.get_children():
		c.queue_free()
	for id in ITEMS:
		var it: Dictionary = ITEMS[id].duplicate()
		it["_id"] = id
		if it.type != tab:
			continue
		list.add_child(_row(id, it))


func _row(id: String, it: Dictionary) -> Control:
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.1, 0.75)
	sb.border_color = Color(0.4, 0.42, 0.6, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	bg.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bg.add_child(h)
	# ícone
	var icon_box := PanelContainer.new()
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.02, 0.02, 0.05)
	isb.set_corner_radius_all(4)
	icon_box.add_theme_stylebox_override("panel", isb)
	icon_box.custom_minimum_size = Vector2(72, 72)
	h.add_child(icon_box)
	var p := ICON_DIR + id + ".png"
	if ResourceLoader.exists(p):
		var tr := TextureRect.new()
		tr.texture = load(p)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(64, 64)
		icon_box.add_child(tr)
	else:
		var q := Game.make_label(str(it.name).substr(0, 1), 30, Color(0.5, 0.52, 0.65))
		icon_box.add_child(q)
	# textos
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	h.add_child(tv)
	var nm := Game.make_label(it.name, 20, Color(1.0, 0.92, 0.7))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(nm)
	var ds := Game.make_label(it.desc, 14, Color(0.82, 0.85, 0.95))
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(380, 0)
	tv.add_child(ds)
	var st := _stats_text(it)
	if st != "":
		var sl := Game.make_label(st, 14, Color(0.55, 1.0, 0.6))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(sl)
	# botão
	var txt := ""
	var cb: Callable
	var enabled := true
	if not _available(id):
		txt = "Em breve"
		enabled = false
	elif _equipped(id):
		txt = "Equipado"
		cb = func(): _unequip(id)
	elif _owned(id):
		txt = "Equipar"
		cb = func(): _equip(id)
	else:
		txt = "◆ %d" % int(it.price)
		cb = func(): _buy(id)
		enabled = Game.coins >= int(it.price)
	var b := Game.make_button(txt, cb if cb.is_valid() else func(): pass)
	b.custom_minimum_size = Vector2(170, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.disabled = not enabled
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	return bg


func _buy(id: String) -> void:
	var it := item(id)
	if Game.coins < int(it.price):
		_msg("Moedas insuficientes.")
		return
	Game.coins -= int(it.price)
	if it.type == "weapon":
		var pl := _player()
		if pl:
			var ow: Array = pl.get("owned_weapons")
			if not ow.has(id):
				ow.append(id)
	elif not Game.items_owned.has(id):
		Game.items_owned.append(id)
	Sfx.play("coin", 0.0, 0.1)
	Sfx.play("levelup", -10.0, 0.0)
	_msg("Comprou: %s!" % it.name)
	_equip(id)


func _equip(id: String) -> void:
	var it := item(id)
	if it.type == "weapon":
		var pl := _player()
		if pl:
			pl.call("equip_weapon", id)
	else:
		Game.equipped[it.type] = id
		_apply_player()
	Sfx.play("pickup", -4.0, 0.05)
	Game.stats_changed.emit()
	_refresh()


func _unequip(id: String) -> void:
	var it := item(id)
	if it.type == "weapon":
		var pl := _player()
		if pl:
			pl.call("equip_weapon", "")
	else:
		Game.equipped[it.type] = ""
		_apply_player()
	Game.stats_changed.emit()
	_refresh()


func _apply_player() -> void:
	var pl := _player()
	if pl and pl.has_method("_apply_stats"):
		pl.call("_apply_stats")
		if pl.has_method("refresh_gear"):
			pl.call("refresh_gear")
		pl.set("hp", mini(int(pl.get("hp")), int(pl.get("max_hp"))))
		pl.call("_update_hud")


func _msg(t: String) -> void:
	msg_label.text = t
	msg_label.modulate.a = 1.0
	var tw := msg_label.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(msg_label, "modulate:a", 0.0, 0.5)


func close_shop() -> void:
	get_tree().paused = false
	_open = null
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close_shop()
