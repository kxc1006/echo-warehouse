extends Node3D

const Salvage = preload("res://salvage.gd")

var items := PackedInt32Array()
var opened := false
var dropped := false
var lid: Node3D
var sign: Label3D


func setup(world: Node3D, at: Vector3, is_drop: bool) -> void:
	position = at
	dropped = is_drop
	var material := Color("48483c") if not dropped else Color("494135")
	world.box(self, Vector3(0, 0.20, 0), Vector3(0.84, 0.39, 0.58), material)
	lid = Node3D.new()
	add_child(lid)
	lid.position = Vector3(0, 0.39, -0.28)
	world.box(lid, Vector3(0, 0, 0.29), Vector3(0.86, 0.065, 0.59), material.lightened(0.1))
	for x in [-0.28, 0.28]:
		world.box(self, Vector3(x, 0.23, 0.296), Vector3(0.055, 0.23, 0.02), Color("9d8b66"))
	world.box(self, Vector3(0, 0.21, 0.301), Vector3(0.26, 0.06, 0.02), Color("c6a46b"), false, 0.55)
	sign = world.sign_panel("", position + Vector3.UP * 0.94, 0, Color("dfc187"))
	sign.reparent(self, true)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = 0.0019
	sign.font_size = 40


func update_contents(contents: PackedInt32Array, is_open: bool) -> void:
	items = contents
	opened = is_open
	lid.rotation.x = 1.01 if opened and not dropped else 0.0
	visible = not (dropped and items.is_empty())
	if dropped:
		sign.text = "掉落物资  ·  %d 件" % items.size()
	elif not opened:
		sign.text = "封存物资箱"
	else:
		sign.text = "已搜空" if items.is_empty() else "已开启  ·  %d 件" % items.size()
