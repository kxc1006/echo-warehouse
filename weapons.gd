extends RefCounted

const Realism = preload("res://realism.gd")
const SERVICE_MODEL := preload("res://realism/service_real.glb")
const HUSH_MODEL := preload("res://realism/hush_real.glb")
const CARBINE_MODEL := preload("res://realism/carbine/M4A1.fbx")

enum { SERVICE, SMG, SCATTER, CARBINE, HUSH }

const KITS := [
	{"name": "勤务手枪", "summary": "入场标配 · 单发", "capacity": 8, "reserve": 24, "damage": 58, "pellets": 1, "spread": 0.0, "reach": 36.0, "pause": 0.27, "reload": 1.15, "noise": 13.0, "auto": false, "one_hand": true, "kick": 0.11, "tint": Color("91c9d3"), "sound": "shot", "length": 0.34},
	{"name": "巡逻冲锋枪", "summary": "按住连射 · 中近距离", "capacity": 18, "reserve": 36, "damage": 30, "pellets": 1, "spread": 0.022, "reach": 24.0, "pause": 0.087, "reload": 1.55, "noise": 16.0, "auto": true, "one_hand": false, "kick": 0.065, "tint": Color("efbc81"), "sound": "shot_smg", "length": 0.51},
	{"name": "近卫散射枪", "summary": "近距离散射 · 动静最大", "capacity": 4, "reserve": 8, "damage": 24, "pellets": 6, "spread": 0.085, "reach": 13.0, "pause": 0.67, "reload": 1.8, "noise": 22.0, "auto": false, "one_hand": false, "kick": 0.22, "tint": Color("f5a184"), "sound": "shot_scatter", "length": 0.69},
	{"name": "巡检卡宾枪", "summary": "远距离单发 · 弹量少", "capacity": 5, "reserve": 10, "damage": 88, "pellets": 1, "spread": 0.0, "reach": 48.0, "pause": 0.43, "reload": 1.7, "noise": 18.0, "auto": false, "one_hand": false, "kick": 0.15, "tint": Color("aabfa3"), "sound": "shot_carbine", "length": 0.74},
	{"name": "低噪手枪", "summary": "动静小 · 单手武器", "capacity": 7, "reserve": 14, "damage": 38, "pellets": 1, "spread": 0.0, "reach": 20.0, "pause": 0.32, "reload": 1.22, "noise": 4.2, "auto": false, "one_hand": true, "kick": 0.08, "tint": Color("c4b1ed"), "sound": "shot_hush", "length": 0.48},
]

const PATTERN := [Vector2(0, 0), Vector2(0.86, -0.16), Vector2(-0.70, 0.20), Vector2(0.11, 0.72), Vector2(-0.37, -0.62), Vector2(0.57, 0.51)]
const FEEL := [
	{"fov": 65.0, "ads_time": 0.12, "hip_spread": 1.0, "aim_spread": 0.60, "lift": 0.033, "side": 0.012, "settle": 14.1, "flash": 0.66, "dot": false},
	{"fov": 61.0, "ads_time": 0.135, "hip_spread": 1.24, "aim_spread": 0.50, "lift": 0.024, "side": 0.019, "settle": 9.1, "flash": 0.72, "dot": true},
	{"fov": 67.0, "ads_time": 0.185, "hip_spread": 1.12, "aim_spread": 0.78, "lift": 0.092, "side": 0.019, "settle": 8.1, "flash": 1.38, "dot": false},
	{"fov": 53.0, "ads_time": 0.195, "hip_spread": 1.0, "aim_spread": 0.45, "lift": 0.046, "side": 0.008, "settle": 10.2, "flash": 0.94, "dot": true},
	{"fov": 67.0, "ads_time": 0.105, "hip_spread": 1.0, "aim_spread": 0.50, "lift": 0.019, "side": 0.006, "settle": 17.0, "flash": 0.16, "dot": false},
]
const IMPORTED := ["service", "smg", "scatter", "carbine", "hush"]
const VIEW_POSITIONS := [Vector3(0.23, -0.325, -0.52), Vector3(0.23, -0.325, -0.61), Vector3(0.23, -0.29, -0.66), Vector3(0.23, -0.325, -0.66), Vector3(0.23, -0.325, -0.51)]
const MODEL_SCALES := [1.12, 0.93, 0.76, 0.88, 1.12]
const MODEL_HEIGHTS := [0.219, 0.260, 0.208, 0.260, 0.219]
const MODEL_DEPTHS := [0.223, 0.561, 1.061, 0.891, 0.185]
static var glass_material: StandardMaterial3D
static var hidden_dot: StandardMaterial3D


static func sight_offset(weapon: int) -> Vector3:
	var mounted_y: float = VIEW_POSITIONS[weapon].y + MODEL_HEIGHTS[weapon] * MODEL_SCALES[weapon]
	if weapon == CARBINE:
		mounted_y = optic_mount(weapon).y + 0.037
	elif FEEL[weapon].dot:
		mounted_y += 0.035
	return Vector3(-VIEW_POSITIONS[weapon].x, -mounted_y - 0.008, 0.0)


static func local_muzzle(weapon: int) -> Vector3:
	var location: Vector3 = VIEW_POSITIONS[weapon]
	if weapon == SERVICE or weapon == HUSH:
		var extension := 0.162 if weapon == HUSH else 0.0
		return location + Vector3(0, 0.222, -0.124 - extension)
	if weapon == CARBINE:
		return location + Vector3(0, 0.184, -0.392)
	var front: float = MODEL_DEPTHS[weapon] * MODEL_SCALES[weapon] * 0.5
	return location + Vector3(0, MODEL_HEIGHTS[weapon] * MODEL_SCALES[weapon] - 0.055, -front)


static func draw_model(world: Node3D, parent: Node3D, weapon: int, tint: Color) -> void:
	var visual := mount_weapon(weapon)
	if visual == null:
		draw_placeholder(world, parent, weapon, tint)
		return
	visual.name = "ImportedWeapon"
	parent.add_child(visual)
	if FEEL[weapon].dot:
		var optic := instantiate_asset("optic")
		if optic != null:
			parent.add_child(optic)
			optic.position = optic_mount(weapon)
			optic.rotation.y = PI
			Realism.coat_weapon(optic)
			prepare_optic_glass(optic)
	if weapon == HUSH:
		var attachment := instantiate_asset("suppressor")
		if attachment != null:
			parent.add_child(attachment)
			attachment.position = local_muzzle(weapon) + Vector3(0, -0.023, 0.095)
			attachment.rotation.y = PI
			Realism.coat_weapon(attachment)


static func optic_mount(weapon: int) -> Vector3:
	if weapon == CARBINE:
		return VIEW_POSITIONS[weapon] + Vector3(0, 0.198, 0.005)
	return VIEW_POSITIONS[weapon] + Vector3(0, MODEL_HEIGHTS[weapon] * MODEL_SCALES[weapon] - 0.004, 0.045)


static func mount_weapon(weapon: int) -> Node3D:
	var origin: Vector3 = VIEW_POSITIONS[weapon]
	if weapon == SERVICE or weapon == HUSH:
		var model: Node3D = (SERVICE_MODEL if weapon == SERVICE else HUSH_MODEL).instantiate()
		# The scanned pistol faces +X and its origin sits above the grip.
		model.rotation.y = PI * 0.5
		model.scale = Vector3.ONE * 1.12
		model.position = origin + Vector3(0, 0.157, 0.0703)
		return model
	if weapon == CARBINE:
		var model: Node3D = CARBINE_MODEL.instantiate()
		# The FBX faces -Z. Center its length on the existing view-model mount.
		model.scale = Vector3.ONE * 0.913
		model.position = origin + Vector3(0, 0.148, 0.0972)
		Realism.coat_weapon(model, true)
		return model
	var model := instantiate_asset(IMPORTED[weapon])
	if model != null:
		model.position = origin
		model.rotation.y = PI
		model.scale = Vector3.ONE * float(MODEL_SCALES[weapon])
		Realism.coat_weapon(model)
	return model


static func instantiate_asset(asset: String) -> Node3D:
	var path := "res://models/%s.glb" % asset
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	return packed.instantiate() as Node3D if packed != null else null


static func prepare_optic_glass(optic: Node3D) -> void:
	if not is_instance_valid(glass_material):
		glass_material = StandardMaterial3D.new()
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass_material.albedo_color = Color(0.55, 0.72, 0.9, 0.12)
		hidden_dot = glass_material.duplicate() as StandardMaterial3D
		hidden_dot.albedo_color.a = 0.0
	for mesh in optic.find_children("*", "MeshInstance3D", true, false):
		for index in range(mesh.mesh.get_surface_count()):
			var surface = mesh.mesh.surface_get_material(index)
			if surface == null:
				continue
			if surface.resource_name.to_lower().contains("glasslens"):
				mesh.set_surface_override_material(index, glass_material)
			elif surface.resource_name.to_lower().contains("ledred"):
				mesh.set_surface_override_material(index, hidden_dot)


static func draw_placeholder(world: Node3D, parent: Node3D, weapon: int, tint: Color) -> void:
	var kit: Dictionary = KITS[weapon]
	var barrel_length: float = kit.length
	var muzzle := -barrel_length - 0.32
	var two_hands: bool = not kit.one_hand
	var body_width := 0.116 if two_hands else 0.096
	world.box(parent, Vector3(0.23, -0.215, -0.45), Vector3(body_width + 0.03, 0.12, 0.31), Color("202a2e"))
	world.box(parent, Vector3(0.23, -0.147, -0.32 - barrel_length * 0.5), Vector3(body_width, 0.081, barrel_length), Color("46545a"))
	world.box(parent, Vector3(0.23, -0.30, -0.39), Vector3(0.11, 0.18, 0.12), Color("374347"))
	world.box(parent, Vector3(0.23, -0.098, muzzle + 0.10), Vector3(0.024, 0.026, 0.048), tint, false, 0.78)
	if two_hands:
		world.box(parent, Vector3(0.23, -0.242, -0.65), Vector3(0.102, 0.11, 0.33), Color("394348"))
		world.box(parent, Vector3(0.23, -0.275, -0.58), Vector3(0.068, 0.11 if weapon == SCATTER else 0.18, 0.11), Color("243237"))
		world.box(parent, Vector3(0.23, -0.15, muzzle - 0.045), Vector3(0.068, 0.061, 0.11), Color("263135"))
	if weapon == CARBINE:
		world.box(parent, Vector3(0.23, -0.083, -0.55), Vector3(0.096, 0.056, 0.166), Color("2a3c41"))
	if weapon == HUSH:
		world.box(parent, Vector3(0.23, -0.15, muzzle + 0.032), Vector3(0.092, 0.092, 0.19), Color("28383e"))
