extends CharacterBody3D

const Roles = preload("res://roles.gd")
const Weapons = preload("res://weapons.gd")
const Salvage = preload("res://salvage.gd")
const Realism = preload("res://realism.gd")

var role: int = 0
var hp: int = 100
var ammo: int = 8
var reserve: int = 24
var reload_time: float = 0.0
var fire_wait: float = 0.0
var stress: float = 0.0
var breathing: float = 0.0
var overloaded: bool = false
var checking: bool = false
var view_pitch: float = 0.0
var input_frame: Dictionary = {}
var camera: Camera3D
var rig: Node3D
var body_model: Node3D
var recoil: float = 0.0
var carrying := false
var dragging := 0
var stun := 0.0
var dash_time := 0.0
var dash_cooldown := 0.0
var dash_direction := Vector3.ZERO
var flash_available := true
var step_time := 0.0
var input_timeout := 0.0
var weapon := Weapons.SERVICE
var weapon_slot := 0
var alternate := -1
var holsters := [Vector3i(Weapons.SERVICE, 8, 24), Vector3i(-1, 0, 0)]
var weapon_model: Node3D
var model_warehouse: Node3D
var aim_amount := 0.0
var view_kick := Vector2.ZERO
var recoil_sequence := 0
var since_shot := 5.0
var pack := PackedInt32Array()
var pack_weight := 0
var search_index := -1
var search_left := 0.0
var emptied_on_down := false


func setup(warehouse: Node3D, new_role: int, local: bool) -> void:
	role = new_role
	ammo = Roles.magazine(role)
	reserve = 18 if role == Roles.DASH else 24
	holsters[0] = Vector3i(Weapons.SERVICE, ammo, reserve)
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.38
	floor_max_angle = deg_to_rad(47)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.31
	shape.height = 1.76
	collider.shape = shape
	collider.position.y = 0.88
	add_child(collider)
	body_model = Node3D.new()
	add_child(body_model)
	var tint: Color = Roles.COLORS[role]
	warehouse.box(body_model, Vector3(0, 1.08, 0), Vector3(0.54, 0.67, 0.34), tint)
	warehouse.box(body_model, Vector3(0, 1.57, 0), Vector3(0.37, 0.36, 0.36), Color("39474c"))
	warehouse.box(body_model, Vector3(0, 1.57, -0.19), Vector3(0.28, 0.08, 0.025), tint.lightened(0.24), false, 0.7)
	warehouse.box(body_model, Vector3(0, 0.41, 0), Vector3(0.47, 0.65, 0.31), Color("253338"))
	if local:
		model_warehouse = warehouse
		body_model.hide()
		camera = Camera3D.new()
		camera.position.y = 1.61
		camera.fov = 80.0
		camera.near = 0.035
		if role == Roles.ECHO:
			var low_vision: Environment = warehouse.environment.duplicate()
			low_vision.fog_enabled = true
			low_vision.fog_mode = Environment.FOG_MODE_DEPTH
			low_vision.fog_light_color = Color("142027")
			low_vision.fog_light_energy = 1.0
			low_vision.fog_depth_begin = 3.6
			low_vision.fog_depth_end = 15.0
			low_vision.fog_density = 0.98
			low_vision.fog_depth_curve = 0.84
			camera.environment = low_vision
		add_child(camera)
		camera.make_current()
		Realism.add_view_lighting(camera)
		rig = Node3D.new()
		camera.add_child(rig)
		refresh_weapon_model()


func refresh_weapon_model() -> void:
	if rig == null:
		return
	if weapon_model != null:
		weapon_model.hide()
		weapon_model.queue_free()
	weapon_model = Node3D.new()
	rig.add_child(weapon_model)
	Weapons.draw_model(model_warehouse, weapon_model, weapon, Weapons.KITS[weapon].tint)
	build_grips()
	for mesh: MeshInstance3D in weapon_model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Realism.VIEW_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func build_grips() -> void:
	var hand := Vector3(0.251, -0.202, -0.424)
	match weapon:
		Weapons.HUSH:
			hand.z += 0.01
		Weapons.CARBINE:
			hand = Vector3(0.251, -0.256, -0.499)
		Weapons.SMG:
			hand = Vector3(0.252, -0.207, -0.48)
		Weapons.SCATTER:
			hand = Vector3(0.248, -0.202, -0.43)
	var wrist := hand + Vector3(0.016, -0.058, 0.081)
	arm_segment(wrist, Vector3(0.38, -0.45, -0.02), 0.046, Color("31352e"))
	arm_segment(wrist, wrist + Vector3(0.009, -0.018, 0.030), 0.047, Color("252a28"))
	arm_segment(hand, wrist, 0.038, Color("302f2c"))
	for i in 3:
		var finger := hand + Vector3(0.009, -0.024 - i * 0.017, -0.009 + i * 0.008)
		arm_segment(finger, finger + Vector3(-0.037, 0.0, -0.020), 0.013, Color("262624"))
	arm_segment(hand + Vector3(0.014, 0.009, 0.014), hand + Vector3(0.008, -0.006, -0.065), 0.013, Color("3d3b36"))
	if not Weapons.KITS[weapon].one_hand:
		var supporting := Vector3(0.205, -0.228, -0.78 if weapon == Weapons.CARBINE else -0.72)
		var cuff := supporting + Vector3(-0.038, -0.045, 0.075)
		arm_segment(cuff, Vector3(0.044, -0.56, -0.31), 0.047, Color("31352e"))
		arm_segment(supporting, cuff, 0.039, Color("302f2c"))
		arm_segment(supporting, supporting + Vector3(0.021, 0.041, -0.005), 0.019, Color("262624"))


func arm_segment(from: Vector3, to: Vector3, radius: float, tint: Color) -> void:
	var segment := MeshInstance3D.new()
	var tube := CapsuleMesh.new()
	var direction := to - from
	tube.radius = radius
	tube.height = direction.length() + radius * 2.0
	tube.radial_segments = 16
	tube.rings = 6
	segment.mesh = tube
	segment.position = (from + to) * 0.5
	segment.quaternion = Quaternion(Vector3.UP, direction.normalized())
	segment.material_override = Realism.fabric(tint)
	weapon_model.add_child(segment)


func magazine_capacity() -> int:
	return Roles.magazine(role) if weapon == Weapons.SERVICE else Weapons.KITS[weapon].capacity


func accepts_weapon(kind: int) -> bool:
	return kind >= 0 and (role != Roles.DASH or Weapons.KITS[kind].one_hand)


func weight_limit() -> int:
	return 14 if role == Roles.HEAVY else 10


func total_load() -> int:
	return pack_weight + (Salvage.BEACON_WEIGHT if carrying else 0)


func hands_busy() -> bool:
	return carrying or pack_weight >= (11 if role == Roles.HEAVY else 7)


func replace_pack(items: PackedInt32Array) -> void:
	pack = items
	pack_weight = Salvage.mass(items)


func enforce_carry_weapon() -> void:
	if hands_busy() and not Weapons.KITS[weapon].one_hand:
		switch_weapon(0)


func switch_weapon(slot: int) -> bool:
	if slot == weapon_slot or holsters[slot].x < 0:
		return false
	holsters[weapon_slot] = Vector3i(weapon, ammo, reserve)
	equip(slot)
	return true


func take_weapon(stock: Vector3i) -> Vector3i:
	var prior: Vector3i = holsters[1]
	if weapon_slot == 1:
		prior = Vector3i(weapon, ammo, reserve)
	else:
		holsters[0] = Vector3i(weapon, ammo, reserve)
	holsters[1] = stock
	alternate = stock.x
	equip(1)
	return prior


func equip(slot: int) -> void:
	var stock: Vector3i = holsters[slot]
	weapon_slot = slot
	weapon = stock.x
	ammo = stock.y
	reserve = stock.z
	reload_time = 0.0
	fire_wait = maxf(fire_wait, 0.18)
	aim_amount = 0.0
	view_kick = Vector2.ZERO
	recoil = 0.0
	recoil_sequence = 0
	since_shot = 5.0
	refresh_weapon_model()


func adjust_view(relative: Vector2) -> void:
	var slower := lerpf(1.0, 0.62 if Weapons.FEEL[weapon].dot else 0.79, aim_amount)
	rotation.y = wrapf(rotation.y - relative.x * 0.00235 * slower, -PI, PI)
	view_pitch = clampf(view_pitch - relative.y * 0.00235 * slower, -1.40, 1.40)
	update_camera_angles()


func update_camera_angles() -> void:
	if is_instance_valid(camera):
		camera.rotation.x = clampf(view_pitch + view_kick.x, -1.40, 1.40)
		camera.rotation.y = view_kick.y
		camera.rotation.z = -view_kick.y * 0.18


func add_weapon_recoil() -> void:
	if since_shot > 0.32:
		recoil_sequence = 0
	var feel: Dictionary = Weapons.FEEL[weapon]
	var side := 1.0 if recoil_sequence % 5 < 3 else -1.0
	var climb := 1.0 + minf(float(recoil_sequence) * 0.085, 0.42) if weapon == Weapons.SMG else 1.0
	var brace := lerpf(1.0, 0.74, aim_amount)
	view_kick += Vector2(feel.lift * climb, feel.side * side) * brace
	view_kick.x = minf(0.24, view_kick.x)
	view_kick.y = clampf(view_kick.y, -0.13, 0.13)
	recoil = maxf(recoil, Weapons.KITS[weapon].kick * brace)
	recoil_sequence += 1
	since_shot = 0.0
	update_camera_angles()


func move_operator(delta: float, frame: Dictionary) -> void:
	if hp <= 0:
		velocity = Vector3.ZERO
		return
	var axis: Vector2 = frame.get("axis", Vector2.ZERO)
	var sprinting: bool = frame.get("run", false)
	var aim_request: bool = frame.get("aim", false) and (not sprinting or axis.is_zero_approx()) and reload_time <= 0.0 and dash_time <= 0.0
	var feel: Dictionary = Weapons.FEEL[weapon]
	aim_amount = move_toward(aim_amount, 1.0 if aim_request else 0.0, delta / float(feel.ads_time))
	since_shot += delta
	view_kick *= exp(-float(feel.settle) * delta)
	var speed := movement_speed(sprinting)
	var desired := Vector3(axis.x, 0.0, axis.y).rotated(Vector3.UP, rotation.y) * speed
	velocity.x = move_toward(velocity.x, desired.x, delta * 27.0)
	velocity.z = move_toward(velocity.z, desired.z, delta * 27.0)
	velocity.y -= delta * 20.0
	if dash_time > 0.0:
		velocity.x = dash_direction.x * 14.5
		velocity.z = dash_direction.z * 14.5
	elif is_on_floor() and frame.get("jump", false):
		velocity.y = 4.25 if role == Roles.HEAVY else 5.5
	move_and_slide()
	dash_time = maxf(0.0, dash_time - delta)
	if is_instance_valid(rig):
		recoil *= exp(-float(feel.settle) * delta * 0.82)
		var phase := float(Time.get_ticks_msec()) * 0.012
		var sway := clampf(Vector2(velocity.x, velocity.z).length() / 7.0, 0.0, 1.0)
		var raise_curve := smoothstep(0.0, 1.0, aim_amount)
		camera.fov = lerpf(80.0, feel.fov, raise_curve)
		var aim_offset := Weapons.sight_offset(weapon) * raise_curve
		var motion := (1.0 - raise_curve * 0.82) * sway
		rig.position = Vector3(sin(phase) * motion * 0.015, cos(phase * 2.0) * motion * 0.010, recoil) + aim_offset
		rig.rotation = Vector3(recoil * 0.65 - (0.24 if reload_time > 0.0 else 0.0), view_kick.y * 0.52, view_kick.y * 0.22)
		update_camera_angles()


func movement_speed(sprinting: bool) -> float:
	var speed := 6.6 if sprinting else 4.35
	if role == Roles.HEAVY:
		speed = 5.35 if sprinting else 3.6
	elif role == Roles.DASH and not carrying:
		speed = 8.3 if sprinting else 5.3
	if carrying and role != Roles.HEAVY:
		speed *= 0.66
	var easy_weight := 6 if role == Roles.HEAVY else 2
	speed *= 1.0 - minf(0.28, maxf(0.0, pack_weight - easy_weight) * 0.034)
	if dragging != 0:
		speed *= 0.74
	if stun > 0:
		speed *= 0.64
	return speed


func try_dash(side: float) -> bool:
	if role != Roles.DASH or dash_cooldown > 0.0 or carrying or stun > 0.0 or not is_on_floor():
		return false
	dash_direction = Vector3.RIGHT.rotated(Vector3.UP, rotation.y) * (-1.0 if side < 0.0 else 1.0)
	dash_time = 0.17
	dash_cooldown = 4.0
	return true


func noise_radius() -> float:
	var actual_speed := Vector2(velocity.x, velocity.z).length()
	if actual_speed < 0.7 or not is_on_floor():
		return 0.0
	if role == Roles.STEALTH:
		return 2.8 if actual_speed > 4.7 else 1.45
	return 9.0 if actual_speed > 4.7 else 4.2


func eye() -> Vector3:
	return position + Vector3.UP * 1.61


func forward() -> Vector3:
	var pitch := clampf(view_pitch + view_kick.x, -1.40, 1.40)
	return Vector3(0, 0, -1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, rotation.y + view_kick.y)
