class_name PlaygroundBuilder
extends Node3D

## Builds the full-screen cozy 2.5D Queensland Playground diorama.
## Extends lush grass, sandy coves, and stone paths from z = -4.2 to z = +13.0
## with foreground framing props (z = +3.3..+6.2), Slide Hill, Flying Fox,
## Climbing Frame, cozy Spring-Rider Frogs, Ground is Lava pit, Dress-Up Box, and Castle Fort.

const FLOOR_Z_MIN := -3.8
const FLOOR_Z_MAX := 3.8

var markers: Dictionary = {}
var spring_frog_pads: Array[Dictionary] = []
var lava_visuals: Array[MeshInstance3D] = []
var lava_area: Area3D = null
var lava_particles: CPUParticles3D = null

var _mat_grass: StandardMaterial3D = null
var _mat_wood: StandardMaterial3D = null
var _mat_stone: StandardMaterial3D = null
var _mat_sand: StandardMaterial3D = null
var _mat_lava: StandardMaterial3D = null
var _prop_mat_cache: Dictionary = {}


func build_playground() -> Dictionary:
	_clear_children()
	markers.clear()
	spring_frog_pads.clear()
	lava_visuals.clear()
	lava_area = null
	lava_particles = null
	_prop_mat_cache.clear()

	_mat_grass = BackdropDiorama.make_textured_floor_material("grass")
	_mat_wood = BackdropDiorama.make_textured_floor_material("wood")
	_mat_stone = BackdropDiorama.make_textured_floor_material("stone")
	_mat_sand = BackdropDiorama.make_textured_floor_material("sand")
	_mat_lava = BackdropDiorama.make_textured_floor_material("lava")

	_build_environment_lighting()
	BackdropDiorama.attach(self, "res://assets/art/bg_playground.png", "playground", -5.8)

	_build_slide_hill_zone()
	_build_lava_and_climbing_zone()
	_build_dressup_plaza()
	_build_castle_fort_zone()
	_build_foreground_scenery()
	_build_perimeter_bounds()

	return {
		"markers": markers,
		"spring_frog_pads": spring_frog_pads,
		"lava_visuals": lava_visuals,
		"lava_area": lava_area,
		"lava_particles": lava_particles,
	}


func _clear_children() -> void:
	for child in get_children():
		child.queue_free()


func _build_environment_lighting() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.50, 0.82, 0.99)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.99, 0.97, 0.91)
	env.ambient_light_energy = 0.82
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.96, 0.87)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	add_child(sun)


func _build_slide_hill_zone() -> void:
	var root := Node3D.new()
	root.name = "SlideHillZone"
	add_child(root)

	# Full-depth park lawn extending to z = +13.0 and left wing x = -34..-8
	_add_box(root, "ParkGrassLeft", Vector3(-21.0, -0.25, 4.4), Vector3(26.0, 0.5, 17.6), Color(0.42, 0.78, 0.36), true, _mat_grass)
	# Winding stone path across lower Slide Hill
	_add_box(root, "SlidePathLeft", Vector3(-20.0, 0.015, 0.8), Vector3(11.0, 0.04, 2.2), Color(0.75, 0.76, 0.78), false, _mat_stone)
	# Low decorative park fence rail
	_add_box(root, "BackParkFence", Vector3(-20.0, 0.42, -3.95), Vector3(24.0, 0.84, 0.20), Color(0.76, 0.57, 0.36), true, _mat_wood)

	# Grassy Slide Hill mound layers + walkable climb ramp up to y = 2.8
	_add_box(root, "HillBase", Vector3(-13.8, 0.65, -0.1), Vector3(7.5, 1.3, 4.8), Color(0.36, 0.72, 0.32), true, _mat_grass)
	_add_box(root, "HillSummit", Vector3(-12.6, 1.95, -0.1), Vector3(3.4, 1.7, 4.0), Color(0.40, 0.76, 0.35), true, _mat_grass)
	_build_ramp(root, "HillClimbRamp", Vector3(-19.5, 0.0, 0.2), Vector3(-14.1, 2.8, 0.2), 2.5, Color(0.74, 0.53, 0.33), 9, _mat_wood)

	# Colorful yellow & red slide descending smoothly to the right
	_build_ramp(root, "SlideChute", Vector3(-11.2, 2.75, 0.5), Vector3(-8.2, 0.15, 0.5), 1.5, Color(0.98, 0.80, 0.22), 0)
	_add_box(root, "SlideRailL", Vector3(-9.7, 1.65, -0.32), Vector3(4.0, 0.26, 0.14), Color(0.92, 0.33, 0.28), false).rotation.z = -0.71
	_add_box(root, "SlideRailR", Vector3(-9.7, 1.65, 1.32), Vector3(4.0, 0.26, 0.14), Color(0.92, 0.33, 0.28), false).rotation.z = -0.71

	# Lookout post & ring at summit for Piggyback Scan
	_add_cylinder(root, "LookoutPost", Vector3(-12.2, 3.25, -1.35), 0.12, 0.9, Color(0.60, 0.42, 0.26), false)
	_add_cylinder(root, "LookoutRing", Vector3(-12.4, 2.82, 0.0), 0.72, 0.06, Color(0.98, 0.85, 0.28), false)

	# Shade trees & bushes
	_build_park_tree(root, "ParkTreeLeft", Vector3(-22.0, 0.0, -2.5), 1.08, Color(0.26, 0.65, 0.30))
	_build_park_tree(root, "ParkTreeWing", Vector3(-26.5, 0.0, 1.5), 1.15, Color(0.30, 0.69, 0.33))
	_build_park_tree(root, "ParkTreeMid", Vector3(-15.5, 0.0, -3.1), 0.92, Color(0.30, 0.69, 0.33))
	_add_sphere(root, "BushA", Vector3(-20.2, 0.45, -2.2), 0.60, Color(0.32, 0.70, 0.32), false)
	_add_sphere(root, "BushB", Vector3(-17.8, 0.42, -2.8), 0.58, Color(0.94, 0.45, 0.58), false)

	markers["player_spawn"] = Vector3(-20.4, 0.25, 0.3)
	markers["sister_hill"] = Vector3(-21.8, 0.25, -1.25)
	markers["hill_summit"] = Vector3(-12.6, 2.85, 0.0)
	markers["piggyback_spot"] = Vector3(-12.4, 2.85, 0.0)


func _build_lava_and_climbing_zone() -> void:
	var root := Node3D.new()
	root.name = "LavaAndClimbingZone"
	add_child(root)

	# Safe grass entry strip extending to z = +13.0
	_add_box(root, "SafeEntryGrass", Vector3(-5.0, -0.25, 4.4), Vector3(6.0, 0.5, 17.6), Color(0.42, 0.78, 0.36), true, _mat_grass)
	_add_box(root, "EntryEdgeBorder", Vector3(-2.1, 0.06, 0.0), Vector3(0.45, 0.24, 7.6), Color(0.76, 0.56, 0.35), true, _mat_wood)

	# Park picnic table & bench
	_build_picnic_table(root, "EntryPicnicTable", Vector3(-5.6, 0.0, -2.1))
	_build_park_bench(root, "EntryBench", Vector3(-5.8, 0.0, 2.1))

	# Lava basin solid sub-floor + foreground park grass apron (z = +3.2..+13.2) so ZERO void at bottom!
	_add_box(root, "LavaSubFloor", Vector3(4.25, -0.35, 0.0), Vector3(12.5, 0.45, 8.6), Color(0.46, 0.12, 0.06), true)
	_add_box(root, "LavaForegroundGrass", Vector3(4.25, -0.22, 8.2), Vector3(12.5, 0.5, 10.0), Color(0.42, 0.78, 0.36), true, _mat_grass)
	_add_box(root, "LavaForegroundStoneRim", Vector3(4.25, 0.06, 3.2), Vector3(12.5, 0.22, 0.55), Color(0.74, 0.76, 0.78), true, _mat_stone)

	var lava_mesh := MeshInstance3D.new()
	lava_mesh.name = "GlowingLavaSurface"
	var lbox := BoxMesh.new()
	lbox.size = Vector3(12.3, 0.14, 7.0)
	lava_mesh.mesh = lbox
	lava_mesh.material_override = _mat_lava
	lava_mesh.position = Vector3(4.25, 0.02, -0.3)
	root.add_child(lava_mesh)
	lava_visuals.append(lava_mesh)

	lava_particles = _make_lava_particles(Vector3(4.25, 0.22, -0.2), Vector3(5.6, 0.15, 2.9))
	root.add_child(lava_particles)

	for i in range(6):
		var bx := -0.4 + float(i) * 1.9
		var bz := -1.8 if i % 2 == 0 else 1.4
		var bubble := _add_sphere(root, "LavaBubble_%d" % i, Vector3(bx, 0.06, bz), 0.34, Color(1.0, 0.62, 0.14), false)
		bubble.scale = Vector3(1.2, 0.45, 1.2)
		lava_visuals.append(bubble)

	lava_area = Area3D.new()
	lava_area.name = "LavaFloorHazard"
	lava_area.position = Vector3(4.25, 0.15, -0.3)
	lava_area.monitoring = true
	lava_area.monitorable = false
	var lcol := CollisionShape3D.new()
	var lshape := BoxShape3D.new()
	lshape.size = Vector3(11.8, 0.48, 6.4)
	lcol.shape = lshape
	lava_area.add_child(lcol)
	root.add_child(lava_area)

	# Cozy 2.5D safe platforms & authentic green/wooden Spring-Rider Frogs
	_add_box(root, "LavaPlank_1", Vector3(-0.3, 0.36, 0.2), Vector3(2.3, 0.35, 2.4), Color(0.76, 0.56, 0.34), true, _mat_wood)

	_add_box(root, "FrogPad_1", Vector3(1.7, 0.25, 0.2), Vector3(1.6, 0.35, 1.8), Color(0.62, 0.72, 0.44), true, _mat_stone)
	_build_spring_frog(root, "SpringFrog_1", Vector3(1.7, 0.42, 0.2), 13.0)

	_build_climbing_frame(root, "ClimbingFrame", Vector3(3.8, 0.0, -0.9))
	_add_box(root, "ClimbingDeck", Vector3(3.8, 1.45, -0.9), Vector3(2.8, 0.32, 2.4), Color(0.30, 0.64, 0.90), true)

	_add_box(root, "PicnicIsland", Vector3(3.9, 0.36, 1.5), Vector3(2.5, 0.52, 2.2), Color(0.45, 0.78, 0.40), true, _mat_grass)
	_add_box(root, "PicnicIslandTop", Vector3(3.9, 0.78, 1.5), Vector3(1.4, 0.16, 1.0), Color(0.84, 0.62, 0.38), true, _mat_wood)

	_add_box(root, "FrogPad_2", Vector3(6.1, 0.28, 1.2), Vector3(1.6, 0.38, 1.8), Color(0.62, 0.72, 0.44), true, _mat_stone)
	_build_spring_frog(root, "SpringFrog_2", Vector3(6.1, 0.47, 1.2), 13.2)

	_build_flying_fox(root, Vector3(6.2, 0.0, -1.1))
	_add_box(root, "FlyingFoxDeck", Vector3(7.3, 1.50, -1.0), Vector3(2.8, 0.34, 2.4), Color(0.95, 0.56, 0.28), true)

	_add_box(root, "SteppingStone_A", Vector3(6.9, 0.40, 0.4), Vector3(1.9, 0.45, 1.9), Color(0.80, 0.74, 0.64), true, _mat_stone)
	_add_box(root, "SteppingStone_B", Vector3(9.2, 0.52, 0.1), Vector3(2.1, 0.55, 2.4), Color(0.76, 0.56, 0.35), true, _mat_wood)

	markers["lava_checkpoint"] = Vector3(-3.0, 0.25, 0.2)
	markers["sister_lava"] = Vector3(-4.2, 0.25, -1.35)
	markers["dressup_tiara_prop"] = Vector3(3.8, 1.78, -0.9)
	markers["dressup_cape_prop"] = Vector3(7.3, 1.84, -1.0)
	markers["dressup_wand_prop"] = Vector3(9.2, 0.94, 0.1)


func _build_dressup_plaza() -> void:
	var root := Node3D.new()
	root.name = "DressUpPlaza"
	add_child(root)

	# Full-depth park grass + sandy play-pit cove
	_add_box(root, "PlazaGrass", Vector3(14.25, -0.25, 4.4), Vector3(7.5, 0.5, 17.6), Color(0.42, 0.78, 0.36), true, _mat_grass)
	_add_box(root, "PlazaSandCove", Vector3(14.25, -0.02, 5.2), Vector3(6.8, 0.14, 4.4), Color(0.95, 0.84, 0.60), false, _mat_sand)
	_add_box(root, "PlazaDeck", Vector3(14.2, 0.12, 0.0), Vector3(4.8, 0.24, 4.6), Color(0.82, 0.64, 0.42), true, _mat_wood)
	_add_box(root, "PlazaBorder", Vector3(10.65, 0.08, 0.0), Vector3(0.45, 0.26, 7.2), Color(0.76, 0.56, 0.35), true, _mat_wood)

	# Dress-Up Box (colorful open chest)
	var box_root := Node3D.new()
	box_root.name = "DressUpBoxProp"
	box_root.position = Vector3(14.2, 0.24, -1.25)
	root.add_child(box_root)
	var mat_chest := BackdropDiorama.make_painted_prop_material(Color(0.88, 0.34, 0.52), "stripes")
	_add_box(box_root, "ChestBase", Vector3(0.0, 0.36, 0.0), Vector3(1.5, 0.72, 1.0), Color(0.88, 0.34, 0.52), true, mat_chest)
	_add_box(box_root, "ChestTrim", Vector3(0.0, 0.66, 0.0), Vector3(1.56, 0.14, 1.06), Color(0.98, 0.82, 0.24), false)
	var lid := _add_box(box_root, "ChestLid", Vector3(0.0, 0.95, -0.44), Vector3(1.54, 0.16, 0.96), Color(0.78, 0.24, 0.44), false, mat_chest)
	lid.rotation_degrees.x = -58.0
	_add_sphere(box_root, "CostumeFeather", Vector3(-0.32, 0.82, 0.10), 0.18, Color(0.55, 0.36, 0.88), false)
	_add_sphere(box_root, "CostumeBow", Vector3(0.28, 0.82, 0.12), 0.16, Color(0.32, 0.78, 0.95), false)

	_build_park_bench(root, "PlazaBench", Vector3(14.2, 0.24, 1.9))
	_build_park_tree(root, "PlazaTree", Vector3(16.6, 0.0, -2.9), 1.0, Color(0.28, 0.68, 0.34))

	markers["dressup_box"] = Vector3(14.2, 0.35, -0.3)
	markers["sister_plaza"] = Vector3(12.2, 0.25, -1.25)


func _build_castle_fort_zone() -> void:
	var root := Node3D.new()
	root.name = "CastleFortZone"
	add_child(root)

	# Full-depth grass + generous right wing (x = 18..55, z = -4.4..+13.2)
	_add_box(root, "FortGrass", Vector3(36.5, -0.25, 4.4), Vector3(37.0, 0.5, 17.6), Color(0.42, 0.78, 0.36), true, _mat_grass)
	_add_box(root, "FortPath", Vector3(23.0, 0.015, 0.8), Vector3(10.0, 0.04, 2.2), Color(0.75, 0.76, 0.78), false, _mat_stone)
	_add_box(root, "FortSandPit", Vector3(32.5, -0.02, 2.8), Vector3(4.8, 0.14, 3.6), Color(0.95, 0.84, 0.60), false, _mat_sand)
	_add_box(root, "BackFenceRight", Vector3(30.0, 0.42, -3.95), Vector3(24.0, 0.84, 0.20), Color(0.76, 0.57, 0.36), true, _mat_wood)

	# Bridge ramp onto Fort Lower Deck
	_build_ramp(root, "FortEntryRamp", Vector3(18.6, 0.0, 0.6), Vector3(22.1, 2.1, 0.6), 2.2, Color(0.74, 0.52, 0.32), 7, _mat_wood)

	_add_box(root, "FortBase", Vector3(24.9, 1.05, 0.0), Vector3(5.8, 2.1, 5.2), Color(0.70, 0.49, 0.30), true, _mat_wood)
	_add_box(root, "FortTrim", Vector3(24.9, 2.02, 2.62), Vector3(5.8, 0.22, 0.14), Color(0.95, 0.76, 0.24), false)

	# Spring-Rider Frog #3 on Fort Lower Deck
	_build_spring_frog(root, "SpringFrog_Fort", Vector3(23.5, 2.12, 1.1), 12.8)
	_build_ramp(root, "FortUpperRamp", Vector3(22.8, 2.1, -1.2), Vector3(25.8, 4.0, -1.2), 1.9, Color(0.68, 0.47, 0.28), 6, _mat_wood)

	_add_box(root, "FortTower", Vector3(28.0, 2.0, -0.1), Vector3(4.6, 4.0, 4.8), Color(0.78, 0.58, 0.38), true, _mat_wood)
	_add_box(root, "TowerFloor", Vector3(28.0, 3.92, -0.1), Vector3(4.7, 0.20, 4.9), Color(0.88, 0.72, 0.48), false, _mat_wood)

	for bx in [25.9, 27.2, 28.6, 30.0]:
		_add_box(root, "MerlonFront_%s" % str(bx), Vector3(bx, 4.25, 2.25), Vector3(0.65, 0.52, 0.26), Color(0.74, 0.52, 0.32), false)
		_add_box(root, "MerlonBack_%s" % str(bx), Vector3(bx, 4.25, -2.35), Vector3(0.65, 0.52, 0.26), Color(0.74, 0.52, 0.32), false)
	for bz in [-1.5, 0.0, 1.3]:
		_add_box(root, "MerlonRight_%s" % str(bz), Vector3(30.15, 4.25, bz), Vector3(0.26, 0.52, 0.65), Color(0.74, 0.52, 0.32), false)

	var mat_flag := BackdropDiorama.make_painted_prop_material(Color(0.32, 0.64, 0.94), "stripes")
	for fpos in [Vector3(25.9, 4.5, -2.2), Vector3(30.0, 4.5, -2.2), Vector3(30.0, 4.5, 2.1)]:
		_add_cylinder(root, "FlagPole", fpos + Vector3(0.0, 0.75, 0.0), 0.06, 1.5, Color(0.92, 0.90, 0.85), false)
		_add_box(root, "FlagBanner", fpos + Vector3(0.32, 1.25, 0.0), Vector3(0.64, 0.38, 0.06), Color(0.32, 0.64, 0.94), false, mat_flag)

	_build_park_tree(root, "FortTreeRight", Vector3(32.2, 0.0, -2.5), 1.12, Color(0.26, 0.65, 0.30))
	_build_park_tree(root, "FortTreeFar", Vector3(37.5, 0.0, 0.5), 1.20, Color(0.30, 0.69, 0.33))

	markers["fort_lower_deck"] = Vector3(23.5, 2.2, 0.0)
	markers["castle_fort_top"] = Vector3(28.0, 4.15, 0.0)
	markers["muffin_tower"] = Vector3(27.1, 4.05, -0.9)
	markers["stripe_tower"] = Vector3(28.9, 4.05, -1.1)
	markers["muffin_rescue_spot"] = Vector3(27.1, 4.15, 0.4)
	markers["sister_fort"] = Vector3(23.6, 2.15, -1.1)


func _build_foreground_scenery() -> void:
	var fg := Node3D.new()
	fg.name = "ForegroundCozyProps"
	add_child(fg)

	# Non-colliding watercolor foreground framing details across z = +3.3..+6.2
	var placements := [
		["wildflowers", Vector3(-22.2, 0.0, 3.8)],
		["grass_tuft", Vector3(-18.6, 0.0, 4.6)],
		["picnic_basket", Vector3(-14.5, 0.0, 3.9)],
		["pebbles", Vector3(-10.2, 0.0, 4.9)],
		["wildflowers", Vector3(-6.4, 0.0, 3.7)],
		["grass_tuft", Vector3(-2.5, 0.0, 4.8)],
		["wildflowers", Vector3(1.4, 0.0, 4.3)],
		["pebbles", Vector3(5.2, 0.0, 5.1)],
		["grass_tuft", Vector3(8.8, 0.0, 4.0)],
		["picnic_basket", Vector3(12.2, 0.0, 3.6)],
		["wildflowers", Vector3(16.0, 0.0, 4.8)],
		["pebbles", Vector3(19.6, 0.0, 3.9)],
		["grass_tuft", Vector3(24.0, 0.0, 4.7)],
		["wildflowers", Vector3(28.5, 0.0, 3.8)],
		["grass_tuft", Vector3(32.5, 0.0, 5.0)],
	]
	for entry in placements:
		BackdropDiorama.build_cozy_foreground_prop(fg, entry[0], entry[1])


func _build_spring_frog(parent: Node3D, frog_name: String, pos: Vector3, bounce_vel: float) -> void:
	var frog_root := Node3D.new()
	frog_root.name = frog_name
	frog_root.position = pos
	parent.add_child(frog_root)

	# Coiled metal spring + cozy wooden/green carved frog rider
	_add_cylinder(frog_root, "SpringBase", Vector3(0.0, 0.06, 0.0), 0.34, 0.12, Color(0.56, 0.42, 0.28), false)
	_add_cylinder(frog_root, "SpringCoil", Vector3(0.0, 0.22, 0.0), 0.16, 0.28, Color(0.75, 0.78, 0.82), false)
	var body := _add_sphere(frog_root, "FrogBody", Vector3(0.0, 0.44, 0.0), 0.44, Color(0.28, 0.78, 0.36), false)
	body.scale = Vector3(1.18, 0.56, 1.0)
	_add_cylinder(frog_root, "HandleBar", Vector3(0.18, 0.64, 0.0), 0.04, 0.48, Color(0.96, 0.80, 0.24), false).rotation.x = PI * 0.5
	_add_sphere(frog_root, "FrogEyeL", Vector3(0.22, 0.68, -0.18), 0.11, Color(0.98, 0.98, 0.98), false)
	_add_sphere(frog_root, "FrogEyeR", Vector3(0.22, 0.68, 0.18), 0.11, Color(0.98, 0.98, 0.98), false)
	_add_sphere(frog_root, "FrogPupilL", Vector3(0.28, 0.70, -0.18), 0.055, Color(0.10, 0.12, 0.18), false)
	_add_sphere(frog_root, "FrogPupilR", Vector3(0.28, 0.70, 0.18), 0.055, Color(0.10, 0.12, 0.18), false)

	var pad_area := Area3D.new()
	pad_area.name = frog_name + "_Trigger"
	pad_area.position = Vector3(0.0, 0.48, 0.0)
	pad_area.monitoring = true
	pad_area.monitorable = false
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.78
	col.shape = sph
	pad_area.add_child(col)
	frog_root.add_child(pad_area)

	spring_frog_pads.append({
		"area": pad_area,
		"visual": frog_root,
		"bounce_velocity": bounce_vel,
	})


func _build_perimeter_bounds() -> void:
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(5.0, 4.0, FLOOR_Z_MAX + 0.35), Vector3(72.0, 12.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(5.0, 4.0, FLOOR_Z_MIN - 0.35), Vector3(72.0, 12.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-24.3, 4.0, 0.0), Vector3(0.5, 12.0, 10.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(34.3, 4.0, 0.0), Vector3(0.5, 12.0, 10.0))


func _build_climbing_frame(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var frame := Node3D.new()
	frame.name = node_name
	frame.position = pos
	parent.add_child(frame)
	for x_off in [-1.15, 1.15]:
		for z_off in [-1.05, 1.05]:
			_add_cylinder(frame, "Post_%s_%s" % [str(x_off), str(z_off)], Vector3(x_off, 0.85, z_off), 0.09, 1.7, Color(0.94, 0.34, 0.30), false)
	for rung_y in [0.45, 0.95]:
		_add_box(frame, "Rung_%s" % str(rung_y), Vector3(-1.15, rung_y, 0.0), Vector3(0.08, 0.08, 2.1), Color(0.98, 0.82, 0.24), false)


func _build_flying_fox(parent: Node3D, pos: Vector3) -> void:
	var ff := Node3D.new()
	ff.name = "FlyingFox"
	ff.position = pos
	parent.add_child(ff)
	_add_cylinder(ff, "PostL", Vector3(-2.6, 1.95, 0.0), 0.13, 3.9, Color(0.58, 0.40, 0.24), false)
	_add_cylinder(ff, "PostR", Vector3(2.6, 1.95, 0.0), 0.13, 3.9, Color(0.58, 0.40, 0.24), false)
	_add_box(ff, "ZiplineRail", Vector3(0.0, 3.75, 0.0), Vector3(5.6, 0.16, 0.22), Color(0.24, 0.56, 0.88), false)
	_add_cylinder(ff, "HandleBarDrop", Vector3(0.8, 3.15, 0.0), 0.04, 1.1, Color(0.22, 0.22, 0.26), false)
	_add_sphere(ff, "HandleSeat", Vector3(0.8, 2.58, 0.0), 0.18, Color(0.98, 0.78, 0.22), false)


func _build_picnic_table(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var tbl := Node3D.new()
	tbl.name = node_name
	tbl.position = pos
	parent.add_child(tbl)
	_add_box(tbl, "TableTop", Vector3(0.0, 0.74, 0.0), Vector3(2.0, 0.14, 1.05), Color(0.78, 0.56, 0.34), true)
	_add_box(tbl, "BenchA", Vector3(0.0, 0.40, 0.75), Vector3(2.0, 0.12, 0.38), Color(0.74, 0.52, 0.30), true)
	_add_box(tbl, "BenchB", Vector3(0.0, 0.40, -0.75), Vector3(2.0, 0.12, 0.38), Color(0.74, 0.52, 0.30), true)
	_add_box(tbl, "LegL", Vector3(-0.65, 0.36, 0.0), Vector3(0.14, 0.72, 1.5), Color(0.58, 0.39, 0.22), false)
	_add_box(tbl, "LegR", Vector3(0.65, 0.36, 0.0), Vector3(0.14, 0.72, 1.5), Color(0.58, 0.39, 0.22), false)


func _build_park_bench(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var bench := Node3D.new()
	bench.name = node_name
	bench.position = pos
	parent.add_child(bench)
	_add_box(bench, "Seat", Vector3(0.0, 0.44, 0.0), Vector3(1.8, 0.14, 0.58), Color(0.78, 0.56, 0.34), true)
	_add_box(bench, "Back", Vector3(0.0, 0.82, 0.24), Vector3(1.8, 0.45, 0.12), Color(0.72, 0.50, 0.29), false)
	_add_box(bench, "LegL", Vector3(-0.72, 0.22, 0.0), Vector3(0.14, 0.44, 0.50), Color(0.24, 0.28, 0.34), false)
	_add_box(bench, "LegR", Vector3(0.72, 0.22, 0.0), Vector3(0.14, 0.44, 0.50), Color(0.24, 0.28, 0.34), false)


func _build_park_tree(parent: Node3D, node_name: String, pos: Vector3, scale_val: float, leaf_col: Color) -> void:
	var tree := Node3D.new()
	tree.name = node_name
	tree.position = pos
	tree.scale = Vector3.ONE * scale_val
	parent.add_child(tree)
	_add_cylinder(tree, "Trunk", Vector3(0.0, 1.5, 0.0), 0.36, 3.0, Color(0.52, 0.35, 0.22), true)
	_add_sphere(tree, "CanopyMain", Vector3(0.0, 3.4, 0.0), 1.65, leaf_col, false)
	_add_sphere(tree, "CanopyL", Vector3(-1.1, 3.0, 0.2), 1.15, leaf_col.lightened(0.08), false)
	_add_sphere(tree, "CanopyR", Vector3(1.1, 2.95, -0.2), 1.2, leaf_col.darkened(0.06), false)


func _build_ramp(parent: Node3D, node_name: String, from_pos: Vector3, to_pos: Vector3, width: float, color: Color, step_count: int, override_mat: Material = null) -> void:
	var diff := to_pos - from_pos
	var length := diff.length()
	var mid := (from_pos + to_pos) * 0.5
	var angle_z := atan2(diff.y, diff.x)

	var body := StaticBody3D.new()
	body.name = node_name
	body.position = mid
	body.rotation.z = angle_z
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 0.22, width)
	col.shape = shape
	body.add_child(col)

	if step_count <= 0:
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(length, 0.18, width)
		mesh_inst.mesh = box
		mesh_inst.material_override = override_mat if override_mat != null else _make_toon_material(color)
		body.add_child(mesh_inst)
	else:
		for i in range(step_count):
			var t := (float(i) + 0.5) / float(step_count)
			var step_pos := from_pos.lerp(to_pos, t)
			_add_box(parent, "%s_Step_%d" % [node_name, i], step_pos + Vector3(0.0, -0.05, 0.0), Vector3(length / float(step_count) + 0.12, 0.18, width), color, false, override_mat)


func _make_lava_particles(pos: Vector3, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "LavaEmberParticles"
	p.amount = 24
	p.lifetime = 1.6
	p.preprocess = 1.0
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.68, 0.16, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sph.material = mat
	p.mesh = sph
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 25.0
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	return p


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool, override_mat: Material = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = override_mat if override_mat != null else _make_toon_material(color)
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
	var key := color.to_html()
	if _prop_mat_cache.has(key):
		return _prop_mat_cache[key]
	var mat := BackdropDiorama.make_painted_prop_material(color, "soft")
	_prop_mat_cache[key] = mat
	return mat
