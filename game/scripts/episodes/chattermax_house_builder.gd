class_name ChattermaxHouseBuilder
extends Node3D

## Builds the Studio 2.5D Heeler House + Back Deck + Backyard diorama for Episode 3 ("Chattermax!"),
## using BackdropDiorama painted backdrops, textured wood/grass/stone/water floors,
## sprinkler water spray CPUParticles3D, and flower bloom sparkles.

const FLOOR_Z_MIN := -3.5
const FLOOR_Z_MAX := 3.5
const UPSTAIRS_Y := 3.4

const WONDER_BLOCK_SCRIPT := preload("res://scripts/core/wonder_block.gd")
const WONDER_STAR_SCRIPT := preload("res://scripts/core/wonder_star.gd")
const SPRING_PAD_SCRIPT := preload("res://scripts/core/spring_pad_3d.gd")

var markers: Dictionary = {}
var room_bounds: Dictionary = {}
var refs: Dictionary = {}

var _mat_wood: StandardMaterial3D
var _mat_grass: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_water: StandardMaterial3D


func build_house() -> Dictionary:
	_clear_children()
	markers.clear()
	room_bounds.clear()
	refs.clear()

	_mat_wood = BackdropDiorama.make_textured_floor_material("wood")
	_mat_grass = BackdropDiorama.make_textured_floor_material("grass")
	_mat_stone = BackdropDiorama.make_textured_floor_material("stone")
	_mat_water = BackdropDiorama.make_textured_floor_material("water")
	_mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_water.albedo_color = Color(0.70, 0.92, 1.0, 0.80)

	_build_environment_lighting()
	_build_kitchen()
	_build_bathroom()
	_build_living_room()
	_build_upstairs_hallway()
	_build_back_deck()
	_build_backyard()
	_build_mario_wonder_course()
	_build_perimeter_walls()

	return {
		"markers": markers,
		"room_bounds": room_bounds,
		"refs": refs,
	}


func _clear_children() -> void:
	for child in get_children():
		child.queue_free()


func _build_environment_lighting() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.84, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.96, 0.92)
	env.ambient_light_energy = 0.78
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.97, 0.88)
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-46.0, 26.0, 0.0)
	add_child(sun)

	var backdrop := BackdropDiorama.attach(self, "res://assets/art/bg_backyard.png", "backyard", -4.3)
	refs["backdrop"] = backdrop


func _build_kitchen() -> void:
	var root := Node3D.new()
	root.name = "Kitchen"
	add_child(root)

	room_bounds["kitchen"] = Rect2(-24.0, FLOOR_Z_MIN, 12.0, 7.0)

	# Textured stone/tile floor & pastel sage walls
	_add_box(root, "Floor", Vector3(-18.0, -0.25, 0.0), Vector3(12.0, 0.5, 7.2), Color(0.95, 0.92, 0.84), true, _mat_stone)
	for ix in range(4):
		for iz in range(2):
			if (ix + iz) % 2 == 0:
				_add_box(root, "Tile_%d_%d" % [ix, iz], Vector3(-22.5 + ix * 3.0, 0.01, -1.6 + iz * 3.2), Vector3(1.5, 0.02, 1.5), Color(0.84, 0.79, 0.68), false)

	# Low timber baseboard trim (keeps painted backdrop 100% open & visible!)
	_add_box(root, "BaseboardBack", Vector3(-18.0, 0.225, -3.55), Vector3(12.0, 0.45, 0.22), Color(0.82, 0.72, 0.56), true, _mat_wood)
	_add_box(root, "BaseboardLeft", Vector3(-24.05, 0.225, 0.0), Vector3(0.24, 0.45, 7.2), Color(0.82, 0.72, 0.56), true, _mat_wood)
	_add_wall_divider_with_arch(root, "KitchenArch", -12.0, 0.0, 3.4, Color(0.92, 0.85, 0.72))

	# Fridge & back cabinets with painted prop materials
	var fridge_mat := BackdropDiorama.make_painted_prop_material(Color(0.95, 0.96, 0.98), "soft")
	var cab_mat := BackdropDiorama.make_painted_prop_material(Color(0.96, 0.92, 0.82), "soft")
	_add_box(root, "Fridge", Vector3(-22.4, 1.25, -2.5), Vector3(1.3, 2.5, 1.1), Color(0.95, 0.96, 0.98), true, fridge_mat)
	_add_box(root, "FridgeHandle", Vector3(-21.9, 1.45, -1.92), Vector3(0.08, 0.55, 0.08), Color(0.70, 0.74, 0.80), false)
	_add_box(root, "BackCounter", Vector3(-18.0, 0.48, -2.75), Vector3(5.8, 0.96, 1.1), Color(0.96, 0.92, 0.82), true, cab_mat)
	_add_box(root, "CounterTop", Vector3(-18.0, 0.98, -2.75), Vector3(5.9, 0.08, 1.2), Color(0.76, 0.56, 0.36), false, _mat_wood)

	# Reachable Kitchen Island centered on z = 0.0 Mario lane
	_add_box(root, "KitchenIsland", Vector3(-17.8, 0.36, 0.0), Vector3(2.0, 0.72, 1.25), Color(0.96, 0.92, 0.82), true, cab_mat)
	_add_box(root, "IslandTop", Vector3(-17.8, 0.74, 0.0), Vector3(2.1, 0.08, 1.35), Color(0.78, 0.58, 0.38), false, _mat_wood)
	_add_box(root, "KitchenTable", Vector3(-14.3, 0.38, -2.0), Vector3(2.0, 0.76, 1.2), Color(0.78, 0.57, 0.36), true, _mat_wood)

	markers["kitchen_center"] = Vector3(-18.0, 0.2, 0.0)
	markers["strawberries_spawn"] = Vector3(-17.8, 0.92, 0.0)


func _build_bathroom() -> void:
	var root := Node3D.new()
	root.name = "Bathroom"
	add_child(root)

	room_bounds["bathroom"] = Rect2(-12.0, FLOOR_Z_MIN, 12.0, 7.0)

	# Aqua textured stone-tile floor & low baseboard trim
	_add_box(root, "Floor", Vector3(-6.0, -0.25, 0.0), Vector3(12.0, 0.5, 7.2), Color(0.84, 0.93, 0.96), true, _mat_stone)
	_add_box(root, "BaseboardBack", Vector3(-6.0, 0.225, -3.55), Vector3(12.0, 0.45, 0.22), Color(0.74, 0.86, 0.94), true, _mat_wood)
	_add_wall_divider_with_arch(root, "BathroomArch", 0.0, 0.0, 3.4, Color(0.84, 0.90, 0.96))

	# Bath rug on z = 0.0
	var rug_mat := BackdropDiorama.make_painted_prop_material(Color(0.98, 0.74, 0.82), "dots")
	_add_box(root, "BathRug", Vector3(-7.4, 0.02, 0.0), Vector3(2.6, 0.03, 1.2), Color(0.98, 0.74, 0.82), false, rug_mat)

	# Recessed Clawfoot-style Bathtub positioned cleanly just behind z = 0.0 lane (-1.45)
	var tub_mat := BackdropDiorama.make_painted_prop_material(Color(0.98, 0.98, 0.99), "soft")
	var tub := Node3D.new()
	tub.name = "Bathtub"
	tub.position = Vector3(-7.8, 0.0, -1.45)
	root.add_child(tub)
	_add_box(tub, "TubFloor", Vector3(0.0, 0.12, 0.0), Vector3(2.8, 0.24, 1.5), Color(0.98, 0.98, 0.99), true, tub_mat)
	_add_box(tub, "TubWallBack", Vector3(0.0, 0.45, -0.68), Vector3(2.8, 0.78, 0.16), Color(0.98, 0.98, 0.99), true, tub_mat)
	_add_box(tub, "TubWallFront", Vector3(0.0, 0.45, 0.68), Vector3(2.8, 0.78, 0.16), Color(0.96, 0.97, 0.99), true, tub_mat)
	_add_box(tub, "TubWallLeft", Vector3(-1.32, 0.45, 0.0), Vector3(0.16, 0.78, 1.5), Color(0.98, 0.98, 0.99), true, tub_mat)
	_add_box(tub, "TubWallRight", Vector3(1.32, 0.45, 0.0), Vector3(0.16, 0.78, 1.5), Color(0.98, 0.98, 0.99), true, tub_mat)
	_add_box(tub, "TubRim", Vector3(0.0, 0.86, 0.68), Vector3(2.88, 0.08, 0.24), Color(0.88, 0.94, 0.98), false)

	# Rising Textured Water Mesh inside the tub
	var water_mesh := MeshInstance3D.new()
	water_mesh.name = "BathWater"
	var wbox := BoxMesh.new()
	wbox.size = Vector3(2.44, 0.56, 1.18)
	water_mesh.mesh = wbox
	water_mesh.material_override = _mat_water
	water_mesh.position = Vector3(0.0, 0.24, 0.0)
	water_mesh.scale = Vector3(1.0, 0.05, 1.0)
	tub.add_child(water_mesh)
	refs["bath_water"] = water_mesh

	# Chrome Faucet/Tap on right end of tub
	_add_box(root, "BathTapStand", Vector3(-6.2, 0.98, -1.45), Vector3(0.14, 0.42, 0.14), Color(0.80, 0.84, 0.88), false)
	_add_box(root, "BathTapSpout", Vector3(-6.4, 1.15, -1.45), Vector3(0.36, 0.10, 0.10), Color(0.84, 0.88, 0.92), false)
	_add_cylinder(root, "BathTapKnob", Vector3(-6.15, 1.24, -1.45), 0.12, 0.08, Color(0.24, 0.64, 0.94), false)

	# Vanity & mirror (behind z = 0.0 lane)
	var vanity_mat := BackdropDiorama.make_painted_prop_material(Color(0.97, 0.95, 0.90), "soft")
	_add_box(root, "Vanity", Vector3(-2.6, 0.45, -2.75), Vector3(1.8, 0.9, 0.9), Color(0.97, 0.95, 0.90), true, vanity_mat)
	_add_box(root, "Mirror", Vector3(-2.6, 1.45, -3.28), Vector3(1.2, 0.85, 0.08), Color(0.76, 0.92, 0.99), false)

	markers["bathroom_center"] = Vector3(-5.0, 0.2, 0.0)
	markers["bath_stool_spawn"] = Vector3(-2.6, 0.05, 0.0)
	markers["bath_stool_target"] = Vector3(-5.5, 0.05, 0.0)
	markers["bath_tap"] = Vector3(-6.1, 0.95, 0.0)
	markers["ducky_tub_low"] = Vector3(-7.8, 0.35, -1.45)
	markers["ducky_tub_high"] = Vector3(-7.8, 0.92, -1.45)


func _build_living_room() -> void:
	var root := Node3D.new()
	root.name = "LivingRoom"
	add_child(root)

	room_bounds["living_room"] = Rect2(0.0, FLOOR_Z_MIN, 12.0, 7.0)

	# Textured timber floor & low baseboard trim
	_add_box(root, "Floor", Vector3(6.0, -0.25, 0.0), Vector3(12.0, 0.5, 7.2), Color(0.84, 0.67, 0.46), true, _mat_wood)
	_add_box(root, "BaseboardBack", Vector3(6.0, 0.225, -3.55), Vector3(12.0, 0.45, 0.22), Color(0.84, 0.74, 0.56), true, _mat_wood)
	_add_wall_divider_with_arch(root, "DeckDoorway", 12.0, 0.0, 3.4, Color(0.92, 0.86, 0.74))

	# Coral Sofa & Living Rug (CoffeeTable on z = 0.0 as Mario step-up!)
	var sofa_mat := BackdropDiorama.make_painted_prop_material(Color(0.92, 0.50, 0.34), "stripes")
	var lrug_mat := BackdropDiorama.make_painted_prop_material(Color(0.95, 0.88, 0.72), "dots")
	_add_box(root, "SofaBase", Vector3(2.8, 0.35, -1.8), Vector3(3.0, 0.7, 1.3), Color(0.92, 0.50, 0.34), true, sofa_mat)
	_add_box(root, "SofaBack", Vector3(2.8, 0.90, -2.32), Vector3(3.0, 0.9, 0.32), Color(0.88, 0.45, 0.30), true, sofa_mat)
	_add_cylinder(root, "LivingRug", Vector3(3.2, 0.02, 0.0), 2.0, 0.03, Color(0.95, 0.88, 0.72), false, lrug_mat)
	_add_box(root, "CoffeeTable", Vector3(3.2, 0.25, 0.0), Vector3(1.4, 0.45, 0.95), Color(0.65, 0.46, 0.28), true, _mat_wood)

	# Bookshelf / TV stand behind z = 0.0
	_add_box(root, "MediaStand", Vector3(8.8, 0.38, -2.3), Vector3(2.0, 0.76, 0.8), Color(0.64, 0.45, 0.29), true, _mat_wood)
	_add_box(root, "TVScreen", Vector3(8.8, 1.05, -2.3), Vector3(1.3, 0.75, 0.12), Color(0.18, 0.22, 0.30), false)

	# Decorative staircase along back wall + Mario-style elevated jump steps on z = 0.0 (walk underneath at y=0!)
	_build_stair_ramp(root, Vector3(5.0, 0.0, -2.0), Vector3(11.0, UPSTAIRS_Y, -2.0), 1.4, false)
	_add_box(root, "StairPlatformA", Vector3(6.8, 1.68, 0.0), Vector3(1.7, 0.22, 1.3), Color(0.84, 0.64, 0.38), true, _mat_wood)
	_add_box(root, "StairPlatformB", Vector3(9.4, 2.58, 0.0), Vector3(1.7, 0.22, 1.3), Color(0.84, 0.64, 0.38), true, _mat_wood)

	markers["living_room_center"] = Vector3(4.5, 0.2, 0.0)
	markers["stairs_bottom"] = Vector3(6.8, 0.2, 0.0)
	markers["chase_wp_0"] = Vector3(2.4, 0.25, 0.0)
	markers["chase_wp_1"] = Vector3(6.8, 1.85, 0.0)
	markers["chase_wp_2"] = Vector3(10.6, 0.25, 0.0)
	markers["chase_wp_3"] = Vector3(-1.8, 0.25, 0.0)
	markers["chase_wp_4"] = Vector3(4.8, 0.25, 0.0)


func _build_upstairs_hallway() -> void:
	var root := Node3D.new()
	root.name = "UpstairsHallway"
	add_child(root)

	room_bounds["upstairs_hallway"] = Rect2(0.0, FLOOR_Z_MIN, 12.0, 7.0)

	# Split textured wood floor slabs so the jump stairwell (x = 6.2..10.5 on z=0) stays open!
	_add_box(root, "UpstairsFloorLeft", Vector3(3.1, UPSTAIRS_Y - 0.18, 0.0), Vector3(6.2, 0.36, 5.2), Color(0.88, 0.76, 0.56), true, _mat_wood)
	_add_box(root, "UpstairsFloorBack", Vector3(9.1, UPSTAIRS_Y - 0.18, -2.0), Vector3(5.8, 0.36, 1.8), Color(0.88, 0.76, 0.56), true, _mat_wood)
	_add_box(root, "UpstairsLanding", Vector3(11.3, UPSTAIRS_Y - 0.18, 0.0), Vector3(1.4, 0.36, 4.4), Color(0.88, 0.76, 0.56), true, _mat_wood)

	# Low Baseboard Trim & Stairwell Safety Railing behind z = 0.0
	_add_box(root, "UpstairsBaseboard", Vector3(6.0, UPSTAIRS_Y + 0.22, -3.55), Vector3(12.0, 0.44, 0.22), Color(0.88, 0.84, 0.94), true)
	_add_box(root, "StairRailing", Vector3(8.5, UPSTAIRS_Y + 0.45, -1.25), Vector3(5.2, 0.12, 0.12), Color(0.98, 0.96, 0.92), true)

	# Hallway Rug (painted stripes!)
	var hrug_mat := BackdropDiorama.make_painted_prop_material(Color(0.96, 0.72, 0.58), "stripes")
	_add_box(root, "HallwayRug", Vector3(3.2, UPSTAIRS_Y + 0.02, 0.0), Vector3(3.4, 0.03, 1.8), Color(0.96, 0.72, 0.58), false, hrug_mat)

	# Upstairs Cupboard (just behind z = 0.0 so player walks smoothly in front!)
	var cupboard := Node3D.new()
	cupboard.name = "HallwayCupboard"
	cupboard.position = Vector3(2.3, UPSTAIRS_Y, -1.55)
	root.add_child(cupboard)

	_add_box(cupboard, "CupboardBack", Vector3(0.0, 1.15, -0.52), Vector3(1.8, 2.3, 0.14), Color(0.76, 0.58, 0.38), true, _mat_wood)
	_add_box(cupboard, "CupboardLeft", Vector3(-0.84, 1.15, 0.0), Vector3(0.14, 2.3, 1.1), Color(0.82, 0.63, 0.42), true, _mat_wood)
	_add_box(cupboard, "CupboardRight", Vector3(0.84, 1.15, 0.0), Vector3(0.14, 2.3, 1.1), Color(0.82, 0.63, 0.42), true, _mat_wood)
	_add_box(cupboard, "CupboardTop", Vector3(0.0, 2.25, 0.0), Vector3(1.88, 0.16, 1.16), Color(0.76, 0.58, 0.38), false, _mat_wood)
	_add_box(cupboard, "CupboardShelf", Vector3(0.0, 0.72, 0.0), Vector3(1.64, 0.10, 0.96), Color(0.88, 0.72, 0.50), false, _mat_wood)

	# Hinged Cupboard Door
	var door_pivot := Node3D.new()
	door_pivot.name = "CupboardDoorPivot"
	door_pivot.position = Vector3(-0.80, 1.12, 0.54)
	cupboard.add_child(door_pivot)
	_add_box(door_pivot, "DoorPanel", Vector3(0.80, 0.0, 0.0), Vector3(1.60, 2.10, 0.08), Color(0.94, 0.84, 0.66), false)
	_add_sphere(door_pivot, "DoorKnob", Vector3(1.42, 0.0, 0.07), 0.08, Color(0.95, 0.78, 0.24), false)
	refs["cupboard_door_pivot"] = door_pivot

	markers["cupboard_pos"] = Vector3(2.3, UPSTAIRS_Y + 0.2, 0.0)
	markers["cupboard_inside"] = Vector3(2.3, UPSTAIRS_Y + 0.78, -1.45)
	markers["upstairs_landing"] = Vector3(11.2, UPSTAIRS_Y + 0.2, 0.0)


func _build_back_deck() -> void:
	var root := Node3D.new()
	root.name = "BackDeck"
	add_child(root)

	room_bounds["back_deck"] = Rect2(12.0, FLOOR_Z_MIN, 5.0, 7.0)

	# Textured timber veranda deck + roof
	_add_box(root, "VerandaDeck", Vector3(14.5, 0.0, 0.0), Vector3(5.0, 0.4, 7.2), Color(0.76, 0.56, 0.38), true, _mat_wood)
	_add_box(root, "VerandaRoof", Vector3(14.5, 3.25, 0.0), Vector3(5.2, 0.22, 7.2), Color(0.90, 0.42, 0.35), false)
	for z_post in [-3.1, 3.1]:
		_add_box(root, "VerandaPost_%s" % str(z_post), Vector3(16.7, 1.65, z_post), Vector3(0.22, 3.1, 0.22), Color(0.96, 0.94, 0.90), true)

	# Gentle veranda steps down to backyard grass
	_build_stair_ramp(root, Vector3(18.4, 0.0, 0.0), Vector3(16.9, 0.2, 0.0), 4.8)

	# Deck Garden Tap + Watering Can (behind z = 0.0 lane)
	_add_box(root, "DeckTapPost", Vector3(13.2, 0.65, -1.65), Vector3(0.18, 0.9, 0.18), Color(0.45, 0.52, 0.58), false)
	_add_box(root, "DeckTapSpout", Vector3(13.2, 1.05, -1.45), Vector3(0.10, 0.10, 0.35), Color(0.84, 0.88, 0.92), false)
	_add_cylinder(root, "DeckTapHandle", Vector3(13.2, 1.15, -1.65), 0.12, 0.06, Color(0.22, 0.68, 0.42), false)

	var watering_can := Node3D.new()
	watering_can.name = "WateringCan"
	watering_can.position = Vector3(13.9, 0.2, -1.2)
	root.add_child(watering_can)
	_add_cylinder(watering_can, "CanBody", Vector3(0.0, 0.22, 0.0), 0.20, 0.38, Color(0.24, 0.66, 0.92), false)
	_add_box(watering_can, "CanSpout", Vector3(0.24, 0.28, 0.18), Vector3(0.26, 0.08, 0.08), Color(0.98, 0.82, 0.24), false)
	refs["watering_can"] = watering_can

	# Flower Pot (just behind z = 0.0 lane; pickup aligned at z = 0.0)
	var pot := Node3D.new()
	pot.name = "FlowerPot"
	pot.position = Vector3(15.2, 0.2, -0.75)
	root.add_child(pot)
	_add_cylinder(pot, "PotBase", Vector3(0.0, 0.22, 0.0), 0.32, 0.44, Color(0.82, 0.42, 0.24), false)
	_add_cylinder(pot, "PotSoil", Vector3(0.0, 0.43, 0.0), 0.28, 0.04, Color(0.36, 0.24, 0.15), false)

	var wilted := Node3D.new()
	wilted.name = "FlowerWilted"
	pot.add_child(wilted)
	_add_box(wilted, "DroopStem", Vector3(0.08, 0.54, 0.0), Vector3(0.06, 0.22, 0.06), Color(0.56, 0.58, 0.32), false)
	_add_sphere(wilted, "DroopHead", Vector3(0.16, 0.52, 0.0), 0.11, Color(0.72, 0.56, 0.48), false)
	refs["flower_wilted"] = wilted

	var bloomed := Node3D.new()
	bloomed.name = "FlowerBloomed"
	bloomed.visible = false
	pot.add_child(bloomed)
	_add_cylinder(bloomed, "Stem", Vector3(0.0, 0.68, 0.0), 0.05, 0.52, Color(0.26, 0.72, 0.32), false)
	_add_sphere(bloomed, "Center", Vector3(0.0, 0.98, 0.0), 0.14, Color(0.99, 0.84, 0.20), false)
	for i in range(6):
		var ang := float(i) * TAU / 6.0
		_add_sphere(bloomed, "Petal_%d" % i, Vector3(cos(ang) * 0.20, 0.98 + sin(ang) * 0.04, sin(ang) * 0.20), 0.12, Color(0.96, 0.36, 0.64), false)
	refs["flower_bloomed"] = bloomed

	var bloom_sparkles := _make_sparkle_particles(Color(1.0, 0.86, 0.32, 0.95), Color(0.98, 0.48, 0.72, 0.95))
	bloom_sparkles.name = "BloomSparkles"
	bloom_sparkles.position = Vector3(0.0, 0.85, 0.0)
	pot.add_child(bloom_sparkles)
	refs["bloom_sparkles"] = bloom_sparkles

	markers["player_spawn"] = Vector3(14.5, 0.3, 0.0)
	markers["companion_spawn"] = Vector3(13.3, 0.3, -1.35)
	markers["deck_tap"] = Vector3(13.5, 0.3, 0.0)
	markers["flower_pot"] = Vector3(15.2, 0.3, 0.0)


func _build_backyard() -> void:
	var root := Node3D.new()
	root.name = "Backyard"
	add_child(root)

	room_bounds["backyard"] = Rect2(17.0, FLOOR_Z_MIN, 17.0, 7.0)

	# Lush textured grass lawn & low picket fence rails
	_add_box(root, "GrassLawn", Vector3(25.5, -0.25, 0.0), Vector3(17.5, 0.5, 8.0), Color(0.41, 0.78, 0.36), true, _mat_grass)
	_add_box(root, "BackFence", Vector3(25.5, 0.42, -3.8), Vector3(17.5, 0.84, 0.24), Color(0.75, 0.58, 0.39), true, _mat_wood)
	_add_box(root, "RightFence", Vector3(34.1, 0.42, 0.0), Vector3(0.28, 0.84, 8.0), Color(0.75, 0.58, 0.39), true, _mat_wood)

	# Poinciana Tree in far right
	var tree := Node3D.new()
	tree.name = "PoincianaTree"
	tree.position = Vector3(31.2, 0.0, -2.2)
	root.add_child(tree)
	_add_cylinder(tree, "Trunk", Vector3(0.0, 1.8, 0.0), 0.52, 3.6, Color(0.49, 0.33, 0.22), true)
	_add_sphere(tree, "CanopyMain", Vector3(0.0, 4.1, 0.0), 2.2, Color(0.26, 0.64, 0.29), false)
	for i in range(4):
		var offset := Vector3(-1.1 + i * 0.75, 4.5 + (i % 2) * 0.4, 0.9)
		_add_sphere(tree, "Blossom_%d" % i, offset, 0.58, Color(0.95, 0.30, 0.46), false)

	# Dividing Garden Bushes Hedge at x = 24.5
	var hedge_top := Node3D.new()
	hedge_top.name = "GardenBushesTop"
	root.add_child(hedge_top)
	_add_box(hedge_top, "BushWallTop", Vector3(24.5, 0.89, -2.35), Vector3(0.95, 1.78, 2.5), Color(0.24, 0.60, 0.28), true)
	_add_box(hedge_top, "BushWallBot", Vector3(24.5, 0.89, 2.35), Vector3(0.95, 1.78, 2.5), Color(0.24, 0.60, 0.28), true)
	for bz in [-3.0, -2.1, -1.4, 1.4, 2.1, 3.0]:
		_add_sphere(hedge_top, "BushLeaf_%s" % str(bz), Vector3(24.5, 1.55, bz), 0.62, Color(0.28, 0.68, 0.32), false)

	# Center Bush Gate (blocks walking & unassisted jump until final sprinkler is shut off, then opens!)
	var bush_gate := Node3D.new()
	bush_gate.name = "BushGate"
	bush_gate.position = Vector3(24.5, 0.0, 0.0)
	root.add_child(bush_gate)
	_add_box(bush_gate, "GateHedge", Vector3(0.0, 0.89, 0.0), Vector3(0.95, 1.78, 2.2), Color(0.25, 0.64, 0.30), true)
	for gz in [-0.6, 0.0, 0.6]:
		_add_sphere(bush_gate, "GateLeaf_%s" % str(gz), Vector3(0.0, 1.58, gz), 0.58, Color(0.30, 0.72, 0.34), false)
	refs["bush_gate"] = bush_gate

	# Dry Stone Patio Pad where Uncle Rad stands safely behind z = 0.0
	_add_cylinder(root, "RadPatioPad", Vector3(30.2, 0.03, -1.35), 1.45, 0.06, Color(0.88, 0.84, 0.74), false, _mat_stone)

	# 3 Sprinklers aligned cleanly along z = 0.0 (visuals slightly behind at z = -0.85 so valves sit at z = 0.0)
	var sprinkler_positions := [
		Vector3(19.6, 0.0, -0.85),
		Vector3(21.8, 0.0, -0.85),
		Vector3(27.6, 0.0, -0.85),
	]
	var sprinkler_nodes: Array = []
	for i in range(sprinkler_positions.size()):
		var sp := _build_sprinkler_node("Sprinkler_%d" % (i + 1), sprinkler_positions[i])
		root.add_child(sp)
		sprinkler_nodes.append(sp)
	refs["sprinklers"] = sprinkler_nodes

	markers["valve_1"] = Vector3(19.2, 0.2, 0.0)
	markers["valve_2"] = Vector3(21.4, 0.2, 0.0)
	markers["valve_3"] = Vector3(27.6, 0.2, 0.0)
	markers["garden_bench_spawn"] = Vector3(21.0, 0.05, 0.0)
	markers["garden_bench_target"] = Vector3(23.1, 0.05, 0.0)
	markers["rad_backyard"] = Vector3(30.2, 0.2, -1.35)
	markers["chattermax_perch"] = Vector3(20.6, 0.2, 0.0)


func _build_sprinkler_node(node_name: String, pos: Vector3) -> Node3D:
	var sp := Node3D.new()
	sp.name = node_name
	sp.position = pos
	_add_cylinder(sp, "Base", Vector3(0.0, 0.08, 0.0), 0.22, 0.16, Color(0.24, 0.64, 0.90), false)
	_add_cylinder(sp, "Nozzle", Vector3(0.0, 0.22, 0.0), 0.07, 0.18, Color(0.95, 0.82, 0.22), false)

	# Translucent spinning water spray cone
	var spray := Node3D.new()
	spray.name = "WaterSpray"
	spray.position = Vector3(0.0, 0.32, 0.0)
	sp.add_child(spray)

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.45, 0.86, 1.0, 0.52)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var jet := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.55
		cm.height = 1.35
		jet.mesh = cm
		jet.material_override = wmat
		jet.position = Vector3(side * 0.55, 0.45, 0.0)
		jet.rotation.z = -side * 0.85
		spray.add_child(jet)

	# Sparkling Water Spray CPUParticles3D
	var water_particles := CPUParticles3D.new()
	water_particles.name = "WaterParticles"
	water_particles.amount = 24
	water_particles.lifetime = 0.85
	water_particles.emitting = true
	water_particles.position = Vector3(0.0, 0.32, 0.0)
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.06
	drop_mesh.height = 0.12
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.58, 0.92, 1.0, 0.85)
	drop_mesh.material = drop_mat
	water_particles.mesh = drop_mesh
	water_particles.direction = Vector3(0.0, 1.0, 0.0)
	water_particles.spread = 52.0
	water_particles.gravity = Vector3(0.0, -7.5, 0.0)
	water_particles.initial_velocity_min = 2.6
	water_particles.initial_velocity_max = 4.2
	water_particles.scale_amount_min = 0.55
	water_particles.scale_amount_max = 1.15
	sp.add_child(water_particles)

	return sp


func _make_sparkle_particles(color_a: Color, color_b: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.85
	p.emitting = false
	var sph := SphereMesh.new()
	sph.radius = 0.075
	sph.height = 0.15
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color_a
	sph.material = mat
	p.mesh = sph
	var grad := Gradient.new()
	grad.colors = PackedColorArray([color_a, color_b])
	p.color_ramp = grad
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 78.0
	p.gravity = Vector3(0.0, -2.5, 0.0)
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	return p


func _build_mario_wonder_course() -> void:
	var course := Node3D.new()
	course.name = "MarioWonderCourse"
	add_child(course)

	# 5 Glossy '?' WonderBlocks on z = 0.0 at fun head-bonk jump heights
	for pos in [
		Vector3(-20.4, 2.75, 0.0),
		Vector3(-9.5, 2.75, 0.0),
		Vector3(1.5, 2.75, 0.0),
		Vector3(14.5, 2.85, 0.0),
		Vector3(26.2, 2.85, 0.0),
	]:
		var wb := WONDER_BLOCK_SCRIPT.new()
		wb.position = pos
		course.add_child(wb)

	# 2 Bouncy SpringPad3D cushions on z = 0.0 (Living Room stairwell launch + Backyard hedge hop)
	var stair_spring := SPRING_PAD_SCRIPT.new()
	stair_spring.name = "LivingSpringPad"
	stair_spring.position = Vector3(8.2, 0.0, 0.0)
	stair_spring.set("launch_power", 15.2)
	stair_spring.set("pad_color", Color(0.95, 0.28, 0.28))
	course.add_child(stair_spring)

	var yard_spring := SPRING_PAD_SCRIPT.new()
	yard_spring.name = "BackyardSpringPad"
	yard_spring.position = Vector3(23.2, 0.0, 0.0)
	yard_spring.set("launch_power", 14.5)
	yard_spring.set("pad_color", Color(0.28, 0.78, 0.42))
	course.add_child(yard_spring)

	# Parabolic arcs of spinning WonderStar coins guiding jumps along z = 0.0!
	var star_arcs := [
		# Kitchen Island jump arc
		Vector3(-19.0, 1.4, 0.0), Vector3(-17.8, 2.1, 0.0), Vector3(-16.6, 1.4, 0.0),
		# Bathroom tub/stool jump arc
		Vector3(-8.8, 1.6, 0.0), Vector3(-7.8, 2.3, 0.0), Vector3(-6.8, 1.6, 0.0),
		# Living Room Coffee Table + Stairwell spring arc
		Vector3(2.4, 1.2, 0.0), Vector3(3.2, 1.7, 0.0), Vector3(4.0, 1.2, 0.0),
		Vector3(8.2, 2.3, 0.0), Vector3(8.2, 3.3, 0.0), Vector3(8.2, 4.3, 0.0),
		# Upstairs Hallway reward stars
		Vector3(4.2, 4.3, 0.0), Vector3(3.2, 4.3, 0.0),
		# Back Deck & Backyard bushes jump arc
		Vector3(16.0, 1.3, 0.0),
		Vector3(23.6, 2.2, 0.0), Vector3(24.5, 3.0, 0.0), Vector3(25.4, 2.2, 0.0),
	]
	for i in range(star_arcs.size()):
		var st := WONDER_STAR_SCRIPT.new()
		st.name = "WonderStar_%d" % i
		st.position = star_arcs[i]
		course.add_child(st)


func _build_perimeter_walls() -> void:
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(5.0, 3.0, FLOOR_Z_MAX + 0.35), Vector3(64.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(5.0, 3.0, FLOOR_Z_MIN - 0.35), Vector3(64.0, 10.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-24.3, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(34.3, 3.0, 0.0), Vector3(0.5, 10.0, 9.0))


func _build_stair_ramp(parent: Node3D, from_pos: Vector3, to_pos: Vector3, width: float, with_col: bool = true) -> void:
	var diff := to_pos - from_pos
	var length := diff.length()
	var mid := (from_pos + to_pos) * 0.5
	var angle_z := atan2(diff.y, diff.x)

	if with_col:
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
		_add_box(parent, "Step_%d" % i, step_pos + Vector3(0.0, -0.05, 0.0), Vector3(length / float(step_count) + 0.1, 0.16, width), Color(0.74, 0.53, 0.33), false, _mat_wood)


func _add_wall_divider_with_arch(parent: Node3D, node_name: String, x_pos: float, y_base: float, height: float, color: Color) -> void:
	var arch := Node3D.new()
	arch.name = node_name
	arch.position = Vector3(x_pos, y_base, 0.0)
	parent.add_child(arch)
	var trim_mat := BackdropDiorama.make_painted_prop_material(color, "soft")
	_add_box(arch, "BackPillar", Vector3(0.0, height * 0.5, -3.4), Vector3(0.24, height, 0.36), color, true, trim_mat)
	_add_box(arch, "HeaderBeam", Vector3(0.0, height - 0.18, 0.0), Vector3(0.24, 0.36, 7.2), color, false, trim_mat)


func _add_window(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var win := Node3D.new()
	win.name = node_name
	win.position = pos
	parent.add_child(win)
	_add_box(win, "Frame", Vector3.ZERO, Vector3(1.8, 1.35, 0.12), Color(0.97, 0.97, 0.99), false)
	_add_box(win, "Glass", Vector3(0.0, 0.0, 0.03), Vector3(1.5, 1.05, 0.08), Color(0.66, 0.88, 0.99), false)


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool, mat_override: Material = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat_override if mat_override != null else _make_toon_material(color)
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


func _add_cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool, mat_override: Material = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	mesh_inst.mesh = cyl
	mesh_inst.material_override = mat_override if mat_override != null else _make_toon_material(color)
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
