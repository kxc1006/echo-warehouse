extends Node3D

var flash_texture: GradientTexture2D


func _ready() -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.54, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 0.80, 0.95), Color(1, 0.77, 0.42, 0.93), Color(1, 0.48, 0.14, 0.45), Color(1, 0.24, 0.08, 0)])
	flash_texture = GradientTexture2D.new()
	flash_texture.gradient = ramp
	flash_texture.fill = GradientTexture2D.FILL_RADIAL
	flash_texture.fill_from = Vector2(0.5, 0.5)
	flash_texture.fill_to = Vector2(1.0, 0.5)


func muzzle(at: Vector3, intensity: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var flash := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(0.205, 0.175) * intensity
	flash.mesh = card
	var surface := StandardMaterial3D.new()
	surface.albedo_texture = flash_texture
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = surface
	flash.position = at
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	var tween := create_tween()
	tween.tween_property(surface, "albedo_color:a", 0.0, 0.064).from(1.0)
	tween.tween_callback(flash.queue_free)


func impact(at: Vector3, normal: Vector3, tint: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var grit := CPUParticles3D.new()
	grit.emitting = false
	grit.one_shot = true
	grit.amount = 7
	grit.lifetime = 0.31
	grit.explosiveness = 1.0
	grit.direction = normal.normalized()
	grit.spread = 48.0
	grit.initial_velocity_min = 0.8
	grit.initial_velocity_max = 2.4
	grit.gravity = Vector3(0, -6.0, 0)
	grit.scale_amount_min = 0.40
	grit.scale_amount_max = 1.0
	grit.position = at + normal * 0.028
	var chip := BoxMesh.new()
	chip.size = Vector3(0.028, 0.025, 0.025)
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip.material = surface
	grit.mesh = chip
	add_child(grit)
	grit.finished.connect(grit.queue_free)
	grit.emitting = true
