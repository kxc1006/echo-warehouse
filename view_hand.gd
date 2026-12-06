extends Node3D

const HandAsset := preload("res://realism/hands/anatomical_hand.glb")
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
const CURL_ANGLES := [0.82, 1.00, 0.46]
static var glove_material: StandardMaterial3D
static var jacket_material: StandardMaterial3D
static var cuff_material: StandardMaterial3D
static var pad_material: StandardMaterial3D
static var jacket_mesh: ArrayMesh
static var cuff_mesh: ArrayMesh
static var pad_mesh: SphereMesh

var palm: Node3D
var skeleton: Skeleton3D
var fingers: Array[PackedInt32Array] = []
var rests: Array[PackedVector4Array] = []
var sleeve: MeshInstance3D
var cuff: MeshInstance3D
var left := false


func setup(is_left: bool, layer: int) -> void:
	left = is_left
	prepare_materials()
	palm = Node3D.new()
	add_child(palm)
	var art := HandAsset.instantiate() as Node3D
	palm.add_child(art)
	skeleton = art.find_children("*", "Skeleton3D", true, false)[0]
	var wrist := rest_point("hand_r")
	var knuckles := rest_point("middle_01_r") - wrist
	var thumb_side := rest_point("index_01_r") - rest_point("pinky_01_r")
	art.transform = Transform3D(palm_basis(knuckles, thumb_side, false), wrist).affine_inverse() * art.transform
	for digit: String in FINGERS:
		var ids := PackedInt32Array()
		var neutral := PackedVector4Array()
		for joint in range(1, 4):
			var bone := skeleton.find_bone("%s_0%d_r" % [digit, joint])
			var pose := skeleton.get_bone_pose_rotation(bone)
			ids.append(bone)
			neutral.append(Vector4(pose.x, pose.y, pose.z, pose.w))
		fingers.append(ids)
		rests.append(neutral)
	for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = glove_material
		mesh.extra_cull_margin = 2.0
		set_view_layer(mesh, layer)
	for digit in range(4):
		add_knuckle_pad(fingers[digit][0], layer, 0.7 if digit == 3 else 1.0)
	sleeve = wear(jacket_mesh, jacket_material, layer)
	cuff = wear(cuff_mesh, cuff_material, layer)


func rest_point(bone: String) -> Vector3:
	return palm.to_local(skeleton.to_global(skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin))


func add_knuckle_pad(bone: int, layer: int, width: float) -> void:
	var anchor := BoneAttachment3D.new()
	anchor.bone_idx = bone
	skeleton.add_child(anchor)
	var bone_rest := skeleton.get_bone_global_rest(bone)
	var palm_dorsal := skeleton.global_basis.inverse() * (palm.global_basis * Vector3.FORWARD)
	var outward := (bone_rest.basis.inverse() * palm_dorsal).normalized()
	var pad := MeshInstance3D.new()
	pad.mesh = pad_mesh
	pad.material_override = pad_material
	pad.position = outward * 0.010 + Vector3.UP * 0.003
	pad.quaternion = Quaternion(Vector3.BACK, outward)
	pad.scale = Vector3(width, 1, 0.52)
	set_view_layer(pad, layer)
	anchor.add_child(pad)


static func palm_basis(forward: Vector3, thumb_side: Vector3, mirrored: bool) -> Basis:
	var y := forward.normalized()
	var x := (thumb_side - y * thumb_side.dot(y)).normalized()
	var z := x.cross(y)
	return Basis(x, y, -z if mirrored else z)


func pose(wrist: Vector3, elbow: Vector3, forward: Vector3, thumb_side: Vector3, grip: float, index_grip: float) -> void:
	palm.transform = Transform3D(palm_basis(forward, thumb_side, left).scaled(Vector3.ONE * 0.81), wrist)
	var direction := elbow - wrist
	var length := direction.length()
	var forearm := Basis(Quaternion(Vector3.UP, direction / length))
	sleeve.transform = Transform3D(forearm * Basis.from_scale(Vector3(1, length, 1)), wrist)
	cuff.transform = Transform3D(forearm * Basis.from_scale(Vector3(1, 0.040, 1)), wrist - direction / length * 0.005)
	for digit in fingers.size():
		var curl := index_grip if digit == 0 else grip
		for segment in 3:
			var value := rests[digit][segment]
			var neutral := Quaternion(value.x, value.y, value.z, value.w)
			# The imported hand has a mirrored rest transform. Positive local Z curls inward.
			var angle: float = CURL_ANGLES[segment] * curl
			if digit == 4:
				angle *= 0.48
			skeleton.set_bone_pose_rotation(fingers[digit][segment], neutral * Quaternion(Vector3.BACK, angle))


func wear(shape: Mesh, finish: Material, layer: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = finish
	set_view_layer(part, layer)
	add_child(part)
	return part


static func set_view_layer(mesh: MeshInstance3D, layer: int) -> void:
	mesh.layers = layer
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func prepare_materials() -> void:
	if glove_material != null:
		return
	glove_material = fabric(Color("252722"), preload("res://realism/hands/glove_normal.jpg"), preload("res://realism/hands/glove_rough.jpg"), Vector3(6, 6, 1), 0.56)
	jacket_material = fabric(Color("4a4c3a"), preload("res://realism/hands/sleeve_normal.jpg"), preload("res://realism/hands/sleeve_rough.jpg"), Vector3(2, 3, 1), 0.78)
	cuff_material = jacket_material.duplicate()
	cuff_material.albedo_color = Color("2d3027")
	pad_material = glove_material.duplicate()
	pad_material.albedo_color = Color("30332d")
	pad_material.roughness_texture = null
	pad_material.roughness = 0.82
	pad_mesh = SphereMesh.new()
	pad_mesh.radius = 0.010
	pad_mesh.height = 0.017
	pad_mesh.radial_segments = 12
	pad_mesh.rings = 6
	jacket_mesh = garment([0.0, 0.05, 0.13, 0.22, 0.33, 0.48, 0.65, 0.86, 1.0], [0.034, 0.038, 0.039, 0.042, 0.048, 0.051, 0.054, 0.057, 0.058], 0.005)
	cuff_mesh = garment([0.0, 0.06, 0.21, 0.76, 0.95, 1.0], [0.034, 0.038, 0.039, 0.040, 0.041, 0.035], 0.0005)


static func fabric(tint: Color, normal: Texture2D, rough: Texture2D, tiling: Vector3, relief: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.normal_enabled = true
	material.normal_texture = normal
	material.normal_scale = relief
	material.roughness_texture = rough
	material.uv1_scale = tiling
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func garment(track: Array, radii: Array, wrinkle: float) -> ArrayMesh:
	const SIDES := 32
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in track.size():
		var along: float = track[ring]
		for segment in range(SIDES + 1):
			var u := float(segment) / SIDES
			var angle := u * TAU
			var radius: float = radii[ring] + wrinkle * sin(angle * 4.0 + along * 19.0) * sin(along * PI)
			surface.set_uv(Vector2(u, along))
			surface.add_vertex(Vector3(cos(angle) * radius, along + wrinkle * sin(angle * 2.0 + along * 11.0), sin(angle) * radius * 0.79))
	for ring in range(track.size() - 1):
		for segment in SIDES:
			var a := ring * (SIDES + 1) + segment
			var b := a + SIDES + 1
			for vertex in [a, b, a + 1, a + 1, b, b + 1]:
				surface.add_index(vertex)
	surface.generate_normals()
	surface.generate_tangents()
	return surface.commit()
