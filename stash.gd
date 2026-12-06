extends RefCounted

const Salvage = preload("res://salvage.gd")

var directory: String


func _init(location := "user://recovery_receipts") -> void:
	directory = location


func record(key: String, items: PackedInt32Array) -> Error:
	if items.is_empty():
		return OK
	if key.is_empty() or key.length() > 90 or not valid_items(items):
		return ERR_INVALID_DATA
	for character in key:
		if not "0123456789abcdef-".contains(character):
			return ERR_INVALID_DATA
	var root := ProjectSettings.globalize_path(directory)
	var error := DirAccess.make_dir_recursive_absolute(root)
	if error != OK:
		return error
	var path := root.path_join(key + ".json")
	if FileAccess.file_exists(path):
		return OK
	var pending := root.path_join("%s-%s.pending" % [key, OS.get_process_id()])
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(Array(items)))
	file.close()
	error = DirAccess.rename_absolute(pending, path)
	if error != OK and FileAccess.file_exists(path):
		return OK
	return error


func counts() -> PackedInt32Array:
	var totals := PackedInt32Array()
	totals.resize(Salvage.GOODS.size())
	var folder := DirAccess.open(directory)
	if folder == null:
		return totals
	for filename in folder.get_files():
		if not filename.ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(filename)))
		if not parsed is Array or parsed.size() > Salvage.SLOTS:
			continue
		for item in parsed:
			if (item is int or item is float) and is_finite(item) and item == floor(item) and item >= 0 and item < Salvage.GOODS.size():
				totals[int(item)] += 1
	return totals


func valid_items(items: PackedInt32Array) -> bool:
	if items.size() > Salvage.SLOTS:
		return false
	for item in items:
		if item < 0 or item >= Salvage.GOODS.size():
			return false
	return true
