extends Node3D

const Weapons = preload("res://weapons.gd")
const Industrial = preload("res://industrial.gdshader")
const Realism = preload("res://realism.gd")

const START := Vector3(-5.8, 0.05, 8.3)
const LOOT := Vector3(23.2, 3.28, -10.1)
const LOOT_SITES := [LOOT, Vector3(12.45, 3.28, -5.7)]
const EXIT := Vector3(-6.4, 0.06, 8.2)
const GATE := Vector3(10.2, 0, 6.35)
const METAL := Color("4d5550")
const WALL := Color("74796e")
const TRIM := Color("29342f")
const AMBER := Color("edbc55")
const TEAL := Color("9ed49d")

var loot_display: Node3D
var exit_light: OmniLight3D
var materials: Dictionary = {}
var industrial_materials: Dictionary = {}
var environment: Environment
var gate_panel: MeshInstance3D
var gate_status: Label3D
var gate_open := false
var armory: Array[Dictionary] = []


func build() -> void:
	var staging := WorldEnvironment.new()
	environment = Realism.environment()
	staging.environment = environment
	add_child(staging)
	box(self, Vector3(0, -0.16, 0), Vector3(20, 0.32, 24), Color("555951"), true)
	box(self, Vector3(-10.2, 3, 0), Vector3(0.4, 6, 24.5), WALL, true)
	wall_section(-12.25, -9.45, 1.55, 3.1)
	wall_section(-6.55, 5.0, 1.55, 3.1)
	wall_section(7.7, 12.25, 1.55, 3.1)
	wall_section(-12.25, -9.45, 4.65, 3.1)
	wall_section(-6.55, 12.25, 4.65, 3.1)
	box(self, Vector3(0, 3, -12.2), Vector3(20, 6, 0.4), WALL, true)
	box(self, Vector3(0, 3, 12.2), Vector3(20, 6, 0.4), WALL, true)
	box(self, Vector3(0, 6.24, 0), Vector3(20, 0.3, 24), TRIM, true)
	box(self, Vector3(0, 3.0, -7.125), Vector3(20, 0.20, 9.75), METAL, true)
	box(self, Vector3(-6.4, 1.5, -3.5), Vector3(7.2, 3, 0.28), WALL, true)
	box(self, Vector3(3.25, 1.5, -3.5), Vector3(6, 3, 0.28), WALL, true)
	box(self, Vector3(-1.6, 2.6, -3.5), Vector3(2.4, 0.8, 0.28), TRIM, true)
	box(self, Vector3(-1.8, 4.58, -10.65), Vector3(0.28, 2.96, 2.7), WALL, true)
	box(self, Vector3(-1.8, 4.58, -4.7), Vector3(0.28, 2.96, 4.8), WALL, true)
	box(self, Vector3(-1.8, 5.67, -7.9), Vector3(0.28, 0.78, 1.6), TRIM, true)
	box(self, Vector3(-2.25, 3.56, -2.35), Vector3(15.5, 0.92, 0.17), TRIM, true)
	box(self, Vector3(9.46, 3.56, -2.35), Vector3(1.08, 0.92, 0.17), TRIM, true)
	build_stairs(7.12)
	build_annex()
	for pillar_x in [-9.72, 9.72]:
		for pillar_z in [-9.0, -4.2, 1.8, 7.3]:
			box(self, Vector3(pillar_x, 3, pillar_z), Vector3(0.55, 6, 0.42), TRIM, true)
	for crate_data in [Vector3(-3, 0, 4.1), Vector3(2.7, 0, 4.2), Vector3(-7.5, 0, 0.8), Vector3(1.2, 0, -6.1), Vector3(4.5, 3.1, -5.0), Vector3(-5, 3.1, -5.8), Vector3(6, 3.1, -10.0)]:
		crate(crate_data)
	for z in [-9.4, -5.1, 0.6, 6.3, 10.6]:
		for x in [-5.6, 5.5]:
			var ceiling := 5.88 if z > -2.25 else 2.83
			fixture(Vector3(x, ceiling, z), Color("acd6df") if z < 4.0 else Color("e2c6a3"), 8.2)
			if z < -2.25:
				fixture(Vector3(x, 5.87, z), Color("abcbdc") if x > 0 else Color("8bd1d2"), 7.7)
	for index in range(12):
		box(self, Vector3(5.23, 0.009, 9.2 - index * 0.67), Vector3(0.09, 0.018, 0.37), AMBER)
		box(self, Vector3(8.86, 0.009, 9.2 - index * 0.67), Vector3(0.09, 0.018, 0.37), AMBER)
	sign_panel("01 / 入场与撤离", Vector3(-6.4, 2.62, 11.95), PI, TEAL)
	sign_panel("楼梯 / 02", Vector3(9.94, 2.32, 0.15), -PI / 2.0, AMBER)
	sign_panel("二楼 / 沿连廊前往装卸区", Vector3(-5.7, 5.42, -11.94), 0, TEAL)
	build_exit()
	build_armory()
	build_dressing()
	loot_display = Node3D.new()
	loot_display.position = LOOT
	add_child(loot_display)
	box(loot_display, Vector3(0, 0.35, 0), Vector3(0.91, 0.55, 0.59), Color("1d3539"), false, 0.1)
	box(loot_display, Vector3(0, 0.63, 0), Vector3(0.93, 0.09, 0.62), TEAL, false, 0.85)
	for x in [-0.34, 0.34]:
		box(loot_display, Vector3(x, 0.35, 0.31), Vector3(0.055, 0.41, 0.02), TEAL, false, 0.7)
	var tag := sign_panel("信标箱  /  F", LOOT + Vector3.UP * 1.18, 0, TEAL)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	remove_child(tag)
	loot_display.add_child(tag)
	tag.position = Vector3.UP * 1.18


func build_stairs(center_x: float) -> void:
	for index in range(10):
		var height := (index + 1) * 0.31
		var z := 2.5 - index * 0.5
		box(self, Vector3(center_x, height - 0.15, z), Vector3(3.24, 0.30, 0.50), METAL)
		box(self, Vector3(center_x, height + 0.006, z + 0.225), Vector3(3.23, 0.018, 0.042), AMBER)
		if index % 2 == 0:
			for x in [center_x - 1.74, center_x + 1.74]:
				box(self, Vector3(x, height + 0.32, z), Vector3(0.08, 0.65, 0.08), TRIM)
	var ramp := StaticBody3D.new()
	add_child(ramp)
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x in [center_x - 1.65, center_x + 1.65]:
		points.append(Vector3(x, 0, 2.75))
		points.append(Vector3(x, -0.17, 2.75))
		points.append(Vector3(x, 3.1, -2.25))
		points.append(Vector3(x, -0.17, -2.25))
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	ramp.add_child(collision)


func wall_section(from_z: float, to_z: float, y: float, height: float) -> void:
	box(self, Vector3(10.2, y, (from_z + to_z) * 0.5), Vector3(0.4, height, to_z - from_z), WALL, true)


func build_annex() -> void:
	var annex_tint := Color("585b50")
	box(self, Vector3(18, -0.16, 0), Vector3(16, 0.32, 24), annex_tint, true)
	box(self, Vector3(26.2, 3, 0), Vector3(0.4, 6, 24.5), WALL, true)
	box(self, Vector3(18, 3, -12.2), Vector3(16, 6, 0.4), WALL, true)
	box(self, Vector3(18, 3, 12.2), Vector3(16, 6, 0.4), WALL, true)
	box(self, Vector3(18, 6.24, 0), Vector3(16, 0.3, 24), TRIM, true)
	box(self, Vector3(18, 3.0, -7.125), Vector3(16, 0.20, 9.75), METAL, true)
	box(self, Vector3(14.7, 3.56, -2.35), Vector3(9.4, 0.92, 0.17), TRIM, true)
	box(self, Vector3(24.65, 3.56, -2.35), Vector3(2.7, 0.92, 0.17), TRIM, true)
	build_stairs(21.3)
	for location in [Vector3(14.3, 0, 7.8), Vector3(18.2, 0, 3.5), Vector3(13.7, 0, -3.1), Vector3(23.5, 0, -6.7), Vector3(14.8, 3.1, -5.8), Vector3(18.3, 3.1, -10.8), Vector3(24.8, 3.1, -4.5)]:
		crate(location)
	for x in [13.0, 19.2, 24.0]:
		for z in [-9.1, -4.7, 2.6, 8.6]:
			fixture(Vector3(x, 2.82 if z < -2.25 else 5.86, z), Color("b7ac93"), 7.7)
			if z < -2.25:
				fixture(Vector3(x, 5.86, z), Color("b5d8db"), 7.7)
	for index in range(15):
		box(self, Vector3(10.65 + index * 0.66, 0.015, 6.35), Vector3(0.34, 0.021, 0.066), AMBER)
	for index in range(12):
		box(self, Vector3(20.91, 0.02, 6.1 - index * 0.3), Vector3(0.075, 0.023, 0.16), AMBER)
	for index in range(21):
		box(self, Vector3(9.2 + index * 0.63, 3.115, -8.13), Vector3(0.30, 0.023, 0.067), TEAL)
	gate_panel = box(self, GATE + Vector3.UP * 1.32, Vector3(0.33, 2.64, 2.67), Color("333d4a"), true)
	box(self, GATE + Vector3.UP * 2.87, Vector3(0.6, 0.28, 2.9), TRIM, true)
	gate_status = sign_panel("声控门  /  F", GATE + Vector3(-0.3, 2.47, 0), -PI / 2, AMBER)
	sign_panel("北侧检修通道", Vector3(9.95, 2.14, -7.97), -PI / 2, TEAL)
	sign_panel("二楼连廊  /  装卸区", Vector3(9.95, 5.16, -7.97), -PI / 2, TEAL)
	sign_panel("装卸区  /  东梯", Vector3(25.95, 2.40, 1.2), -PI / 2, AMBER)
	sign_panel("北侧货台", Vector3(23.2, 5.34, -11.94), 0, TEAL)
	sign_panel("连廊货台", Vector3(10.43, 5.16, -4.95), PI / 2.0, TEAL)


func set_gate(opened: bool) -> void:
	if gate_open == opened:
		return
	gate_open = opened
	gate_panel.visible = not opened
	gate_panel.get_child(0).set_deferred("collision_layer", 0 if opened else 1)
	gate_status.text = "声控门已开" if opened else "声控门  /  F"
	gate_status.modulate = TEAL if opened else AMBER


func build_armory() -> void:
	add_rack(Vector3(-3.8, 0.0, 5.9), Weapons.HUSH)
	add_rack(Vector3(7.5, 0.0, 6.0), Weapons.SMG)
	add_rack(Vector3(11.2, 0.0, -5.0), Weapons.SCATTER)
	add_rack(Vector3(5.55, 3.1, -8.4), Weapons.CARBINE)
	reset_armory()


func add_rack(at: Vector3, default_weapon: int) -> void:
	box(self, at + Vector3.UP * 0.43, Vector3(1.18, 0.86, 0.67), TRIM, true)
	box(self, at + Vector3.UP * 0.89, Vector3(1.25, 0.07, 0.71), METAL)
	var tint: Color = Weapons.KITS[default_weapon].tint
	box(self, at + Vector3(0, 0.68, 0.34), Vector3(0.92, 0.043, 0.026), tint, false, 0.66)
	var sign := sign_panel("", at + Vector3.UP * 1.68, 0, tint)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 43
	sign.pixel_size = 0.0022
	armory.append({"at": at, "preset": default_weapon, "stock": Vector3i(-2, 0, 0), "sign": sign, "model": null})


func reset_armory() -> void:
	for index in range(armory.size()):
		var weapon: int = armory[index].preset
		var kit: Dictionary = Weapons.KITS[weapon]
		set_rack(index, Vector3i(weapon, kit.capacity, kit.reserve))


func set_rack(index: int, stock: Vector3i) -> void:
	var rack := armory[index]
	var previous: Vector3i = rack.stock
	if previous == stock:
		return
	rack.stock = stock
	var sign: Label3D = rack.sign
	if stock.x >= 0:
		sign.text = "%s  /  F" % Weapons.KITS[stock.x].name
		sign.modulate = Weapons.KITS[stock.x].tint
	else:
		sign.text = "空武器架"
		sign.modulate = Color("839397")
	if stock.x == previous.x:
		return
	if is_instance_valid(rack.model):
		rack.model.free()
	rack.model = null
	if stock.x >= 0:
		var model := Node3D.new()
		model.position = rack.at + Vector3(-0.38, 1.14, 0.16)
		model.rotation.y = -PI * 0.5
		add_child(model)
		Weapons.draw_model(self, model, stock.x, sign.modulate)
		rack.model = model


func armory_state() -> PackedInt32Array:
	var packed := PackedInt32Array()
	for rack in armory:
		var stock: Vector3i = rack.stock
		packed.append_array(PackedInt32Array([stock.x, stock.y, stock.z]))
	return packed


func apply_armory_state(packed: PackedInt32Array) -> void:
	for index in range(armory.size()):
		var offset := index * 3
		set_rack(index, Vector3i(packed[offset], packed[offset + 1], packed[offset + 2]))


func build_exit() -> void:
	box(self, EXIT, Vector3(3.8, 0.10, 2.7), Color("364a3f"), false, 0.18)
	for x in [-1.86, 1.86]:
		box(self, EXIT + Vector3(x, 0.055, 0), Vector3(0.07, 0.025, 2.7), TEAL, false, 1.2)
	for z in [-1.32, 1.32]:
		box(self, EXIT + Vector3(0, 0.055, z), Vector3(3.8, 0.025, 0.07), TEAL, false, 1.2)
	exit_light = fixture(EXIT + Vector3(0, 2.85, 0), TEAL, 4.6)
	for side in [-1.0, 1.0]:
		box(self, EXIT + Vector3(side * 1.97, 1.01, 1.47), Vector3(0.12, 2.02, 0.16), METAL)
		box(self, EXIT + Vector3(side * 1.97, 1.78, 1.47), Vector3(0.125, 0.22, 0.18), TEAL, false, 1.0)
	sign_panel("回收组  /  撤离区", EXIT + Vector3(0, 2.19, 1.49), PI, TEAL)


func build_dressing() -> void:
	for z in [-11.0, -6.8, -2.1, 2.4, 6.9, 11.0]:
		box(self, Vector3(8.0, 5.97, z), Vector3(35.7, 0.35, 0.32), TRIM)
		box(self, Vector3(8.0, 5.79, z), Vector3(35.7, 0.08, 0.52), METAL)
	for x in [-8.8, 24.7]:
		for height in [2.65, 5.52]:
			box(self, Vector3(x, height, 0), Vector3(0.22, 0.16, 22.0), Color("736c4e"))
			box(self, Vector3(x + 0.31, height - 0.27, 0), Vector3(0.13, 0.11, 21.8), METAL)
	for point in [Vector3(-9.94, 1.45, 1.9), Vector3(25.93, 4.22, -8.0), Vector3(25.93, 1.43, 5.6)]:
		box(self, point, Vector3(0.16, 0.90, 0.58), Color("3a463d"))
		var inward := 0.09 if point.x < 0.0 else -0.09
		box(self, point + Vector3(inward, 0.19, 0), Vector3(0.034, 0.16, 0.42), Color("a9bb7c"), false, 0.6)
	for index in range(13):
		var dash_mark := box(self, Vector3(10.95 + index * 0.31, 0.013, -7.63), Vector3(0.14, 0.018, 1.15), AMBER)
		dash_mark.rotation.y = -0.57
	for x in [13.15, 19.70]:
		var lamp := fixture(Vector3(x, 5.8, 6.4), Color("e6dbc3"), 8.3)
		lamp.light_energy = 1.17
		lamp.shadow_enabled = true
	var staging_lamp := fixture(Vector3(-4.2, 5.8, 7.8), Color("eae5d9"), 10.5)
	staging_lamp.light_energy = 1.8
	staging_lamp.shadow_enabled = true
	for z in [6.3, 1.7]:
		var lane_lamp := fixture(Vector3(-8.25, 3.3, z), Color("eef1f6"), 6.2)
		lane_lamp.light_energy = 1.05


func crate(at: Vector3) -> void:
	var collision := box(self, at + Vector3(0, 0.54, 0), Vector3(1.6, 1.08, 1.34), Color("6b6251"), true)
	collision.hide()
	Realism.build_crate_stack(self, at)


func fixture(at: Vector3, tint: Color, reach: float) -> OmniLight3D:
	box(self, at, Vector3(1.45, 0.09, 0.18), tint, false, 1.75)
	var lamp := OmniLight3D.new()
	lamp.position = at - Vector3.UP * 0.15
	lamp.light_color = tint
	lamp.light_energy = 0.92
	lamp.omni_range = reach
	add_child(lamp)
	return lamp


func sign_panel(caption: String, at: Vector3, yaw: float, tint: Color) -> Label3D:
	var sign := Label3D.new()
	sign.text = caption
	sign.font = make_font()
	sign.font_size = 58
	sign.outline_size = 7
	sign.pixel_size = 0.0045
	sign.modulate = tint
	sign.position = at
	sign.rotation.y = yaw
	add_child(sign)
	return sign


static func make_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Segoe UI"])
	return font


func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, solid := false, glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = material(tint, glow)
	if solid and glow <= 0.0:
		var finish := 2.0 if size.x >= 8.0 and size.z >= 6.0 and size.y < 0.5 else (1.0 if size.y >= 2.6 else 0.0)
		mesh.material_override = industrial_surface(tint, finish)
	mesh.position = at
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		mesh.add_child(body)
		body.add_child(collider)
	return mesh


func industrial_surface(tint: Color, kind: float) -> Material:
	if kind == 2.0 and tint == TRIM:
		return Realism.finish("steel", Color("5f625f"), 2.2, true)
	if kind == 2.0:
		return Realism.finish("floor", Color("eeece7"), 4.0, true)
	if kind == 1.0 and tint == WALL:
		return Realism.finish("wall", Color("b0afaa"), 3.0, true)
	var key := "%s:%s" % [tint.to_html(), kind]
	if not industrial_materials.has(key):
		var coating := ShaderMaterial.new()
		coating.shader = Industrial
		coating.set_shader_parameter("base_tint", tint)
		coating.set_shader_parameter("surface_kind", kind)
		industrial_materials[key] = coating
	return industrial_materials[key]


func material(tint: Color, glow: float) -> StandardMaterial3D:
	var key := "%s:%s" % [tint.to_html(), glow]
	if not materials.has(key):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = 0.86
		if glow > 0.0:
			surface.emission_enabled = true
			surface.emission = tint
			surface.emission_energy_multiplier = glow
		materials[key] = surface
	return materials[key]
