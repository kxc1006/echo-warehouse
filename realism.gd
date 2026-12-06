extends RefCounted

const VIEW_LAYER := 2
const CARBINE_TEXTURES := "res://realism/carbine/M4A1_"
const CRATE := preload("res://realism/crate_real.glb")
const FABRIC := preload("res://glove_fabric.gdshader")

static var finishes: Dictionary = {}
static var carbine_finish: StandardMaterial3D
static var fabric_colors: Dictionary = {}


static func environment() -> Environment:
	var result := Environment.new()
	result.background_mode = Environment.BG_COLOR
	result.background_color = Color("24292b")
	result.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	result.ambient_light_color = Color("e0e2e3")
	result.ambient_light_energy = 0.63
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://realism/workshop.hdr")
	panorama.energy_multiplier = 0.48
	var sky := Sky.new()
	sky.sky_material = panorama
	result.sky = sky
	result.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		result.tonemap_mode = Environment.TONE_MAPPER_AGX
		result.tonemap_exposure = 1.28
		result.ssao_enabled = true
		result.ssao_radius = 0.85
		result.ssao_intensity = 1.5
		result.ssao_light_affect = 0.18
	return result


static func finish(label: String, tint: Color, meters: float, world_space: bool) -> StandardMaterial3D:
	var key := [label, tint, meters, world_space]
	if not finishes.has(key):
		var path := "res://realism/" + label
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.albedo_texture = load(path + "_diff.jpg")
		surface.normal_enabled = true
		surface.normal_texture = load(path + "_nor_gl.jpg")
		surface.normal_scale = 0.35 if label == "steel" else 0.58
		surface.roughness_texture = load(path + "_rough.jpg")
		surface.metallic = 0.62 if label == "steel" else 0.0
		surface.uv1_triplanar = true
		surface.uv1_world_triplanar = world_space
		surface.uv1_scale = Vector3.ONE / meters
		surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		finishes[key] = surface
	return finishes[key]


static func coat_weapon(model: Node3D, full_texture := false) -> void:
	if full_texture and carbine_finish == null:
		carbine_finish = StandardMaterial3D.new()
		carbine_finish.albedo_texture = load(CARBINE_TEXTURES + "Base_Color.png")
		carbine_finish.normal_enabled = true
		carbine_finish.normal_texture = load(CARBINE_TEXTURES + "Normal.png")
		carbine_finish.roughness_texture = load(CARBINE_TEXTURES + "Roughness.png")
		carbine_finish.metallic_texture = load(CARBINE_TEXTURES + "Metallic.png")
		carbine_finish.metallic = 1.0
		carbine_finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if full_texture:
			mesh.material_override = carbine_finish
			continue
		for index in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(index) as StandardMaterial3D
			if original != null and original.resource_name in ["gunmetal", "steelBare", "alloyGrey"]:
				var tint := Color("8a8a87") if original.resource_name == "steelBare" else Color("575b58")
				mesh.set_surface_override_material(index, finish("steel", tint, 0.28, false))


static func add_view_lighting(camera: Camera3D) -> void:
	add_view_light(camera, Vector3(-0.18, 0.04, -0.31), Color("e7edf4"), 0.92)
	add_view_light(camera, Vector3(0.55, 0.19, -0.90), Color("f4dac0"), 0.74)


static func fabric(tint: Color) -> ShaderMaterial:
	if not fabric_colors.has(tint):
		var surface := ShaderMaterial.new()
		surface.shader = FABRIC
		surface.set_shader_parameter("fabric_color", tint)
		fabric_colors[tint] = surface
	return fabric_colors[tint]


static func add_view_light(camera: Camera3D, at: Vector3, tint: Color, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = 1.25
	lamp.light_cull_mask = VIEW_LAYER
	camera.add_child(lamp)


static func build_crate_stack(parent: Node3D, at: Vector3) -> void:
	for level in 2:
		var crate := CRATE.instantiate() as Node3D
		crate.position = at + Vector3(0.010, 0.54 * level, -0.099)
		crate.scale = Vector3(1.96, 1.795, 2.49)
		parent.add_child(crate)
