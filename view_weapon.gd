extends Node3D

const Weapons := preload("res://weapons.gd")
const Realism := preload("res://realism.gd")
const Hand := preload("res://view_hand.gd")

const RIGHT_WRISTS := [Vector3(0.265, -0.248, -0.386), Vector3(0.262, -0.254, -0.434), Vector3(0.262, -0.275, -0.412), Vector3(0.263, -0.282, -0.437), Vector3(0.265, -0.248, -0.376)]
const LEFT_WRISTS := [Vector3(0.159, -0.252, -0.386), Vector3(0.149, -0.232, -0.621), Vector3(0.150, -0.225, -0.703), Vector3(0.151, -0.222, -0.744), Vector3(0.159, -0.252, -0.376)]
const MAG_GRIPS := [Vector3(0.230, -0.215, -0.434), Vector3(0.230, -0.277, -0.615), Vector3.ZERO, Vector3(0.230, -0.280, -0.614), Vector3(0.230, -0.215, -0.424)]
const MAG_NAMES := ["", "Mesh2", "", "Magazine", ""]
const ACTION_NAMES := ["service_pistol_slide_a", "", "pump-shotgun_5", "Charging_Handle", "service_pistol_slide_b"]
const RIGHT_REACH := Vector3(-0.21, 0.68, -0.84)
const RIGHT_THUMB := Vector3(0.16, 0.90, 0.45)
const LEFT_REACH := Vector3(0.71, 0.33, -0.90)
const LEFT_THUMB := Vector3(-0.33, 0.88, 0.07)

var weapon: int
var right_hand: Node3D
var left_hand: Node3D
var magazine: Node3D
var magazine_rest := Vector3.ZERO
var moving_action: Node3D
var action_rest := Vector3.ZERO
var shell: Node3D


func setup(world: Node3D, kind: int, single_grip: bool) -> void:
	weapon = kind
	Weapons.draw_model(world, self, weapon, Weapons.KITS[weapon].tint)
	magazine = find_child(MAG_NAMES[weapon], true, false) as Node3D if not MAG_NAMES[weapon].is_empty() else null
	if weapon == Weapons.SERVICE or weapon == Weapons.HUSH:
		magazine = build_sidearm_magazine(world)
	if magazine != null:
		magazine_rest = magazine.position
	if not ACTION_NAMES[weapon].is_empty():
		moving_action = find_child(ACTION_NAMES[weapon], true, false) as Node3D
		if moving_action != null:
			action_rest = moving_action.position
	if weapon == Weapons.SCATTER:
		shell = build_shell(world)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		Hand.set_view_layer(mesh, Realism.VIEW_LAYER)
	right_hand = add_hand(false)
	left_hand = add_hand(true)
	animate(0.0, 1, single_grip, 5.0)


func add_hand(is_left: bool) -> Node3D:
	var hand := Hand.new()
	add_child(hand)
	hand.setup(is_left, Realism.VIEW_LAYER)
	return hand


func animate(reload_phase: float, rounds: int, single_grip: bool, since_shot: float) -> void:
	var right: Vector3 = RIGHT_WRISTS[weapon]
	var trigger_curl := 0.37 + 0.15 * exp(-since_shot * 17.0)
	right_hand.pose(right, Vector3(0.39, -0.48, 0.035), RIGHT_REACH, RIGHT_THUMB, 0.90, trigger_curl)
	var left: Vector3 = LEFT_WRISTS[weapon]
	var reach := LEFT_REACH
	var thumb := LEFT_THUMB
	var grip := 0.64
	var reload_weight := blend_span(0.0, 0.19, reload_phase) * (1.0 - blend_span(0.83, 1.0, reload_phase))
	var reload_hand := left
	var action := 0.0
	if weapon == Weapons.SCATTER:
		reload_hand = load_shell(reload_phase, rounds, left)
		var cycle := blend_span(0.76, 0.86, reload_phase) * (1.0 - blend_span(0.86, 0.98, reload_phase))
		action = cycle * 0.040
		reload_hand.z += action
	elif magazine != null:
		var travel := magazine_travel(reload_phase)
		magazine.visible = reload_phase < 0.42 or reload_phase > 0.52
		place_part(magazine, magazine_rest, travel)
		reload_hand = MAG_GRIPS[weapon] + Vector3(-0.062, -0.038, 0.061) + travel
		var charge := blend_span(0.76, 0.84, reload_phase) * (1.0 - blend_span(0.85, 0.96, reload_phase))
		action = charge * (0.032 if weapon == Weapons.CARBINE else 0.023)
		if weapon != Weapons.SMG:
			var upper: Vector3 = Weapons.VIEW_POSITIONS[weapon] + Vector3(-0.050, 0.253, 0.155)
			reload_hand = reload_hand.lerp(upper + Vector3(0, 0, action), charge)
	if moving_action != null:
		var shot_cycle := 0.016 * (1.0 - smoothstep(0.0, 0.085, since_shot)) if Weapons.KITS[weapon].one_hand else 0.0
		place_part(moving_action, action_rest, Vector3(0, 0, maxf(action, shot_cycle)))
	if reload_weight > 0.0:
		left = left.lerp(reload_hand, reload_weight)
		reach = reach.lerp(Vector3(0.76, 0.36, -0.62), reload_weight)
		thumb = thumb.lerp(Vector3(-0.17, 0.68, 0.53), reload_weight)
		grip = lerpf(grip, 0.88, reload_weight)
	left_hand.visible = not single_grip or reload_weight > 0.03
	if single_grip:
		left.y -= 0.18 * (1.0 - reload_weight)
	left_hand.pose(left, Vector3(-0.075, -0.49, -0.09), reach, thumb, grip, grip * 0.85)


func magazine_travel(phase: float) -> Vector3:
	var lower := Vector3(-0.028, -0.101, 0.010) * blend_span(0.19, 0.29, phase)
	var pocket := Vector3(-0.23, -0.156, 0.044)
	var stow := lower.lerp(pocket, blend_span(0.29, 0.45, phase))
	return stow * (1.0 - blend_span(0.51, 0.77, phase))


func load_shell(phase: float, rounds: int, rest: Vector3) -> Vector3:
	var socket := Vector3(0.23, -0.191, -0.584)
	var pocket := Vector3(0.018, -0.43, -0.247)
	var cycle := inverse_lerp(0.15, 0.77, phase) * rounds
	shell.visible = cycle >= 0.0 and cycle < rounds and fposmod(cycle, 1.0) > 0.14
	var finger_target := socket
	if cycle < 0.0:
		finger_target = rest.lerp(pocket, blend_span(0.0, 0.15, phase))
	elif cycle < rounds:
		var beat := fposmod(cycle, 1.0)
		finger_target = pocket.lerp(socket, blend_span(0.08, 0.66, beat))
		shell.visible = shell.visible and beat < 0.77
		if cycle < rounds - 1:
			finger_target = finger_target.lerp(pocket, blend_span(0.76, 1.0, beat))
	else:
		finger_target = socket.lerp(rest, blend_span(0.77, 0.88, phase))
	shell.position = finger_target
	return finger_target + Vector3(-0.063, -0.026, 0.053)


func place_part(part: Node3D, rest: Vector3, offset: Vector3) -> void:
	var holder := part.get_parent() as Node3D
	part.position = rest + holder.global_basis.inverse() * global_basis * offset


static func blend_span(start: float, finish: float, phase: float) -> float:
	return smoothstep(start, finish, phase)


func build_sidearm_magazine(world: Node3D) -> Node3D:
	var assembly := Node3D.new()
	add_child(assembly)
	assembly.position = MAG_GRIPS[weapon]
	assembly.rotation.x = -0.27
	world.box(assembly, Vector3(0, 0.046, 0), Vector3(0.019, 0.094, 0.029), Color("343638"))
	world.box(assembly, Vector3(0, -0.001, 0), Vector3(0.028, 0.010, 0.040), Color("262727"))
	return assembly


func build_shell(world: Node3D) -> Node3D:
	var cartridge := Node3D.new()
	add_child(cartridge)
	cartridge.rotation.x = PI * 0.5
	for item in [[-0.007, 0.041, 0.0095, Color("7c2924")], [0.019, 0.011, 0.010, Color("b98b4e")]]:
		var mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = item[2]
		cylinder.bottom_radius = item[2]
		cylinder.height = item[1]
		cylinder.radial_segments = 16
		mesh.mesh = cylinder
		mesh.position.y = item[0]
		mesh.material_override = world.material(item[3], 0.0)
		cartridge.add_child(mesh)
	return cartridge
