class_name CreekBuilder
extends Node3D

## Builds the procedural cel-shaded 2.5D Granddad's Cabin & Creek diorama.
## Exposes markers, stepping stones, and water material for Episode 4 & Free-Roam.

const FLOOR_Z_MIN := -4.0
const FLOOR_Z_MAX := 4.0
const VISUAL_FLOOR_Z_CENTER := 4.65
const VISUAL_FLOOR_Z_DEPTH := 17.7
const BACKDROP_SCRIPT := preload("res://scripts/core/backdrop_diorama.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")

var markers: Dictionary = {}
var room_bounds: Dictionary = {}
var water_material: StandardMaterial3D
var stepping_stones: Array[Node3D] = []
var _backdrop: Node3D


func build_creek() -> Dictionary:
	_clear_children()
	markers.clear()
	room_bounds.clear()
	stepping_stones.clear()

	_build_environment_lighting()
	_backdrop = BACKDROP_SCRIPT.attach(self, "res://assets/art/bg_creek.png", "creek", -5.8)
	_build_cabin_porch()
	_build_creek_water_and_crossing()
	_build_east_creek_bank()
	_build_treasure_ridge()
	_build_cozy_foreground_props()
	_build_perimeter_walls()

	return {
		"markers": markers,
		"room_bounds": room_bounds,
		"water_material": water_material,
		"stepping_stones": stepping_stones,
	}


func _clear_children() -> void:
	for child in get_children():
		child.queue_free()


func _build_environment_lighting() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.85, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.96, 0.90)
	env.ambient_light_energy = 0.75
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.96, 0.85)
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-46.0, 28.0, 0.0)
	add_child(sun)


func _build_cabin_porch() -> void:
	var root := Node3D.new()
	root.name = "CabinPorch"
	add_child(root)

	room_bounds["cabin_porch"] = Rect2(-25.0, FLOOR_Z_MIN, 18.5, 8.0)

	# Outer left meadow wing + seamless full-depth cabin timber deck (z = -4.2 .. +13.5)
	var left_meadow := _add_box(root, "LeftMeadowWing", Vector3(-31.0, -0.35, VISUAL_FLOOR_Z_CENTER), Vector3(12.2, 0.5, VISUAL_FLOOR_Z_DEPTH), Color(0.42, 0.76, 0.35), false)
	left_meadow.material_override = BACKDROP_SCRIPT.make_textured_floor_material("grass")

	var porch_floor := _add_box(root, "PorchFloor", Vector3(-15.75, -0.25, VISUAL_FLOOR_Z_CENTER), Vector3(18.5, 0.5, VISUAL_FLOOR_Z_DEPTH), Color(0.76, 0.56, 0.36), true)
	porch_floor.material_override = BACKDROP_SCRIPT.make_textured_floor_material("wood")

	# Queenslander cabin wall with French windows looking out onto the creek woods (z = -3.95)
	BACKDROP_SCRIPT.build_queenslander_wall(root, "CabinBackWall", -18.2, 13.6, 5.2, 0.0, -3.95, Color(0.95, 0.87, 0.72), [-21.0, -14.8], "vj_panel")
	var left_trim := _add_box(root, "CabinLeftTrim", Vector3(-24.85, 0.22, 0.0), Vector3(0.28, 0.45, 8.4), Color(0.54, 0.36, 0.22), true)
	left_trim.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.54, 0.36, 0.22), "soft")

	# Open timber veranda posts & railing looking toward the creek
	for x_post in [-11.2, -8.8, -6.9]:
		var post := _add_box(root, "PorchPost_%s" % str(x_post), Vector3(x_post, 1.5, -3.75), Vector3(0.22, 3.0, 0.22), Color(0.52, 0.34, 0.20), true)
		post.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.52, 0.34, 0.20), "soft")
	var veranda_rail := _add_box(root, "VerandaRail", Vector3(-9.0, 0.55, -3.75), Vector3(4.5, 0.14, 0.16), Color(0.96, 0.94, 0.88), false)
	veranda_rail.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.96, 0.94, 0.88), "soft")

	# Warm woven cabin rug beneath Xylophone & Rug Island
	var cabin_rug := _add_cylinder(root, "CabinWovenRug", Vector3(-18.6, 0.015, 0.1), 3.4, 0.03, Color(0.90, 0.80, 0.65), false)
	cabin_rug.material_override = BACKDROP_SCRIPT.make_cozy_rug_material("woven")

	# 1. High Shelf for Garbage Bags (reachable with movable stool on z=0; player walks cleanly underneath!)
	var shelf := _add_box(root, "SupplyShelf", Vector3(-12.0, 1.66, 0.0), Vector3(2.3, 0.22, 1.4), Color(0.84, 0.63, 0.40), true)
	shelf.material_override = BACKDROP_SCRIPT.make_textured_floor_material("wood")
	_add_box(root, "ShelfBracketL", Vector3(-12.9, 0.85, -0.75), Vector3(0.16, 1.55, 0.16), Color(0.54, 0.36, 0.22), false)
	_add_box(root, "ShelfBracketR", Vector3(-11.1, 0.85, -0.75), Vector3(0.16, 1.55, 0.16), Color(0.54, 0.36, 0.22), false)

	# 2. Rug Island Mound for Shovel (stepped cozy cushions & blankets on z=0)
	var r1 := _add_cylinder(root, "RugMoundBase", Vector3(-16.6, 0.225, 0.0), 1.85, 0.45, Color(0.88, 0.46, 0.38), true)
	r1.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.88, 0.46, 0.38), "stripes")
	var r2 := _add_cylinder(root, "RugMoundMid", Vector3(-16.6, 0.675, 0.0), 1.32, 0.45, Color(0.96, 0.78, 0.32), true)
	r2.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.96, 0.78, 0.32), "dots")
	var r3 := _add_cylinder(root, "RugMoundTop", Vector3(-16.6, 1.125, 0.0), 0.85, 0.45, Color(0.42, 0.76, 0.68), true)
	r3.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.42, 0.76, 0.68), "soft")

	# 3. Bouncy Camp Beds (primary bed on z=0 lane, spare bed in background z=-2.0)
	for bed_spec in [
		{"name": "CampBedA", "pos": Vector3(-9.4, 0.32, 0.0), "quilt": Color(0.36, 0.68, 0.92)},
		{"name": "CampBedB", "pos": Vector3(-9.4, 0.32, -2.0), "quilt": Color(0.94, 0.56, 0.36)},
	]:
		var bp: Vector3 = bed_spec["pos"]
		var bf := _add_box(root, bed_spec["name"] + "_Frame", bp + Vector3(0.0, -0.08, 0.0), Vector3(2.2, 0.32, 1.4), Color(0.58, 0.39, 0.24), true)
		bf.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.58, 0.39, 0.24), "soft")
		var bm := _add_box(root, bed_spec["name"] + "_Mattress", bp + Vector3(0.0, 0.16, 0.0), Vector3(2.05, 0.24, 1.28), bed_spec["quilt"], true)
		bm.material_override = BACKDROP_SCRIPT.make_painted_prop_material(bed_spec["quilt"], "stripes")
		var bpil := _add_box(root, bed_spec["name"] + "_Pillow", bp + Vector3(-0.72, 0.32, 0.0), Vector3(0.45, 0.16, 0.90), Color(0.99, 0.96, 0.84), false)
		bpil.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.99, 0.96, 0.84), "soft")

	markers["player_spawn"] = Vector3(-22.0, 0.2, 0.0)
	markers["companion_spawn"] = Vector3(-23.2, 0.2, -1.45)
	markers["xylophone_pos"] = Vector3(-20.0, 0.0, 0.0)
	markers["mort_porch_pos"] = Vector3(-18.6, 0.2, -1.45)
	markers["stool_spawn"] = Vector3(-13.9, 0.05, 0.0)
	markers["shelf_garbage_bags"] = Vector3(-12.0, 2.02, 0.0)
	markers["rug_island_shovel"] = Vector3(-16.6, 1.55, 0.0)
	markers["bed_bounce_spray"] = Vector3(-9.4, 2.95, 0.0)
	markers["bed_a"] = Vector3(-9.4, 0.56, 0.0)
	markers["bed_b"] = Vector3(-9.4, 0.56, -2.0)


func _build_creek_water_and_crossing() -> void:
	var root := Node3D.new()
	root.name = "CreekCrossing"
	add_child(root)

	room_bounds["creek_crossing"] = Rect2(-6.5, FLOOR_Z_MIN, 13.7, 8.0)

	# Creek bed floor & full-depth water spanning z = -4.2 .. +13.5
	_add_box(root, "CreekBed", Vector3(10.5, -0.78, VISUAL_FLOOR_Z_CENTER), Vector3(44.0, 0.3, VISUAL_FLOOR_Z_DEPTH + 0.4), Color(0.44, 0.39, 0.28), true)

	# Water surface spanning crossing AND curving behind east bank (initially murky!)
	water_material = BACKDROP_SCRIPT.make_textured_floor_material("water")
	water_material.albedo_color = Color(0.50, 0.48, 0.30, 0.88)
	water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_material.roughness = 0.22
	water_material.metallic = 0.06

	var cross_water := MeshInstance3D.new()
	cross_water.name = "CrossingWater"
	var cw_box := BoxMesh.new()
	cw_box.size = Vector3(14.0, 0.14, VISUAL_FLOOR_Z_DEPTH)
	cross_water.mesh = cw_box
	cross_water.material_override = water_material
	cross_water.position = Vector3(0.3, -0.32, VISUAL_FLOOR_Z_CENTER)
	root.add_child(cross_water)

	var stream_water := MeshInstance3D.new()
	stream_water.name = "StreamWater"
	var sw_box := BoxMesh.new()
	sw_box.size = Vector3(24.0, 0.14, 2.8)
	stream_water.mesh = sw_box
	stream_water.material_override = water_material
	stream_water.position = Vector3(18.5, -0.32, -3.2)
	root.add_child(stream_water)

	# Wobbly Stepping Stones aligned cleanly along z=0 Mario lane
	var stone_coords := [
		Vector3(-4.4, 0.08, 0.0),
		Vector3(-2.1, 0.10, 0.0),
		Vector3(0.2, 0.08, 0.0),
	]
	for i in stone_coords.size():
		var stone_root := Node3D.new()
		stone_root.name = "SteppingStone_%d" % i
		stone_root.position = stone_coords[i]
		root.add_child(stone_root)

		var mesh := _add_cylinder(stone_root, "StoneMesh", Vector3.ZERO, 0.96, 0.46, Color(0.62, 0.64, 0.62), false)
		mesh.material_override = BACKDROP_SCRIPT.make_textured_floor_material("stone")
		mesh.scale = Vector3(1.05, 1.0, 0.92)
		var body := StaticBody3D.new()
		body.name = "StoneBody"
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.96
		cyl.height = 0.46
		col.shape = cyl
		body.add_child(col)
		stone_root.add_child(body)
		stepping_stones.append(stone_root)

	# Hollow Log Bridge spanning x = 1.6 .. 6.2 on z=0
	var log_root := Node3D.new()
	log_root.name = "FallenLogBridge"
	log_root.position = Vector3(3.9, 0.14, 0.0)
	root.add_child(log_root)

	var log_mesh := MeshInstance3D.new()
	var log_cyl := CylinderMesh.new()
	log_cyl.top_radius = 0.56
	log_cyl.bottom_radius = 0.62
	log_cyl.height = 4.7
	log_cyl.radial_segments = 14
	log_mesh.mesh = log_cyl
	log_mesh.rotation.z = PI * 0.5
	log_mesh.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.52, 0.34, 0.19), "soft")
	log_root.add_child(log_mesh)

	# Flat walkable top collider so players never slip off the round log
	var log_body := StaticBody3D.new()
	log_body.name = "LogCollider"
	var log_col := CollisionShape3D.new()
	var log_box := BoxShape3D.new()
	log_box.size = Vector3(4.8, 0.48, 1.45)
	log_col.shape = log_box
	log_col.position = Vector3(0.0, 0.18, 0.0)
	log_body.add_child(log_col)
	log_root.add_child(log_body)

	markers["creek_bank_west"] = Vector3(-7.4, 0.25, 0.0)
	markers["creek_bank_east"] = Vector3(7.6, 0.25, 0.0)


func _build_east_creek_bank() -> void:
	var root := Node3D.new()
	root.name = "EastCreekBank"
	add_child(root)

	room_bounds["creek_bank"] = Rect2(7.2, FLOOR_Z_MIN, 22.8, 8.0)

	# Lush riverbank grass extending seamlessly from z = -2.15 to z = +13.5 + sandy shore edge
	var bank_floor := _add_box(root, "BankFloor", Vector3(18.5, -0.25, 5.7), Vector3(23.0, 0.5, 15.7), Color(0.42, 0.76, 0.35), true)
	bank_floor.material_override = BACKDROP_SCRIPT.make_textured_floor_material("grass")
	var sandy_shore := _add_box(root, "SandyShore", Vector3(18.5, -0.22, -2.05), Vector3(23.0, 0.44, 0.9), Color(0.84, 0.76, 0.54), true)
	sandy_shore.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")

	# Creek reeds, bushes & eucalyptus trees along background bank (z = -2.2, clear of z=0 & camera)
	for i in range(5):
		var tx := 9.0 + float(i) * 4.5
		var tree := Node3D.new()
		tree.name = "CreekTree_%d" % i
		tree.position = Vector3(tx, 0.0, -2.1)
		root.add_child(tree)
		_add_cylinder(tree, "Trunk", Vector3(0.0, 1.3, 0.0), 0.28, 2.6, Color(0.68, 0.62, 0.52), false)
		_add_sphere(tree, "FoliageA", Vector3(0.0, 2.9, 0.0), 1.2, Color(0.32, 0.66, 0.38), false)
		_add_sphere(tree, "FoliageB", Vector3(0.8, 2.6, 0.2), 0.85, Color(0.38, 0.72, 0.42), false)

	for r_i in range(6):
		var rx := 8.5 + float(r_i) * 3.6
		_add_cylinder(root, "Reed_%d" % r_i, Vector3(rx, 0.35, -2.2), 0.06, 0.9, Color(0.28, 0.58, 0.24), false)

	markers["mort_creek_pos"] = Vector3(10.6, 0.2, -1.45)
	markers["bandit_bag_pos"] = Vector3(13.2, 0.2, -1.55)
	markers["rubbish_spots"] = [
		Vector3(12.2, 0.12, 0.0),
		Vector3(14.8, 0.12, 0.0),
		Vector3(17.5, 0.12, 0.0),
		Vector3(20.0, 0.12, 0.0),
		Vector3(22.4, 0.12, 0.0),
	]
	markers["rock_step_1_spawn"] = Vector3(24.4, 0.05, 0.0)
	markers["rock_step_2_spawn"] = Vector3(25.8, 0.05, 0.0)
	markers["rock_step_1_target"] = Vector3(27.2, 0.05, 0.0)
	markers["rock_step_2_target"] = Vector3(28.7, 0.05, 0.0)
	markers["free_roam_spawn"] = Vector3(12.0, 0.25, 0.0)


func _build_treasure_ridge() -> void:
	var root := Node3D.new()
	root.name = "TreasureRidge"
	add_child(root)

	room_bounds["treasure_ridge"] = Rect2(29.8, FLOOR_Z_MIN, 12.2, 8.0)

	# Elevated sunny ridge (top at y = 1.65) extending seamlessly to z = +13.5 + right wing
	var ridge := _add_box(root, "RidgePlateau", Vector3(36.0, 0.825, VISUAL_FLOOR_Z_CENTER), Vector3(12.4, 1.65, VISUAL_FLOOR_Z_DEPTH), Color(0.52, 0.78, 0.38), true)
	ridge.material_override = BACKDROP_SCRIPT.make_textured_floor_material("grass")
	var right_wing := _add_box(root, "RightRidgeWing", Vector3(50.2, 0.825, VISUAL_FLOOR_Z_CENTER), Vector3(16.0, 1.65, VISUAL_FLOOR_Z_DEPTH), Color(0.52, 0.78, 0.38), false)
	right_wing.material_override = BACKDROP_SCRIPT.make_textured_floor_material("grass")
	var rock_face := _add_box(root, "RidgeRockFace", Vector3(29.9, 0.82, VISUAL_FLOOR_Z_CENTER), Vector3(0.45, 1.64, VISUAL_FLOOR_Z_DEPTH), Color(0.58, 0.55, 0.50), false)
	rock_face.material_override = BACKDROP_SCRIPT.make_textured_floor_material("stone")
	var sand_patch := _add_box(root, "RidgeSandPatch", Vector3(34.2, 1.66, 0.2), Vector3(4.5, 0.04, 3.6), Color(0.90, 0.79, 0.54), false)
	sand_patch.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")

	# Background boulders & wildflower bushes (low border so painted creek backdrop shines)
	var bush_a := _add_sphere(root, "RidgeBushA", Vector3(39.8, 2.0, -2.5), 0.95, Color(0.28, 0.64, 0.32), false)
	bush_a.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.28, 0.64, 0.32), "dots")
	var bush_b := _add_sphere(root, "RidgeBushB", Vector3(40.4, 1.95, 2.4), 0.9, Color(0.32, 0.68, 0.35), false)
	bush_b.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.32, 0.68, 0.35), "dots")
	var ridge_fence := _add_box(root, "RidgeFence", Vector3(41.9, 1.9, 0.0), Vector3(0.4, 0.55, 8.4), Color(0.56, 0.53, 0.48), true)
	ridge_fence.material_override = BACKDROP_SCRIPT.make_textured_floor_material("stone")

	markers["boulder_spawn"] = Vector3(33.5, 1.65, 0.0)
	markers["dig_spot"] = Vector3(33.7, 1.66, 0.0)
	markers["chilli_creek_pos"] = Vector3(36.8, 1.66, -1.45)


func _build_cozy_foreground_props() -> void:
	var fg := Node3D.new()
	fg.name = "CozyForegroundProps"
	add_child(fg)

	var specs := [
		{"kind": "potted_plant", "pos": Vector3(-23.0, 0.0, 3.8)},
		{"kind": "floor_cushion", "pos": Vector3(-19.8, 0.0, 4.4)},
		{"kind": "book_stack", "pos": Vector3(-16.5, 0.0, 3.7)},
		{"kind": "toy_blocks", "pos": Vector3(-12.6, 0.0, 4.6)},
		{"kind": "picnic_basket", "pos": Vector3(-8.4, 0.0, 3.9)},
		{"kind": "pebbles", "pos": Vector3(-5.2, -0.25, 4.2)},
		{"kind": "grass_tuft", "pos": Vector3(8.5, 0.0, 3.6)},
		{"kind": "wildflowers", "pos": Vector3(11.4, 0.0, 4.7)},
		{"kind": "pebbles", "pos": Vector3(14.8, 0.0, 3.8)},
		{"kind": "grass_tuft", "pos": Vector3(18.5, 0.0, 5.1)},
		{"kind": "wildflowers", "pos": Vector3(22.2, 0.0, 3.9)},
		{"kind": "picnic_basket", "pos": Vector3(26.0, 0.0, 4.4)},
		{"kind": "wildflowers", "pos": Vector3(31.8, 1.65, 3.9)},
		{"kind": "grass_tuft", "pos": Vector3(36.2, 1.65, 4.8)},
		{"kind": "pebbles", "pos": Vector3(39.4, 1.65, 3.8)},
	]
	for s in specs:
		BACKDROP_SCRIPT.build_cozy_foreground_prop(fg, str(s["kind"]), s["pos"])


func _build_perimeter_walls() -> void:
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(8.5, 3.0, FLOOR_Z_MAX + 0.35), Vector3(72.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(8.5, 3.0, FLOOR_Z_MIN - 0.35), Vector3(72.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-25.2, 3.0, 0.0), Vector3(0.5, 10.0, 10.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(42.2, 3.0, 0.0), Vector3(0.5, 10.0, 10.0))


static func create_granddad_mort_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "GranddadMortVisual"

	var visual: Node3D = CHARACTER_VISUAL_SCRIPT.new()
	visual.name = "CharacterVisual"
	visual.set("character_id", "granddad")
	root.add_child(visual)

	# Translucent ice cube overlay shown when frozen by Magic Xylophone
	var ice_mesh := MeshInstance3D.new()
	ice_mesh.name = "IceOverlay"
	var ice_box := BoxMesh.new()
	ice_box.size = Vector3(1.15, 1.92, 0.95)
	ice_mesh.mesh = ice_box
	ice_mesh.position = Vector3(0.0, 0.96, 0.0)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.58, 0.88, 1.0, 0.44)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.12
	ice_mesh.material_override = ice_mat
	ice_mesh.visible = false
	root.add_child(ice_mesh)

	return {
		"root": root,
		"visual": visual,
		"ice_overlay": ice_mesh,
	}


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = _make_toon_material(color)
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


func _add_cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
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
	mat.roughness = 0.85
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat
