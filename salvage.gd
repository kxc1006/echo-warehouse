extends RefCounted

const SLOTS := 4
const BEACON_WEIGHT := 4
const SECURE_TIME := 5.0

enum { DOCUMENT, CIRCUIT, TOOL_SET, OPTICS, CORE }

const GOODS := [
	{"name": "密封货运档案", "mass": 1, "value": 80, "color": Color("c5d8db")},
	{"name": "巡检电路板", "mass": 2, "value": 210, "color": Color("83c2cb")},
	{"name": "校准工具盒", "mass": 3, "value": 340, "color": Color("8db8da")},
	{"name": "工业光学组件", "mass": 4, "value": 610, "color": Color("c5a5e3")},
	{"name": "密封控制核心", "mass": 6, "value": 1150, "color": Color("e9b46c")},
]

const CACHE_LAYOUT := [
	[Vector3(-8.3, 0, 6.35), [DOCUMENT, CIRCUIT]],
	[Vector3(-5.8, 0, -6.7), [TOOL_SET, DOCUMENT]],
	[Vector3(7.0, 3.1, -4.7), [OPTICS, CIRCUIT]],
	[Vector3(13.6, 0, 6.5), [CIRCUIT, TOOL_SET]],
	[Vector3(24.1, 0, -3.9), [OPTICS, DOCUMENT]],
	[Vector3(16.7, 3.1, -8.9), [CORE, CIRCUIT]],
	[Vector3(23.6, 3.1, -5.0), [OPTICS, DOCUMENT]],
]


static func mass(items: PackedInt32Array) -> int:
	var total := 0
	for item in items:
		total += int(GOODS[item].mass)
	return total


static func value(items: PackedInt32Array) -> int:
	var total := 0
	for item in items:
		total += int(GOODS[item].value)
	return total
