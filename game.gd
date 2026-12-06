extends Node3D

const Warehouse = preload("res://warehouse.gd")
const Operator = preload("res://operator.gd")
const Interface = preload("res://hud.gd")
const Roles = preload("res://roles.gd")
const Weapons = preload("res://weapons.gd")
const Salvage = preload("res://salvage.gd")
const RaidLoot = preload("res://raid_loot.gd")
const Stash = preload("res://stash.gd")
const FireFx = preload("res://fire_fx.gd")
const PORT := 28645
const DURATION := 360.0

var world: Warehouse
var hud: Interface
var overview: Camera3D
var actors: Dictionary = {}
var guards: Array[Dictionary] = []
var guard_views: Array[Node3D] = []
var scent_trail: Array[Dictionary] = []
var cues: Array = []
var cue_meshes: Array[MeshInstance3D] = []
var echo_surface: StandardMaterial3D
var scent_surface: StandardMaterial3D
var ping_mesh: MeshInstance3D
var ping_time := 0.0
var sound_bank: Dictionary = {}
var mode := "menu"
var finished := ""
var carrier := 0
var loot_position := Warehouse.LOOT
var host_role := 0
var started := false
var remaining := DURATION
var elapsed := 0.0
var send_tick := 0.0
var notice_left := 0.0
var smoke_mode := ""
var flags := PackedStringArray()
var requested_role := 0
var flashes: Array[Dictionary] = []
var loot_cursor := 0
var shots_fired := 0
var heard_shots: Dictionary = {}
var round_report := ""
var cargo: RaidLoot
var stash: Stash
var stash_override := ""
var latest_packs: Dictionary = {}
var receipt_key := ""
var extract_progress := 0.0
var extract_alive := 0
var extract_inside := 0
var evacuation_guard_delay := -1.0
var evacuation_guard_called := false
var feedback: FireFx
var range_choice := 0


func _ready() -> void:
	flags = OS.get_cmdline_user_args()
	loot_cursor = randi_range(0, Warehouse.LOOT_SITES.size() - 1)
	get_window().title = "回声仓库 0.7 · 武器操作"
	world = Warehouse.new()
	add_child(world)
	world.build()
	cargo = RaidLoot.new(self)
	cargo.reset()
	stash_override = OS.get_environment("ECHO_TEST_STASH")
	stash = Stash.new() if stash_override.is_empty() else Stash.new(stash_override)
	overview = Camera3D.new()
	add_child(overview)
	overview.position = Vector3(8.6, 2.3, 10.5)
	overview.look_at(Vector3(2.2, 1.55, -1.1))
	hud = Interface.new()
	add_child(hud)
	hud.build(Warehouse.make_font())
	hud.play.connect(on_play)
	hud.inventory_drop.connect(func(slot: int) -> void: submit_action("drop_slot", slot))
	hud.inventory_close.connect(close_inventory)
	hud.stash_requested.connect(func() -> void: hud.show_stash(stash.counts()))
	hud.update_stash_summary(stash.counts())
	feedback = FireFx.new()
	add_child(feedback)
	build_markers()
	for sound in ["step", "shot", "confirm", "flash", "hit_ui", "down_ui"]:
		sound_bank[sound] = synth_sound(sound)
	for kit in Weapons.KITS:
		if not sound_bank.has(kit.sound):
			sound_bank[kit.sound] = synth_sound(kit.sound)
	multiplayer.peer_disconnected.connect(on_peer_disconnected)
	multiplayer.connected_to_server.connect(on_connected)
	multiplayer.connection_failed.connect(on_connection_failed)
	multiplayer.server_disconnected.connect(on_server_disconnected)
	if flags.has("--preview") or flags.has("--preview-handling") or flags.has("--smoke-handling") or flags.has("--smoke-solo") or flags.has("--smoke-ai") or flags.has("--smoke-roles") or flags.has("--smoke-weapons") or flags.has("--smoke-cargo") or flags.has("--smoke-range") or flags.has("--smoke-host") or flags.has("--smoke-client"):
		var qa: Node = load("res://qa.gd").new()
		add_child(qa)
		qa.run.call_deferred(self)


func on_play(which: String, role: int, address: String) -> void:
	if which == "back":
		return_to_menu("选择干员，开始下一局。")
		return
	if mode == "join":
		mode = "menu"
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	clear_round()
	mode = which
	close_inventory()
	host_role = role
	requested_role = role
	if which == "range":
		open_range()
		return
	if which == "join":
		var peer := ENetMultiplayerPeer.new()
		var host := address.strip_edges()
		var error := peer.create_client("127.0.0.1" if host.is_empty() else host, PORT)
		if error != OK:
			return_to_menu("连接地址无效。")
			return
		multiplayer.multiplayer_peer = peer
		hud.status.text = "正在连接房主…"
		return
	if which == "host":
		var peer := ENetMultiplayerPeer.new()
		if smoke_mode == "host":
			peer.set_bind_ip("127.0.0.1")
		var error := peer.create_server(PORT, 1)
		if error != OK:
			return_to_menu("开房失败。请检查是否已有窗口占用端口 %s。" % PORT)
			return
		multiplayer.multiplayer_peer = peer
	spawn_actor(1, role)
	setup_guards()
	if smoke_mode.is_empty():
		rotate_loot_site()
	started = which == "solo"
	open_game()
	if which == "host":
		notify("等待第二位干员。可在另一个窗口用 127.0.0.1 加入。", 7.0)
	else:
		notify("F 搜物资 · Tab 查看背包。信标在装卸区二楼。", 5.0)


func open_game() -> void:
	hud.show_game()
	hud.reticle.show()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_range() -> void:
	var actor := spawn_actor(1, Roles.SCENT)
	actor.position = Vector3(-8.85, 0.05, 9.38)
	range_choice = Weapons.SERVICE
	for at in [Vector3(-8.85, 0, 5.3), Vector3(-8.85, 0, -2.15), Vector3(-5.55, 0, 1.16)]:
		register_guard([at, at])
		guards.back().reset_wait = 0.0
	for cache in cargo.caches:
		cache.hide()
	started = true
	open_game()
	notify("射击靶场 · T 换枪，右键开镜，F10 返回整备", 5.0)


func return_to_menu(caption: String) -> void:
	mode = "menu"
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	clear_round()
	close_inventory()
	overview.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.layout.hide()
	hud.result.hide()
	hud.menu.show()
	hud.status.text = caption
	hud.update_stash_summary(stash.counts())


func clear_round() -> void:
	for actor in actors.values():
		actor.free()
	actors.clear()
	cargo.reset()
	latest_packs.clear()
	for view in guard_views:
		view.free()
	guard_views.clear()
	guards.clear()
	scent_trail.clear()
	for flash in flashes:
		flash.marker.free()
	flashes.clear()
	cues.clear()
	set_markers([])
	ping_mesh.hide()
	ping_time = 0.0
	finished = ""
	round_report = ""
	shots_fired = 0
	heard_shots.clear()
	carrier = 0
	remaining = DURATION
	elapsed = 0.0
	started = false
	send_tick = 0.0
	notice_left = 0.0
	extract_progress = 0.0
	extract_inside = 0
	extract_alive = 0
	evacuation_guard_called = false
	evacuation_guard_delay = -1.0
	receipt_key = "%x-%x-%x" % [Time.get_ticks_usec(), OS.get_process_id(), randi()]
	hud.shade.color.a = 0.0
	hud.flash_shade.color.a = 0.0
	world.set_gate(false)
	world.reset_armory()
	loot_position = Warehouse.LOOT
	update_loot_display()


func rotate_loot_site() -> void:
	loot_position = Warehouse.LOOT_SITES[loot_cursor]
	loot_cursor = (loot_cursor + 1) % Warehouse.LOOT_SITES.size()
	update_loot_display()


func spawn_actor(id: int, role: int) -> Operator:
	var actor := Operator.new()
	add_child(actor)
	actor.position = Warehouse.START + (Vector3(1.45, 0, 0) if id != 1 else Vector3.ZERO)
	actor.setup(world, role, id == multiplayer.get_unique_id())
	actors[id] = actor
	if latest_packs.has(id):
		actor.replace_pack(latest_packs[id])
	return actor


@rpc("any_peer", "call_remote", "reliable")
func select_network_role(role: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if mode != "host" or actors.has(id) or finished != "":
		return
	var chosen := clampi(role, 0, Roles.NAMES.size() - 1)
	if chosen == host_role:
		chosen = (chosen + 1) % Roles.NAMES.size()
	spawn_actor(id, chosen)
	if not started:
		for player_id in actors:
			actors[player_id].position = Warehouse.START + (Vector3(1.45, 0, 0) if player_id != 1 else Vector3.ZERO)
		started = true
	publish_loot()
	notify("两人到齐。先搜物资，再去装卸区找信标。", 4.0)


func on_peer_disconnected(id: int) -> void:
	if mode != "host" or not actors.has(id):
		return
	cargo.spill(actors[id])
	if carrier == id:
		loot_position = actors[id].position + Vector3.UP * 0.12
		carrier = 0
	for actor in actors.values():
		if actor.dragging == id:
			actor.dragging = 0
	actors[id].queue_free()
	actors.erase(id)
	publish_loot()
	notify("队友已离开。你可以继续撤离。", 4.0)


func on_connected() -> void:
	if mode == "join":
		hud.status.text = "已连接，正在同步行动…"
		select_network_role.rpc_id(1, requested_role)


func on_connection_failed() -> void:
	if mode == "join":
		return_to_menu("连接失败。请确认房主已开房、IP 可达。")


func on_server_disconnected() -> void:
	if mode == "join":
		return_to_menu("与房主的连接已断开。")


func setup_guards() -> void:
	var routes: Array = [
		[Vector3(4.45, 0, -1.9), Vector3(4.45, 0, 2.35), Vector3(4.45, 0, -1.9), Vector3(1.2, 0, -1.9)],
		[Vector3(3.15, 3.1, -8.0), Vector3(3.15, 3.1, -3.65), Vector3(3.15, 3.1, -8.0), Vector3(-4.3, 3.1, -8.0)],
		[Vector3(16.4, 0, -8.8), Vector3(16.4, 0, 4.2), Vector3(16.4, 0, -8.8), Vector3(21.7, 0, -8.8)],
		[Vector3(15.6, 3.1, -7.7), Vector3(23.4, 3.1, -7.7), Vector3(23.4, 3.1, -9.5), Vector3(23.4, 3.1, -7.7)]
	]
	for route in routes:
		register_guard(route)


func register_guard(route: Array) -> void:
	guards.append({"position": route[0], "yaw": 0.0, "health": 100, "route": route, "next": 1, "shot": 1.0, "step": 0.45, "alert": 0.0, "stun": 0.0, "listen": 0.0, "heard_at": Vector3.ZERO})
	add_guard_view()


func advance_evacuation_guard(delta: float) -> void:
	if evacuation_guard_delay < 0.0:
		return
	evacuation_guard_delay -= delta
	if evacuation_guard_delay <= 0.0:
		evacuation_guard_delay = -1.0
		register_guard([Vector3(1.4, 0, 10.2), Vector3(-4.2, 0, 10.2), Vector3(-4.4, 0, 7.25)])
		publish_event("evac_patrol", Warehouse.EXIT)


func add_guard_view() -> void:
	var guard := Node3D.new()
	add_child(guard)
	guard_views.append(guard)
	guard.hide()
	if mode == "range":
		build_range_target(guard)
		return
	world.box(guard, Vector3(0, 0.93, 0), Vector3(0.56, 0.65, 0.39), Color("8c5545"))
	world.box(guard, Vector3(0, 1.43, 0), Vector3(0.39, 0.33, 0.38), Color("4f4b45"))
	world.box(guard, Vector3(0, 1.47, -0.194), Vector3(0.34, 0.08, 0.045), Color("ff9b6f"), false, 1.5)
	world.box(guard, Vector3(-0.13, 0.30, 0), Vector3(0.18, 0.58, 0.26), Color("303b3f"))
	world.box(guard, Vector3(0.13, 0.30, 0), Vector3(0.18, 0.58, 0.26), Color("303b3f"))
	world.box(guard, Vector3(0.32, 0.93, -0.18), Vector3(0.11, 0.12, 0.43), Color("242d31"))


func build_range_target(target: Node3D) -> void:
	world.box(target, Vector3(0, 0.046, 0), Vector3(0.63, 0.092, 0.59), Color("333737"))
	for x in [-0.206, 0.206]:
		world.box(target, Vector3(x, 0.55, -0.085), Vector3(0.041, 1.02, 0.056), Color("4f5049"))
	world.box(target, Vector3(0, 1.033, 0), Vector3(0.52, 0.67, 0.059), Color("7a6851"))
	world.box(target, Vector3(0, 1.45, 0), Vector3(0.31, 0.23, 0.055), Color("7a6851"))
	world.box(target, Vector3(0, 1.045, 0.032), Vector3(0.474, 0.607, 0.008), Color("b3aa90"))
	world.box(target, Vector3(0, 1.449, 0.03), Vector3(0.275, 0.195, 0.008), Color("91856d"))
	for i in 4:
		var ring := MeshInstance3D.new()
		var circle := CylinderMesh.new()
		circle.top_radius = 0.190 - 0.045 * i
		circle.bottom_radius = circle.top_radius
		circle.height = 0.002
		circle.radial_segments = 40
		ring.mesh = circle
		ring.rotation.x = PI * 0.5
		ring.position = Vector3(0, 1.05, 0.038 + 0.002 * i)
		ring.material_override = world.material(Color("48473f") if i % 2 == 0 else Color("b3aa90"), 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		target.add_child(ring)


func _physics_process(delta: float) -> void:
	if mode == "menu" or finished != "":
		return
	var local := get_local()
	if local != null:
		local.input_frame = read_input(local)
		local.move_operator(delta, local.input_frame)
	if mode == "join":
		send_tick += delta
		if local != null and send_tick >= 1.0 / 30.0:
			send_tick = 0.0
			remote_input.rpc_id(1, local.input_frame)
		return
	if not started:
		return
	elapsed += delta
	if mode != "range":
		remaining = maxf(0, remaining - delta)
	for id in actors:
		var actor: Operator = actors[id]
		actor.carrying = carrier == id
		if actor != local:
			actor.input_timeout = maxf(0.0, actor.input_timeout - delta)
			if actor.input_timeout == 0.0:
				actor.input_frame = {}
			actor.move_operator(delta, actor.input_frame)
		advance_operator(id, actor, delta)
	advance_flashes(delta)
	advance_evacuation_guard(delta)
	if mode == "range":
		for target in guards:
			if target.health <= 0:
				target.reset_wait += delta
				if target.reset_wait >= 0.78:
					target.health = 100
					target.reset_wait = 0.0
	elif smoke_mode.is_empty() or smoke_mode == "ai":
		for index in range(guards.size()):
			advance_guard(index, delta)
	if mode != "range":
		check_end(delta)
	send_tick += delta
	if send_tick >= 0.055 or finished != "":
		send_tick = 0.0
		publish_state()


func read_input(actor: Operator) -> Dictionary:
	var frame := {"axis": Vector2.ZERO, "yaw": actor.rotation.y, "pitch": actor.view_pitch}
	if not smoke_mode.is_empty():
		return actor.input_frame.merged(frame)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return frame
	var horizontal := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var vertical := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	frame.axis = Vector2(horizontal, vertical).limit_length()
	frame.run = Input.is_physical_key_pressed(KEY_SHIFT)
	frame.jump = Input.is_physical_key_pressed(KEY_SPACE)
	frame.scan = Input.is_physical_key_pressed(KEY_Q)
	frame.breathe = Input.is_physical_key_pressed(KEY_X)
	frame.trigger = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	frame.aim = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	return frame


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or hud == null:
		return
	if event.physical_keycode == KEY_ESCAPE and hud.inventory.visible:
		close_inventory()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_TAB:
		if hud.inventory.visible:
			close_inventory()
		elif mode == "menu":
			hud.show_stash(stash.counts())
		elif finished == "" and get_local() != null:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			refresh_pack_view()
		get_viewport().set_input_as_handled()


func close_inventory() -> void:
	hud.inventory.hide()
	hud.inventory_view = ""
	if mode != "menu" and finished == "" and get_local() != null and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func refresh_pack_view() -> void:
	var local := get_local()
	if local != null:
		hud.show_pack(local.pack, local.total_load(), local.weight_limit(), local.carrying)


func _unhandled_input(event: InputEvent) -> void:
	if mode == "menu" or finished != "" or hud.inventory.visible:
		return
	var local := get_local()
	if local == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F10:
			return_to_menu("已返回整备。")
			return
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			notify("点击画面恢复操作  ·  F10 返回整备", 4.0)
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			match event.physical_keycode:
				KEY_F: submit_action("interact")
				KEY_R: submit_action("reload")
				KEY_G: submit_action("ping")
				KEY_V: submit_action("flash")
				KEY_B: submit_action("drop_beacon")
				KEY_T: submit_action("range_weapon")
				KEY_1: submit_action("slot_one")
				KEY_2: submit_action("slot_two")
				KEY_Q:
					if local.role == Roles.DASH:
						submit_action("dash_left" if Input.is_physical_key_pressed(KEY_A) else "dash_right")
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		local.adjust_view(event.screen_relative)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			submit_action("fire")


func get_local() -> Operator:
	return actors.get(multiplayer.get_unique_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func remote_input(frame: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if mode != "host" or not actors.has(id):
		return
	var axis: Vector2 = frame.get("axis", Vector2.ZERO) if frame.get("axis") is Vector2 else Vector2.ZERO
	if not axis.is_finite():
		axis = Vector2.ZERO
	var actor: Operator = actors[id]
	actor.input_timeout = 0.30
	apply_view(actor, frame.get("yaw", 0.0), frame.get("pitch", 0.0))
	actor.input_frame = {"axis": axis.limit_length(), "run": frame.get("run") == true, "jump": frame.get("jump") == true, "scan": frame.get("scan") == true, "breathe": frame.get("breathe") == true, "trigger": frame.get("trigger") == true, "aim": frame.get("aim") == true}


func apply_view(actor: Operator, yaw: Variant, pitch: Variant) -> void:
	if (yaw is float or yaw is int) and (pitch is float or pitch is int) and is_finite(yaw) and is_finite(pitch):
		actor.rotation.y = wrapf(yaw, -PI, PI)
		actor.view_pitch = clampf(pitch, -1.4, 1.4)


func advance_operator(id: int, actor: Operator, delta: float) -> void:
	actor.fire_wait = maxf(0.0, actor.fire_wait - delta)
	actor.stun = maxf(0.0, actor.stun - delta)
	actor.dash_cooldown = maxf(0.0, actor.dash_cooldown - delta)
	if actor.reload_time > 0.0:
		actor.reload_time = maxf(0.0, actor.reload_time - delta)
		if actor.reload_time == 0.0:
			var refill := mini(actor.magazine_capacity() - actor.ammo, actor.reserve)
			actor.ammo += refill
			actor.reserve -= refill
	if actor.hp <= 0:
		actor.dragging = 0
		actor.search_index = -1
		actor.search_left = 0.0
		cargo.spill(actor)
		if carrier == id:
			drop_beacon(actor)
		return
	cargo.advance_search(id, actor, delta)
	if Weapons.KITS[actor.weapon].auto and actor.input_frame.get("trigger", false):
		fire(id, actor)
	if actor.dragging != 0:
		advance_drag(actor, delta)
	actor.step_time = maxf(0.0, actor.step_time - delta)
	var noise := actor.noise_radius()
	if actor.step_time == 0.0 and noise > 0.0:
		actor.step_time = 0.36 if noise > 5.0 else 0.49
		publish_event("operator_step", actor.position + Vector3.UP * 0.18, Vector3(noise, 0, 0), id)
	if actor.role != Roles.SCENT:
		return
	var axis: Vector2 = actor.input_frame.get("axis", Vector2.ZERO)
	var resting: bool = actor.input_frame.get("breathe", false) and axis.length_squared() < 0.01 and not actor.input_frame.get("jump", false) and Vector2(actor.velocity.x, actor.velocity.z).length() < 0.25
	if resting and (actor.stress > 0.0 or actor.breathing > 0.0):
		actor.breathing += delta
		actor.checking = false
		if actor.breathing >= 3.0:
			actor.stress = 0.0
			actor.overloaded = false
			actor.breathing = 0.0
	else:
		actor.breathing = 0.0
		actor.checking = actor.input_frame.get("scan", false)
		if actor.checking and not actor.overloaded:
			actor.stress = minf(10.0, actor.stress + delta)
			if actor.stress >= 10.0:
				actor.overloaded = true
				publish_event("stress", actor.position)


func advance_drag(actor: Operator, delta: float) -> void:
	var target: Operator = actors.get(actor.dragging)
	if target == null or target.hp > 0 or actor.position.distance_to(target.position) > 3.3:
		actor.dragging = 0
		return
	var behind := Vector3(0, 0, 1.12).rotated(Vector3.UP, actor.rotation.y)
	target.move_and_collide((actor.position + behind - target.position).limit_length(delta * 5.3))


func downed_near(actor: Operator) -> int:
	for id in actors:
		var target: Operator = actors[id]
		if target != actor and target.hp <= 0 and target.position.distance_to(actor.position) < 2.05 and visible_between(actor.eye(), target.position + Vector3.UP * 0.4):
			return id
	return 0


func submit_action(action: String, parameter := 0) -> void:
	var actor := get_local()
	if actor == null:
		return
	if mode == "join":
		remote_action.rpc_id(1, action, actor.rotation.y, actor.view_pitch, parameter)
	else:
		handle_action(1, action, parameter)


@rpc("any_peer", "call_remote", "reliable")
func remote_action(action: String, yaw: float, pitch: float, parameter: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if mode == "host" and actors.has(id):
		apply_view(actors[id], yaw, pitch)
		handle_action(id, action, parameter)


func handle_action(id: int, action: String, parameter := 0) -> void:
	if not started or finished != "" or not actors.has(id):
		return
	var actor: Operator = actors[id]
	if actor.hp <= 0:
		return
	match action:
		"range_weapon":
			if mode == "range":
				range_choice = (range_choice + 1) % Weapons.KITS.size()
				var kit: Dictionary = Weapons.KITS[range_choice]
				if range_choice == Weapons.SERVICE:
					actor.holsters[0] = Vector3i(range_choice, kit.capacity, kit.reserve)
					actor.equip(0)
				else:
					actor.take_weapon(Vector3i(range_choice, kit.capacity, kit.reserve))
				notify("%s  ·  %s" % [kit.name, kit.summary], 2.6)
		"interact":
			if mode == "range":
				return
			if actor.role == Roles.HEAVY and actor.dragging != 0:
				actor.dragging = 0
			elif carrier == 0 and actor.position.distance_to(loot_position) < 2.05 and visible_between(actor.eye(), loot_position + Vector3.UP * 0.36):
				if actor.total_load() + Salvage.BEACON_WEIGHT <= actor.weight_limit():
					carrier = id
					actor.carrying = true
					actor.enforce_carry_weapon()
					if not evacuation_guard_called:
						evacuation_guard_called = true
						evacuation_guard_delay = 7.0
					update_loot_display()
					publish_event("pickup", actor.position)
				else:
					publish_event("pack_heavy", actor.position, Vector3.ZERO, id)
			elif actor.role == Roles.HEAVY and downed_near(actor) != 0:
				actor.dragging = downed_near(actor)
			elif not world.gate_open and actor.position.distance_to(Warehouse.GATE) < 2.35:
				if actor.role == Roles.STEALTH:
					publish_event("gate_denied", actor.position, Vector3.ZERO, id)
				else:
					world.set_gate(true)
					alert_near(actor.position, 10.0)
					publish_event("gate_open", Warehouse.GATE)
			else:
				var cache := cargo.closest(actor)
				if cache >= 0:
					cargo.interact(id, actor, cache)
				else:
					interact_armory(id, actor)
		"reload":
			if actor.reload_time == 0.0 and actor.equip_time <= Operator.READY_TIME and actor.ammo < actor.magazine_capacity() and actor.reserve > 0:
				actor.reload_time = Weapons.KITS[actor.weapon].reload
		"slot_one":
			actor.switch_weapon(0)
		"slot_two":
			if actor.alternate >= 0 and actor.hands_busy() and not Weapons.KITS[actor.alternate].one_hand:
				publish_event("carry_weapon", actor.position, Vector3.ZERO, id)
			else:
				actor.switch_weapon(1)
		"drop_slot":
			cargo.drop_slot(actor, parameter)
		"drop_beacon":
			if carrier == id:
				drop_beacon(actor)
		"fire":
			fire(id, actor)
		"dash_left", "dash_right":
			if actor.try_dash(-1.0 if action == "dash_left" else 1.0):
				publish_event("dash", actor.position, actor.dash_direction, id)
		"flash":
			if actor.flash_available:
				actor.flash_available = false
				throw_flash(actor)
		"ping":
			var eye := actor.eye()
			var surface := wall_hit(eye, eye + actor.forward() * 30.0)
			var mark: Vector3 = surface.get("position", eye + actor.forward() * 11.0)
			publish_event("ping", mark)


func drop_beacon(actor: Operator) -> void:
	carrier = 0
	actor.carrying = false
	loot_position = actor.position + Vector3.UP * 0.12
	update_loot_display()
	publish_event("beacon_down", loot_position)


func rack_near(actor: Operator) -> int:
	var nearest := 2.0
	var result := -1
	for index in range(world.armory.size()):
		var rack := world.armory[index]
		if rack.stock.x < 0:
			continue
		var distance := actor.position.distance_to(rack.at)
		if distance < nearest and visible_between(actor.eye(), rack.at + Vector3.UP * 1.04):
			nearest = distance
			result = index
	return result


func interact_armory(id: int, actor: Operator) -> void:
	var index := rack_near(actor)
	if index < 0:
		return
	var rack := world.armory[index]
	var stock: Vector3i = rack.stock
	if not actor.accepts_weapon(stock.x):
		publish_event("weapon_denied", rack.at, Vector3.ZERO, id)
		return
	var returned := actor.take_weapon(stock)
	actor.enforce_carry_weapon()
	world.set_rack(index, returned)
	publish_event("weapon_pickup", rack.at, Vector3.ZERO, id, stock.x)


func fire(id: int, actor: Operator) -> void:
	if actor.ammo == 0 or actor.fire_wait > 0 or actor.reload_time > 0 or actor.dash_time > 0 or actor.equip_time > Operator.READY_TIME:
		return
	if actor.hands_busy() and not Weapons.KITS[actor.weapon].one_hand:
		return
	actor.search_index = -1
	actor.search_left = 0.0
	var kit: Dictionary = Weapons.KITS[actor.weapon]
	var feel: Dictionary = Weapons.FEEL[actor.weapon]
	actor.ammo -= 1
	shots_fired += 1
	actor.fire_wait = kit.pause
	actor.breathing = 0.0
	var eye := actor.eye()
	var forward := actor.forward()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward).normalized()
	var first_impact := eye + forward * float(kit.reach)
	var surface_normal := Vector3.ZERO
	var damage_applied := false
	var down_confirmed := false
	var spread := float(kit.spread) * lerpf(feel.hip_spread, feel.aim_spread, actor.aim_amount)
	for index in range(kit.pellets):
		var offset: Vector2 = Weapons.PATTERN[index]
		if actor.weapon == Weapons.SMG:
			offset = Weapons.PATTERN[(actor.ammo % (Weapons.PATTERN.size() - 1)) + 1]
		var direction := (forward + (right * offset.x + up * offset.y) * spread).normalized()
		var trace := resolve_shot(eye, direction, kit.reach, kit.damage)
		if index == 0:
			first_impact = trace.impact
			surface_normal = trace.normal
		damage_applied = damage_applied or trace.hit
		down_confirmed = down_confirmed or trace.downed
	actor.add_weapon_recoil()
	publish_event("weapon_shot", eye, first_impact, id, actor.weapon)
	if damage_applied:
		publish_event("hit", first_impact, Vector3.ZERO, id, int(down_confirmed))
	elif surface_normal != Vector3.ZERO:
		publish_event("surface_hit", first_impact, surface_normal, id)
	alert_near(eye, kit.noise, true)


func resolve_shot(eye: Vector3, direction: Vector3, reach: float, damage: int) -> Dictionary:
	var ray_end := eye + direction * reach
	var wall := wall_hit(eye, ray_end)
	var impact: Vector3 = wall.get("position", ray_end)
	var length := eye.distance_to(impact)
	var hit_guard: Dictionary = {}
	for guard in guards:
		if guard.health <= 0:
			continue
		var center: Vector3 = guard.position + Vector3.UP * 1.0
		var along := (center - eye).dot(direction)
		var nearest := eye + direction * along
		if along > 0.0 and along < length and center.distance_to(nearest) < 0.58:
			hit_guard = guard
			length = along
			impact = nearest
	if not hit_guard.is_empty():
		hit_guard.health -= damage
		hit_guard.alert = 5.0
	return {"impact": impact, "hit": not hit_guard.is_empty(), "downed": not hit_guard.is_empty() and hit_guard.health <= 0, "normal": wall.get("normal", Vector3.ZERO) if hit_guard.is_empty() else Vector3.ZERO}


func throw_flash(actor: Operator) -> void:
	var from := actor.eye()
	var forward := actor.forward()
	var wall := wall_hit(from, from + forward * 9.0)
	var landing: Vector3 = wall.get("position", from + forward * 9.0)
	landing -= forward * 0.26
	var floor_hit := wall_hit(landing, landing - Vector3.UP * 4.0)
	landing = floor_hit.get("position", landing)
	landing.y += 0.25
	var marker := world.box(self, landing, Vector3(0.18, 0.25, 0.18), Color("ffc981"), false, 1.4)
	flashes.append({"position": landing, "timer": 0.72, "marker": marker})
	publish_event("flash_mark", landing)


func advance_flashes(delta: float) -> void:
	for index in range(flashes.size() - 1, -1, -1):
		var flash := flashes[index]
		flash.timer -= delta
		if flash.timer <= 0.0:
			flash.marker.queue_free()
			flashes.remove_at(index)
			detonate_flash(flash.position)


func detonate_flash(spot: Vector3) -> void:
	publish_event("flash", spot)
	for id in actors:
		var actor: Operator = actors[id]
		var dist := actor.eye().distance_to(spot)
		if actor.hp <= 0 or dist > 7.0:
			continue
		var can_see := visible_between(actor.eye(), spot)
		if actor.role != Roles.QUIET:
			actor.stun = 2.2 if can_see else 0.9
		if can_see:
			var scale := clampf(1.0 - dist / 9.0, 0.20, 0.84)
			publish_event("flash_hit", spot, Vector3(scale, 0, 0), id)
	for guard in guards:
		var eye: Vector3 = guard.position + Vector3.UP * 1.37
		if guard.health > 0 and eye.distance_to(spot) < 6.8 and visible_between(spot, eye):
			guard.stun = 3.2


func alert_near(spot: Vector3, radius: float, from_weapon := false) -> void:
	for index in range(guards.size()):
		var guard := guards[index]
		var delta: Vector3 = spot - guard.position
		if guard.health > 0 and delta.length() < radius:
			guard.alert = maxf(guard.alert, 2.0)
			guard.listen = 0.85
			guard.heard_at = spot
			if from_weapon:
				heard_shots[index] = true


func advance_guard(index: int, delta: float) -> void:
	var guard := guards[index]
	if guard.health <= 0:
		return
	if guard.stun > 0.0:
		guard.stun = maxf(0.0, guard.stun - delta)
		guard.shot = maxf(guard.shot, 0.35)
		return
	var pos: Vector3 = guard.position
	var facing := Vector3(0, 0, -1).rotated(Vector3.UP, guard.yaw)
	guard.alert = maxf(0.0, guard.alert - delta)
	guard.listen = maxf(0.0, guard.listen - delta)
	guard.shot = maxf(0.0, guard.shot - delta)
	var target: Operator
	var target_id := 0
	var nearest := 13.5
	for id in actors:
		var actor: Operator = actors[id]
		var toward := actor.position - pos
		if actor.hp <= 0 or toward.length() >= nearest:
			continue
		var can_see := visible_between(pos + Vector3.UP * 1.37, actor.eye())
		var hearing := actor.noise_radius() * (1.0 if can_see else 0.54)
		if absf(toward.y) < 1.5 and toward.length() < hearing:
			guard.alert = maxf(guard.alert, 1.3)
			guard.yaw = atan2(-toward.x, -toward.z)
		if can_see and (guard.alert > 0 or facing.dot(toward.normalized()) > 0.34):
			target = actor
			target_id = id
			nearest = toward.length()
	if target != null:
		var offset := target.position - pos
		guard.yaw = atan2(-offset.x, -offset.z)
		guard.alert = 2.2
		if guard.shot == 0.0:
			guard.shot = 1.35
			target.hp = maxi(0, target.hp - 17)
			publish_event("guard_shot", pos + Vector3.UP * 1.25, target.eye(), target_id)
			if target.hp == 0 and carrier == target_id:
				drop_beacon(target)
			if target.hp == 0:
				cargo.spill(target)
		return
	if guard.listen > 0.0:
		var direction: Vector3 = guard.heard_at - pos
		guard.yaw = atan2(-direction.x, -direction.z)
		return
	var goal: Vector3 = guard.route[guard.next]
	var to_goal := goal - pos
	if to_goal.length() < 0.12:
		guard.next = (guard.next + 1) % guard.route.size()
		return
	guard.yaw = atan2(-to_goal.x, -to_goal.z)
	guard.position = pos.move_toward(goal, 1.95 * delta)
	guard.step -= delta
	if guard.step <= 0.0:
		guard.step = 0.52
		add_step(index, guard.position)


func add_step(index: int, at: Vector3) -> void:
	scent_trail.append({"position": at, "time": elapsed, "guard": index})
	while not scent_trail.is_empty() and (elapsed - scent_trail.front().time > 17.0 or scent_trail.size() > 72):
		scent_trail.pop_front()
	publish_event("step", at + Vector3.UP * 0.18)


func at_exit(spot: Vector3) -> bool:
	var offset := spot - Warehouse.EXIT
	return absf(offset.x) < 1.89 and absf(offset.z) < 1.34 and absf(offset.y) < 0.6


func check_end(delta := 0.0) -> void:
	var alive := 0
	var in_exit := 0
	var injured_evacuated := false
	for actor in actors.values():
		if actor.hp > 0:
			alive += 1
			if at_exit(actor.position):
				in_exit += 1
		elif at_exit(actor.position):
			injured_evacuated = true
	extract_alive = alive
	extract_inside = in_exit
	if remaining <= 0.0:
		finish_round("撤离窗口已关闭")
	elif alive == 0:
		finish_round("回收小队失联")
	elif carrier != 0 and in_exit == alive:
		extract_progress = minf(Salvage.SECURE_TIME, extract_progress + delta)
		if extract_progress >= Salvage.SECURE_TIME:
			finish_round("信标与伤员已撤离 · 撤离成功" if injured_evacuated else "信标已回收 · 撤离成功", true)
	else:
		extract_progress = 0.0


func finish_round(caption: String, successful := false) -> void:
	finished = caption
	var seconds := floori(elapsed)
	round_report = "用时 %02d:%02d  ·  开火 %d 次  ·  %d 名守卫听到枪声" % [floori(seconds / 60.0), seconds % 60, shots_fired, heard_shots.size()]
	show_debrief(caption, round_report, receipt_key + "-1", extracted_items(1, successful), successful)
	if mode == "host":
		for id in multiplayer.get_peers():
			receive_ending.rpc_id(id, caption, round_report, "%s-%x" % [receipt_key, id], extracted_items(id, successful), successful)


func extracted_items(id: int, successful: bool) -> PackedInt32Array:
	var actor: Operator = actors.get(id)
	if successful and actor != null and actor.hp > 0 and at_exit(actor.position):
		return actor.pack.duplicate()
	return PackedInt32Array()


func show_debrief(caption: String, report: String, key: String, items: PackedInt32Array, successful: bool) -> void:
	var cargo_summary := "本局物资未入库"
	if successful:
		var save_status := OK
		if smoke_mode.is_empty() or not stash_override.is_empty():
			save_status = stash.record(key, items)
		if save_status == OK:
			cargo_summary = "已带回 %d 件战利品  ·  价值 %d" % [items.size(), Salvage.value(items)]
		else:
			cargo_summary = "仓库写入失败  ·  %s" % error_string(save_status)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_result(caption, report, cargo_summary)
	hud.update_stash_summary(stash.counts())


@rpc("authority", "call_remote", "reliable")
func receive_ending(caption: String, report: String, key: String, items: PackedInt32Array, successful: bool) -> void:
	if mode == "join" and finished == "":
		finished = caption
		round_report = report
		show_debrief(caption, report, key, items, successful)


func publish_loot() -> void:
	if mode == "host":
		var packs := {}
		for id in actors:
			packs[id] = actors[id].pack
		receive_loot.rpc(cargo.state(), packs)


@rpc("authority", "call_remote", "reliable")
func receive_loot(rows: Array, packs: Dictionary) -> void:
	if mode != "join":
		return
	cargo.apply_state(rows)
	latest_packs = packs
	for id in packs:
		if actors.has(id):
			actors[id].replace_pack(packs[id])


func wall_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query)


func visible_between(from: Vector3, to: Vector3) -> bool:
	return wall_hit(from, to).is_empty()


func clues_for(actor: Operator) -> Array:
	var out := []
	if actor == null or actor.hp <= 0:
		return out
	if actor.role == Roles.ECHO:
		for step in scent_trail:
			var pos: Vector3 = step.position
			if elapsed - step.time < 0.65 and actor.position.distance_to(pos) < 8.0:
				out.append([pos + Vector3.UP * 0.8, 0])
	elif actor.role == Roles.SCENT and actor.checking:
		for index in range(scent_trail.size() - 1, -1, -1):
			var step: Dictionary = scent_trail[index]
			var pos: Vector3 = step.position
			var radius := 4.0 if actor.overloaded else 14.0
			if actor.position.distance_to(pos) < radius and elapsed - step.time < 16.0 and (not actor.overloaded or absf(actor.position.y - pos.y) < 1.0):
				out.append([pos + Vector3.UP * 0.055, 1])
				if out.size() >= (2 if actor.overloaded else 32):
					break
	return out


func publish_state() -> void:
	var list := {}
	var guard_list := []
	for id in actors:
		var actor: Operator = actors[id]
		list[id] = [actor.role, actor.position, actor.rotation.y, actor.hp, actor.ammo, actor.reserve, actor.reload_time, actor.stress, actor.breathing, actor.overloaded, actor.checking, actor.stun, actor.dash_cooldown, actor.flash_available, actor.dragging, Vector3i(actor.weapon, actor.weapon_slot, actor.alternate), actor.search_left, actor.equip_time]
	for guard in guards:
		guard_list.append([guard.position, guard.yaw, guard.health])
	set_guard_views(guard_list)
	set_markers(clues_for(get_local()))
	update_loot_display()
	if mode == "host":
		var stock := world.armory_state()
		for id in multiplayer.get_peers():
			if not actors.has(id):
				continue
			var packed_clues := PackedVector3Array()
			for clue in clues_for(actors.get(id)):
				packed_clues.append(clue[0])
			var evacuation := Vector3(extract_progress, extract_inside, extract_alive)
			receive_state.rpc_id(id, list, guard_list, carrier, loot_position, remaining, world.gate_open, packed_clues, stock, evacuation)


@rpc("authority", "call_remote", "unreliable_ordered")
func receive_state(list: Dictionary, guard_list: Array, owner_id: int, position_of_loot: Vector3, time_left: float, opened: bool, received_cues: PackedVector3Array, stock: PackedInt32Array, evacuation: Vector3) -> void:
	if mode != "join":
		return
	for id in actors.keys():
		if not list.has(id):
			actors[id].queue_free()
			actors.erase(id)
	for id in list:
		var state: Array = list[id]
		var actor: Operator = actors[id] if actors.has(id) else spawn_actor(id, state[0])
		if id != multiplayer.get_unique_id():
			actor.position = state[1]
			actor.rotation.y = state[2]
		elif state[3] <= 0 or actor.position.distance_to(state[1]) > 0.90:
			actor.position = state[1]
			actor.velocity = Vector3.ZERO
		actor.hp = state[3]
		actor.ammo = state[4]
		actor.reserve = state[5]
		actor.reload_time = state[6]
		actor.stress = state[7]
		actor.breathing = state[8]
		actor.overloaded = state[9]
		actor.checking = state[10]
		actor.stun = state[11]
		actor.dash_cooldown = state[12]
		actor.flash_available = state[13]
		actor.dragging = state[14]
		var weapon_state: Vector3i = state[15]
		actor.apply_equipped_weapon(weapon_state.x, state[17] if state.size() > 17 else 0.0)
		actor.weapon_slot = weapon_state.y
		actor.alternate = weapon_state.z
		actor.search_left = state[16]
		actor.carrying = id == owner_id
	if not started and get_local() != null:
		started = true
		open_game()
		notify("你是%s。G 标记，F 交互。" % Roles.NAMES[get_local().role], 5.0)
	carrier = owner_id
	loot_position = position_of_loot
	remaining = time_left
	extract_progress = evacuation.x
	extract_inside = int(evacuation.y)
	extract_alive = int(evacuation.z)
	world.set_gate(opened)
	world.apply_armory_state(stock)
	set_guard_views(guard_list)
	var local := get_local()
	var labeled := []
	if local != null:
		for spot in received_cues:
			labeled.append([spot, local.role])
	set_markers(labeled)
	update_loot_display()


func set_guard_views(states: Array) -> void:
	while guard_views.size() < states.size():
		add_guard_view()
	for index in range(states.size()):
		guard_views[index].visible = states[index][2] > 0
		guard_views[index].position = states[index][0]
		guard_views[index].rotation.y = states[index][1]


func update_loot_display() -> void:
	world.loot_display.visible = carrier == 0
	world.loot_display.position = loot_position
	world.exit_light.light_energy = 2.0 if carrier != 0 else 0.92


func build_markers() -> void:
	echo_surface = StandardMaterial3D.new()
	echo_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	echo_surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	echo_surface.no_depth_test = true
	echo_surface.disable_fog = true
	echo_surface.albedo_color = Color("8cecf1a9")
	scent_surface = StandardMaterial3D.new()
	scent_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scent_surface.albedo_color = Color("ffc37d")
	for index in range(32):
		var dot := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radial_segments = 12
		shape.rings = 6
		dot.mesh = shape
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dot)
		dot.hide()
		cue_meshes.append(dot)
	ping_mesh = world.box(self, Vector3.ZERO, Vector3(0.19, 0.19, 0.19), Warehouse.TEAL, false, 1.1)
	ping_mesh.material_override = echo_surface
	ping_mesh.hide()


func set_markers(markers: Array) -> void:
	cues = markers
	for index in range(cue_meshes.size()):
		var dot := cue_meshes[index]
		dot.visible = index < markers.size()
		if dot.visible:
			var marker: Array = markers[index]
			dot.position = marker[0]
			dot.material_override = echo_surface if marker[1] == 0 else scent_surface
			dot.scale = Vector3(0.38, 0.55, 0.38) if marker[1] == 0 else Vector3(0.23, 0.08, 0.28) * maxf(0.45, 1.0 - index / 54.0)


func publish_event(event: String, spot: Vector3, toward := Vector3.ZERO, id := 0, detail := 0) -> void:
	receive_event(event, spot, toward, id, detail)
	if mode == "host":
		receive_event.rpc(event, spot, toward, id, detail)


@rpc("authority", "call_remote", "reliable")
func receive_event(event: String, spot: Vector3, toward: Vector3, id: int, detail: int) -> void:
	var local := get_local()
	match event:
		"step", "operator_step":
			var obstructed := local != null and not visible_between(local.eye(), spot)
			var volume := -17.0 if obstructed else -7.0
			if event == "operator_step":
				volume -= 9.0 if toward.x < 3.0 else 5.0
			sound_at("step", spot, volume)
		"guard_shot":
			sound_at("shot", spot, -12.0)
			draw_tracer(spot, toward, Color("f6b479"))
			if id == multiplayer.get_unique_id() and local != null:
				hud.shade.color.a = 0.24
		"weapon_shot":
			var kit: Dictionary = Weapons.KITS[detail]
			sound_at(kit.sound, spot, -16.0 if detail == Weapons.HUSH else -7.0)
			var face := (toward - spot).normalized()
			var muzzle := spot + face * 0.50 - Vector3.UP * 0.12
			if id == multiplayer.get_unique_id() and local != null:
				if is_instance_valid(local.weapon_model):
					muzzle = local.weapon_model.to_global(Weapons.local_muzzle(detail))
				if mode == "join":
					local.add_weapon_recoil()
			feedback.muzzle(muzzle, Weapons.FEEL[detail].flash)
			if detail != Weapons.HUSH:
				draw_tracer(muzzle, toward, kit.tint.darkened(0.21))
		"surface_hit":
			feedback.impact(spot, toward, Color("d6bb91"))
		"weapon_pickup":
			if id == multiplayer.get_unique_id():
				notify("已拾取%s · 1 / 2 切换" % Weapons.KITS[detail].name, 3.5)
				sound_at("confirm", spot, -8.0)
		"weapon_denied":
			if id == multiplayer.get_unique_id():
				notify("飞步只能使用单手武器。入口附近有低噪手枪。", 3.5)
		"hit":
			if id == multiplayer.get_unique_id():
				hud.mark_hit(detail == 1)
				local_feedback_sound("down_ui" if detail == 1 else "hit_ui")
		"pickup":
			notify("信标已取回。携带者使用手枪，队友掩护。B 可放下交接。", 5.0)
			sound_at("confirm", spot, -9.0)
		"loot_open":
			if id == multiplayer.get_unique_id():
				notify("物资箱已开启，再按 F 取一件。", 2.4)
		"loot_take":
			if id == multiplayer.get_unique_id():
				notify("已装入背包  ·  %s" % Salvage.GOODS[detail].name, 2.2)
		"pack_full", "pack_heavy", "carry_weapon":
			if id == multiplayer.get_unique_id():
				match event:
					"pack_full": notify("背包已满。Tab 放下物资，或让队友拾取。", 3.5)
					"pack_heavy": notify("超过负重上限。Tab 卸下一件，或请队友带走。", 3.5)
					"carry_weapon": notify("负重占用双手。可使用手枪，或先卸下物资。", 3.5)
		"beacon_down":
			notify("信标已放在地上。注意重新拾取。", 3.0)
		"evac_patrol":
			notify("入口发现增援。撤离时留人掩护。", 4.0)
		"stress":
			notify("嗅迹 · 我快跟丢了，需要调息。", 3.0)
		"gate_open":
			world.set_gate(true)
			notify("口令已通过，装卸区声控门开启。", 3.0)
			sound_at("confirm", spot, -4.0)
		"gate_denied":
			if id == multiplayer.get_unique_id():
				notify("潜行无法发出口令。请叫队友代开，或绕北侧检修通道。", 4.0)
		"dash":
			if mode == "join" and id == multiplayer.get_unique_id() and local != null:
				local.dash_direction = toward
				local.dash_time = 0.17
		"flash_mark":
			if mode == "join":
				var marker := world.box(self, spot, Vector3(0.18, 0.25, 0.18), Color("ffc981"), false, 1.4)
				get_tree().create_timer(0.72).timeout.connect(marker.queue_free)
		"flash":
			sound_at("flash", spot, -7.0)
		"flash_hit":
			if id == multiplayer.get_unique_id():
				hud.flash_shade.color.a = toward.x
		"ping":
			ping_mesh.position = spot
			ping_mesh.show()
			ping_time = 5.0


func sound_at(which: String, at: Vector3, volume: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var local := get_local()
	if local != null and not can_hear(local.role, which):
		return
	if local != null and local.stun > 0.0:
		volume -= 18.0
	var audio := AudioStreamPlayer3D.new()
	audio.stream = sound_bank[which]
	audio.position = at
	audio.volume_db = volume
	audio.max_distance = 23.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


func can_hear(role: int, which: String) -> bool:
	return role != Roles.QUIET or which == "confirm"


func local_feedback_sound(which: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = sound_bank[which]
	audio.volume_db = -13.0 if which == "hit_ui" else -10.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


func synth_sound(which: String) -> AudioStreamWAV:
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_8_BITS
	audio.mix_rate = 22050
	var seconds := 0.095 if which == "step" else 0.22
	var sample_count := int(audio.mix_rate * seconds)
	var data := PackedByteArray()
	data.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4012
	for index in range(sample_count):
		var t := float(index) / audio.mix_rate
		var signal_value := 0.0
		match which:
			"step": signal_value = (sin(t * TAU * 92.0) * 0.75 + rng.randf_range(-0.25, 0.25)) * exp(-30.0 * t)
			"shot": signal_value = (sin(t * TAU * 114.0) * 0.42 + rng.randf_range(-0.88, 0.88)) * exp(-24.0 * t)
			"shot_smg": signal_value = (sin(t * TAU * 158.0) * 0.3 + rng.randf_range(-0.8, 0.8)) * exp(-56.0 * t)
			"shot_scatter": signal_value = (sin(t * TAU * 63.0) * 0.64 + rng.randf_range(-0.85, 0.85)) * exp(-15.0 * t)
			"shot_carbine": signal_value = (sin(t * TAU * 94.0) * 0.53 + rng.randf_range(-0.99, 0.99)) * exp(-20.0 * t)
			"shot_hush": signal_value = (sin(t * TAU * 201.0) * 0.52 + rng.randf_range(-0.46, 0.46)) * exp(-71.0 * t)
			"confirm": signal_value = sin(t * TAU * (505.0 if t < 0.11 else 715.0)) * sin(t / seconds * PI) * 0.42
			"flash": signal_value = rng.randf_range(-0.95, 0.95) * exp(-28.0 * t)
			"hit_ui": signal_value = sin(t * TAU * 1190.0) * exp(-78.0 * t) * 0.45
			"down_ui": signal_value = (sin(t * TAU * 770.0) * 0.55 + sin(t * TAU * 340.0) * 0.45) * exp(-31.0 * t) * 0.50
		data[index] = int(clampf(signal_value, -1, 1) * 118.0) & 255
	audio.data = data
	return audio


func draw_tracer(from: Vector3, to: Vector3, tint: Color) -> void:
	var length := from.distance_to(to)
	if length < 0.03:
		return
	var beam := world.box(self, (from + to) * 0.5, Vector3(0.019, 0.019, length), tint, false, 0.9)
	var up := Vector3.RIGHT if absf((from - to).normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	beam.look_at(to, up)
	get_tree().create_timer(0.075).timeout.connect(beam.queue_free)


func notify(caption: String, seconds: float) -> void:
	hud.message.text = caption
	notice_left = seconds


func _process(delta: float) -> void:
	if hud == null or mode == "menu":
		return
	var local := get_local()
	if local == null:
		return
	notice_left = maxf(0.0, notice_left - delta)
	hud.message.visible = notice_left > 0.0
	hud.shade.color.a = move_toward(hud.shade.color.a, 0.0, delta * 0.78)
	hud.flash_shade.color.a = move_toward(hud.flash_shade.color.a, 0.0, delta * 0.92)
	ping_time = maxf(0.0, ping_time - delta)
	ping_mesh.visible = ping_time > 0.0
	hud.role_text.text = "%s  /  %s" % [Roles.NAMES[local.role], Roles.SPECIALTIES[local.role]]
	hud.role_text.add_theme_color_override("font_color", Roles.COLORS[local.role])
	if finished == "" and local.hp > 0:
		hud.combat_hud(delta, local.aim_amount, Weapons.FEEL[local.weapon].dot)
	var seconds := ceili(remaining)
	hud.timer.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	hud.mission.text = "回入口集合撤离" if carrier != 0 else "搜两处货台 · 装卸区二楼"
	if carrier == 0 and loot_position not in Warehouse.LOOT_SITES:
		hud.mission.text = "信标掉落 · 重新拾取"
	if mode == "range":
		hud.mission.text = "武器靶场 · T 循环换枪"
		hud.timer.text = "靶场"
		hud.role_text.text = Weapons.KITS[local.weapon].name
		hud.role_text.add_theme_color_override("font_color", Weapons.KITS[local.weapon].tint)
	hud.partner_text.text = "单人训练   ·   G 标记" if mode == "solo" else "等待第二位干员   ·   F10 返回整备"
	if mode == "range":
		hud.partner_text.text = "右键开镜 · F10 返回整备"
	for id in actors:
		actors[id].body_model.rotation.x = PI * 0.5 if actors[id].hp <= 0 else 0.0
		if id != multiplayer.get_unique_id():
			var teammate: Operator = actors[id]
			var assignment := "倒地" if teammate.hp <= 0 else ("背信标" if teammate.carrying else ("重载" if teammate.hands_busy() else "可掩护"))
			hud.partner_text.text = "%s  ·  %s  ·  %d kg" % [Roles.NAMES[teammate.role], assignment, teammate.total_load()]
	hud.health.text = "体力  %03d" % local.hp
	hud.health.modulate = Interface.RED if local.hp < 35 else Color.WHITE
	hud.ammo.text = ("装填中" if local.reload_time > 0.0 else "%02d / %02d" % [local.ammo, local.reserve])
	hud.weapon_name.text = Weapons.KITS[local.weapon].name
	hud.weapon_name.add_theme_color_override("font_color", Weapons.KITS[local.weapon].tint)
	hud.weapon_slots.text = "1 勤务手枪    2 %s" % ("空槽" if local.alternate < 0 else Weapons.KITS[local.alternate].name)
	hud.controls_line.text = "左键射击   R 装填   F 交互   1/2 切换   " + ("V 震撼弹 ×1" if local.flash_available else "震撼弹已用")
	hud.tracking.text = role_readout(local)
	hud.pack_line.text = "TAB 背包  %d/%d  ·  %d/%d kg  ·  %s" % [local.pack.size(), Salvage.SLOTS, local.total_load(), local.weight_limit(), "B 交接信标" if local.carrying else "%d 价值" % Salvage.value(local.pack)]
	if hud.inventory_view == "pack":
		refresh_pack_view()
	if finished == "" and carrier != 0 and (extract_progress > 0.0 or at_exit(local.position)):
		var caption := "撤离确认  %.1f 秒" % maxf(0, Salvage.SECURE_TIME - extract_progress) if extract_progress > 0 else "等待队员进入撤离区  %d/%d" % [extract_inside, extract_alive]
		hud.set_extraction(extract_progress, caption)
	else:
		hud.set_extraction(0, "")
	for rack in world.armory:
		var range_to_rack := local.position.distance_to(rack.at)
		rack.sign.visible = range_to_rack > 2.0 and range_to_rack < 13.0
	for cache in cargo.caches:
		var cache_distance := local.position.distance_to(cache.position)
		cache.sign.visible = cache_distance > 2.0 and cache_distance < 11.0
	if mode == "range":
		hud.tracking.text = Weapons.KITS[local.weapon].summary
		hud.hint.text = ""
		return
	if local.hp <= 0:
		hud.hint.text = "已倒地 · 背包物资掉落，队友可回收"
	elif not started:
		hud.hint.text = "等待队友加入"
	elif finished != "":
		hud.hint.text = ""
	elif local.dragging != 0:
		hud.hint.text = "[ F ]  放开倒地队友"
	elif local.search_left > 0.0:
		hud.hint.text = "搜索中  %.1f 秒   ·   保持站定" % local.search_left
	elif carrier == 0 and local.position.distance_to(loot_position) < 2.05:
		hud.hint.text = "[ F ]  回收信标箱"
	elif local.role == Roles.HEAVY and downed_near(local) != 0:
		hud.hint.text = "[ F ]  拖行倒地队友"
	elif not world.gate_open and local.position.distance_to(Warehouse.GATE) < 2.35:
		hud.hint.text = "声控门  ·  请队友代开，或走北侧检修通道" if local.role == Roles.STEALTH else "[ F ]  发出口令并开门"
	else:
		hud.hint.text = gear_hint(local)


func gear_hint(local: Operator) -> String:
	var cache_index := cargo.closest(local)
	if cache_index >= 0:
		var cache = cargo.caches[cache_index]
		if not cache.opened:
			return "[ F ]  搜索封存物资箱"
		var item: Dictionary = Salvage.GOODS[cache.items[0]]
		return "[ F ]  %s  ·  %d kg  ·  价值 %d" % [item.name, item.mass, item.value]
	var index := rack_near(local)
	if index < 0:
		return ""
	var stock: Vector3i = world.armory[index].stock
	var kit: Dictionary = Weapons.KITS[stock.x]
	if not local.accepts_weapon(stock.x):
		return "%s  ·  飞步仅可装备单手武器" % kit.name
	var verb := "拾取" if local.alternate < 0 else "替换副槽"
	return "[ F ]  %s%s  ·  %s" % [verb, kit.name, kit.summary]


func role_readout(local: Operator) -> String:
	if local.stun > 0.0:
		return "震撼中 · 行动变慢  %.1f 秒" % local.stun
	match local.role:
		Roles.ECHO: return "远视受限，近处响动会留下回声"
		Roles.SCENT:
			if local.breathing > 0.0:
				return "调息中   %.1f / 3.0 秒" % local.breathing
			if local.overloaded:
				return "头痛 · 线索变弱   停下按住 X 调息"
			return "按住 Q 追踪  /  负荷 %d%%\n停下按住 X 调息" % int(local.stress * 10.0)
		Roles.QUIET: return "环境音静默 · 免疫震撼迟滞"
		Roles.HEAVY: return "负重稳定 · 靠近倒地队友按 F 拖行"
		Roles.DASH:
			if local.carrying:
				return "携带信标箱 · 侧闪暂停"
			return "侧闪冷却 %.1f 秒" % local.dash_cooldown if local.dash_cooldown > 0.0 else "Q 右闪  /  A + Q 左闪"
		Roles.STEALTH: return "脚步轻 · 声控门需要协助"
	return ""
