class_name HeelerHouseBuilder
extends Node3D

## Builds the procedural cel-shaded 2.5D Heeler House + Backyard diorama.
## Exposes room bounds and named marker positions for Episode 1 & Free-Roam.

const FLOOR_Z_MIN := -3.5
const FLOOR_Z_MAX := 3.5
const NURSERY_Y := 3.4

const BG_PLAYROOM_PATH := "res://assets/art/bg_heeler_playroom.png"
const BG_BACKYARD_PATH := "res://assets/art/bg_backyard.png"

var markers: Dictionary = {}
var room_bounds: Dictionary = {}
var backdrop: BackdropDiorama
var _wood_mat: StandardMaterial3D
var _grass_mat: StandardMaterial3D
var _sand_mat: StandardMaterial3D
var _stone_mat: StandardMaterial3D


func build_house() -> Dictionary:
	_clear_children()
	markers.clear()
	room_bounds.clear()

	_wood_mat = BackdropDiorama.make_textured_floor_material("wood")
	_grass_mat = BackdropDiorama.make_textured_floor_material("grass")
	_sand_mat = BackdropDiorama.make_textured_floor_material("sand")
	_stone_mat = BackdropDiorama.make_textured_floor_material("stone")

	_build_parents_bedroom()
	_build_playroom()
	_build_living_room()
	_build_upstairs_nursery()
	_build_backyard()
	_build_perimeter_walls()

	backdrop = BackdropDiorama.attach(self, BG_PLAYROOM_PATH, "house", -8.5)

	return {
		"markers": markers,
		"room_bounds": room_bounds,
		"backdrop": backdrop,
	}


func _clear_children() -> void:
	backdrop = null
	for child in get_children():
		child.queue_free()


func _build_parents_bedroom() -> void:
	var root := Node3D.new()
	root.name = "ParentsBedroom"
	add_child(root)

	room_bounds["parents_bedroom"] = Rect2(-24.0, FLOOR_Z_MIN, 12.0, 7.0)

	# Warm hardwood floor & peach/cream back wall
	_add_box_mat(root, "Floor", Vector3(-18.0, -0.25, 0.0), Vector3(12.0, 0.5, 7.2), _wood_mat, true)
	_add_box(root, "BackWall", Vector3(-18.0, 1.7, -3.55), Vector3(12.0, 3.4, 0.25), Color(0.98, 0.89, 0.78), true)
	_add_box(root, "LeftWall", Vector3(-24.1, 1.7, 0.0), Vector3(0.3, 3.4, 7.2), Color(0.95, 0.84, 0.72), true)
	_add_wall_divider_with_arch(root, "BedroomArch", -12.0, 0.0, 3.4, Color(0.98, 0.89, 0.78))

	# Double bed (Bandit & Chilli)
	_add_box(root, "BedFrame", Vector3(-20.4, 0.35, -1.6), Vector3(3.4, 0.5, 2.5), Color(0.58, 0.38, 0.24), true)
	_add_box(root, "BedHeadboard", Vector3(-22.0, 0.95, -1.6), Vector3(0.28, 1.3, 2.55), Color(0.50, 0.31, 0.19), true)
	_add_box(root, "Mattress", Vector3(-20.3, 0.68, -1.6), Vector3(3.15, 0.28, 2.3), Color(0.96, 0.96, 0.98), false)
	_add_box(root, "Quilt", Vector3(-19.7, 0.75, -1.6), Vector3(2.1, 0.24, 2.36), Color(0.42, 0.69, 0.88), false)
	_add_box(root, "PillowA", Vector3(-21.3, 0.86, -2.1), Vector3(0.55, 0.18, 0.85), Color(0.99, 0.93, 0.68), false)
	_add_box(root, "PillowB", Vector3(-21.3, 0.86, -1.1), Vector3(0.55, 0.18, 0.85), Color(0.99, 0.93, 0.68), false)

	# Bedroom rug
	_add_cylinder(root, "BedroomRug", Vector3(-16.5, 0.02, 0.6), 1.8, 0.04, Color(0.92, 0.76, 0.52), false)

	# Nightstand + Sticker Book prop
	_add_box(root, "Nightstand", Vector3(-17.8, 0.4, -2.6), Vector3(0.9, 0.8, 0.8), Color(0.64, 0.45, 0.29), true)
	_add_box(root, "StickerBookProp", Vector3(-17.8, 0.86, -2.6), Vector3(0.52, 0.09, 0.38), Color(0.22, 0.58, 0.92), false)
	_add_box(root, "StickerBookStar", Vector3(-17.8, 0.91, -2.6), Vector3(0.18, 0.03, 0.18), Color(0.99, 0.83, 0.22), false)

	# Sunny bedroom window
	_add_window(root, "BedroomWindow", Vector3(-15.2, 1.9, -3.4))

	markers["player_spawn"] = Vector3(-17.0, 0.2, 0.8)
	markers["companion_spawn"] = Vector3(-15.5, 0.2, 0.8)
	markers["bandit_bedroom"] = Vector3(-19.5, 0.2, 0.5)
	markers["chilli_bedroom"] = Vector3(-18.2, 0.2, -0.4)
	markers["sticker_book_prop"] = Vector3(-17.8, 0.95, -2.6)


func _build_playroom() -> void:
	var root := Node3D.new()
	root.name = "Playroom"
	add_child(root)

	room_bounds["playroom"] = Rect2(-12.0, FLOOR_Z_MIN, 14.0, 7.0)

	# Buttercream walls + warm timber floor
	_add_box_mat(root, "Floor", Vector3(-5.0, -0.25, 0.0), Vector3(14.0, 0.5, 7.2), _wood_mat, true)
	_add_box(root, "BackWall", Vector3(-5.0, 1.7, -3.55), Vector3(14.0, 3.4, 0.25), Color(0.99, 0.95, 0.74), true)
	_add_wall_divider_with_arch(root, "PlayroomArch", 2.0, 0.0, 3.4, Color(0.99, 0.95, 0.74))

	# Signature Watermelon Circular Rug
	_add_cylinder(root, "WatermelonRind", Vector3(-5.2, 0.02, 0.5), 2.75, 0.03, Color(0.28, 0.72, 0.36), false)
	_add_cylinder(root, "WatermelonWhite", Vector3(-5.2, 0.025, 0.5), 2.48, 0.03, Color(0.96, 0.98, 0.91), false)
	_add_cylinder(root, "WatermelonPink", Vector3(-5.2, 0.03, 0.5), 2.32, 0.03, Color(0.95, 0.38, 0.46), false)
	for i in range(8):
		var angle := float(i) * TAU / 8.0
		var seed_pos := Vector3(-5.2 + cos(angle) * 1.45, 0.048, 0.5 + sin(angle) * 1.45)
		_add_cylinder(root, "WatermelonSeed_%d" % i, seed_pos, 0.11, 0.02, Color(0.14, 0.14, 0.18), false)

	# Iconic Blue Play Tent
	var tent := Node3D.new()
	tent.name = "BluePlayTent"
	tent.position = Vector3(-9.3, 0.0, -1.6)
	root.add_child(tent)
	_add_cone(tent, "TentCanopy", Vector3(0.0, 1.1, 0.0), 1.45, 2.2, Color(0.22, 0.52, 0.88), true)
	_add_box(tent, "TentDoor", Vector3(0.0, 0.55, 0.95), Vector3(0.85, 1.1, 0.35), Color(0.12, 0.24, 0.45), false)
	_add_cylinder(tent, "TentFinial", Vector3(0.0, 2.25, 0.0), 0.14, 0.18, Color(0.98, 0.80, 0.22), false)

	# Colorful Toy Boxes & Zoo Basket
	_add_box(root, "ToyBoxRed", Vector3(-2.0, 0.38, -2.5), Vector3(1.2, 0.76, 0.9), Color(0.90, 0.33, 0.28), true)
	_add_box(root, "ToyBoxYellow", Vector3(-0.6, 0.32, -2.5), Vector3(1.0, 0.64, 0.9), Color(0.98, 0.82, 0.25), true)
	_add_box(root, "PlayroomShelf", Vector3(-6.0, 0.9, -3.1), Vector3(2.4, 1.8, 0.6), Color(0.96, 0.92, 0.84), true)
	_add_window(root, "PlayroomWindow", Vector3(-3.0, 1.95, -3.4))

	markers["playroom_center"] = Vector3(-5.2, 0.2, 0.5)
	markers["critter_lion"] = Vector3(-4.6, 0.35, -0.2)
	markers["critter_monkey"] = Vector3(-8.2, 0.35, -0.2)
	markers["critter_duck"] = Vector3(-1.3, 0.35, 1.4)
	markers["keepy_playroom_balloon"] = Vector3(-5.2, 2.1, 0.5)


func _build_living_room() -> void:
	var root := Node3D.new()
	root.name = "LivingRoom"
	add_child(root)

	room_bounds["living_room"] = Rect2(2.0, FLOOR_Z_MIN, 14.0, 7.0)

	# Mint/cream walls & timber floor
	_add_box_mat(root, "Floor", Vector3(9.0, -0.25, 0.0), Vector3(14.0, 0.5, 7.2), _wood_mat, true)
	_add_box(root, "BackWall", Vector3(9.0, 1.7, -3.55), Vector3(14.0, 3.4, 0.25), Color(0.84, 0.94, 0.88), true)
	_add_wall_divider_with_arch(root, "BackyardDoorway", 16.0, 0.0, 3.4, Color(0.84, 0.94, 0.88))

	# Cozy Coral/Orange Sofa
	_add_box(root, "SofaBase", Vector3(5.3, 0.35, -1.8), Vector3(3.4, 0.7, 1.4), Color(0.92, 0.50, 0.34), true)
	_add_box(root, "SofaBack", Vector3(5.3, 0.92, -2.35), Vector3(3.4, 0.95, 0.35), Color(0.88, 0.45, 0.30), true)
	_add_box(root, "SofaArmL", Vector3(3.75, 0.68, -1.8), Vector3(0.35, 0.72, 1.4), Color(0.88, 0.45, 0.30), true)
	_add_box(root, "SofaArmR", Vector3(6.85, 0.68, -1.8), Vector3(0.35, 0.72, 1.4), Color(0.88, 0.45, 0.30), true)

	# Living room cream rug & coffee table
	_add_cylinder(root, "LivingRug", Vector3(5.5, 0.02, 0.7), 2.1, 0.03, Color(0.95, 0.91, 0.80), false)
	_add_box(root, "CoffeeTable", Vector3(5.5, 0.26, 0.7), Vector3(1.5, 0.45, 0.9), Color(0.65, 0.46, 0.28), true)

	# Living room windows
	_add_window(root, "LivingWindowA", Vector3(4.5, 1.95, -3.4))
	_add_window(root, "LivingWindowB", Vector3(11.0, 1.95, -3.4))

	# Walkable wooden staircase along back wall up to Upstairs Nursery (x = 8.5 -> 14.5, y = 0 -> 3.4)
	_build_stair_ramp(root, Vector3(8.5, 0.0, -2.0), Vector3(14.5, NURSERY_Y, -2.0), 1.8)

	markers["living_room_center"] = Vector3(6.0, 0.2, 1.2)
	markers["critter_penguin"] = Vector3(5.6, 0.56, 0.7)
	markers["critter_spider"] = Vector3(11.5, 0.35, 1.6)
	markers["stairs_bottom"] = Vector3(8.2, 0.2, -2.0)


func _build_upstairs_nursery() -> void:
	var root := Node3D.new()
	root.name = "UpstairsNursery"
	add_child(root)

	room_bounds["upstairs_nursery"] = Rect2(2.0, FLOOR_Z_MIN, 14.0, 7.0)

	# Floor slab split so the stairwell (x = 8.5..14.8, z = -3.1..-1.0) stays open!
	# Main Nursery Floor (left half: x = 2.0..8.5)
	_add_box_mat(root, "NurseryFloorLeft", Vector3(5.25, NURSERY_Y - 0.18, 0.0), Vector3(6.5, 0.36, 7.2), _wood_mat, true)
	# Front corridor past the stairwell (x = 8.5..16.0, z = -0.9..3.5)
	_add_box_mat(root, "NurseryFloorFront", Vector3(12.25, NURSERY_Y - 0.18, 1.3), Vector3(7.5, 0.36, 4.4), _wood_mat, true)
	# Top landing at right of stairs (x = 14.5..16.0, z = -3.5..-0.9)
	_add_box_mat(root, "NurseryLanding", Vector3(15.25, NURSERY_Y - 0.18, -2.2), Vector3(1.5, 0.36, 2.6), _wood_mat, true)

	# Soft pastel lavender/blue walls
	_add_box(root, "NurseryBackWall", Vector3(9.0, NURSERY_Y + 1.6, -3.55), Vector3(14.0, 3.2, 0.25), Color(0.87, 0.89, 0.98), true)
	_add_box(root, "NurseryLeftWall", Vector3(2.05, NURSERY_Y + 1.6, 0.0), Vector3(0.3, 3.2, 7.2), Color(0.84, 0.86, 0.96), true)
	# Right wall with open window where balloon flies in!
	_add_box(root, "NurseryRightWallLow", Vector3(15.9, NURSERY_Y + 0.5, 0.0), Vector3(0.3, 1.0, 7.2), Color(0.84, 0.86, 0.96), true)
	_add_box(root, "NurseryRightWallHigh", Vector3(15.9, NURSERY_Y + 2.75, 0.0), Vector3(0.3, 0.9, 7.2), Color(0.84, 0.86, 0.96), true)
	_add_box(root, "NurseryWindowFrame", Vector3(15.9, NURSERY_Y + 1.65, 0.0), Vector3(0.38, 1.3, 0.2), Color(0.98, 0.98, 0.98), false)

	# Stairwell safety railing on front side of opening
	_add_box(root, "StairRailing", Vector3(11.5, NURSERY_Y + 0.45, -0.95), Vector3(6.0, 0.12, 0.12), Color(0.98, 0.96, 0.92), true)

	# Baby Crib in back-left of Nursery
	_add_box(root, "CribBase", Vector3(3.4, NURSERY_Y + 0.35, -2.2), Vector3(2.1, 0.5, 1.3), Color(0.98, 0.97, 0.94), true)
	_add_box(root, "CribRailBack", Vector3(3.4, NURSERY_Y + 0.85, -2.8), Vector3(2.1, 0.7, 0.12), Color(0.98, 0.97, 0.94), true)
	_add_box(root, "CribRailFront", Vector3(3.4, NURSERY_Y + 0.85, -1.6), Vector3(2.1, 0.7, 0.12), Color(0.98, 0.97, 0.94), true)
	_add_box(root, "CribBlanket", Vector3(3.4, NURSERY_Y + 0.62, -2.2), Vector3(1.85, 0.14, 1.05), Color(0.98, 0.78, 0.86), false)

	# Soft cloud rug
	_add_cylinder(root, "NurseryRug", Vector3(7.4, NURSERY_Y + 0.02, 0.8), 1.7, 0.03, Color(0.76, 0.88, 0.98), false)

	# Invisible invisible safety stop at left end so pushables stay on floor
	markers["nursery_landing"] = Vector3(14.5, NURSERY_Y + 0.2, 0.2)
	markers["nursery_window"] = Vector3(15.4, NURSERY_Y + 1.5, 0.2)
	markers["stripey_box_spawn"] = Vector3(8.2, NURSERY_Y + 0.05, 0.6)
	markers["baby_pram_spawn"] = Vector3(6.2, NURSERY_Y + 0.05, 0.6)
	markers["nursery_reward_balloon"] = Vector3(3.8, NURSERY_Y + 1.0, 0.6)
	markers["bandit_80s_photo"] = Vector3(3.2, NURSERY_Y + 0.35, 1.4)


func _build_backyard() -> void:
	var root := Node3D.new()
	root.name = "Backyard"
	add_child(root)

	room_bounds["backyard"] = Rect2(16.0, FLOOR_Z_MIN, 18.0, 7.0)

	# Veranda deck + gentle stairs to grass
	_add_box_mat(root, "VerandaDeck", Vector3(17.5, 0.0, 0.0), Vector3(3.0, 0.4, 7.2), _wood_mat, true)
	_add_box(root, "VerandaRoof", Vector3(17.5, 3.25, 0.0), Vector3(3.2, 0.22, 7.2), Color(0.90, 0.42, 0.35), false)
	for z_post in [-3.1, 3.1]:
		_add_box(root, "VerandaPost_%s" % str(z_post), Vector3(18.8, 1.65, z_post), Vector3(0.22, 3.1, 0.22), Color(0.96, 0.94, 0.90), true)

	# Gentle veranda ramp steps down to backyard grass
	_build_stair_ramp(root, Vector3(20.4, 0.0, 0.0), Vector3(18.9, 0.2, 0.0), 4.6)

	# Lush textured backyard lawn & stone stepping path
	_add_box_mat(root, "GrassLawn", Vector3(26.5, -0.25, 0.0), Vector3(15.5, 0.5, 8.0), _grass_mat, true)
	for step_i in range(4):
		_add_box_mat(root, "SteppingStone_%d" % step_i, Vector3(21.4 + float(step_i) * 1.4, 0.015, 0.0 + sin(float(step_i)) * 0.3), Vector3(0.85, 0.04, 0.65), _stone_mat, false)
	_add_box(root, "BackFence", Vector3(25.0, 1.1, -3.8), Vector3(18.0, 2.2, 0.25), Color(0.75, 0.58, 0.39), true)
	_add_box(root, "RightFence", Vector3(34.1, 1.1, 0.0), Vector3(0.3, 2.2, 8.0), Color(0.75, 0.58, 0.39), true)

	# Iconic Poinciana Tree with bright pink/red blossoms
	var tree := Node3D.new()
	tree.name = "PoincianaTree"
	tree.position = Vector3(28.0, 0.0, -2.0)
	root.add_child(tree)
	_add_cylinder(tree, "Trunk", Vector3(0.0, 1.8, 0.0), 0.55, 3.6, Color(0.49, 0.33, 0.22), true)
	_add_sphere(tree, "CanopyCenter", Vector3(0.0, 4.1, 0.0), 2.35, Color(0.26, 0.64, 0.29), false)
	_add_sphere(tree, "CanopyLeft", Vector3(-1.7, 3.7, 0.3), 1.65, Color(0.30, 0.68, 0.32), false)
	_add_sphere(tree, "CanopyRight", Vector3(1.8, 3.65, -0.2), 1.75, Color(0.24, 0.61, 0.28), false)
	var blossom_offsets := [
		Vector3(-1.4, 4.7, 0.8), Vector3(0.4, 5.1, 0.6), Vector3(1.6, 4.5, 0.5),
		Vector3(-0.7, 4.2, 1.4), Vector3(1.1, 3.9, 1.1), Vector3(-2.1, 3.9, 0.7),
	]
	for i in range(blossom_offsets.size()):
		var col := Color(0.95, 0.28, 0.42) if i % 2 == 0 else Color(0.98, 0.45, 0.58)
		_add_sphere(tree, "Blossom_%d" % i, blossom_offsets[i], 0.62, col, false)

	# Sandbox with colorful sand rim & textured sand
	_add_box(root, "SandboxFrame", Vector3(23.5, 0.14, 1.5), Vector3(2.8, 0.28, 2.2), Color(0.88, 0.42, 0.28), true)
	_add_box_mat(root, "SandboxSand", Vector3(23.5, 0.18, 1.5), Vector3(2.4, 0.24, 1.8), _sand_mat, false)

	markers["backyard_center"] = Vector3(24.0, 0.2, 0.2)
	markers["keepy_backyard_balloon"] = Vector3(24.5, 2.2, 0.4)
	markers["poinciana_tree"] = Vector3(28.0, 0.2, -0.8)
	markers["sandbox"] = Vector3(23.5, 0.35, 1.5)


func _build_perimeter_walls() -> void:
	# Invisible front & back Z-bounds so 2.5D characters stay on stage
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(5.0, 3.0, FLOOR_Z_MAX + 0.35), Vector3(64.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(5.0, 3.0, FLOOR_Z_MIN - 0.35), Vector3(64.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-24.3, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(34.3, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))


func _build_stair_ramp(parent: Node3D, from_pos: Vector3, to_pos: Vector3, width: float) -> void:
	var diff := to_pos - from_pos
	var length := diff.length()
	var mid := (from_pos + to_pos) * 0.5
	var angle_z := atan2(diff.y, diff.x)

	var body := StaticBody3D.new()
	body.name = "StairRamp"
	body.position = mid
	body.rotation.z = angle_z
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 0.2, width)
	col.shape = shape
	body.add_child(col)

	# Visual wooden steps along the ramp
	var step_count := 8
	for i in range(step_count):
		var t := (float(i) + 0.5) / float(step_count)
		var step_pos := from_pos.lerp(to_pos, t)
		_add_box_mat(parent, "Step_%d" % i, step_pos + Vector3(0.0, -0.05, 0.0), Vector3(length / float(step_count) + 0.1, 0.16, width), _wood_mat, false)


func _add_wall_divider_with_arch(parent: Node3D, node_name: String, x_pos: float, y_base: float, height: float, color: Color) -> void:
	var arch := Node3D.new()
	arch.name = node_name
	arch.position = Vector3(x_pos, y_base, 0.0)
	parent.add_child(arch)
	# Back pier and top header leaving wide open walk-through in Z (-2.2..2.8)
	_add_box(arch, "BackPier", Vector3(0.0, height * 0.5, -3.0), Vector3(0.28, height, 1.1), color, true)
	_add_box(arch, "Header", Vector3(0.0, height - 0.35, 0.0), Vector3(0.28, 0.7, 7.2), color, false)


func _add_window(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var win := Node3D.new()
	win.name = node_name
	win.position = pos
	parent.add_child(win)
	_add_box(win, "Frame", Vector3.ZERO, Vector3(1.8, 1.35, 0.12), Color(0.97, 0.97, 0.99), false)
	var glass := _add_box(win, "Glass", Vector3(0.0, 0.0, 0.03), Vector3(1.5, 1.05, 0.08), Color(0.66, 0.88, 0.99, 0.42), false)
	if glass.material_override is StandardMaterial3D:
		(glass.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _add_box_mat(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if has_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)

	return mesh_inst


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool) -> MeshInstance3D:
	return _add_box_mat(parent, node_name, pos, size, _make_toon_material(color), has_collision)


func _add_cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	mesh_inst.mesh = cyl
	mesh_inst.material_override = _make_toon_material(color)
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if has_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)

	return mesh_inst


func _add_cone(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 12
	mesh_inst.mesh = cyl
	mesh_inst.material_override = _make_toon_material(color)
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if has_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius * 0.72
		shape.height = height
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)

	return mesh_inst


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mesh_inst.mesh = sph
	mesh_inst.material_override = _make_toon_material(color)
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if has_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = radius
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)

	return mesh_inst


func _add_invisible_wall(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _make_toon_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.86
	return mat
