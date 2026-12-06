extends CanvasLayer

const Roles = preload("res://roles.gd")
const Salvage = preload("res://salvage.gd")

signal play(mode: String, role: int, address: String)
signal inventory_drop(slot: int)
signal inventory_close
signal stash_requested

const TEAL := Color("bfd8bc")
const GOLD := Color("f4ca87")
const WHITE := Color("edf0e6")
const MUTED := Color("adb8ad")
const DARK := Color("151c19ec")
const RED := Color("ffa590")

var root: Control
var menu: Control
var layout: Control
var rules: Label
var role_buttons: Array[Button] = []
var address: LineEdit
var status: Label
var mission: Label
var role_text: Label
var partner_text: Label
var timer: Label
var health: Label
var ammo: Label
var weapon_name: Label
var weapon_slots: Label
var tracking: Label
var controls_line: Label
var message: Label
var hint: Label
var reticle: Control
var aim_dot: Control
var hit_layer: Control
var hit_left := 0.0
var hit_total := 0.2
var last_hit_level := 0
var shade: ColorRect
var flash_shade: ColorRect
var result: Control
var result_text: Label
var result_report: Label
var result_cargo: Label
var pack_line: Label
var extract_bar: ProgressBar
var extract_label: Label
var inventory: Control
var inventory_title: Label
var inventory_summary: Label
var inventory_rows: Array[Label] = []
var drop_buttons: Array[Button] = []
var warehouse_summary: Label
var inventory_view := ""
var font: Font
var chosen_role := 0


func build(new_font: Font) -> void:
	font = new_font
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout = Control.new()
	root.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker := panel(layout, Vector2(0, 0), Vector2(28, 26), Vector2(365, 111))
	label(marker, "回 声 仓 库   /   收容行动", Vector2(17, 11), Vector2(332, 24), 17, TEAL)
	mission = label(marker, "上楼回收信标箱", Vector2(17, 42), Vector2(334, 31), 23, WHITE)
	partner_text = label(marker, "", Vector2(17, 79), Vector2(334, 24), 15, MUTED)
	var role_card := panel(layout, Vector2(1, 0), Vector2(-344, 26), Vector2(316, 105))
	role_text = label(role_card, "", Vector2(16, 12), Vector2(290, 27), 21, GOLD)
	tracking = label(role_card, "", Vector2(16, 52), Vector2(288, 46), 16, MUTED)
	tracking.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var time_card := panel(layout, Vector2(0.5, 0), Vector2(-58, 26), Vector2(116, 45))
	timer = label(time_card, "05:00", Vector2(0, 0), Vector2(116, 45), 24, WHITE)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stat_card := panel(layout, Vector2(0, 1), Vector2(28, -116), Vector2(320, 88))
	weapon_name = label(stat_card, "勤务手枪", Vector2(14, 6), Vector2(190, 33), 21, TEAL)
	ammo = label(stat_card, "08 / 24", Vector2(208, 6), Vector2(99, 33), 20, WHITE)
	ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health = label(stat_card, "体力  100", Vector2(14, 49), Vector2(91, 25), 15, TEAL)
	weapon_slots = label(stat_card, "1 勤务手枪    2 空槽", Vector2(108, 49), Vector2(198, 25), 14, MUTED)
	weapon_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var controls := panel(layout, Vector2(1, 1), Vector2(-474, -85), Vector2(446, 57))
	controls_line = label(controls, "", Vector2(13, 5), Vector2(419, 45), 14, MUTED)
	var cargo_card := panel(layout, Vector2(0.5, 1), Vector2(-160, -88), Vector2(320, 60))
	pack_line = label(cargo_card, "", Vector2(9, 9), Vector2(302, 42), 15, WHITE)
	pack_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var countdown := panel(layout, Vector2(0.5, 0.5), Vector2(-184, 100), Vector2(368, 68))
	extract_label = label(countdown, "", Vector2(15, 6), Vector2(338, 25), 16, TEAL)
	extract_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	extract_bar = ProgressBar.new()
	countdown.add_child(extract_bar)
	extract_bar.position = Vector2(18, 42)
	extract_bar.size = Vector2(332, 6)
	extract_bar.show_percentage = false
	extract_bar.max_value = Salvage.SECURE_TIME
	extract_bar.step = 0.01
	var fill := StyleBoxFlat.new()
	fill.bg_color = TEAL
	extract_bar.add_theme_stylebox_override("fill", fill)
	countdown.hide()
	message = anchored_label(layout, Vector2(0.5, 0), Vector2(-325, 150), Vector2(650, 49), 21, GOLD)
	hint = anchored_label(layout, Vector2(0.5, 0.5), Vector2(-350, 45), Vector2(700, 42), 19, TEAL)
	reticle = Control.new()
	layout.add_child(reticle)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip(reticle, Vector2(-12, -1), Vector2(7, 2), WHITE)
	strip(reticle, Vector2(5, -1), Vector2(7, 2), WHITE)
	strip(reticle, Vector2(-1, -12), Vector2(2, 7), WHITE)
	strip(reticle, Vector2(-1, 5), Vector2(2, 7), WHITE)
	aim_dot = center_layer(layout)
	strip(aim_dot, Vector2(-2, -2), Vector2(4, 4), Color("f4b873"))
	aim_dot.hide()
	hit_layer = center_layer(layout)
	for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spoke := ColorRect.new()
		spoke.position = direction * 10.0
		spoke.size = Vector2(7, 2)
		spoke.rotation = direction.angle()
		spoke.color = WHITE
		spoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hit_layer.add_child(spoke)
	hit_layer.hide()
	shade = ColorRect.new()
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.8, 0.11, 0.07, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_shade = ColorRect.new()
	root.add_child(flash_shade)
	flash_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_shade.color = Color(0.93, 0.94, 0.9, 0)
	flash_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_menu()
	build_result()
	build_inventory()
	layout.hide()


func build_menu() -> void:
	menu = Control.new()
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := ColorRect.new()
	menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("0e161b64")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := panel(menu, Vector2(0.5, 0.5), Vector2(-334, -290), Vector2(668, 580))
	strip(card, Vector2(28, 30), Vector2(7, 17), TEAL)
	label(card, "回收组  /  双人行动", Vector2(47, 23), Vector2(580, 30), 17, TEAL)
	label(card, "回声仓库", Vector2(28, 56), Vector2(546, 70), 54, WHITE)
	label(card, "沿途搜装备，去装卸区回收信标，再回入口撤离。", Vector2(30, 135), Vector2(610, 32), 20, MUTED)
	label(card, "选择干员", Vector2(30, 184), Vector2(608, 25), 16, TEAL)
	for index in range(Roles.NAMES.size()):
		var column := index % 3
		var row := floori(index / 3.0)
		var caption: String = "%s · %s" % [Roles.NAMES[index], Roles.SPECIALTIES[index]]
		var choice := button(card, caption, Vector2(30 + column * 207, 216 + row * 52), Vector2(194, 44))
		choice.add_theme_font_size_override("font_size", 16)
		choice.pressed.connect(select_role.bind(index))
		role_buttons.append(choice)
	rules = label(card, "", Vector2(31, 324), Vector2(610, 52), 16, MUTED)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var host := button(card, "创建双人行动", Vector2(30, 386), Vector2(296, 50), true)
	var solo := button(card, "单人训练", Vector2(342, 386), Vector2(296, 50))
	address = LineEdit.new()
	card.add_child(address)
	address.position = Vector2(30, 454)
	address.size = Vector2(296, 44)
	address.placeholder_text = "房主 IP，默认 127.0.0.1"
	address.add_theme_font_override("font", font)
	address.add_theme_font_size_override("font_size", 15)
	var join := button(card, "加入双人房", Vector2(342, 454), Vector2(296, 44))
	solo.pressed.connect(func() -> void: play.emit("solo", chosen_role, ""))
	host.pressed.connect(func() -> void: play.emit("host", chosen_role, ""))
	join.pressed.connect(func() -> void: play.emit("join", chosen_role, address.text))
	status = label(card, "局域网双人合作  ·  选择重复角色时自动补位", Vector2(30, 512), Vector2(361, 27), 14, MUTED)
	warehouse_summary = label(card, "", Vector2(30, 541), Vector2(361, 27), 14, TEAL)
	var range_button := button(card, "射击靶场", Vector2(395, 518), Vector2(119, 42))
	range_button.add_theme_font_size_override("font_size", 16)
	range_button.pressed.connect(func() -> void: play.emit("range", chosen_role, ""))
	var stash_button := button(card, "本机仓库", Vector2(526, 518), Vector2(112, 42))
	stash_button.add_theme_font_size_override("font_size", 16)
	stash_button.pressed.connect(func() -> void: stash_requested.emit())
	select_role(0)


func build_result() -> void:
	result = Control.new()
	root.add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := panel(result, Vector2(0.5, 0.5), Vector2(-270, -126), Vector2(540, 252))
	result_text = label(card, "", Vector2(17, 22), Vector2(506, 55), 32, WHITE)
	result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_report = label(card, "", Vector2(17, 84), Vector2(506, 33), 17, MUTED)
	result_report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_cargo = label(card, "", Vector2(17, 117), Vector2(506, 32), 17, TEAL)
	result_cargo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := button(card, "返回整备", Vector2(155, 171), Vector2(230, 48), true)
	back.pressed.connect(func() -> void: play.emit("back", 0, ""))
	result.hide()


func select_role(choice: int) -> void:
	chosen_role = choice
	for index in range(role_buttons.size()):
		role_buttons[index].modulate = Roles.COLORS[index] if index == choice else WHITE
	rules.text = Roles.DETAILS[choice]


func show_game() -> void:
	menu.hide()
	layout.show()
	result.hide()
	hit_left = 0.0
	last_hit_level = 0
	hit_layer.hide()
	aim_dot.hide()


func show_result(caption: String, report: String, cargo: String) -> void:
	result_text.text = caption
	result_report.text = report
	result_cargo.text = cargo
	inventory.hide()
	inventory_view = ""
	result.show()
	reticle.hide()
	aim_dot.hide()
	hit_layer.hide()
	set_extraction(0, "")


func build_inventory() -> void:
	inventory = Control.new()
	root.add_child(inventory)
	inventory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	inventory.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("0b100db6")
	var card := panel(inventory, Vector2(0.5, 0.5), Vector2(-264, -205), Vector2(528, 410))
	inventory_title = label(card, "", Vector2(24, 15), Vector2(480, 31), 24, WHITE)
	inventory_summary = label(card, "", Vector2(24, 54), Vector2(480, 29), 16, MUTED)
	for index in range(Salvage.GOODS.size()):
		var top := 98 + index * 43
		var row := panel(card, Vector2.ZERO, Vector2(24, top), Vector2(480, 37))
		inventory_rows.append(label(row, "", Vector2(12, 1), Vector2(360, 35), 16, WHITE))
		var drop := button(row, "放下", Vector2(397, 3), Vector2(73, 30))
		drop.add_theme_font_size_override("font_size", 14)
		drop.pressed.connect(func() -> void: inventory_drop.emit(index))
		drop_buttons.append(drop)
	var done := button(card, "关闭  /  Tab", Vector2(184, 338), Vector2(160, 44), true)
	done.pressed.connect(func() -> void: inventory_close.emit())
	inventory.hide()


func show_pack(items: PackedInt32Array, mass: int, limit: int, has_beacon: bool) -> void:
	inventory_view = "pack"
	inventory.show()
	inventory_title.text = "行动背包"
	inventory_summary.text = "%d / %d 格   ·   %d / %d kg   ·   价值 %d%s" % [items.size(), Salvage.SLOTS, mass, limit, Salvage.value(items), "   ·   携带信标" if has_beacon else ""]
	for index in range(inventory_rows.size()):
		var item_label := inventory_rows[index]
		item_label.get_parent().visible = index < Salvage.SLOTS
		drop_buttons[index].visible = index < items.size()
		if index < items.size():
			var item: Dictionary = Salvage.GOODS[items[index]]
			item_label.text = "%s   ·   %d kg   ·   %d" % [item.name, item.mass, item.value]
			item_label.add_theme_color_override("font_color", item.color)
		else:
			item_label.text = "空槽"
			item_label.add_theme_color_override("font_color", MUTED)


func show_stash(counts: PackedInt32Array) -> void:
	inventory_view = "stash"
	inventory.show()
	inventory_title.text = "本机仓库"
	update_stash_summary(counts)
	inventory_summary.text = warehouse_summary.text
	for index in range(counts.size()):
		var item: Dictionary = Salvage.GOODS[index]
		var item_label := inventory_rows[index]
		item_label.get_parent().show()
		item_label.text = "%s   ×%d   ·   价值 %d" % [item.name, counts[index], counts[index] * int(item.value)]
		item_label.add_theme_color_override("font_color", item.color if counts[index] > 0 else MUTED)
		drop_buttons[index].hide()


func update_stash_summary(counts: PackedInt32Array) -> void:
	var quantity := 0
	var total := 0
	for index in range(counts.size()):
		quantity += counts[index]
		total += counts[index] * int(Salvage.GOODS[index].value)
	warehouse_summary.text = "本机仓库  ·  %d 件  ·  估值 %d" % [quantity, total]


func set_extraction(progress: float, caption: String) -> void:
	extract_bar.value = progress
	extract_label.text = caption
	extract_label.get_parent().visible = not caption.is_empty()


func center_layer(parent: Control) -> Control:
	var layer := Control.new()
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return layer


func mark_hit(downed: bool) -> void:
	last_hit_level = 2 if downed else 1
	hit_total = 0.26 if downed else 0.17
	hit_left = hit_total
	hit_layer.modulate = GOLD if downed else WHITE
	hit_layer.show()


func combat_hud(delta: float, aimed: float, optics: bool) -> void:
	reticle.modulate.a = 1.0 - smoothstep(0.10, 0.81, aimed)
	aim_dot.visible = optics and aimed > 0.83
	hit_left = maxf(0.0, hit_left - delta)
	hit_layer.visible = hit_left > 0.0
	if hit_left > 0.0:
		var fraction := hit_left / hit_total
		hit_layer.modulate.a = clampf(fraction * 1.7, 0.0, 1.0)
		hit_layer.scale = Vector2.ONE * lerpf(0.84, 1.11, fraction)


func panel(parent: Control, anchor: Vector2, offset: Vector2, dimensions: Vector2) -> Panel:
	var surface := Panel.new()
	parent.add_child(surface)
	surface.anchor_left = anchor.x
	surface.anchor_right = anchor.x
	surface.anchor_top = anchor.y
	surface.anchor_bottom = anchor.y
	surface.offset_left = offset.x
	surface.offset_top = offset.y
	surface.offset_right = offset.x + dimensions.x
	surface.offset_bottom = offset.y + dimensions.y
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = DARK
	style.border_color = Color("556257")
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	surface.add_theme_stylebox_override("panel", style)
	return surface


func label(parent: Control, value: String, at: Vector2, dimensions: Vector2, pixels: int, tint: Color) -> Label:
	var item := Label.new()
	parent.add_child(item)
	item.position = at
	item.size = dimensions
	item.text = value
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", pixels)
	item.add_theme_color_override("font_color", tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func anchored_label(parent: Control, anchor: Vector2, offset: Vector2, dimensions: Vector2, pixels: int, tint: Color) -> Label:
	var item := label(parent, "", offset, dimensions, pixels, tint)
	item.anchor_left = anchor.x
	item.anchor_right = anchor.x
	item.anchor_top = anchor.y
	item.anchor_bottom = anchor.y
	item.offset_left = offset.x
	item.offset_top = offset.y
	item.offset_right = offset.x + dimensions.x
	item.offset_bottom = offset.y + dimensions.y
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_constant_override("outline_size", 7)
	return item


func button(parent: Control, caption: String, at: Vector2, dimensions: Vector2, primary := false) -> Button:
	var item := Button.new()
	parent.add_child(item)
	item.position = at
	item.size = dimensions
	item.text = caption
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(2)
		style.set_border_width_all(1)
		style.border_color = Color("8da683") if primary or state != "normal" else Color("46554a")
		style.bg_color = Color("3a513e") if primary else Color("263127")
		if state != "normal":
			style.bg_color = style.bg_color.lightened(0.18)
		item.add_theme_stylebox_override(state, style)
	return item


func strip(parent: Control, at: Vector2, dimensions: Vector2, tint: Color) -> void:
	var item := ColorRect.new()
	parent.add_child(item)
	item.position = at
	item.size = dimensions
	item.color = tint
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
