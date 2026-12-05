class_name CreekBuilder
extends Node3D

## Builds the procedural cel-shaded 2.5D Granddad's Cabin & Creek diorama.
## Exposes markers, stepping stones, and water material for Episode 4 & Free-Roam.

const FLOOR_Z_MIN := -4.0
const FLOOR_Z_MAX := 4.0

var markers: Dictionary = {}
var room_bounds: Dictionary = {}
var water_material: StandardMaterial3D
var stepping_stones: Array[Node3D] = []


func build_creek() -> Dictionary:
	_clear_children()
	markers.clear()
	room_bounds.clear()
	stepping_stones.clear()

	_build_environment_lighting()
	_build_cabin_porch()
	_build_creek_water_and_crossing()
	_build_east_creek_bank()
	_build_treasure_ridge()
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

	# Cabin timber deck & rustic back wall
	_add_box(root, "PorchFloor", Vector3(-15.75, -0.25, 0.0), Vector3(18.5, 0.5, 8.4), Color(0.76, 0.56, 0.36), true)
	_add_box(root, "CabinBackWall", Vector3(-18.5, 1.9, -4.05), Vector3(13.0, 3.8, 0.3), Color(0.64, 0.44, 0.28), true)
	_add_box(root, "CabinLeftWall", Vector3(-24.85, 1.9, 0.0), Vector3(0.35, 3.8, 8.4), Color(0.58, 0.39, 0.24), true)
	_add_box(root, "CabinWindowFrame", Vector3(-20.2, 2.1, -3.85), Vector3(2.1, 1.4, 0.14), Color(0.95, 0.92, 0.82), false)
	_add_box(root, "CabinWindowGlass", Vector3(-20.2, 2.1, -3.82), Vector3(1.75, 1.1, 0.10), Color(0.72, 0.91, 0.98), false)

	# Porch awning posts
	for x_post in [-24.0, -16.0, -8.5]:
		_add_box(root, "PorchPost_%s" % str(x_post), Vector3(x_post, 1.8, -3.6), Vector3(0.26, 3.6, 0.26), Color(0.52, 0.34, 0.20), true)

	# 1. High Shelf for Garbage Bags (reachable with movable stool)
	_add_box(root, "SupplyShelf", Vector3(-12.4, 1.32, -1.6), Vector3(2.3, 0.22, 1.5), Color(0.84, 0.63, 0.40), true)
	_add_box(root, "ShelfBracketL", Vector3(-13.3, 0.65, -2.15), Vector3(0.18, 1.25, 0.18), Color(0.54, 0.36, 0.22), false)
	_add_box(root, "ShelfBracketR", Vector3(-11.5, 0.65, -2.15), Vector3(0.18, 1.25, 0.18), Color(0.54, 0.36, 0.22), false)

	# 2. Rug Island Mound for Shovel (stepped cozy cushions & blankets)
	_add_cylinder(root, "RugMoundBase", Vector3(-15.0, 0.225, 2.0), 2.05, 0.45, Color(0.88, 0.46, 0.38), true)
	_add_cylinder(root, "RugMoundMid", Vector3(-15.0, 0.675, 2.0), 1.45, 0.45, Color(0.96, 0.78, 0.32), true)
	_add_cylinder(root, "RugMoundTop", Vector3(-15.0, 1.125, 2.0), 0.92, 0.45, Color(0.42, 0.76, 0.68), true)

	# 3. Bouncy Camp Beds for Bug Spray
	for bed_spec in [
		{"name": "CampBedA", "pos": Vector3(-10.0, 0.32, -1.2), "quilt": Color(0.36, 0.68, 0.92)},
		{"name": "CampBedB", "pos": Vector3(-10.0, 0.32, 1.5), "quilt": Color(0.94, 0.56, 0.36)},
	]:
		var bp: Vector3 = bed_spec["pos"]
		_add_box(root, bed_spec["name"] + "_Frame", bp + Vector3(0.0, -0.08, 0.0), Vector3(2.2, 0.32, 1.5), Color(0.58, 0.39, 0.24), true)
		_add_box(root, bed_spec["name"] + "_Mattress", bp + Vector3(0.0, 0.16, 0.0), Vector3(2.05, 0.24, 1.38), bed_spec["quilt"], true)
		_add_box(root, bed_spec["name"] + "_Pillow", bp + Vector3(-0.72, 0.32, 0.0), Vector3(0.45, 0.16, 0.95), Color(0.99, 0.96, 0.84), false)

	markers["player_spawn"] = Vector3(-21.6, 0.2, 0.5)
	markers["companion_spawn"] = Vector3(-23.0, 0.2, 0.5)
	markers["xylophone_pos"] = Vector3(-19.6, 0.0, 0.2)
	markers["mort_porch_pos"] = Vector3(-17.4, 0.2, 0.0)
	markers["stool_spawn"] = Vector3(-15.2, 0.05, -0.6)
	markers["shelf_garbage_bags"] = Vector3(-12.4, 1.62, -1.6)
	markers["rug_island_shovel"] = Vector3(-15.0, 1.52, 2.0)
	markers["bed_bounce_spray"] = Vector3(-10.0, 2.25, -1.2)
	markers["bed_a"] = Vector3(-10.0, 0.55, -1.2)
	markers["bed_b"] = Vector3(-10.0, 0.55, 1.5)


func _build_creek_water_and_crossing() -> void:
	var root := Node3D.new()
	root.name = "CreekCrossing"
	add_child(root)

	room_bounds["creek_crossing"] = Rect2(-6.5, FLOOR_Z_MIN, 13.7, 8.0)

	# Creek bed floor below water
	_add_box(root, "CreekBed", Vector3(10.5, -0.78, 0.0), Vector3(36.0, 0.3, 9.5), Color(0.44, 0.39, 0.28), true)

	# Water surface spanning crossing AND curving behind east bank (initially murky!)
	water_material = StandardMaterial3D.new()
	water_material.albedo_color = Color(0.40, 0.42, 0.25, 0.86)
	water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_material.roughness = 0.22
	water_material.metallic = 0.06

	var cross_water := MeshInstance3D.new()
	cross_water.name = "CrossingWater"
	var cw_box := BoxMesh.new()
	cw_box.size = Vector3(14.0, 0.14, 9.0)
	cross_water.mesh = cw_box
	cross_water.material_override = water_material
	cross_water.position = Vector3(0.3, -0.32, 0.0)
	root.add_child(cross_water)

	var stream_water := MeshInstance3D.new()
	stream_water.name = "StreamWater"
	var sw_box := BoxMesh.new()
	sw_box.size = Vector3(23.0, 0.14, 2.8)
	stream_water.mesh = sw_box
	stream_water.material_override = water_material
	stream_water.position = Vector3(18.5, -0.32, -3.2)
	root.add_child(stream_water)

	# Wobbly Stepping Stones (generous width for friendly platforming)
	var stone_coords := [
		Vector3(-4.4, 0.08, 0.2),
		Vector3(-2.1, 0.10, -0.4),
		Vector3(0.2, 0.08, 0.3),
	]
	for i in stone_coords.size():
		var stone_root := Node3D.new()
		stone_root.name = "SteppingStone_%d" % i
		stone_root.position = stone_coords[i]
		root.add_child(stone_root)

		var mesh := _add_cylinder(stone_root, "StoneMesh", Vector3.ZERO, 0.96, 0.46, Color(0.62, 0.64, 0.62), false)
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

	# Hollow Log Bridge spanning x = 1.6 .. 6.2
	var log_root := Node3D.new()
	log_root.name = "FallenLogBridge"
	log_root.position = Vector3(3.9, 0.14, 0.1)
	root.add_child(log_root)

	var log_mesh := MeshInstance3D.new()
	var log_cyl := CylinderMesh.new()
	log_cyl.top_radius = 0.56
	log_cyl.bottom_radius = 0.62
	log_cyl.height = 4.7
	log_cyl.radial_segments = 14
	log_mesh.mesh = log_cyl
	log_mesh.rotation.z = PI * 0.5
	log_mesh.material_override = _make_toon_material(Color(0.49, 0.32, 0.18))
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

	markers["creek_bank_west"] = Vector3(-7.4, 0.25, 0.2)
	markers["creek_bank_east"] = Vector3(7.6, 0.25, 0.2)


func _build_east_creek_bank() -> void:
	var root := Node3D.new()
	root.name = "EastCreekBank"
	add_child(root)

	room_bounds["creek_bank"] = Rect2(7.2, FLOOR_Z_MIN, 22.8, 8.0)

	# Lush riverbank grass & sandy shore edge along the creek
	_add_box(root, "BankFloor", Vector3(18.5, -0.25, 0.9), Vector3(23.0, 0.5, 6.2), Color(0.42, 0.76, 0.35), true)
	_add_box(root, "SandyShore", Vector3(18.5, -0.22, -2.05), Vector3(23.0, 0.44, 0.7), Color(0.84, 0.76, 0.54), true)

	# Creek reeds, bushes & tall eucalyptus trees along back
	for i in range(5):
		var tx := 9.0 + float(i) * 4.5
		var tree := Node3D.new()
		tree.name = "CreekTree_%d" % i
		tree.position = Vector3(tx, 0.0, 3.6 if i % 2 == 0 else -1.85)
		root.add_child(tree)
		_add_cylinder(tree, "Trunk", Vector3(0.0, 1.5, 0.0), 0.32, 3.0, Color(0.68, 0.62, 0.52), false)
		_add_sphere(tree, "FoliageA", Vector3(0.0, 3.3, 0.0), 1.35, Color(0.32, 0.66, 0.38), false)
		_add_sphere(tree, "FoliageB", Vector3(0.85, 3.0, 0.2), 0.95, Color(0.38, 0.72, 0.42), false)

	for r_i in range(6):
		var rx := 8.5 + float(r_i) * 3.6
		_add_cylinder(root, "Reed_%d" % r_i, Vector3(rx, 0.35, -2.2), 0.06, 0.9, Color(0.28, 0.58, 0.24), false)

	markers["mort_creek_pos"] = Vector3(10.6, 0.2, -0.3)
	markers["bandit_bag_pos"] = Vector3(13.2, 0.2, -1.6)
	markers["rubbish_spots"] = [
		Vector3(12.2, 0.12, 1.4),
		Vector3(14.8, 0.12, -1.2),
		Vector3(17.5, 0.12, 1.6),
		Vector3(20.0, 0.12, -0.8),
		Vector3(22.4, 0.12, 1.2),
	]
	markers["rock_step_1_spawn"] = Vector3(24.6, 0.05, -1.3)
	markers["rock_step_2_spawn"] = Vector3(25.8, 0.05, 1.6)
	markers["rock_step_1_target"] = Vector3(27.2, 0.05, 0.2)
	markers["rock_step_2_target"] = Vector3(28.7, 0.05, 0.2)
	markers["free_roam_spawn"] = Vector3(12.0, 0.25, 0.6)


func _build_treasure_ridge() -> void:
	var root := Node3D.new()
	root.name = "TreasureRidge"
	add_child(root)

	room_bounds["treasure_ridge"] = Rect2(29.8, FLOOR_Z_MIN, 12.2, 8.0)

	# Elevated sunny ridge (top at y = 1.65)
	_add_box(root, "RidgePlateau", Vector3(36.0, 0.825, 0.0), Vector3(12.4, 1.65, 8.4), Color(0.52, 0.78, 0.38), true)
	_add_box(root, "RidgeRockFace", Vector3(29.9, 0.82, 0.0), Vector3(0.45, 1.64, 8.4), Color(0.58, 0.55, 0.50), false)
	_add_box(root, "RidgeSandPatch", Vector3(34.2, 1.66, 0.2), Vector3(4.5, 0.04, 3.6), Color(0.90, 0.79, 0.54), false)

	# Background boulders & wildflower bushes
	_add_sphere(root, "RidgeBushA", Vector3(39.8, 2.1, -2.5), 1.1, Color(0.28, 0.64, 0.32), false)
	_add_sphere(root, "RidgeBushB", Vector3(40.4, 2.0, 2.4), 1.0, Color(0.32, 0.68, 0.35), false)
	_add_box(root, "RidgeFence", Vector3(41.9, 2.3, 0.0), Vector3(0.4, 1.4, 8.4), Color(0.56, 0.53, 0.48), true)

	markers["boulder_spawn"] = Vector3(33.5, 1.65, 0.2)
	markers["dig_spot"] = Vector3(33.7, 1.66, 0.2)
	markers["chilli_creek_pos"] = Vector3(36.8, 1.66, -0.9)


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

	var rust := _static_toon_mat(Color(0.84, 0.45, 0.22))
	var cream := _static_toon_mat(Color(0.95, 0.89, 0.78))
	var grey := _static_toon_mat(Color(0.76, 0.77, 0.80))
	var dark := _static_toon_mat(Color(0.45, 0.22, 0.11))
	var olive := _static_toon_mat(Color(0.38, 0.52, 0.28))
	var nose_col := _static_toon_mat(Color(0.12, 0.14, 0.20))
	var white := _static_toon_mat(Color(0.99, 0.99, 1.0))

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	# Torso & belly
	_static_box(body_pivot, Vector3(0.0, 0.66, 0.0), Vector3(0.62, 0.68, 0.46), rust)
	_static_box(body_pivot, Vector3(0.0, 0.60, 0.22), Vector3(0.42, 0.48, 0.08), cream)
	_static_box(body_pivot, Vector3(0.0, 0.74, -0.22), Vector3(0.36, 0.24, 0.06), dark)

	# Legs
	for lx in [-0.20, 0.20]:
		for lz in [-0.11, 0.11]:
			_static_box(body_pivot, Vector3(lx, 0.20, lz), Vector3(0.16, 0.40, 0.16), rust)

	# Tail pivot (interactive target for tail-tickle unfreeze!)
	var tail_pivot := Node3D.new()
	tail_pivot.name = "TailPivot"
	tail_pivot.position = Vector3(0.0, 0.46, -0.24)
	body_pivot.add_child(tail_pivot)
	var tail_mesh := _static_box(tail_pivot, Vector3(0.0, 0.12, -0.18), Vector3(0.14, 0.14, 0.34), rust)
	tail_mesh.rotation.x = 0.55
	_static_sphere(tail_pivot, Vector3(0.0, 0.22, -0.32), 0.09, grey)

	# Head + distinguished grey muzzle & bushy eyebrows
	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 1.04, 0.02)
	body_pivot.add_child(head)
	_static_box(head, Vector3(0.0, 0.26, 0.0), Vector3(0.62, 0.54, 0.48), rust)
	_static_box(head, Vector3(0.0, 0.16, 0.25), Vector3(0.42, 0.23, 0.24), grey)
	_static_sphere(head, Vector3(0.0, 0.23, 0.37), 0.075, nose_col)

	for side in [-1.0, 1.0]:
		_static_sphere(head, Vector3(side * 0.14, 0.33, 0.24), 0.072, white)
		_static_sphere(head, Vector3(side * 0.14, 0.33, 0.27), 0.04, nose_col)
		_static_box(head, Vector3(side * 0.14, 0.44, 0.25), Vector3(0.15, 0.06, 0.06), grey)
		var ear := _static_box(head, Vector3(side * 0.21, 0.58, -0.02), Vector3(0.14, 0.24, 0.10), dark)
		ear.rotation.z = -side * 0.16

	# Granddad Mort's iconic camo bush cap
	_static_cylinder(head, Vector3(0.0, 0.55, 0.03), 0.31, 0.04, olive)
	_static_cylinder(head, Vector3(0.0, 0.64, 0.0), 0.21, 0.16, olive)

	# Translucent ice cube overlay shown when frozen by Magic Xylophone
	var ice_mesh := MeshInstance3D.new()
	ice_mesh.name = "IceOverlay"
	var ice_box := BoxMesh.new()
	ice_box.size = Vector3(0.95, 1.75, 0.85)
	ice_mesh.mesh = ice_box
	ice_mesh.position = Vector3(0.0, 0.88, 0.0)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.58, 0.88, 1.0, 0.46)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.12
	ice_mesh.material_override = ice_mat
	ice_mesh.visible = false
	root.add_child(ice_mesh)

	return {
		"root": root,
		"body_pivot": body_pivot,
		"tail_pivot": tail_pivot,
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


static func _static_toon_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


static func _static_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _static_sphere(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _static_cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
