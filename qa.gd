extends Node

const Warehouse = preload("res://warehouse.gd")
const Operator = preload("res://operator.gd")
const Roles = preload("res://roles.gd")
const Weapons = preload("res://weapons.gd")
const Salvage = preload("res://salvage.gd")
var errors := 0
var game: Node3D


func run(instance: Node3D) -> void:
	game = instance
	var args := OS.get_cmdline_user_args()
	if args.has("--preview"):
		await preview()
	elif args.has("--preview-handling"):
		await preview_handling()
	elif args.has("--smoke-handling"):
		await smoke_handling()
	elif args.has("--smoke-solo"):
		await solo()
	elif args.has("--smoke-ai"):
		await guard_ai()
	elif args.has("--smoke-roles"):
		await roles_and_map()
	elif args.has("--smoke-weapons"):
		await weapons_and_loop()
	elif args.has("--smoke-cargo"):
		await cargo_and_extraction()
	elif args.has("--smoke-range"):
		await range_feel()
	elif args.has("--smoke-host"):
		await network_host()
	elif args.has("--smoke-client"):
		await network_client()
	print("QA COMPLETE · %d errors" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func frames(count: int) -> void:
	for index in range(count):
		await get_tree().physics_frame


func check(condition: bool, caption: String) -> void:
	if condition:
		print("PASS ", caption)
	else:
		errors += 1
		printerr("FAIL ", caption)


func solo() -> void:
	game.smoke_mode = "solo"
	game.on_play("solo", 1, "")
	await frames(12)
	var actor: CharacterBody3D = game.get_local()
	check(actor != null and actor.is_on_floor(), "player spawns on warehouse floor")
	if actor == null:
		return
	actor.position = Vector3(7.12, 0.05, 3.7)
	actor.input_frame = {"axis": Vector2(0, -1)}
	await frames(132)
	actor.input_frame = {}
	check(actor.position.y > 3.00 and actor.position.y < 3.25, "FPS player can walk up the stairs: %s" % actor.position)
	actor.position = Vector3(-5.5, 0.06, 8.5)
	actor.rotation.y = 0.0
	actor.view_pitch = -0.13
	game.guards[0].position = Vector3(-5.5, 0, 4.6)
	await frames(18)
	game.handle_action(1, "fire")
	check(game.guards[0].health == 42 and actor.ammo == 7, "fire registers a single guard hit")
	await frames(22)
	game.handle_action(1, "fire")
	check(game.guards[0].health <= 0 and actor.ammo == 6, "guard goes down after two hits")
	game.handle_action(1, "reload")
	await frames(75)
	check(actor.ammo == 8 and actor.reserve == 22, "reload transfers reserve rounds")
	game.add_step(1, actor.position + Vector3(0, 0, -3.4))
	actor.input_frame = {"scan": true}
	await frames(10)
	check(game.cues.size() > 0 and game.cues[0][1] == 1, "scent tracker renders a scent clue")
	actor.stress = 9.9
	await frames(12)
	check(actor.overloaded, "continuous scan causes overload")
	actor.input_frame = {"breathe": true}
	await frames(188)
	check(actor.stress == 0.0 and not actor.overloaded, "three seconds of stationary breathing clears overload")
	actor.input_frame = {}
	actor.position = Warehouse.LOOT + Vector3(0, -0.18, 1.05)
	await frames(16)
	game.handle_action(1, "interact")
	check(game.carrier == 1, "loot interaction in range transfers the beacon")
	actor.position = Warehouse.EXIT + Vector3.UP * 0.05
	await frames(318)
	check(game.finished.contains("撤离成功"), "solo round can be completed")
	check(game.round_report.contains("开火 2 次"), "debrief reports shots from a completed raid")


func guard_ai() -> void:
	game.smoke_mode = "ai"
	game.on_play("solo", 0, "")
	await frames(65)
	var guard: Dictionary = game.guards[0]
	check(guard.position.z > -0.8 and game.scent_trail.size() > 0, "guard patrol moves and leaves footsteps")
	var actor: CharacterBody3D = game.get_local()
	actor.position = guard.position + Vector3(0, 0.03, 2.35)
	await frames(88)
	check(actor.hp > 0 and actor.hp < 100, "visible player takes fire from active guard")


func prepare_role(role: int) -> Operator:
	game.on_play("solo", role, "")
	await frames(14)
	return game.get_local()


func roles_and_map() -> void:
	game.smoke_mode = "roles"
	check(game.hud.role_buttons.size() == 6, "menu shows all six operators")
	var echo := await prepare_role(Roles.ECHO)
	check(echo.camera.environment != null and echo.camera.environment.fog_enabled and is_equal_approx(echo.camera.environment.fog_depth_begin, 3.6) and not game.world.environment.fog_enabled, "Echo has personal distance fog while the shared level stays clear")
	var quiet := await prepare_role(Roles.QUIET)
	check(quiet.camera.environment == null and not game.can_hear(Roles.QUIET, "step") and not game.can_hear(Roles.QUIET, "shot"), "Quiet has normal vision and muted environmental sound")
	quiet.view_pitch = -0.68
	game.handle_action(1, "flash")
	check(not quiet.flash_available and game.flashes.size() == 1, "V ability consumes the flash charge and arms a timed flash")
	await frames(48)
	check(quiet.stun == 0.0 and game.hud.flash_shade.color.a > 0.0, "Quiet keeps mobility but receives the visible flash")
	game.detonate_flash(game.guards[0].position + Vector3(0, 0.5, 0.8))
	check(game.guards[0].stun > 3.0, "flash interrupts a nearby exposed guard")
	var regular := await prepare_role(Roles.SCENT)
	game.detonate_flash(regular.position + Vector3(0, 0.3, -1.4))
	check(regular.stun > 2.0 and regular.movement_speed(true) < 5.0, "normal role is slowed by a visible flash")
	var unladen_speed := regular.movement_speed(true)
	regular.stun = 0.0
	regular.carrying = true
	check(regular.movement_speed(true) < 4.5 and unladen_speed < 5.0, "normal role is also slowed while carrying the beacon")
	var heavy := await prepare_role(Roles.HEAVY)
	var heavy_speed := heavy.movement_speed(true)
	game.carrier = 1
	heavy.carrying = true
	check(heavy_speed < 6.6 and is_equal_approx(heavy_speed, heavy.movement_speed(true)), "Heavy moves slower unladen and preserves speed with cargo")
	game.carrier = 0
	heavy.carrying = false
	heavy.position = Warehouse.EXIT + Vector3(0, 0.06, 2.3)
	var downed: Operator = game.spawn_actor(2, Roles.QUIET)
	downed.hp = 0
	downed.position = heavy.position + Vector3(0.4, 0.0, 0.6)
	await frames(8)
	game.handle_action(1, "interact")
	check(heavy.dragging == 2, "Heavy can grab a downed teammate")
	heavy.input_frame = {"axis": Vector2(0, -1)}
	await frames(74)
	heavy.input_frame = {}
	await frames(28)
	check(game.at_exit(downed.position), "Heavy drags a downed teammate into extraction")
	game.carrier = 1
	await frames(316)
	check(game.finished.contains("伤员"), "extraction records the recovered teammate")
	var dash := await prepare_role(Roles.DASH)
	var before := dash.position.x
	game.handle_action(1, "dash_right")
	await frames(20)
	check(dash.position.x > before + 2.0 and dash.dash_cooldown > 3.0, "Dash moves sideways and enters cooldown")
	check(dash.ammo == 6 and dash.movement_speed(true) > 7.0, "Dash has the light weapon and faster sprint")
	dash.dash_cooldown = 0.0
	game.carrier = 1
	dash.carrying = true
	game.handle_action(1, "dash_right")
	check(dash.dash_time == 0.0 and dash.movement_speed(true) < 4.5, "carrying blocks Dash and removes the speed bonus")
	var stealth := await prepare_role(Roles.STEALTH)
	stealth.position = Vector3(8.55, 0.045, 6.35)
	await frames(12)
	game.handle_action(1, "interact")
	check(not game.world.gate_open and not game.visible_between(stealth.eye(), Vector3(12, 1.6, 6.35)), "Stealth cannot activate the closed voice gate")
	stealth.input_frame = {"axis": Vector2(1, 0), "run": true}
	await frames(10)
	check(stealth.noise_radius() > 0.0 and stealth.noise_radius() <= 2.8, "Stealth footsteps have a smaller detection radius")
	stealth.input_frame = {}
	stealth.position = Vector3(8.4, 0.04, -8.0)
	stealth.velocity = Vector3.ZERO
	stealth.input_frame = {"axis": Vector2(1, 0)}
	await frames(56)
	check(stealth.position.x > 11.4 and not game.world.gate_open, "ground maintenance route bypasses the voice gate")
	stealth.position = Vector3(8.4, 3.12, -8.0)
	stealth.velocity = Vector3.ZERO
	await frames(56)
	check(stealth.position.x > 11.4 and stealth.position.y > 3.0, "upstairs connecting bridge leads into the annex")
	stealth.position = Vector3(21.3, 0.05, 3.7)
	stealth.velocity = Vector3.ZERO
	stealth.input_frame = {"axis": Vector2(0, -1)}
	await frames(132)
	check(stealth.position.y > 3.0, "annex east stair is walkable")
	var gate_operator := await prepare_role(Roles.HEAVY)
	gate_operator.position = Vector3(8.55, 0.04, 6.35)
	await frames(10)
	game.handle_action(1, "interact")
	await frames(4)
	check(game.world.gate_open and game.visible_between(gate_operator.eye(), Vector3(12, 1.6, 6.35)), "eligible role opens the voice gate and removes its collider")


func approach_rack(actor: Operator, index: int) -> void:
	actor.position = game.world.armory[index].at + Vector3(0, 0.035, 1.15)
	actor.velocity = Vector3.ZERO
	await frames(8)


func aim_guard(actor: Operator, guard_index: int, spacing: float) -> void:
	actor.position = Vector3(-5.7, 0.04, 8.4)
	actor.velocity = Vector3.ZERO
	actor.rotation.y = 0
	actor.view_pitch = -atan(0.61 / spacing)
	game.guards[guard_index].position = Vector3(-5.7, 0, 8.4 - spacing)
	game.guards[guard_index].health = 100
	await frames(9)


func weapons_and_loop() -> void:
	game.smoke_mode = "weapons"
	var actor := await prepare_role(Roles.SCENT)
	check(game.world.armory.size() == 4 and Weapons.KITS.size() == 5 and actor.weapon == Weapons.SERVICE, "four field weapons and one starting pistol")
	await approach_rack(actor, 1)
	game.handle_action(1, "interact")
	check(actor.weapon == Weapons.SMG and actor.ammo == 18 and game.world.armory[1].stock.x < 0, "SMG pickup equips the weapon and empties the rack")
	actor.input_frame = {"trigger": true}
	await frames(42)
	actor.input_frame = {}
	var remaining_smg := actor.ammo
	check(remaining_smg > 0 and remaining_smg < 15, "holding the trigger consumes several SMG rounds")
	game.handle_action(1, "slot_one")
	check(actor.weapon == Weapons.SERVICE and actor.ammo == 8, "switching back restores the original pistol magazine")
	game.handle_action(1, "slot_two")
	check(actor.weapon == Weapons.SMG and actor.ammo == remaining_smg, "switching preserves SMG ammo")
	await approach_rack(actor, 3)
	game.handle_action(1, "interact")
	check(actor.weapon == Weapons.CARBINE and game.world.armory[3].stock == Vector3i(Weapons.SMG, remaining_smg, 36), "swapping stocks the previous weapon with its actual remaining ammo")
	actor.input_frame = {"aim": true}
	await frames(32)
	check(actor.camera.fov < 60, "carbine aimed view zooms in")
	actor.input_frame = {}
	await aim_guard(actor, 0, 4.5)
	game.handle_action(1, "fire")
	check(actor.ammo == 4 and game.guards[0].health == 12, "carbine lands its distinct single-shot damage")
	game.handle_action(1, "reload")
	await frames(110)
	check(actor.ammo == 5 and actor.reserve == 9, "carbine reload uses its own capacity and reserve")
	await approach_rack(actor, 2)
	game.handle_action(1, "interact")
	await frames(15)
	await aim_guard(actor, 0, 2.5)
	game.handle_action(1, "fire")
	check(actor.weapon == Weapons.SCATTER and actor.ammo == 3 and game.guards[0].health <= 0, "scatter uses one shell and lands multiple close-range pellets")
	var dash := await prepare_role(Roles.DASH)
	await approach_rack(dash, 1)
	game.handle_action(1, "interact")
	check(dash.weapon == Weapons.SERVICE and game.world.armory[1].stock.x == Weapons.SMG, "Dash cannot take two-handed weapons")
	await approach_rack(dash, 0)
	game.handle_action(1, "interact")
	check(dash.weapon == Weapons.HUSH and dash.ammo == 7, "Dash can equip the low-noise sidearm")
	await frames(22)
	for guard in game.guards:
		guard.health = 0
	game.guards[0].health = 100
	game.guards[0].position = dash.position + Vector3(7.0, 0, 0)
	game.handle_action(1, "fire")
	check(game.heard_shots.is_empty(), "low-noise sidearm does not alert a guard seven units away")
	await frames(23)
	game.handle_action(1, "slot_one")
	await frames(21)
	game.handle_action(1, "fire")
	check(game.heard_shots.size() == 1, "service pistol alerts the same guard from that position")
	game.rotate_loot_site()
	var site_a: Vector3 = game.loot_position
	game.rotate_loot_site()
	var site_b: Vector3 = game.loot_position
	check(site_a != site_b and site_a in Warehouse.LOOT_SITES and site_b in Warehouse.LOOT_SITES, "successive raids rotate between both cargo platforms")
	for site in Warehouse.LOOT_SITES:
		game.loot_position = site
		game.carrier = 0
		dash.position = site + Vector3(0, -0.14, 1.06)
		dash.velocity = Vector3.ZERO
		await frames(11)
		game.handle_action(1, "interact")
		check(game.carrier == 1, "beacon can be collected at %s" % site)
	dash.position = Warehouse.EXIT + Vector3.UP * 0.05
	await frames(318)
	check(game.finished.contains("撤离成功") and game.round_report.contains("开火 2 次") and game.round_report.contains("1 名守卫"), "raid records extraction and the consequence of both firing choices")


func cargo_and_extraction() -> void:
	game.smoke_mode = "cargo"
	var carrier_op := await prepare_role(Roles.HEAVY)
	var pack_cache = game.cargo.caches[0]
	var approach: Vector3 = pack_cache.position + Vector3(0, 0.04, 1.12)
	carrier_op.position = approach
	await frames(7)
	game.handle_action(1, "interact")
	carrier_op.input_frame = {"axis": Vector2(1, 0)}
	await frames(12)
	check(not pack_cache.opened and carrier_op.search_left == 0.0, "moving cancels an unfinished search")
	carrier_op.input_frame = {}
	carrier_op.velocity = Vector3.ZERO
	carrier_op.position = approach
	await frames(8)
	game.handle_action(1, "interact")
	await frames(63)
	check(pack_cache.opened and carrier_op.pack.is_empty(), "standing search opens a cache before any items are taken")
	game.handle_action(1, "interact")
	game.handle_action(1, "interact")
	check(carrier_op.pack.size() == 2 and carrier_op.total_load() == 3 and Salvage.value(carrier_op.pack) == 290 and pack_cache.items.is_empty(), "two items have independent weight and value and are removed from their source")
	var support: Operator = game.spawn_actor(2, Roles.QUIET)
	support.position = approach + Vector3(0.6, 0, 0)
	game.hud.inventory_drop.emit(0)
	var loose = game.cargo.caches.back()
	check(loose.dropped and loose.items == PackedInt32Array([Salvage.DOCUMENT]), "backpack button drops the selected item for handoff")
	game.handle_action(2, "interact")
	check(support.pack == PackedInt32Array([Salvage.DOCUMENT]) and loose.items.is_empty(), "the teammate collects the dropped item once")
	game.cargo.add_cache(approach, PackedInt32Array([Salvage.CORE]), true, false)
	var oversized: int = game.cargo.caches.size() - 1
	support.replace_pack(PackedInt32Array([Salvage.CORE, Salvage.TOOL_SET]))
	game.cargo.interact(2, support, oversized)
	check(support.total_load() == 9 and game.cargo.caches[oversized].items.size() == 1, "weight limit rejects an item without consuming it")
	support.replace_pack(PackedInt32Array([Salvage.DOCUMENT, Salvage.DOCUMENT, Salvage.DOCUMENT, Salvage.DOCUMENT]))
	game.cargo.interact(2, support, oversized)
	check(support.pack.size() == 4 and game.cargo.caches[oversized].items.size() == 1, "slot limit rejects an item even with room in the weight budget")
	support.replace_pack(PackedInt32Array([Salvage.OPTICS]))
	support.take_weapon(Vector3i(Weapons.SMG, 18, 30))
	carrier_op.replace_pack(PackedInt32Array([Salvage.CORE, Salvage.TOOL_SET]))
	carrier_op.take_weapon(Vector3i(Weapons.CARBINE, 5, 10))
	carrier_op.position = Warehouse.LOOT + Vector3(0, -0.14, 1.06)
	await frames(10)
	game.handle_action(1, "interact")
	check(game.carrier == 1 and carrier_op.total_load() == 13 and carrier_op.weapon == Weapons.SERVICE and support.weapon == Weapons.SMG, "the signal carrier draws a sidearm while the supporting player keeps a long gun")
	game.handle_action(1, "slot_two")
	check(carrier_op.weapon == Weapons.SERVICE, "the occupied-hands restriction cannot be bypassed by changing slots")
	game.handle_action(1, "drop_beacon")
	support.position = carrier_op.position + Vector3(0.7, 0, 0)
	await frames(8)
	game.handle_action(2, "interact")
	check(game.carrier == 2, "B drops the signal and the second operator can pick it up")
	support.hp = 0
	await frames(8)
	var spilled = game.cargo.caches.back()
	check(game.carrier == 0 and support.pack.is_empty() and spilled.dropped and spilled.items == PackedInt32Array([Salvage.OPTICS]), "being downed spills both the signal and backpack loot without duplication")
	support.hp = 100
	support.emptied_on_down = false
	game.cargo.interact(2, support, game.cargo.caches.size() - 1)
	check(support.pack == PackedInt32Array([Salvage.OPTICS]) and spilled.items.is_empty(), "spilled valuables can be recovered from the floor")
	game.handle_action(1, "interact")
	check(game.carrier == 1, "the first operator recovers the dropped signal")
	carrier_op.position = Warehouse.EXIT + Vector3.UP * 0.05
	support.position = Warehouse.EXIT + Vector3(4, 0.05, 0)
	await frames(40)
	check(game.finished == "" and game.extract_progress == 0.0 and game.extract_inside == 1, "one living teammate outside prevents extraction from starting")
	support.position = Warehouse.EXIT + Vector3(0.9, 0.05, 0)
	await frames(90)
	check(game.extract_progress > 1.2 and game.finished == "", "both living teammates must hold the zone for five seconds")
	support.position = Warehouse.EXIT + Vector3(4, 0.05, 0)
	await frames(5)
	check(game.extract_progress == 0.0, "leaving the zone resets extraction confirmation")
	support.position = Warehouse.EXIT + Vector3(0.9, 0.05, 0)
	await frames(319)
	check(game.finished.contains("撤离成功") and game.hud.result_cargo.text.contains("1490"), "successful extraction reports the local player's own valuables")
	if not game.stash_override.is_empty():
		var before: PackedInt32Array = game.stash.counts()
		check(before[Salvage.CORE] == 1 and before[Salvage.TOOL_SET] == 1 and before[Salvage.OPTICS] == 0, "only the extracted local player's valuables were persisted")
		game.stash.record(game.receipt_key + "-1", carrier_op.pack)
		check(game.stash.counts() == before, "applying the same extraction receipt is idempotent")
		var failed := await prepare_role(Roles.ECHO)
		failed.replace_pack(PackedInt32Array([Salvage.OPTICS]))
		game.remaining = 0.01
		await frames(8)
		check(game.finished.contains("关闭") and game.stash.counts() == before, "a failed raid cannot deposit its backpack")


func range_feel() -> void:
	game.smoke_mode = "range"
	game.on_play("range", Roles.SCENT, "")
	await frames(15)
	var actor: Operator = game.get_local()
	check(game.started and game.guards.size() == 3 and game.remaining == game.DURATION, "shooting range starts with three static targets and no raid timer")
	actor.view_pitch = -atan(0.61 / 4.08)
	game.handle_action(1, "fire")
	check(game.hud.last_hit_level == 1 and game.guards[0].health == 42, "a confirmed hit gives the normal marker")
	var pistol_kick := actor.view_kick.x
	await frames(25)
	check(actor.view_kick.x < pistol_kick * 0.09, "pistol recoil settles predictably")
	game.handle_action(1, "fire")
	check(game.hud.last_hit_level == 2 and game.guards[0].health <= 0, "final shot gives the distinct down marker")
	await frames(53)
	check(game.guards[0].health == 100 and game.hud.hit_left == 0, "range targets reset and hit markers expire")
	actor.rotation.y = PI
	game.handle_action(1, "fire")
	check(game.hud.hit_left == 0, "a shot into a wall does not show a hit marker")
	var fovs := []
	var kicks := []
	for weapon in range(Weapons.KITS.size()):
		if weapon != Weapons.SERVICE:
			game.handle_action(1, "range_weapon")
		actor.input_frame = {"aim": true}
		await frames(33)
		check(actor.weapon == weapon and actor.weapon_model.weapon == weapon and actor.weapon_model.has_node("ImportedWeapon"), "equipped imported model for weapon %d" % weapon)
		fovs.append(actor.camera.fov)
		check(is_equal_approx(actor.camera.fov, Weapons.FEEL[weapon].fov) and game.hud.aim_dot.visible == Weapons.FEEL[weapon].dot, "ADS reaches the tuned sight for weapon %d" % weapon)
		actor.view_kick = Vector2.ZERO
		actor.recoil_sequence = 0
		actor.add_weapon_recoil()
		kicks.append(actor.view_kick.x)
		actor.input_frame = {}
		await frames(21)
	check(fovs[Weapons.CARBINE] < fovs[Weapons.SMG] and fovs[Weapons.SMG] < fovs[Weapons.SCATTER], "carbine optic zoom is stronger than SMG and scatter")
	check(kicks[Weapons.SCATTER] > kicks[Weapons.CARBINE] and kicks[Weapons.CARBINE] > kicks[Weapons.SERVICE] and kicks[Weapons.SERVICE] > kicks[Weapons.HUSH], "weapon recoil impulses preserve distinct weight and feel")
	game.handle_action(1, "range_weapon")
	game.handle_action(1, "range_weapon")
	await frames(21)
	actor.input_frame = {"trigger": true}
	await frames(35)
	check(actor.weapon == Weapons.SMG and actor.recoil_sequence >= 5 and actor.ammo < 14, "SMG automatic fire builds recoil across a burst")


func smoke_handling() -> void:
	game.smoke_mode = "handling"
	game.on_play("range", Roles.SCENT, "")
	await frames(12)
	var actor: Operator = game.get_local()
	var first := actor.weapon_model
	check(first.right_hand.skeleton.get_bone_count() == 16 and first.left_hand.skeleton.get_bone_count() == 16, "first-person hands each use 16 skinned bones")
	game.handle_action(1, "fire")
	game.handle_action(1, "reload")
	await frames(20)
	check(first.magazine_rest.distance_to(first.magazine.position) > 0.065 and actor.ammo == 7, "the pistol magazine comes out before ammo is credited")
	await frames(17)
	check(first.magazine.visible and first.magazine_rest.distance_to(first.magazine.position) > 0.010, "the incoming pistol magazine travels with the reload hand")
	await frames(38)
	check(actor.reload_time == 0.0 and actor.ammo == 8 and actor.reserve == 23 and first.magazine_rest.is_equal_approx(first.magazine.position), "reload seats the magazine and credits ammo exactly once")
	game.handle_action(1, "range_weapon")
	await frames(5)
	check(actor.weapon == Weapons.SMG and actor.weapon_model == first and first.position.y < -0.025, "switch lowers the outgoing gun before replacing the model")
	game.handle_action(1, "fire")
	check(actor.ammo == 18, "the player cannot shoot during the swap")
	await frames(22)
	check(actor.weapon_model.weapon == Weapons.SMG and actor.weapon_model.position.is_zero_approx(), "the incoming gun rises and returns to its ready pose")
	game.handle_action(1, "fire")
	game.handle_action(1, "reload")
	await frames(15)
	game.handle_action(1, "range_weapon")
	check(actor.weapon == Weapons.SCATTER and actor.reload_time == 0.0, "switching interrupts reload without transferring ammo")
	await frames(22)
	actor.ammo = 1
	game.handle_action(1, "reload")
	var pickups := 0
	var visible_shell := false
	for frame in 112:
		await frames(1)
		if actor.weapon_model.shell.visible and not visible_shell:
			pickups += 1
		visible_shell = actor.weapon_model.shell.visible
	check(pickups == 3 and actor.ammo == 4 and actor.reserve == 5, "three missing shells are shown and the correct number is taken from reserve")


func preview_handling() -> void:
	game.smoke_mode = "preview"
	game.on_play("range", Roles.SCENT, "")
	game.notice_left = 0.0
	var actor: Operator = game.get_local()
	actor.view_pitch = -0.13
	await frames(22)
	await capture_handling("ready")
	game.handle_action(1, "fire")
	await frames(20)
	game.handle_action(1, "reload")
	await frames(20)
	await capture_handling("pistol-magazine")
	await frames(63)
	actor.take_weapon(Vector3i(Weapons.CARBINE, 3, 10))
	await frames(32)
	game.handle_action(1, "reload")
	await frames(64)
	await capture_handling("carbine-magazine")
	await frames(49)
	actor.take_weapon(Vector3i(Weapons.SCATTER, 2, 8))
	await frames(30)
	game.handle_action(1, "reload")
	await frames(28)
	await capture_handling("shell")
	await frames(95)
	game.handle_action(1, "slot_one")
	await frames(34)


func capture_handling(label: String) -> void:
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-handling-%s.png" % label) == OK, "captured %s" % label)


func network_host() -> void:
	game.smoke_mode = "host"
	game.on_play("host", 0, "")
	check(not game.started and game.actors.size() == 1, "host waits for the second operator before the raid starts")
	for index in range(600):
		if game.actors.size() == 2:
			break
		await frames(1)
	check(game.actors.size() == 2, "host receives localhost client")
	if game.actors.size() != 2:
		return
	var other_id := 0
	for id in game.actors:
		if id != 1:
			other_id = id
	var other: CharacterBody3D = game.actors[other_id]
	check(game.actors[1].role == 0 and other.role == 1, "host assigns two unique roles")
	game.actors[1].position = Vector3(8.55, 0.04, 6.35)
	game.handle_action(1, "interact")
	await approach_rack(game.actors[1], 0)
	game.handle_action(1, "interact")
	game.actors[1].position = Warehouse.START
	game.cargo.add_cache(Warehouse.START, PackedInt32Array([Salvage.CIRCUIT]), true, true)
	game.handle_action(1, "interact")
	check(game.world.gate_open, "host opens the loading annex voice gate")
	check(game.actors[1].weapon == Weapons.HUSH, "host equips the sidearm before client pickup test")
	game.cargo.add_cache(Vector3(-4.35, 0.025, 6.95), PackedInt32Array([Salvage.DOCUMENT]), true, true)
	game.publish_loot()
	await frames(45)
	for index in range(36):
		game.add_step(0, Vector3(-5.15, 0, 6.0))
		await frames(12)
	check(game.cues.size() > 0 and game.cues[0][1] == 0, "host receives echo-only clues")
	check(other.stress > 0.0, "host received remote scanning input")
	check(other.pack == PackedInt32Array([Salvage.DOCUMENT]) and game.cargo.caches.back().items.is_empty(), "client collects shared cargo under host authority")
	await approach_rack(other, 1)
	for index in range(150):
		if other.weapon == Weapons.SMG:
			break
		await frames(1)
	check(other.weapon == Weapons.SMG and game.world.armory[1].stock.x < 0, "client pickup consumes shared stock on host")
	for index in range(100):
		if other.ammo < 18 and other.aim_amount > 0.7:
			break
		await frames(1)
	check(other.ammo < 18 and other.aim_amount > 0.7, "remote ADS reaches the server and applies the confirmed shot")
	var saw_reload: bool = other.reload_time > 0.0
	for index in range(135):
		saw_reload = saw_reload or other.reload_time > 0.0
		if saw_reload and other.reload_time == 0.0:
			break
		await frames(1)
	check(saw_reload and other.ammo == 18 and other.reserve == 35, "host authorizes client reload and transfers the round exactly once")
	other.position = Warehouse.LOOT + Vector3(0, -0.18, 1.05)
	for index in range(220):
		if game.carrier == other_id:
			break
		await frames(1)
	check(game.carrier == other_id, "client action picks up the beacon on host")
	if game.carrier != other_id:
		return
	other.position = Warehouse.EXIT + Vector3(0.9, 0.05, 0)
	await frames(320)
	check(game.finished.contains("撤离成功"), "host completes joint extraction")
	check(game.hud.result_cargo.text.contains("210"), "host debrief contains the host's own loot")
	if not game.stash_override.is_empty():
		check(game.stash.counts()[Salvage.CIRCUIT] == 1, "host receipt persists the host's own cargo")
	await frames(90)


func network_client() -> void:
	game.smoke_mode = "client"
	game.on_play("join", 0, "127.0.0.1")
	for index in range(600):
		if game.get_local() != null:
			break
		await frames(1)
	var actor: Operator = game.get_local()
	check(actor != null and actor.role == 1 and game.actors.size() == 2, "client receives both players and complementary role")
	if actor == null:
		return
	actor.input_frame = {"scan": true}
	var saw_scent := false
	var saw_gate_open := false
	var saw_shared_sidearm := false
	var saw_switch_motion := false
	var saw_magazine_motion := false
	var requested_reload := false
	for index in range(1360):
		saw_gate_open = saw_gate_open or game.world.gate_open
		saw_shared_sidearm = saw_shared_sidearm or (game.actors[1].weapon == Weapons.HUSH and game.world.armory[0].stock.x < 0)
		if not game.cues.is_empty():
			saw_scent = saw_scent or game.cues[0][1] == 1
		if actor.position.distance_to(Warehouse.LOOT) < 2.05 and game.carrier == 0:
			game.submit_action("interact")
		elif actor.position.distance_to(game.world.armory[1].at) < 1.8 and actor.weapon != Weapons.SMG:
			game.submit_action("interact")
		elif actor.position.distance_to(Vector3(-4.35, 0.025, 6.95)) < 1.7 and actor.pack.is_empty() and game.cargo.caches.size() > Salvage.CACHE_LAYOUT.size():
			game.submit_action("interact")
		if actor.weapon == Weapons.SMG:
			saw_switch_motion = saw_switch_motion or actor.weapon_model.position.y < -0.025
			if actor.weapon_model.weapon == Weapons.SMG:
				var view := actor.weapon_model
				saw_magazine_motion = saw_magazine_motion or view.magazine.position.distance_to(view.magazine_rest) > 0.04
			if not requested_reload:
				actor.input_frame.aim = true
				if actor.ammo < 18:
					game.submit_action("reload")
					requested_reload = true
				elif index % 16 == 0:
					game.submit_action("fire")
		if game.finished != "":
			break
		await frames(1)
	check(saw_scent, "client receives scent cues for its selected role")
	check(saw_gate_open, "client receives the authority's voice gate state")
	check(saw_shared_sidearm and actor.alternate == Weapons.SMG and actor.weapon == Weapons.SERVICE, "client receives equipment state and switches to a sidearm when carrying")
	check(saw_switch_motion and saw_magazine_motion, "client plays switch and mag motion from the authoritative state")
	check(actor.pack == PackedInt32Array([Salvage.DOCUMENT]), "client sees its own synced backpack")
	check(game.finished.contains("撤离成功"), "client receives confirmed joint extraction")
	check(game.round_report.contains("开火"), "client receives the team's combat debrief")
	check(game.hud.result_cargo.text.contains("80"), "client receives its own saved cargo receipt")
	if not game.stash_override.is_empty():
		check(game.stash.counts()[Salvage.DOCUMENT] == 1, "client receipt persists the client's own cargo")


func preview() -> void:
	await frames(20)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-menu.png") == OK, "menu preview captured")
	game.smoke_mode = "preview"
	game.on_play("solo", 1, "")
	await frames(10)
	var actor: CharacterBody3D = game.get_local()
	actor.position = Vector3(6.25, 0.03, 6.8)
	actor.input_frame = {"scan": true}
	await frames(8)
	game.add_step(0, Vector3(6.7, 0, 3.6))
	game.add_step(0, Vector3(6.9, 0.3, 2.3))
	game.add_step(0, Vector3(7.4, 0.6, 1.9))
	await frames(20)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-game.png") == OK, "warehouse preview captured")
	await preview_annex(Roles.ECHO, "echo")
	await preview_annex(Roles.QUIET, "quiet")
	var observer := await prepare_role(Roles.HEAVY)
	await approach_rack(observer, 1)
	observer.rotation.y = 0.0
	observer.camera.rotation.x = -0.29
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-armory.png") == OK, "visible weapon rack and inventory HUD captured")
	observer.replace_pack(PackedInt32Array([Salvage.TOOL_SET, Salvage.CORE]))
	game.refresh_pack_view()
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-cargo.png") == OK, "backpack and rarity labels rendered")
	game.on_play("range", Roles.SCENT, "")
	game.notice_left = 0.0
	var gunner: Operator = game.get_local()
	await frames(12)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-range-service.png") == OK, "first person scanned pistol rendered")
	gunner.take_weapon(Vector3i(Weapons.CARBINE, 5, 10))
	await frames(25)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-range-hip.png") == OK, "first person imported carbine rendered")
	gunner.input_frame = {"aim": true}
	await frames(25)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-range-ads.png") == OK, "carbine sight alignment rendered")
	gunner.view_pitch = -atan(0.61 / 4.08)
	gunner.update_camera_angles()
	game.handle_action(1, "fire")
	await RenderingServer.frame_post_draw
	check(game.hud.last_hit_level == 1 and get_viewport().get_texture().get_image().save_png("../preview-range-hit.png") == OK, "rendered the confirmed hit marker with the imported gun")
	gunner.rotation.y = PI
	await frames(34)
	game.handle_action(1, "fire")
	await frames(17)


func preview_annex(role: int, filename: String) -> void:
	var actor := await prepare_role(role)
	actor.position = Vector3(21.0, 0.035, 8.7)
	actor.rotation.y = 0.0
	game.add_step(2, Vector3(21.0, 0, 3.4))
	await frames(10)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("../preview-%s.png" % filename) == OK, "annex preview captured for %s" % filename)
