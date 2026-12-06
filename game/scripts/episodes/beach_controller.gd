extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_ep4.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const COLLECTIBLE_SCRIPT := preload("res://scripts/episodes/collectible_item.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")
const BACKDROP_SCRIPT := preload("res://scripts/core/backdrop_diorama.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

var _dialogues: Dictionary = {}
var _player: CharacterBody3D
var _camera: Camera3D
var _world_root: Node3D
var _dynamic_props: Node3D

var _wave_layers: Array[MeshInstance3D] = []
var _foam_strip: MeshInstance3D
var _palm_crowns: Array[Node3D] = []
var _remaining_collectibles: int = 0
var _wave_sparkles: CPUParticles3D
var _bandit_vis: Node3D
var _chilli_vis: Node3D
var _sibling_npc: Node3D
var _carry_clear_timer: float = -1.0

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0


func _ready() -> void:
	# Clear any pending navigation params cleanly
	SceneRouter.pending_location_params.clear()
	SceneRouter.pending_title_card.clear()
	if GameState.has_signal("active_character_changed") and not GameState.active_character_changed.is_connected(_on_active_character_changed):
		GameState.active_character_changed.connect(_on_active_character_changed)

	_load_dialogues()
	_ensure_scene_nodes()
	_mount_hud_overlay()
	_build_sunset_environment()
	BACKDROP_SCRIPT.attach(self, "res://assets/art/bg_beach.png", "beach", -6.4)
	_build_beach_diorama()
	_configure_player_and_camera()
	_spawn_beach_npcs_and_castle_trigger()
	_spawn_beach_collectibles()
	_update_beach_objective()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("beach")

	var intro_lines: Array = _dialogues.get("beach", {}).get("intro", [])
	_play_dialogue_sequence(intro_lines)


func _process(delta: float) -> void:
	_tick_dialogue_queue(delta)
	_tick_beach_animations(delta)
	if _carry_clear_timer > 0.0:
		_carry_clear_timer -= delta
		if _carry_clear_timer <= 0.0 and is_instance_valid(_player) and _player.has_method("set_carried_item"):
			_player.call("set_carried_item", "")


func _load_dialogues() -> void:
	if not FileAccess.file_exists(DIALOGUE_JSON_PATH):
		return
	var file := FileAccess.open(DIALOGUE_JSON_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		_dialogues = parsed


func _ensure_scene_nodes() -> void:
	_world_root = get_node_or_null("BeachWorld")
	if _world_root == null:
		_world_root = Node3D.new()
		_world_root.name = "BeachWorld"
		add_child(_world_root)

	_dynamic_props = get_node_or_null("DynamicProps")
	if _dynamic_props == null:
		_dynamic_props = Node3D.new()
		_dynamic_props.name = "DynamicProps"
		add_child(_dynamic_props)

	_player = get_node_or_null("Player")
	if _player == null:
		_player = CharacterBody3D.new()
		_player.name = "Player"
		_player.set_script(PLAYER_SCRIPT)
		add_child(_player)

	var old_comp := get_node_or_null("Companion")
	if old_comp != null:
		old_comp.queue_free()

	_camera = get_node_or_null("CameraDiorama")
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "CameraDiorama"
		_camera.set_script(CAMERA_SCRIPT)
		add_child(_camera)


func _mount_hud_overlay() -> void:
	if get_node_or_null("HudOverlay") != null:
		return
	if not ResourceLoader.exists(HUD_OVERLAY_SCENE_PATH):
		return
	var packed: Resource = load(HUD_OVERLAY_SCENE_PATH)
	if packed is PackedScene:
		var hud: Node = packed.instantiate()
		hud.name = "HudOverlay"
		add_child(hud)


func _build_sunset_environment() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "SunsetEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.95, 0.62, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.85, 0.68)
	env.ambient_light_energy = 0.78
	env_node.environment = env
	_world_root.add_child(env_node)

	var sun_light := DirectionalLight3D.new()
	sun_light.name = "GoldenHourSunLight"
	sun_light.light_color = Color(1.0, 0.78, 0.46)
	sun_light.light_energy = 1.28
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-24.0, 18.0, 0.0)
	_world_root.add_child(sun_light)


func _build_beach_diorama() -> void:
	_wave_layers.clear()
	_palm_crowns.clear()

	# Main golden sand shore extending seamlessly from z = -4.2 all the way to z = +13.5 (no empty bottom edge!)
	var shore := _add_box(_world_root, "SandShore", Vector3(0.0, -0.25, 4.65), Vector3(68.0, 0.5, 17.7), Color(0.95, 0.81, 0.54), true)
	shore.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")
	# Wet darker sand strip along shoreline
	var wet_sand := _add_box(_world_root, "WetSandStrip", Vector3(0.0, -0.22, -3.55), Vector3(68.0, 0.44, 1.3), Color(0.82, 0.66, 0.40), false)
	var wet_mat := BACKDROP_SCRIPT.make_textured_floor_material("sand")
	wet_mat.albedo_color = Color(0.84, 0.78, 0.70)
	wet_sand.material_override = wet_mat

	# Gentle sunset sand dune on the right side
	var dune := _add_cylinder(_world_root, "SandDune", Vector3(17.5, 0.32, 0.0), 4.2, 0.75, Color(0.96, 0.84, 0.58), true)
	dune.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")

	# Wooden boardwalk entrance on the left (x = -22 .. -15)
	var boardwalk := _add_box(_world_root, "BoardwalkDeck", Vector3(-18.5, 0.06, 0.0), Vector3(6.8, 0.16, 3.2), Color(0.72, 0.52, 0.34), true)
	boardwalk.material_override = BACKDROP_SCRIPT.make_textured_floor_material("wood")
	for p_i in 6:
		_add_box(_world_root, "BoardwalkPost_%d" % p_i, Vector3(-21.2 + float(p_i) * 1.1, 0.38, -1.6), Vector3(0.14, 0.65, 0.14), Color(0.58, 0.40, 0.24), false)

	# Animated Ocean Waves along the back (z = -3.8 .. -6.2 in front of bg_beach backdrop)
	var deep_ocean := _add_box(_world_root, "DeepOcean", Vector3(0.0, -0.42, -5.05), Vector3(78.0, 0.3, 2.7), Color(0.14, 0.48, 0.74), false)
	deep_ocean.material_override = BACKDROP_SCRIPT.make_textured_floor_material("water")

	for w_i in 3:
		var wave := MeshInstance3D.new()
		wave.name = "OceanWave_%d" % w_i
		var wbox := BoxMesh.new()
		wbox.size = Vector3(74.0, 0.14, 1.1)
		wave.mesh = wbox
		var wmat := BACKDROP_SCRIPT.make_textured_floor_material("water")
		wmat.albedo_color = Color(0.78 + float(w_i) * 0.06, 0.92 + float(w_i) * 0.02, 1.0, 0.82)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wave.material_override = wmat
		wave.position = Vector3(0.0, -0.20 + float(w_i) * 0.03, -4.25 - float(w_i) * 0.72)
		_world_root.add_child(wave)
		_wave_layers.append(wave)

	# Ocean sun-glint sparkle particles
	_wave_sparkles = CPUParticles3D.new()
	_wave_sparkles.name = "WaveSparkles"
	_wave_sparkles.amount = 20
	_wave_sparkles.lifetime = 2.6
	_wave_sparkles.position = Vector3(0.0, 0.15, -4.8)
	_wave_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wave_sparkles.emission_box_extents = Vector3(20.0, 0.2, 0.9)
	var sp_mesh := SphereMesh.new()
	sp_mesh.radius = 0.08
	sp_mesh.height = 0.16
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(1.0, 0.92, 0.56, 0.90)
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mesh.material = sp_mat
	_wave_sparkles.mesh = sp_mesh
	_wave_sparkles.direction = Vector3(0.0, 1.0, 0.0)
	_wave_sparkles.gravity = Vector3(0.0, -0.2, 0.0)
	_wave_sparkles.initial_velocity_min = 0.2
	_wave_sparkles.initial_velocity_max = 0.5
	_world_root.add_child(_wave_sparkles)

	_foam_strip = MeshInstance3D.new()
	_foam_strip.name = "SeaFoamStrip"
	var fbox := BoxMesh.new()
	fbox.size = Vector3(68.0, 0.06, 0.55)
	_foam_strip.mesh = fbox
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.99, 0.98, 0.96, 0.85)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_foam_strip.material_override = fmat
	_foam_strip.position = Vector3(0.0, -0.02, -3.95)
	_world_root.add_child(_foam_strip)

	# Iconic Sandcastle centerpiece behind z=0 lane
	_build_sandcastle(Vector3(2.0, 0.0, -1.65))

	# 4 Swaying Palm Trees framing the back edge (clear of z=0)
	for p_spec in [
		{"pos": Vector3(-13.8, 0.0, -2.2), "tilt": 0.14},
		{"pos": Vector3(-5.2, 0.0, -2.3), "tilt": -0.10},
		{"pos": Vector3(9.8, 0.0, -2.2), "tilt": -0.12},
		{"pos": Vector3(19.8, 0.45, -2.2), "tilt": 0.10},
	]:
		_build_palm_tree(p_spec["pos"], float(p_spec["tilt"]))

	# Cozy beach umbrella, picnic blanket, and surfboard in background
	_build_beach_camp(Vector3(-8.5, 0.0, -1.9))

	# Cozy non-colliding foreground framing props (z = +3.4 .. +6.0)
	var fg := Node3D.new()
	fg.name = "BeachForegroundProps"
	_world_root.add_child(fg)
	for s in [
		{"kind": "grass_tuft", "pos": Vector3(-21.0, 0.0, 3.7)},
		{"kind": "beach_shell", "pos": Vector3(-16.8, 0.0, 4.3)},
		{"kind": "floor_cushion", "pos": Vector3(-12.5, 0.0, 3.8)},
		{"kind": "pebbles", "pos": Vector3(-8.2, 0.0, 4.9)},
		{"kind": "beach_shell", "pos": Vector3(-4.0, 0.0, 3.6)},
		{"kind": "picnic_basket", "pos": Vector3(-0.6, 0.0, 4.4)},
		{"kind": "beach_shell", "pos": Vector3(3.4, 0.0, 3.9)},
		{"kind": "grass_tuft", "pos": Vector3(7.5, 0.0, 4.8)},
		{"kind": "pebbles", "pos": Vector3(11.4, 0.0, 3.7)},
		{"kind": "floor_cushion", "pos": Vector3(15.2, 0.0, 4.4)},
		{"kind": "beach_shell", "pos": Vector3(19.0, 0.0, 3.8)},
		{"kind": "grass_tuft", "pos": Vector3(22.5, 0.0, 4.6)},
	]:
		BACKDROP_SCRIPT.build_cozy_foreground_prop(fg, str(s["kind"]), s["pos"])

	# Invisible perimeter bounds
	var bounds := Node3D.new()
	bounds.name = "StageBounds"
	_world_root.add_child(bounds)
	_add_invisible_wall(bounds, "FrontZWall", Vector3(0.0, 3.0, 3.1), Vector3(68.0, 8.0, 0.5))
	_add_invisible_wall(bounds, "BackZWall", Vector3(0.0, 3.0, -3.1), Vector3(68.0, 8.0, 0.5))
	_add_invisible_wall(bounds, "LeftXWall", Vector3(-24.2, 3.0, 0.0), Vector3(0.5, 8.0, 10.0))
	_add_invisible_wall(bounds, "RightXWall", Vector3(24.2, 3.0, 0.0), Vector3(0.5, 8.0, 10.0))


func _build_sandcastle(pos: Vector3) -> void:
	var castle := Node3D.new()
	castle.name = "Sandcastle"
	castle.position = pos
	_world_root.add_child(castle)

	var sand_col := Color(0.92, 0.75, 0.46)
	var trim_col := Color(0.84, 0.65, 0.36)

	# Courtyard & central keep
	var cb := _add_box(castle, "CastleBase", Vector3(0.0, 0.35, 0.0), Vector3(2.4, 0.7, 2.2), sand_col, true)
	cb.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")
	var ck := _add_box(castle, "CentralKeep", Vector3(0.0, 1.05, 0.0), Vector3(1.15, 0.9, 1.15), sand_col, true)
	ck.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")
	var kr := _add_cone(castle, "KeepRoof", Vector3(0.0, 1.80, 0.0), 0.72, 0.72, Color(0.92, 0.34, 0.32), false)
	kr.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.92, 0.34, 0.32), "stripes")
	_add_box(castle, "FlagPole", Vector3(0.0, 2.35, 0.0), Vector3(0.05, 0.55, 0.05), Color(0.98, 0.96, 0.90), false)
	var fb := _add_box(castle, "FlagBanner", Vector3(0.20, 2.52, 0.0), Vector3(0.36, 0.20, 0.04), Color(0.26, 0.66, 0.94), false)
	fb.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.26, 0.66, 0.94), "soft")

	# 4 Corner turrets
	for tx in [-0.95, 0.95]:
		for tz in [-0.85, 0.85]:
			var tur := _add_cylinder(castle, "Turret_%s_%s" % [str(tx), str(tz)], Vector3(tx, 0.68, tz), 0.32, 1.35, trim_col, false)
			tur.material_override = BACKDROP_SCRIPT.make_textured_floor_material("sand")
			var troof := _add_cone(castle, "TurretRoof_%s_%s" % [str(tx), str(tz)], Vector3(tx, 1.56, tz), 0.40, 0.48, Color(0.98, 0.80, 0.24), false)
			troof.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.98, 0.80, 0.24), "soft")

	# Cute seashell decorations & bucket
	_add_sphere(castle, "ShellA", Vector3(-0.45, 0.14, 1.25), 0.14, Color(0.98, 0.78, 0.84), false)
	_add_sphere(castle, "ShellB", Vector3(0.55, 0.14, 1.28), 0.14, Color(0.98, 0.90, 0.65), false)
	_add_cylinder(castle, "SandBucket", Vector3(1.65, 0.22, 0.75), 0.22, 0.42, Color(0.26, 0.62, 0.92), false)


func _build_palm_tree(pos: Vector3, tilt_z: float) -> void:
	var tree := Node3D.new()
	tree.name = "PalmTree"
	tree.position = pos
	_world_root.add_child(tree)

	var trunk_col := Color(0.56, 0.39, 0.24)
	for seg in 5:
		var t := float(seg)
		var seg_node := _add_cylinder(tree, "TrunkSeg_%d" % seg, Vector3(sin(t * 0.25) * tilt_z * 2.2, 0.42 + t * 0.76, 0.0), 0.24 - t * 0.02, 0.84, trunk_col, seg == 0)
		seg_node.rotation.z = tilt_z * (0.4 + t * 0.15)

	var crown := Node3D.new()
	crown.name = "PalmCrown"
	crown.position = Vector3(sin(1.0) * tilt_z * 2.2, 4.1, 0.0)
	tree.add_child(crown)
	_palm_crowns.append(crown)

	for f_i in 6:
		var ang := float(f_i) * TAU / 6.0
		var frond := _add_box(crown, "Frond_%d" % f_i, Vector3(cos(ang) * 1.15, -0.08, sin(ang) * 1.15), Vector3(2.2, 0.09, 0.52), Color(0.32, 0.70, 0.34), false)
		frond.rotation.y = -ang
		frond.rotation.z = -0.18

	_add_sphere(crown, "CoconutA", Vector3(-0.22, -0.24, 0.18), 0.18, Color(0.38, 0.24, 0.14), false)
	_add_sphere(crown, "CoconutB", Vector3(0.20, -0.24, -0.15), 0.18, Color(0.38, 0.24, 0.14), false)


func _build_beach_camp(pos: Vector3) -> void:
	var camp := Node3D.new()
	camp.name = "BeachCamp"
	camp.position = pos
	_world_root.add_child(camp)

	# Striped picnic blanket
	var bbase := _add_box(camp, "BlanketBase", Vector3(0.0, 0.03, 0.0), Vector3(3.0, 0.05, 2.2), Color(0.96, 0.42, 0.40), false)
	bbase.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.96, 0.42, 0.40), "stripes")
	var bstr := _add_box(camp, "BlanketStripe", Vector3(0.0, 0.035, 0.0), Vector3(3.0, 0.05, 0.7), Color(0.98, 0.86, 0.34), false)
	bstr.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.98, 0.86, 0.34), "soft")

	# Beach Umbrella
	_add_cylinder(camp, "UmbrellaPole", Vector3(-0.8, 1.3, -0.6), 0.06, 2.6, Color(0.95, 0.94, 0.90), false)
	var ucan := _add_cone(camp, "UmbrellaCanopy", Vector3(-0.8, 2.55, -0.6), 1.65, 0.75, Color(0.24, 0.68, 0.94), false)
	ucan.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.24, 0.68, 0.94), "stripes")

	# Surfboard leaning in sand
	var board := _add_box(camp, "Surfboard", Vector3(2.4, 0.82, -1.2), Vector3(0.55, 1.75, 0.10), Color(0.98, 0.84, 0.26), false)
	board.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.98, 0.84, 0.26), "stripes")
	board.rotation.z = -0.22
	board.rotation.x = 0.12


func _configure_player_and_camera() -> void:
	_player.global_position = Vector3(-16.5, 0.2, 0.0)
	_player.set("side_scroll_2d", false)
	_player.set("bounds_min", Vector3(-23.5, -1.5, -2.35))
	_player.set("bounds_max", Vector3(23.5, 10.0, 2.55))

	_camera.set("target_path", _camera.get_path_to(_player))
	if _camera.has_method("set_room_bounds"):
		_camera.call("set_room_bounds", Vector3(-18.5, 2.2, 7.6), Vector3(18.5, 10.5, 12.0))
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")


func _spawn_beach_npcs_and_castle_trigger() -> void:
	var bandit := FAMILY_NPC_SCRIPT.new()
	bandit.name = "BanditSunset"
	bandit.position = Vector3(-9.2, 0.15, -1.45)
	bandit.set("character_id", "bandit")
	bandit.set("display_name_pt", "Papai")
	bandit.set("display_name_en", "Dad")
	bandit.set("wander_radius", 1.2)
	bandit.set("hint_provider", Callable(self, "_get_beach_hint"))
	var b_lines: Array[Dictionary] = [
		{"speaker": "Bandit", "pt": "O sol se pondo no mar... não tem jeito melhor de terminar as férias!", "en": "The sun setting over the ocean... no better way to wrap up the holidays!"},
		{"speaker": "Bandit", "pt": "Olha que brisa boa! Quem quer sorvete depois?", "en": "Feel that ocean breeze! Who wants ice cream afterwards?"},
	]
	bandit.set("dialogue_lines", b_lines)
	_dynamic_props.add_child(bandit)
	_bandit_vis = bandit.get_node_or_null("CharacterVisual")

	var chilli := FAMILY_NPC_SCRIPT.new()
	chilli.name = "ChilliSunset"
	chilli.position = Vector3(-6.8, 0.15, -1.45)
	chilli.set("character_id", "chilli")
	chilli.set("display_name_pt", "Mamãe")
	chilli.set("display_name_en", "Mum")
	chilli.set("wander_radius", 1.2)
	var c_lines: Array[Dictionary] = [
		{"speaker": "Chilli", "pt": "Sabe qual é o verdadeiro tesouro? As memórias em família na praia!", "en": "You know what the real treasure is? Family memories at the beach!"},
		{"speaker": "Chilli", "pt": "Vão admirar aquele Castelo de Areia gigante ali na frente!", "en": "Go check out that giant Sandcastle down the beach!"},
	]
	chilli.set("dialogue_lines", c_lines)
	_dynamic_props.add_child(chilli)
	_chilli_vis = chilli.get_node_or_null("CharacterVisual")

	var sib_id := "bingo" if GameState.active_character != "bingo" else "bluey"
	var sib := FAMILY_NPC_SCRIPT.new()
	sib.name = "SiblingSunset"
	sib.position = Vector3(-14.0, 0.15, -1.45)
	sib.set("character_id", sib_id)
	sib.set("display_name_pt", "Bingo" if sib_id == "bingo" else "Bluey")
	sib.set("display_name_en", "Bingo" if sib_id == "bingo" else "Bluey")
	sib.set("wander_radius", 1.2)
	var s_lines: Array[Dictionary] = [
		{"speaker": sib.get("display_name_pt"), "pt": "Olha quantas conchinhas brilhando na areia dourada!", "en": "Look at all the seashells sparkling in the golden sand!"},
	]
	sib.set("dialogue_lines", s_lines)
	_dynamic_props.add_child(sib)
	_sibling_npc = sib

	# Sandcastle admire trigger on z=0 (also unlocks sand_castle sticker!)
	var castle_trigger := INTERACTABLE_SCRIPT.new()
	castle_trigger.name = "SandcastleInteractable"
	castle_trigger.position = Vector3(2.0, 0.4, 0.0)
	castle_trigger.set("interact_id", "sandcastle_admire")
	castle_trigger.set("action_kind", "use")
	castle_trigger.set("prompt_pt", "Ver Castelo!")
	castle_trigger.set("prompt_en", "Admire Castle!")
	castle_trigger.set("show_objective_arrow", false)
	castle_trigger.set("auto_pickup", false)
	castle_trigger.set("one_shot", false)
	castle_trigger.set("indicator_height", 1.6)
	castle_trigger.set("trigger_radius", 2.0)
	castle_trigger.connect("interacted", func(_p: Node) -> void:
		AudioManager.play_sfx("sparkle")
		GameState.unlock_sticker("sand_castle")
		SaveSync.sync_with_cloud()
		if is_instance_valid(_chilli_vis) and _chilli_vis.has_method("show_emote"):
			_chilli_vis.call("show_emote", "star", 2.4)
		_play_dialogue_sequence(_dialogues.get("beach", {}).get("sandcastle", []))
	)
	_dynamic_props.add_child(castle_trigger)


func _get_beach_hint() -> Dictionary:
	if _remaining_collectibles > 0:
		return {
			"speaker": "Bandit",
			"pt": "Ainda faltam %d colecionáveis escondidos pela praia ao pôr do sol!" % _remaining_collectibles,
			"en": "There are still %d collectibles hidden along the sunset beach!" % _remaining_collectibles,
		}
	return {
		"speaker": "Bandit",
		"pt": "Vocês acharam todos os colecionáveis da praia! Que férias incríveis!",
		"en": "You found every single beach collectible! What an awesome holiday!",
	}


func _spawn_beach_collectibles() -> void:
	_remaining_collectibles = 0
	var spots := {
		"books": [Vector3(-18.5, 0.25, 0.4), Vector3(-2.5, 0.2, 1.1), Vector3(14.5, 0.2, -0.6)],
		"toys": [Vector3(-11.8, 0.2, -0.8), Vector3(4.2, 0.2, 1.0), Vector3(18.5, 0.8, 0.0)],
		"nature": [Vector3(-14.2, 0.2, 1.2), Vector3(0.4, 0.2, -0.8), Vector3(11.6, 0.2, 0.8)],
		"popsicles": [Vector3(-6.0, 0.25, 0.6), Vector3(7.4, 0.2, -0.9), Vector3(21.2, 0.2, 0.5)],
	}

	for ctype in spots.keys():
		var existing := int(GameState.collectibles.get("beach_%s" % ctype, 0))
		var coords: Array = spots[ctype]
		for idx in range(coords.size()):
			if idx < existing:
				continue
			var item: Area3D = COLLECTIBLE_SCRIPT.new()
			item.name = "Collectible_beach_%s_%d" % [ctype, idx]
			item.position = coords[idx]
			item.call("setup", "beach", ctype, idx)
			item.connect("collected", _on_beach_collectible_picked)
			_dynamic_props.add_child(item)
			_remaining_collectibles += 1


func _on_beach_collectible_picked(_loc: String, ctype: String, _idx: int) -> void:
	_remaining_collectibles = maxi(0, _remaining_collectibles - 1)
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		_player.call("set_carried_item", "flower" if ctype == "nature" else "generic")
		_carry_clear_timer = 2.8
	var lines_map: Dictionary = _dialogues.get("beach", {}).get("collectible_lines", {})
	if lines_map.has(ctype):
		_play_dialogue_sequence([lines_map[ctype]])
	SaveSync.sync_with_cloud()
	_update_beach_objective()


func _on_active_character_changed(new_char_id: String) -> void:
	if not is_instance_valid(_sibling_npc):
		return
	var other_id := "bingo" if new_char_id != "bingo" else "bluey"
	var other_name := "Bingo" if other_id == "bingo" else "Bluey"
	if _sibling_npc.has_method("set_character_identity"):
		_sibling_npc.call("set_character_identity", other_id, other_name, other_name)


func _update_beach_objective() -> void:
	var items: Array = []
	for t in ["books", "toys", "nature", "popsicles"]:
		var count := int(GameState.collectibles.get("beach_" + t, 0))
		items.append({"id": "beach_" + t, "icon": t, "done": count >= 3})
	GameState.set_objective(
		"Praia ao Pôr do Sol (%d restantes)" % _remaining_collectibles,
		"Sunset Beach (%d collectibles left)" % _remaining_collectibles,
		items
	)


func _tick_beach_animations(_delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	for i in _wave_layers.size():
		var w := _wave_layers[i]
		if is_instance_valid(w):
			w.position.z = -4.25 - float(i) * 0.72 + sin(t * 1.8 + float(i) * 1.1) * 0.28
			w.position.y = -0.20 + float(i) * 0.03 + cos(t * 2.1 + float(i)) * 0.04
	if is_instance_valid(_foam_strip):
		_foam_strip.position.z = -3.88 + sin(t * 1.8) * 0.42
		_foam_strip.scale.z = 0.85 + (sin(t * 1.8) + 1.0) * 0.25

	for j in _palm_crowns.size():
		var crown := _palm_crowns[j]
		if is_instance_valid(crown):
			crown.rotation.z = sin(t * 1.3 + float(j) * 0.9) * 0.06


func _play_dialogue_sequence(lines: Array) -> void:
	_dialogue_queue = lines.duplicate(true)
	_dialogue_timer = 0.0
	_advance_dialogue()


func _tick_dialogue_queue(delta: float) -> void:
	if _dialogue_timer <= 0.0:
		return
	_dialogue_timer -= delta
	if _dialogue_timer <= 0.0:
		_advance_dialogue()


func _advance_dialogue() -> void:
	if _dialogue_queue.is_empty():
		return
	var entry: Variant = _dialogue_queue.pop_front()
	if entry is Dictionary:
		var speaker := str(entry.get("speaker", "Chilli"))
		var pt := str(entry.get("pt", ""))
		var en := str(entry.get("en", ""))
		var dur := float(entry.get("duration", 3.4))
		GameState.emit_subtitle(speaker, pt, en, dur)
		_dialogue_timer = dur
	else:
		_dialogue_timer = 0.1


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = _make_toon_mat(color)
	parent.add_child(mi)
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
	return mi


func _add_cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = _make_toon_mat(color)
	parent.add_child(mi)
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
	return mi


func _add_cone(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = _make_toon_mat(color)
	parent.add_child(mi)
	if has_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius * 0.75
		shape.height = height
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)
	return mi


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	mi.position = pos
	mi.material_override = _make_toon_mat(color)
	parent.add_child(mi)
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
	return mi


func _make_unshaded_sphere(pos: Vector3, radius: float, color: Color, alpha: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi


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


func _make_toon_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat
