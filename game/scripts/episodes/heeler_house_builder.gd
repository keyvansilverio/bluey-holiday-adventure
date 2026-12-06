class_name HeelerHouseBuilder
extends Node3D

## Builds the full-screen Cozy Console 2.5D Heeler House + Backyard Queenslander diorama.
## Floors extend seamlessly from z = -4.2 to z = +13.0 with foreground framing props so
## 100% of the viewport bottom is filled with honey-oak floorboards, rugs, and grass.

const FLOOR_Z_MIN := -4.2
const FLOOR_Z_MAX := 13.0
const FLOOR_DEPTH := 17.2
const FLOOR_CENTER_Z := 4.4
const WALL_Z := -3.8
const WALL_HEIGHT := 5.4
const NURSERY_Y := 3.4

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

	# Outdoor painted horizon seen through French windows and across Backyard
	backdrop = BackdropDiorama.attach(self, BG_BACKYARD_PATH, "house", -5.8)

	_build_exterior_wings()
	_build_parents_bedroom()
	_build_playroom()
	_build_living_room()
	_build_upstairs_nursery()
	_build_backyard()
	_build_foreground_framing()
	_build_perimeter_bounds()

	return {
		"markers": markers,
		"room_bounds": room_bounds,
		"backdrop": backdrop,
	}


func _clear_children() -> void:
	backdrop = null
	for child in get_children():
		child.queue_free()


func _build_exterior_wings() -> void:
	var wings := Node3D.new()
	wings.name = "HouseWings"
	add_child(wings)
	# Left interior wing (-32..-24) so panning far left in Bedroom stays 100% framed
	_add_box_mat(wings, "LeftWingFloor", Vector3(-28.0, -0.25, FLOOR_CENTER_Z), Vector3(8.0, 0.5, FLOOR_DEPTH), _wood_mat, true)
	BackdropDiorama.build_queenslander_wall(wings, "LeftWingWall", -28.0, 8.0, WALL_HEIGHT, 0.0, WALL_Z, Color(0.97, 0.87, 0.78), [], "vj_panel")


func _build_parents_bedroom() -> void:
	var root := Node3D.new()
	root.name = "ParentsBedroom"
	add_child(root)
	room_bounds["parents_bedroom"] = Rect2(-24.0, -2.5, 12.0, 5.2)

	# Full-depth honey-oak floor & peach-cream VJ Queenslander wall
	_add_box_mat(root, "Floor", Vector3(-18.0, -0.25, FLOOR_CENTER_Z), Vector3(12.0, 0.5, FLOOR_DEPTH), _wood_mat, true)
	BackdropDiorama.build_queenslander_wall(root, "BedroomWall", -18.0, 12.0, WALL_HEIGHT, 0.0, WALL_Z, Color(0.97, 0.87, 0.78), [-19.5], "vj_panel")
	_add_arch_column(root, "BedroomArch", -12.0, 0.0, 3.7, Color(0.98, 0.96, 0.90))

	# Quilted double bed
	_add_box_mat(root, "BedFrame", Vector3(-20.4, 0.28, -1.9), Vector3(3.4, 0.48, 2.3), BackdropDiorama.make_painted_prop_material(Color(0.58, 0.38, 0.24), "soft"), true)
	_add_box_mat(root, "BedHeadboard", Vector3(-22.0, 0.92, -1.9), Vector3(0.28, 1.25, 2.35), BackdropDiorama.make_painted_prop_material(Color(0.50, 0.31, 0.19), "soft"), true)
	_add_box_mat(root, "Mattress", Vector3(-20.3, 0.60, -1.9), Vector3(3.15, 0.24, 2.1), BackdropDiorama.make_painted_prop_material(Color(0.98, 0.97, 0.95), "soft"), false)
	_add_box_mat(root, "Quilt", Vector3(-19.7, 0.68, -1.9), Vector3(2.1, 0.20, 2.16), BackdropDiorama.make_painted_prop_material(Color(0.42, 0.69, 0.88), "stripes"), false)
	_add_box_mat(root, "PillowA", Vector3(-21.3, 0.78, -2.35), Vector3(0.55, 0.16, 0.80), BackdropDiorama.make_painted_prop_material(Color(0.99, 0.93, 0.68), "soft"), false)
	_add_box_mat(root, "PillowB", Vector3(-21.3, 0.78, -1.45), Vector3(0.55, 0.16, 0.80), BackdropDiorama.make_painted_prop_material(Color(0.99, 0.93, 0.68), "soft"), false)

	# Wardrobe on far left
	_add_box_mat(root, "Wardrobe", Vector3(-23.0, 1.05, -2.8), Vector3(1.2, 2.1, 0.9), BackdropDiorama.make_painted_prop_material(Color(0.76, 0.56, 0.38), "soft"), true)

	# Nightstand + glowing warm bedside lamp + Sticker Book prop
	_add_box_mat(root, "Nightstand", Vector3(-17.8, 0.36, -2.65), Vector3(0.9, 0.72, 0.8), BackdropDiorama.make_painted_prop_material(Color(0.64, 0.45, 0.29), "soft"), true)
	_add_cylinder(root, "LampBase", Vector3(-18.0, 0.80, -2.7), 0.10, 0.16, Color(0.95, 0.88, 0.74), false)
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color(1.0, 0.91, 0.62)
	shade_mat.emission_enabled = true
	shade_mat.emission = Color(1.0, 0.86, 0.45)
	shade_mat.emission_energy_multiplier = 0.55
	_add_cone_mat(root, "LampShade", Vector3(-18.0, 0.98, -2.7), 0.22, 0.24, shade_mat, false)

	_add_box(root, "StickerBookProp", Vector3(-17.55, 0.76, -2.55), Vector3(0.48, 0.08, 0.34), Color(0.22, 0.58, 0.92), false)
	_add_box(root, "StickerBookStar", Vector3(-17.55, 0.81, -2.55), Vector3(0.16, 0.03, 0.16), Color(0.99, 0.83, 0.22), false)

	# Oval braided rug
	var rug := _add_cylinder_mat(root, "BedroomRug", Vector3(-16.2, 0.02, 0.4), 1.9, 0.035, BackdropDiorama.make_cozy_rug_material("woven"), false)
	rug.scale = Vector3(1.25, 1.0, 0.82)

	markers["player_spawn"] = Vector3(-16.5, 0.2, 0.4)
	markers["sister_spawn"] = Vector3(-14.8, 0.2, -0.7)
	markers["bandit_bedroom"] = Vector3(-18.8, 0.2, -0.4)
	markers["chilli_bedroom"] = Vector3(-16.0, 0.2, -1.2)
	markers["sticker_book_prop"] = Vector3(-17.55, 0.85, -2.55)


func _build_playroom() -> void:
	var root := Node3D.new()
	root.name = "Playroom"
	add_child(root)
	room_bounds["playroom"] = Rect2(-12.0, -2.5, 14.0, 5.2)

	# Full-depth honey-oak floor & buttercream VJ wall
	_add_box_mat(root, "Floor", Vector3(-5.0, -0.25, FLOOR_CENTER_Z), Vector3(14.0, 0.5, FLOOR_DEPTH), _wood_mat, true)
	BackdropDiorama.build_queenslander_wall(root, "PlayroomWall", -5.0, 14.0, WALL_HEIGHT, 0.0, WALL_Z, Color(0.98, 0.94, 0.76), [-8.5, -2.0], "vj_panel")
	_add_arch_column(root, "PlayroomArch", 2.0, 0.0, 3.7, Color(0.98, 0.96, 0.90))

	# Overhead colorful bunting flags
	var bunting_cols := [Color(0.95, 0.34, 0.36), Color(0.32, 0.68, 0.94), Color(0.98, 0.82, 0.22), Color(0.46, 0.82, 0.44), Color(0.96, 0.54, 0.72)]
	for i in range(11):
		var bx := -10.8 + float(i) * 1.15
		var sag := sin(float(i) / 10.0 * PI) * 0.32
		var flag := _add_cone_mat(root, "BuntingFlag_%d" % i, Vector3(bx, 3.65 - sag, -2.7), 0.16, 0.30, BackdropDiorama.make_painted_prop_material(bunting_cols[i % bunting_cols.size()], "soft"), false)
		flag.rotation_degrees.z = 180.0

	# Iconic Watermelon Circular Rug
	_add_cylinder_mat(root, "WatermelonRug", Vector3(-5.2, 0.025, 0.5), 2.75, 0.035, BackdropDiorama.make_cozy_rug_material("watermelon"), false)

	# Blue striped teepee tent with wooden poles & warm fairy light
	var tent := Node3D.new()
	tent.name = "BluePlayTent"
	tent.position = Vector3(-9.5, 0.0, -1.9)
	root.add_child(tent)
	_add_cone_mat(tent, "TentCanopy", Vector3(0.0, 1.15, 0.0), 1.45, 2.3, BackdropDiorama.make_painted_prop_material(Color(0.22, 0.52, 0.88), "stripes"), true)
	_add_box(tent, "TentDoor", Vector3(0.0, 0.55, 0.92), Vector3(0.85, 1.1, 0.32), Color(0.12, 0.24, 0.45), false)
	for pole_x in [-1.0, 1.0]:
		_add_cylinder_mat(tent, "TentPole_%s" % str(pole_x), Vector3(pole_x, 0.85, 0.78), 0.06, 1.7, _wood_mat, false)
	var fairy_mat := StandardMaterial3D.new()
	fairy_mat.albedo_color = Color(1.0, 0.94, 0.62)
	fairy_mat.emission_enabled = true
	fairy_mat.emission = Color(1.0, 0.86, 0.38)
	fairy_mat.emission_energy_multiplier = 0.85
	_add_sphere_mat(tent, "FairyLight", Vector3(0.0, 2.35, 0.0), 0.16, fairy_mat, false)

	# Wooden toy shelves with colorful bins, art easel & toy basket
	_add_box_mat(root, "PlayroomShelf", Vector3(-5.8, 0.85, -3.1), Vector3(2.4, 1.7, 0.6), BackdropDiorama.make_painted_prop_material(Color(0.96, 0.92, 0.84), "soft"), true)
	_add_box_mat(root, "ShelfBinBlue", Vector3(-6.4, 0.42, -2.9), Vector3(0.65, 0.42, 0.5), BackdropDiorama.make_painted_prop_material(Color(0.32, 0.64, 0.92), "soft"), false)
	_add_box_mat(root, "ShelfBinCoral", Vector3(-5.2, 0.42, -2.9), Vector3(0.65, 0.42, 0.5), BackdropDiorama.make_painted_prop_material(Color(0.94, 0.46, 0.38), "soft"), false)

	_add_box_mat(root, "ArtEaselBoard", Vector3(-2.5, 1.05, -2.5), Vector3(0.85, 1.05, 0.12), BackdropDiorama.make_painted_prop_material(Color(0.98, 0.97, 0.94), "soft"), false)
	_add_box_mat(root, "ArtEaselLeg", Vector3(-2.5, 0.55, -2.6), Vector3(0.14, 1.1, 0.45), _wood_mat, false)

	_add_cylinder_mat(root, "ToyBasket", Vector3(-0.9, 0.32, -2.1), 0.55, 0.64, BackdropDiorama.make_cozy_rug_material("woven"), true)

	markers["playroom_center"] = Vector3(-5.2, 0.2, 0.5)
	markers["critter_lion"] = Vector3(-4.6, 0.35, -0.2)
	markers["critter_monkey"] = Vector3(-8.0, 0.35, -0.1)
	markers["critter_duck"] = Vector3(-1.3, 0.35, 1.2)
	markers["keepy_playroom_balloon"] = Vector3(-5.2, 1.9, 0.4)


func _build_living_room() -> void:
	var root := Node3D.new()
	root.name = "LivingRoom"
	add_child(root)
	room_bounds["living_room"] = Rect2(2.0, -2.5, 14.0, 5.2)

	# Full-depth honey-oak floor & iconic Heeler sage-green VJ wall with wide sunny windows
	_add_box_mat(root, "Floor", Vector3(9.0, -0.25, FLOOR_CENTER_Z), Vector3(14.0, 0.5, FLOOR_DEPTH), _wood_mat, true)
	BackdropDiorama.build_queenslander_wall(root, "LivingWall", 9.0, 14.0, WALL_HEIGHT, 0.0, WALL_Z, Color(0.66, 0.81, 0.71), [6.0, 12.5], "vj_panel")
	_add_arch_column(root, "BackyardDoorway", 16.0, 0.0, 3.7, Color(0.98, 0.96, 0.90))

	# Plump cream/orange-striped sectional sofa + colorful cushions
	var sofa_mat := BackdropDiorama.make_painted_prop_material(Color(0.93, 0.54, 0.36), "stripes")
	var cushion_a := BackdropDiorama.make_painted_prop_material(Color(0.98, 0.84, 0.28), "soft")
	var cushion_b := BackdropDiorama.make_painted_prop_material(Color(0.42, 0.74, 0.90), "soft")
	_add_box_mat(root, "SofaBase", Vector3(5.3, 0.35, -2.0), Vector3(3.4, 0.7, 1.3), sofa_mat, true)
	_add_box_mat(root, "SofaBack", Vector3(5.3, 0.92, -2.55), Vector3(3.4, 0.95, 0.35), sofa_mat, true)
	_add_box_mat(root, "SofaArmL", Vector3(3.75, 0.68, -2.0), Vector3(0.35, 0.72, 1.3), sofa_mat, true)
	_add_box_mat(root, "SofaArmR", Vector3(6.85, 0.68, -2.0), Vector3(0.35, 0.72, 1.3), sofa_mat, true)
	_add_box_mat(root, "SofaCushionL", Vector3(4.45, 0.82, -2.1), Vector3(0.48, 0.38, 0.25), cushion_a, false)
	_add_box_mat(root, "SofaCushionR", Vector3(6.15, 0.82, -2.1), Vector3(0.48, 0.38, 0.25), cushion_b, false)

	# Woven chevron pastel rug & round oak coffee table
	_add_cylinder_mat(root, "LivingRug", Vector3(5.5, 0.02, 0.4), 2.25, 0.03, BackdropDiorama.make_cozy_rug_material("chevron"), false)
	_add_cylinder_mat(root, "CoffeeTableTop", Vector3(5.5, 0.45, 0.4), 0.78, 0.12, _wood_mat, true)
	_add_cylinder_mat(root, "CoffeeTableLeg", Vector3(5.5, 0.22, 0.4), 0.20, 0.44, _wood_mat, false)

	# Walkable wooden staircase along back wall up to Upstairs Nursery (x = 7.4 -> 12.7, y = 0 -> 3.4, z = -1.9)
	_build_stair_ramp(root, Vector3(7.4, 0.0, -1.9), Vector3(12.7, NURSERY_Y, -1.9), 1.75)

	markers["living_room_center"] = Vector3(6.0, 0.2, 0.8)
	markers["critter_penguin"] = Vector3(5.5, 0.58, 0.4)
	markers["critter_spider"] = Vector3(11.4, 0.35, 1.2)
	markers["stairs_bottom"] = Vector3(7.4, 0.2, -1.9)


func _build_upstairs_nursery() -> void:
	var root := Node3D.new()
	root.name = "UpstairsNursery"
	add_child(root)
	room_bounds["upstairs_nursery"] = Rect2(2.0, -3.5, 12.2, 6.2)

	# Floor slab split cleanly around stairwell opening (x = 7.4..12.7, z = -2.8..-1.0)
	_add_box_mat(root, "NurseryFloorLeft", Vector3(4.9, NURSERY_Y - 0.18, -0.4), Vector3(5.8, 0.36, 6.4), _wood_mat, true)
	_add_box_mat(root, "NurseryFloorFront", Vector3(10.7, NURSERY_Y - 0.18, 0.95), Vector3(5.8, 0.36, 3.7), _wood_mat, true)
	_add_box_mat(root, "NurseryLanding", Vector3(13.4, NURSERY_Y - 0.18, -2.25), Vector3(1.6, 0.36, 2.7), _wood_mat, true)

	# Mint VJ Queenslander wall (height 4.2, window opening for balloon)
	BackdropDiorama.build_queenslander_wall(root, "NurseryWall", 8.1, 12.2, 4.2, NURSERY_Y, -3.7, Color(0.76, 0.90, 0.84), [5.2, 10.6], "vj_panel")
	_add_box(root, "StairRailing", Vector3(10.2, NURSERY_Y + 0.45, -0.95), Vector3(5.0, 0.12, 0.12), Color(0.98, 0.96, 0.92), true)

	# Baby Crib + hanging colorful mobile
	_add_box_mat(root, "CribBase", Vector3(3.4, NURSERY_Y + 0.35, -2.4), Vector3(2.1, 0.5, 1.2), BackdropDiorama.make_painted_prop_material(Color(0.98, 0.97, 0.94), "soft"), true)
	_add_box(root, "CribRailBack", Vector3(3.4, NURSERY_Y + 0.85, -2.95), Vector3(2.1, 0.7, 0.12), Color(0.98, 0.97, 0.94), true)
	_add_box(root, "CribRailFront", Vector3(3.4, NURSERY_Y + 0.85, -1.85), Vector3(2.1, 0.7, 0.12), Color(0.98, 0.97, 0.94), true)
	_add_box_mat(root, "CribBlanket", Vector3(3.4, NURSERY_Y + 0.62, -2.4), Vector3(1.85, 0.14, 1.0), BackdropDiorama.make_painted_prop_material(Color(0.98, 0.78, 0.86), "dots"), false)
	_add_cylinder(root, "MobileStand", Vector3(2.6, NURSERY_Y + 1.45, -2.4), 0.04, 1.3, Color(0.98, 0.96, 0.90), false)
	for mi in range(3):
		var mc: Color = [Color(0.98, 0.82, 0.24), Color(0.46, 0.78, 0.96), Color(0.96, 0.50, 0.68)][mi]
		_add_sphere(root, "MobileCharm_%d" % mi, Vector3(3.0 + float(mi) * 0.35, NURSERY_Y + 1.85, -2.4), 0.11, mc, false)

	# Pastel polka rug
	_add_cylinder_mat(root, "NurseryRug", Vector3(7.4, NURSERY_Y + 0.02, 0.6), 1.7, 0.03, BackdropDiorama.make_cozy_rug_material("polka"), false)

	markers["nursery_landing"] = Vector3(13.2, NURSERY_Y + 0.2, -2.0)
	markers["nursery_window"] = Vector3(13.6, NURSERY_Y + 1.5, 0.2)
	markers["stripey_box_spawn"] = Vector3(8.5, NURSERY_Y + 0.05, 0.6)
	markers["baby_pram_spawn"] = Vector3(6.2, NURSERY_Y + 0.05, 0.6)
	markers["nursery_reward_balloon"] = Vector3(3.4, NURSERY_Y + 0.85, 0.6)
	markers["bandit_80s_photo"] = Vector3(3.4, NURSERY_Y + 0.35, 0.6)


func _build_backyard() -> void:
	var root := Node3D.new()
	root.name = "Backyard"
	add_child(root)
	room_bounds["backyard"] = Rect2(16.0, -2.5, 24.0, 5.2)

	# White Queenslander veranda porch & wooden railing (x = 16..18.6)
	_add_box_mat(root, "VerandaDeck", Vector3(17.3, 0.0, FLOOR_CENTER_Z), Vector3(2.8, 0.4, FLOOR_DEPTH), _wood_mat, true)
	_add_box_mat(root, "VerandaRoof", Vector3(17.4, 3.35, -0.5), Vector3(3.1, 0.22, 8.2), BackdropDiorama.make_painted_prop_material(Color(0.90, 0.42, 0.35), "stripes"), false)
	for z_post in [-3.4, 2.8]:
		_add_box(root, "VerandaPost_%s" % str(z_post), Vector3(18.55, 1.7, z_post), Vector3(0.22, 3.2, 0.22), Color(0.98, 0.97, 0.95), true)
	_add_box(root, "VerandaRailBack", Vector3(17.3, 0.72, -3.4), Vector3(2.6, 0.12, 0.14), Color(0.98, 0.97, 0.95), false)
	_build_stair_ramp(root, Vector3(20.1, 0.0, 0.0), Vector3(18.6, 0.2, 0.0), 5.6)

	# Full-depth lush backyard grass extending through x = 50 and z = +13.0
	_add_box_mat(root, "GrassLawn", Vector3(34.5, -0.25, FLOOR_CENTER_Z), Vector3(31.5, 0.5, FLOOR_DEPTH), _grass_mat, true)

	# Stepping stones & garden picket fence
	for step_i in range(5):
		_add_box_mat(root, "SteppingStone_%d" % step_i, Vector3(21.2 + float(step_i) * 1.45, 0.015, 0.1 + sin(float(step_i)) * 0.35), Vector3(0.88, 0.04, 0.68), _stone_mat, false)
	var fence_mat := BackdropDiorama.make_painted_prop_material(Color(0.78, 0.62, 0.42), "soft")
	_add_box_mat(root, "BackFenceRail", Vector3(29.0, 0.46, -3.75), Vector3(22.0, 0.92, 0.18), fence_mat, true)
	_add_box_mat(root, "RightFenceRail", Vector3(40.2, 0.46, 0.0), Vector3(0.2, 0.92, 7.6), fence_mat, true)

	# Vibrant Poinciana tree with pink/red blossom canopy
	var tree := Node3D.new()
	tree.name = "PoincianaTree"
	tree.position = Vector3(28.5, 0.0, -2.1)
	root.add_child(tree)
	_add_cylinder_mat(tree, "Trunk", Vector3(0.0, 1.85, 0.0), 0.58, 3.7, BackdropDiorama.make_painted_prop_material(Color(0.49, 0.33, 0.22), "soft"), true)
	var leaf_mat := BackdropDiorama.make_painted_prop_material(Color(0.27, 0.65, 0.30), "dots")
	_add_sphere_mat(tree, "CanopyCenter", Vector3(0.0, 4.2, 0.0), 2.45, leaf_mat, false)
	_add_sphere_mat(tree, "CanopyLeft", Vector3(-1.75, 3.8, 0.3), 1.75, leaf_mat, false)
	_add_sphere_mat(tree, "CanopyRight", Vector3(1.85, 3.75, -0.2), 1.80, leaf_mat, false)
	var blossom_offsets := [
		Vector3(-1.4, 4.8, 0.8), Vector3(0.4, 5.2, 0.6), Vector3(1.6, 4.6, 0.5),
		Vector3(-0.7, 4.3, 1.4), Vector3(1.1, 4.0, 1.1), Vector3(-2.1, 4.0, 0.7),
	]
	for i in range(blossom_offsets.size()):
		var col := Color(0.95, 0.28, 0.42) if i % 2 == 0 else Color(0.98, 0.45, 0.58)
		_add_sphere_mat(tree, "Blossom_%d" % i, blossom_offsets[i], 0.64, BackdropDiorama.make_painted_prop_material(col, "soft"), false)

	# Backyard wooden picnic table & sandbox
	_add_box_mat(root, "PicnicTableTop", Vector3(32.0, 0.62, -1.9), Vector3(2.1, 0.14, 1.2), _wood_mat, true)
	_add_box_mat(root, "PicnicBench", Vector3(32.0, 0.34, -1.05), Vector3(2.0, 0.12, 0.45), _wood_mat, false)
	_add_box(root, "SandboxFrame", Vector3(23.5, 0.14, 1.4), Vector3(2.8, 0.28, 2.0), Color(0.88, 0.42, 0.28), true)
	_add_box_mat(root, "SandboxSand", Vector3(23.5, 0.18, 1.4), Vector3(2.4, 0.24, 1.65), _sand_mat, false)

	markers["backyard_center"] = Vector3(22.5, 0.2, 0.2)
	markers["keepy_backyard_balloon"] = Vector3(25.0, 1.9, 0.2)
	markers["poinciana_tree"] = Vector3(28.5, 0.2, -0.5)
	markers["sandbox"] = Vector3(23.5, 0.35, 1.4)


func _build_foreground_framing() -> void:
	var fg := Node3D.new()
	fg.name = "ForegroundFraming"
	add_child(fg)

	var props := [
		["potted_plant", Vector3(-22.5, 0.0, 4.0)],
		["book_stack", Vector3(-18.2, 0.0, 3.8)],
		["floor_cushion", Vector3(-14.2, 0.0, 4.4)],
		["toy_blocks", Vector3(-10.5, 0.0, 3.8)],
		["floor_cushion", Vector3(-6.5, 0.0, 4.8)],
		["book_stack", Vector3(-2.4, 0.0, 3.9)],
		["potted_plant", Vector3(0.5, 0.0, 5.2)],
		["potted_plant", Vector3(3.6, 0.0, 4.0)],
		["floor_cushion", Vector3(8.2, 0.0, 4.6)],
		["book_stack", Vector3(13.0, 0.0, 3.8)],
		["wildflowers", Vector3(20.2, 0.0, 3.9)],
		["grass_tuft", Vector3(24.5, 0.0, 4.8)],
		["picnic_basket", Vector3(27.8, 0.0, 3.7)],
		["wildflowers", Vector3(31.8, 0.0, 4.5)],
		["grass_tuft", Vector3(35.2, 0.0, 5.4)],
	]
	for entry in props:
		BackdropDiorama.build_cozy_foreground_prop(fg, str(entry[0]), entry[1])


func _build_perimeter_bounds() -> void:
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(6.0, 3.0, 2.85), Vector3(72.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(6.0, 3.0, -2.85), Vector3(72.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-23.8, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(36.8, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))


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

	var step_count := 8
	for i in range(step_count):
		var t := (float(i) + 0.5) / float(step_count)
		var step_pos := from_pos.lerp(to_pos, t)
		_add_box_mat(parent, "Step_%d" % i, step_pos + Vector3(0.0, -0.05, 0.0), Vector3(length / float(step_count) + 0.1, 0.16, width), _wood_mat, false)


func _add_arch_column(parent: Node3D, node_name: String, x_pos: float, y_base: float, height: float, color: Color) -> void:
	var arch := Node3D.new()
	arch.name = node_name
	arch.position = Vector3(x_pos, y_base, 0.0)
	parent.add_child(arch)
	_add_box(arch, "ArchColumn", Vector3(0.0, height * 0.5, -3.45), Vector3(0.32, height, 0.42), color, false)
	_add_box(arch, "HeaderBeam", Vector3(0.0, height - 0.16, -1.6), Vector3(0.28, 0.30, 3.9), color, false)


func _spawn_primitive(parent: Node3D, node_name: String, pos: Vector3, mesh: Mesh, mat: Material, col_shape: Shape3D) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if col_shape != null:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		col.shape = col_shape
		body.add_child(col)
		parent.add_child(body)

	return mesh_inst


func _add_box_mat(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, has_collision: bool) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var shape: BoxShape3D = null
	if has_collision:
		shape = BoxShape3D.new()
		shape.size = size
	return _spawn_primitive(parent, node_name, pos, box, mat, shape)


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool) -> MeshInstance3D:
	return _add_box_mat(parent, node_name, pos, size, _make_toon_material(color), has_collision)


func _add_cylinder_mat(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, mat: Material, has_collision: bool) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	var shape: CylinderShape3D = null
	if has_collision:
		shape = CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
	return _spawn_primitive(parent, node_name, pos, cyl, mat, shape)


func _add_cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	return _add_cylinder_mat(parent, node_name, pos, radius, height, _make_toon_material(color), has_collision)


func _add_cone_mat(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, mat: Material, has_collision: bool) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 12
	var shape: CylinderShape3D = null
	if has_collision:
		shape = CylinderShape3D.new()
		shape.radius = radius * 0.72
		shape.height = height
	return _spawn_primitive(parent, node_name, pos, cyl, mat, shape)


func _add_sphere_mat(parent: Node3D, node_name: String, pos: Vector3, radius: float, mat: Material, has_collision: bool) -> MeshInstance3D:
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	var shape: SphereShape3D = null
	if has_collision:
		shape = SphereShape3D.new()
		shape.radius = radius
	return _spawn_primitive(parent, node_name, pos, sph, mat, shape)


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, color: Color, has_collision: bool) -> MeshInstance3D:
	return _add_sphere_mat(parent, node_name, pos, radius, _make_toon_material(color), has_collision)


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
