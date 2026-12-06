extends RefCounted

const Cache = preload("res://salvage_cache.gd")
const Operator = preload("res://operator.gd")
const Salvage = preload("res://salvage.gd")

var game: Node3D
var caches: Array[Cache] = []


func _init(instance: Node3D) -> void:
	game = instance


func reset() -> void:
	for cache in caches:
		cache.free()
	caches.clear()
	for entry in Salvage.CACHE_LAYOUT:
		add_cache(entry[0], PackedInt32Array(entry[1]), false, false)


func add_cache(at: Vector3, items: PackedInt32Array, opened: bool, dropped: bool) -> void:
	var cache := Cache.new()
	game.add_child(cache)
	cache.setup(game.world, at, dropped)
	cache.update_contents(items, opened)
	caches.append(cache)


func near(actor: Operator, index: int) -> bool:
	var at := caches[index].position
	return actor.position.distance_to(at) < 1.95 and absf(actor.position.y - at.y) < 0.95 and game.visible_between(actor.eye(), at + Vector3.UP * 0.48)


func closest(actor: Operator) -> int:
	var best := -1
	var distance := 1.95
	for index in range(caches.size()):
		var cache := caches[index]
		var separation := cache.position.distance_to(actor.position)
		if not cache.items.is_empty() and separation < distance and near(actor, index):
			best = index
			distance = separation
	return best


func interact(id: int, actor: Operator, index: int) -> void:
	var cache := caches[index]
	if not cache.opened:
		if actor.search_index != index:
			actor.search_index = index
			actor.search_left = 0.95
		return
	if cache.items.is_empty():
		return
	var item := cache.items[0]
	if actor.pack.size() >= Salvage.SLOTS:
		game.publish_event("pack_full", actor.position, Vector3.ZERO, id)
		return
	if actor.total_load() + int(Salvage.GOODS[item].mass) > actor.weight_limit():
		game.publish_event("pack_heavy", actor.position, Vector3.ZERO, id)
		return
	var pack := actor.pack.duplicate()
	pack.append(item)
	actor.replace_pack(pack)
	actor.enforce_carry_weapon()
	var remaining := cache.items.duplicate()
	remaining.remove_at(0)
	cache.update_contents(remaining, true)
	game.publish_event("loot_take", cache.position, Vector3.ZERO, id, item)
	game.publish_loot()


func advance_search(id: int, actor: Operator, delta: float) -> void:
	if actor.search_index == -1:
		return
	var index := actor.search_index
	var axis: Vector2 = actor.input_frame.get("axis", Vector2.ZERO)
	if actor.hp <= 0 or axis.length_squared() > 0.01 or not near(actor, index) or caches[index].opened:
		actor.search_index = -1
		actor.search_left = 0.0
		return
	actor.search_left = maxf(0.0, actor.search_left - delta)
	if actor.search_left == 0.0:
		actor.search_index = -1
		caches[index].update_contents(caches[index].items, true)
		game.publish_event("loot_open", actor.position, Vector3.ZERO, id)
		game.publish_loot()


func drop_slot(actor: Operator, slot: int) -> void:
	if slot < 0 or slot >= actor.pack.size():
		return
	var pack := actor.pack.duplicate()
	var item := pack[slot]
	pack.remove_at(slot)
	actor.replace_pack(pack)
	add_cache(actor.position, PackedInt32Array([item]), true, true)
	game.publish_loot()


func spill(actor: Operator) -> void:
	if actor.emptied_on_down:
		return
	actor.emptied_on_down = true
	if not actor.pack.is_empty():
		add_cache(actor.position, actor.pack.duplicate(), true, true)
		actor.replace_pack(PackedInt32Array())
		game.publish_loot()


func state() -> Array:
	var list := []
	for cache in caches:
		list.append([cache.position, cache.items, cache.opened, cache.dropped])
	return list


func apply_state(list: Array) -> void:
	while caches.size() > list.size():
		caches.pop_back().queue_free()
	for index in range(list.size()):
		var entry: Array = list[index]
		if index >= caches.size():
			add_cache(entry[0], entry[1], entry[2], entry[3])
		else:
			caches[index].update_contents(entry[1], entry[2])
