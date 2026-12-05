extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_ep3.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const HOUSE_BUILDER_SCRIPT := preload("res://scripts/episodes/chattermax_house_builder.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const COMPANION_SCRIPT := preload("res://scripts/core/companion_ai.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const PUSHABLE_SCRIPT := preload("res://scripts/core/pushable_object.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

const BG_PLAYROOM_PATH := "res://assets/art/bg_heeler_playroom.png"
const BG_BACKYARD_PATH := "res://assets/art/bg_backyard.png"

enum Stage {
	STAGE_1_SPRINKLERS,
	STAGE_2_FETCH_HEALTHY,
	STAGE_3_FETCH_SQUEAKY,
	STAGE_4_FETCH_PRETTY,
	STAGE_5_CUPBOARD_DECOY,
	STAGE_6_CATCH_CHATTERMAX,
	STAGE_7_RAD_REWARD,
	COMPLETED,
}

var current_stage: Stage = Stage.STAGE_1_SPRINKLERS
var _dialogues: Dictionary = {}
var _markers: Dictionary = {}
var _refs: Dictionary = {}

var _builder: Node3D
var _player: CharacterBody3D
var _companion: CharacterBody3D
var _camera: Camera3D
var _dynamic_props: Node3D

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _dialogue_done_cb: Callable = Callable()

# NPCs & shared props
var _uncle_rad: FamilyNPC
var _bandit_npc: FamilyNPC
var _chilli_npc: FamilyNPC
var _chattermax_perch: Node3D
var _chattermax_perch_vis: CharacterVisual
var _chattermax_feed_area: Area3D
var _carried_item_root: Node3D
var _bg_tex_house: Texture2D
var _bg_tex_backyard: Texture2D
var _current_bg_zone: String = "backyard"

# Stage 1: Backyard Sprinklers
var _sprinklers: Array = []
var _valves_closed: Dictionary = {"valve_1": false, "valve_2": false, "valve_3": false}
var _garden_bench: CharacterBody3D
var _bench_placed: bool = false
var _bench_ring: MeshInstance3D
var _bush_gate_open: bool = false
var _bush_gate_t: float = 0.0

# Stage 2: Healthy (Kitchen Strawberries)
var _strawberries_area: Area3D
var _carrying_item: String = ""

# Stage 3: Squeaky (Bathroom Stool + Rising Bathwater + Rubber Ducky)
var _bath_stool: CharacterBody3D
var _stool_placed: bool = false
var _stool_ring: MeshInstance3D
var _bath_tap_area: Area3D
var _bath_filling: bool = false
var _bath_fill_t: float = 0.0
var _ducky_area: Area3D

# Stage 4: Pretty (Back Deck Tap + Wilted->Bloomed Flower)
var _deck_tap_area: Area3D
var _flower_area: Area3D
var _flower_bloom_anim: float = -1.0

# Stage 5: Upstairs Cupboard Decoy
var _stair_guide_arrow: Node3D
var _cupboard_area: Area3D
var _cupboard_opening: bool = false
var _cupboard_open_t: float = 0.0
var _blue_decoy: Node3D

# Stage 6: Downstairs Red Chattermax Chase
var _red_chase_node: Node3D
var _red_chase_area: Area3D
var _sound_ring: MeshInstance3D
var _chase_waypoints: Array[Vector3] = []
var _chase_wp_idx: int = 0
var _chase_pause_timer: float = 0.0
var _chirp_timer: float = 0.0

# Stage 7: Rad Reward
var _finish_timer: float = -1.0


func _ready() -> void:
	_load_dialogues()
	_ensure_scene_nodes()
	_mount_hud_overlay()

	var layout: Dictionary = _builder.call("build_house")
	_markers = layout.get("markers", {})
	_refs = layout.get("refs", {})
	_bg_tex_house = _load_texture_safe(BG_PLAYROOM_PATH)
	_bg_tex_backyard = _load_texture_safe(BG_BACKYARD_PATH)

	_configure_player_and_camera()
	_start_episode_3()
	if DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy":
		AudioManager.play_music("house")


func _process(delta: float) -> void:
	_tick_dialogue_queue(delta)
	_tick_stage_logic(delta)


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
	_builder = get_node_or_null("HouseBuilder")
	if _builder == null:
		_builder = Node3D.new()
		_builder.name = "HouseBuilder"
		_builder.set_script(HOUSE_BUILDER_SCRIPT)
		add_child(_builder)
	elif _builder.get_script() == null:
		_builder.set_script(HOUSE_BUILDER_SCRIPT)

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

	_companion = get_node_or_null("Companion")
	if _companion == null:
		_companion = CharacterBody3D.new()
		_companion.name = "Companion"
		_companion.set_script(COMPANION_SCRIPT)
		add_child(_companion)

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


func _configure_player_and_camera() -> void:
	_player.set("bounds_min", Vector3(-23.8, -1.5, -3.2))
	_player.set("bounds_max", Vector3(33.8, 12.0, 3.2))
	_companion.set("target_player_path", _companion.get_path_to(_player))
	_camera.set("target_path", _camera.get_path_to(_player))
	_camera.set("offset", Vector3(0.0, 2.75, 8.6))
	_camera.set("pitch_degrees", -11.5)
	if _camera.has_method("set_room_bounds"):
		_camera.call("set_room_bounds", Vector3(-19.5, 2.2, 7.2), Vector3(30.5, 9.2, 10.6))


func _start_episode_3() -> void:
	_player.global_position = _markers.get("player_spawn", Vector3(14.5, 0.3, 0.6))
	_companion.global_position = _markers.get("companion_spawn", Vector3(13.3, 0.3, 0.9))
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	_carried_item_root = Node3D.new()
	_carried_item_root.name = "CarriedItemRoot"
	_carried_item_root.position = Vector3(0.0, 1.85, 0.0)
	_player.add_child(_carried_item_root)

	_spawn_uncle_rad()
	_spawn_parents()
	_setup_stage_1_sprinklers()


# ==============================================================================
# STAGE 1: BACKYARD SPRINKLER & GARDEN BENCH PUZZLE
# ==============================================================================

func _setup_stage_1_sprinklers() -> void:
	current_stage = Stage.STAGE_1_SPRINKLERS
	_sprinklers = _refs.get("sprinklers", [])

	GameState.set_objective(
		"Desligar os 3 Irrigadores do Quintal",
		"Shut off the 3 Backyard Sprinklers",
		[
			{"id": "valve_1", "icon": "star", "done": false},
			{"id": "valve_2", "icon": "star", "done": false},
			{"id": "push_bench", "icon": "box", "done": false},
			{"id": "valve_3", "icon": "star", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep3_dialogue("intro_sprinklers"))

	# Spawn 3 interactive water valves
	for vid in ["valve_1", "valve_2", "valve_3"]:
		var pos: Vector3 = _markers.get(vid, Vector3(20.0, 0.2, 0.0))
		var valve := INTERACTABLE_SCRIPT.new()
		valve.name = "Interact_" + vid
		valve.position = pos
		valve.set("interact_id", vid)
		valve.set("prompt_pt", "Fechar Registro")
		valve.set("prompt_en", "Shut Off Valve")
		valve.set("show_objective_arrow", true)
		valve.set("auto_pickup", false)
		valve.set("one_shot", true)
		valve.set("indicator_height", 1.35)
		valve.set("trigger_radius", 1.45)
		valve.add_child(_build_valve_mesh(Color(0.92, 0.28, 0.26)))
		valve.connect("interacted", _on_valve_interacted.bind(vid, valve))
		_dynamic_props.add_child(valve)

	# Pushable Garden Bench to jump over the bushes
	var bench_spawn: Vector3 = _markers.get("garden_bench_spawn", Vector3(21.2, 0.05, 0.1))
	var bench_target: Vector3 = _markers.get("garden_bench_target", Vector3(23.1, 0.05, 0.1))
	_garden_bench = PUSHABLE_SCRIPT.new()
	_garden_bench.name = "GardenBench"
	_garden_bench.position = bench_spawn
	_garden_bench.set("object_id", "garden_bench")
	_garden_bench.set("requires_teamwork", false)
	_garden_bench.set("push_speed", 3.2)
	_garden_bench.set("box_size", Vector3(1.5, 0.72, 1.05))
	_garden_bench.set("bounds_min_x", 18.4)
	_garden_bench.set("bounds_max_x", 23.4)
	_garden_bench.set("bounds_min_z", -2.8)
	_garden_bench.set("bounds_max_z", 2.8)
	_garden_bench.set("has_target", true)
	_garden_bench.set("target_position", bench_target)
	_garden_bench.set("target_radius", 1.15)
	_garden_bench.add_child(_build_garden_bench_mesh())
	_garden_bench.connect("reached_target", _on_bench_reached_target)
	_dynamic_props.add_child(_garden_bench)

	_bench_ring = _build_target_ring(bench_target + Vector3(0.0, 0.04, 0.0), 0.95, Color(0.99, 0.85, 0.20, 0.72))
	_dynamic_props.add_child(_bench_ring)


func _on_bench_reached_target(_obj_id: String) -> void:
	if _bench_placed:
		return
	_bench_placed = true
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("push_bench")
	if is_instance_valid(_bench_ring):
		_bench_ring.visible = false
	_play_dialogue_sequence(_get_ep3_dialogue("sprinkler_bench_hint"))


func _on_valve_interacted(_by_player: Node, vid: String, valve_node: Area3D) -> void:
	if _valves_closed.get(vid, false):
		return
	_valves_closed[vid] = true
	AudioManager.play_sfx("bop")
	GameState.mark_objective_item(vid)

	# Recolor valve wheel green & turn off corresponding sprinkler spray
	if is_instance_valid(valve_node):
		var wheel := valve_node.get_node_or_null("ValveVisual/Wheel") as MeshInstance3D
		if wheel != null and wheel.material_override is StandardMaterial3D:
			(wheel.material_override as StandardMaterial3D).albedo_color = Color(0.24, 0.76, 0.36)

	var sp_idx := 0
	if vid == "valve_2":
		sp_idx = 1
	elif vid == "valve_3":
		sp_idx = 2
		_open_bush_gate()
	if sp_idx < _sprinklers.size() and is_instance_valid(_sprinklers[sp_idx]):
		var sp_node := _sprinklers[sp_idx] as Node3D
		var spray := sp_node.get_node_or_null("WaterSpray")
		if spray != null:
			spray.visible = false
		var particles := sp_node.get_node_or_null("WaterParticles") as CPUParticles3D
		if particles != null:
			particles.emitting = false

	var closed_count := 0
	for k in _valves_closed.keys():
		if _valves_closed[k]:
			closed_count += 1

	if closed_count == 1:
		_play_dialogue_sequence(_get_ep3_dialogue("valve_closed_1"))
	elif closed_count == 2:
		_play_dialogue_sequence(_get_ep3_dialogue("valve_closed_2"))
	elif closed_count >= 3:
		if not _bench_placed:
			_bench_placed = true
			GameState.mark_objective_item("push_bench")
			if is_instance_valid(_bench_ring):
				_bench_ring.visible = false
		_open_bush_gate()
		AudioManager.play_sfx("fanfare")
		if is_instance_valid(_uncle_rad) and _uncle_rad._visual != null:
			_uncle_rad._visual.show_emote("heart", 2.4)
		_show_player_emote("star", 2.0)
		_play_dialogue_sequence(_get_ep3_dialogue("sprinkler_final_off"), Callable(self, "_enter_stage_2_fetch_healthy"))


func _open_bush_gate() -> void:
	if _bush_gate_open:
		return
	_bush_gate_open = true
	var gate := _refs.get("bush_gate", null) as Node3D
	if is_instance_valid(gate):
		var col := gate.get_node_or_null("GateHedge_Body/CollisionShape3D") as CollisionShape3D
		if col != null:
			col.disabled = true


# ==============================================================================
# STAGE 2: CHATTERMAX PROMPT 1 — HEALTHY (KITCHEN STRAWBERRIES)
# ==============================================================================

func _enter_stage_2_fetch_healthy() -> void:
	current_stage = Stage.STAGE_2_FETCH_HEALTHY

	# Move Uncle Rad near deck edge so backyard lawn becomes social hub
	if is_instance_valid(_uncle_rad):
		_uncle_rad.move_to_anchor(Vector3(19.2, 0.2, -1.6))
		_uncle_rad.wander_radius = 1.6

	_spawn_chattermax_on_perch()

	GameState.set_objective(
		"Chattermax quer algo SAUDÁVEL (Morangos na Cozinha)",
		"Chattermax wants something HEALTHY (Kitchen Strawberries)",
		[
			{"id": "grab_strawberries", "icon": "nature", "done": false},
			{"id": "feed_healthy", "icon": "star", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep3_dialogue("chattermax_prompt_1_healthy"))

	# Spawn Kitchen Strawberries
	var sb_pos: Vector3 = _markers.get("strawberries_spawn", Vector3(-17.8, 0.88, -0.4))
	_strawberries_area = INTERACTABLE_SCRIPT.new()
	_strawberries_area.name = "StrawberriesPickup"
	_strawberries_area.position = sb_pos
	_strawberries_area.set("interact_id", "strawberries")
	_strawberries_area.set("prompt_pt", "Pegar Morangos")
	_strawberries_area.set("prompt_en", "Pick Strawberries")
	_strawberries_area.set("show_objective_arrow", true)
	_strawberries_area.set("auto_pickup", true)
	_strawberries_area.set("one_shot", true)
	_strawberries_area.set("indicator_height", 1.25)
	_strawberries_area.set("trigger_radius", 1.55)
	_strawberries_area.add_child(_build_strawberries_mesh())
	_strawberries_area.connect("interacted", _on_strawberries_picked)
	_dynamic_props.add_child(_strawberries_area)


func _on_strawberries_picked(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_2_FETCH_HEALTHY:
		return
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item("grab_strawberries")
	_set_carried_item("strawberries")
	if is_instance_valid(_strawberries_area):
		_strawberries_area.queue_free()

	_enable_chattermax_feed("Dar Morangos", "Give Strawberries")
	_play_dialogue_sequence(_get_ep3_dialogue("strawberries_picked"))


# ==============================================================================
# STAGE 3: CHATTERMAX PROMPT 2 — SQUEAKY (BATH STOOL + RISING WATER + DUCKY)
# ==============================================================================

func _enter_stage_3_fetch_squeaky() -> void:
	current_stage = Stage.STAGE_3_FETCH_SQUEAKY
	_clear_carried_item()
	_disable_chattermax_feed()

	GameState.set_objective(
		"Algo que FAZ BARULHO (Encher Banheira e pegar Patinho)",
		"Something SQUEAKY (Fill Bathtub & grab Rubber Ducky)",
		[
			{"id": "push_stool", "icon": "box", "done": false},
			{"id": "turn_bath_tap", "icon": "star", "done": false},
			{"id": "grab_ducky", "icon": "duck", "done": false},
			{"id": "feed_squeaky", "icon": "star", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep3_dialogue("chattermax_prompt_2_squeaky"))

	# Pushable Bath Step Stool
	var stool_spawn: Vector3 = _markers.get("bath_stool_spawn", Vector3(-2.6, 0.05, -0.4))
	var stool_target: Vector3 = _markers.get("bath_stool_target", Vector3(-5.5, 0.05, -1.1))
	_bath_stool = PUSHABLE_SCRIPT.new()
	_bath_stool.name = "BathStepStool"
	_bath_stool.position = stool_spawn
	_bath_stool.set("object_id", "bath_stool")
	_bath_stool.set("requires_teamwork", false)
	_bath_stool.set("push_speed", 3.0)
	_bath_stool.set("box_size", Vector3(0.9, 0.55, 0.75))
	_bath_stool.set("bounds_min_x", -11.4)
	_bath_stool.set("bounds_max_x", -0.6)
	_bath_stool.set("bounds_min_z", -2.8)
	_bath_stool.set("bounds_max_z", 2.8)
	_bath_stool.set("has_target", true)
	_bath_stool.set("target_position", stool_target)
	_bath_stool.set("target_radius", 1.2)
	_bath_stool.add_child(_build_bath_stool_mesh())
	_bath_stool.connect("reached_target", _on_stool_reached_target)
	_dynamic_props.add_child(_bath_stool)

	_stool_ring = _build_target_ring(stool_target + Vector3(0.0, 0.04, 0.0), 0.75, Color(0.28, 0.78, 0.98, 0.78))
	_dynamic_props.add_child(_stool_ring)

	# Bathtub Tap (enabled once stool reaches target!)
	_bath_tap_area = INTERACTABLE_SCRIPT.new()
	_bath_tap_area.name = "BathTapInteract"
	_bath_tap_area.position = _markers.get("bath_tap", Vector3(-6.1, 0.95, -1.6))
	_bath_tap_area.set("interact_id", "bath_tap")
	_bath_tap_area.set("prompt_pt", "Abrir Torneira")
	_bath_tap_area.set("prompt_en", "Turn On Tap")
	_bath_tap_area.set("show_objective_arrow", false)
	_bath_tap_area.set("auto_pickup", false)
	_bath_tap_area.set("one_shot", true)
	_bath_tap_area.set("indicator_height", 1.15)
	_bath_tap_area.set("trigger_radius", 1.55)
	_bath_tap_area.call("set_enabled", false)
	_bath_tap_area.connect("interacted", _on_bath_tap_turned)
	_dynamic_props.add_child(_bath_tap_area)

	# Rubber Ducky inside the empty bathtub (rises with water!)
	_ducky_area = INTERACTABLE_SCRIPT.new()
	_ducky_area.name = "RubberDuckyPickup"
	_ducky_area.position = _markers.get("ducky_tub_low", Vector3(-7.8, 0.30, -1.8))
	_ducky_area.set("interact_id", "rubber_ducky")
	_ducky_area.set("prompt_pt", "Pegar Patinho")
	_ducky_area.set("prompt_en", "Grab Rubber Ducky")
	_ducky_area.set("show_objective_arrow", false)
	_ducky_area.set("auto_pickup", true)
	_ducky_area.set("one_shot", true)
	_ducky_area.set("indicator_height", 1.05)
	_ducky_area.set("trigger_radius", 1.75)
	_ducky_area.add_child(_build_rubber_ducky_mesh())
	_ducky_area.call("set_enabled", false)
	_ducky_area.connect("interacted", _on_ducky_picked)
	_dynamic_props.add_child(_ducky_area)


func _on_stool_reached_target(_obj_id: String) -> void:
	if _stool_placed:
		return
	_stool_placed = true
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("push_stool")
	if is_instance_valid(_stool_ring):
		_stool_ring.visible = false
	if is_instance_valid(_bath_tap_area):
		_bath_tap_area.call("set_enabled", true)
		_bath_tap_area.set("show_objective_arrow", true)
	_play_dialogue_sequence(_get_ep3_dialogue("stool_pushed"))


func _on_bath_tap_turned(_by_player: Node) -> void:
	if _bath_filling:
		return
	_bath_filling = true
	_bath_fill_t = 0.0
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("turn_bath_tap")


func _on_ducky_picked(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_3_FETCH_SQUEAKY:
		return
	AudioManager.play_sfx("bop")
	GameState.mark_objective_item("grab_ducky")
	_set_carried_item("ducky")
	if is_instance_valid(_ducky_area):
		_ducky_area.queue_free()

	_enable_chattermax_feed("Dar Patinho", "Give Rubber Ducky")
	_play_dialogue_sequence(_get_ep3_dialogue("ducky_picked"))


# ==============================================================================
# STAGE 4: CHATTERMAX PROMPT 3 — PRETTY (DECK TAP & FLOWER BLOOM)
# ==============================================================================

func _enter_stage_4_fetch_pretty() -> void:
	current_stage = Stage.STAGE_4_FETCH_PRETTY
	_clear_carried_item()
	_disable_chattermax_feed()

	GameState.set_objective(
		"Algo BONITO (Regar e pegar Flor no Deck)",
		"Something PRETTY (Water & pick Flower on Back Deck)",
		[
			{"id": "water_flower", "icon": "nature", "done": false},
			{"id": "grab_flower", "icon": "star", "done": false},
			{"id": "feed_pretty", "icon": "star", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep3_dialogue("chattermax_prompt_3_pretty"))

	_deck_tap_area = INTERACTABLE_SCRIPT.new()
	_deck_tap_area.name = "DeckTapInteract"
	_deck_tap_area.position = _markers.get("deck_tap", Vector3(13.5, 0.3, -1.9))
	_deck_tap_area.set("interact_id", "deck_tap")
	_deck_tap_area.set("prompt_pt", "Regar a Flor")
	_deck_tap_area.set("prompt_en", "Water Flower")
	_deck_tap_area.set("show_objective_arrow", true)
	_deck_tap_area.set("auto_pickup", false)
	_deck_tap_area.set("one_shot", true)
	_deck_tap_area.set("indicator_height", 1.35)
	_deck_tap_area.set("trigger_radius", 1.45)
	_deck_tap_area.connect("interacted", _on_deck_tap_used)
	_dynamic_props.add_child(_deck_tap_area)

	_flower_area = INTERACTABLE_SCRIPT.new()
	_flower_area.name = "FlowerPickup"
	_flower_area.position = _markers.get("flower_pot", Vector3(15.0, 0.3, 1.0)) + Vector3(0.0, 0.55, 0.0)
	_flower_area.set("interact_id", "pretty_flower")
	_flower_area.set("prompt_pt", "Pegar Flor")
	_flower_area.set("prompt_en", "Pick Flower")
	_flower_area.set("show_objective_arrow", false)
	_flower_area.set("auto_pickup", true)
	_flower_area.set("one_shot", true)
	_flower_area.set("indicator_height", 1.15)
	_flower_area.set("trigger_radius", 1.35)
	_flower_area.call("set_enabled", false)
	_flower_area.connect("interacted", _on_flower_picked)
	_dynamic_props.add_child(_flower_area)


func _on_deck_tap_used(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_4_FETCH_PRETTY:
		return
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("water_flower")

	var wilted := _refs.get("flower_wilted", null) as Node3D
	var bloomed := _refs.get("flower_bloomed", null) as Node3D
	if is_instance_valid(wilted):
		wilted.visible = false
	if is_instance_valid(bloomed):
		bloomed.visible = true
		bloomed.scale = Vector3.ONE * 0.25
	var bloom_sparkles := _refs.get("bloom_sparkles", null) as CPUParticles3D
	if is_instance_valid(bloom_sparkles):
		bloom_sparkles.restart()
		bloom_sparkles.emitting = true
	_flower_bloom_anim = 0.0

	if is_instance_valid(_flower_area):
		_flower_area.call("set_enabled", true)
		_flower_area.set("show_objective_arrow", true)
	_play_dialogue_sequence(_get_ep3_dialogue("flower_bloomed"))


func _on_flower_picked(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_4_FETCH_PRETTY:
		return
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item("grab_flower")
	_set_carried_item("flower")

	var bloomed := _refs.get("flower_bloomed", null) as Node3D
	if is_instance_valid(bloomed):
		bloomed.visible = false
	if is_instance_valid(_flower_area):
		_flower_area.queue_free()

	_enable_chattermax_feed("Dar Flor", "Give Flower")
	_play_dialogue_sequence(_get_ep3_dialogue("flower_picked"))


# ==============================================================================
# SHARED CHATTERMAX PERCH & FEED CALLBACKS
# ==============================================================================

func _spawn_chattermax_on_perch() -> void:
	var perch_pos: Vector3 = _markers.get("chattermax_perch", Vector3(20.6, 0.2, 0.6))
	_chattermax_perch = Node3D.new()
	_chattermax_perch.name = "ChattermaxPerch"
	_chattermax_perch.position = perch_pos
	_dynamic_props.add_child(_chattermax_perch)

	# Colorful crate perch + Red Chattermax
	_add_part_box(_chattermax_perch, Vector3(0.0, 0.22, 0.0), Vector3(0.95, 0.44, 0.95), Color(0.96, 0.78, 0.28))
	var cmesh := _build_chattermax_mesh(true, false)
	cmesh.name = "ChattermaxVisual"
	cmesh.position = Vector3(0.0, 0.44, 0.0)
	_chattermax_perch.add_child(cmesh)
	_chattermax_perch_vis = cmesh as CharacterVisual
	if is_instance_valid(_chattermax_perch_vis):
		_chattermax_perch_vis.show_emote("exclamation", 2.0)

	_chattermax_feed_area = INTERACTABLE_SCRIPT.new()
	_chattermax_feed_area.name = "FeedChattermaxArea"
	_chattermax_feed_area.position = Vector3(0.0, 0.5, 0.0)
	_chattermax_feed_area.set("interact_id", "feed_chattermax")
	_chattermax_feed_area.set("prompt_pt", "Entregar")
	_chattermax_feed_area.set("prompt_en", "Give Item")
	_chattermax_feed_area.set("show_objective_arrow", false)
	_chattermax_feed_area.set("auto_pickup", true)
	_chattermax_feed_area.set("one_shot", false)
	_chattermax_feed_area.set("indicator_height", 1.35)
	_chattermax_feed_area.set("trigger_radius", 1.55)
	_chattermax_feed_area.call("set_enabled", false)
	_chattermax_feed_area.connect("interacted", _on_chattermax_fed)
	_chattermax_perch.add_child(_chattermax_feed_area)


func _enable_chattermax_feed(pt: String, en: String) -> void:
	if not is_instance_valid(_chattermax_feed_area):
		return
	_chattermax_feed_area.set("prompt_pt", pt)
	_chattermax_feed_area.set("prompt_en", en)
	_chattermax_feed_area.call("set_enabled", true)
	_chattermax_feed_area.set("show_objective_arrow", true)


func _disable_chattermax_feed() -> void:
	if not is_instance_valid(_chattermax_feed_area):
		return
	_chattermax_feed_area.call("set_enabled", false)
	_chattermax_feed_area.set("show_objective_arrow", false)


func _on_chattermax_fed(_by_player: Node) -> void:
	if _carrying_item.is_empty():
		return
	if current_stage == Stage.STAGE_2_FETCH_HEALTHY and _carrying_item == "strawberries":
		AudioManager.play_sfx("bop")
		GameState.mark_objective_item("feed_healthy")
		_enter_stage_3_fetch_squeaky()
	elif current_stage == Stage.STAGE_3_FETCH_SQUEAKY and _carrying_item == "ducky":
		AudioManager.play_sfx("bop")
		GameState.mark_objective_item("feed_squeaky")
		_enter_stage_4_fetch_pretty()
	elif current_stage == Stage.STAGE_4_FETCH_PRETTY and _carrying_item == "flower":
		AudioManager.play_sfx("oops")
		GameState.mark_objective_item("feed_pretty")
		_trigger_wallet_theft_to_stage_5()


# ==============================================================================
# STAGE 5 & 6: WALLET THEFT -> UPSTAIRS DECOY CUPBOARD -> DOWNSTAIRS CHASE
# ==============================================================================

func _trigger_wallet_theft_to_stage_5() -> void:
	current_stage = Stage.STAGE_5_CUPBOARD_DECOY
	_clear_carried_item()
	_disable_chattermax_feed()

	# Remove backyard Chattermax perch visual as it dashes indoors!
	if is_instance_valid(_chattermax_perch):
		var cvis := _chattermax_perch.get_node_or_null("ChattermaxVisual")
		if cvis != null:
			cvis.visible = false

	GameState.set_objective(
		"Procurar o Chattermax no Armário lá em cima!",
		"Check the Upstairs Cupboard for Chattermax!",
		[{"id": "open_cupboard", "icon": "box", "done": false}]
	)
	_play_dialogue_sequence(_get_ep3_dialogue("wallet_theft"))

	_spawn_stair_guide()

	# Blue Old Decoy Chattermax inside upstairs cupboard
	_blue_decoy = _build_chattermax_mesh(false, false)
	_blue_decoy.name = "BlueDecoyChattermax"
	_blue_decoy.position = _markers.get("cupboard_inside", Vector3(2.3, 4.18, -2.45))
	_blue_decoy.visible = false
	_dynamic_props.add_child(_blue_decoy)

	# Cupboard inspect Interactable
	_cupboard_area = INTERACTABLE_SCRIPT.new()
	_cupboard_area.name = "CupboardInteract"
	_cupboard_area.position = _markers.get("cupboard_pos", Vector3(2.3, 3.6, -1.6))
	_cupboard_area.set("interact_id", "open_cupboard")
	_cupboard_area.set("prompt_pt", "Abrir Armário")
	_cupboard_area.set("prompt_en", "Open Cupboard")
	_cupboard_area.set("show_objective_arrow", true)
	_cupboard_area.set("auto_pickup", false)
	_cupboard_area.set("one_shot", true)
	_cupboard_area.set("indicator_height", 1.75)
	_cupboard_area.set("trigger_radius", 1.65)
	_cupboard_area.connect("interacted", _on_cupboard_opened)
	_dynamic_props.add_child(_cupboard_area)


func _spawn_stair_guide() -> void:
	_stair_guide_arrow = Node3D.new()
	_stair_guide_arrow.name = "StairGuideArrow"
	_stair_guide_arrow.position = Vector3(5.0, 1.6, -2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.16)
	var tip := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.02
	cm.height = 0.36
	tip.mesh = cm
	tip.material_override = mat
	_stair_guide_arrow.add_child(tip)
	_dynamic_props.add_child(_stair_guide_arrow)


func _on_cupboard_opened(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_5_CUPBOARD_DECOY:
		return
	_cupboard_opening = true
	_cupboard_open_t = 0.0
	if is_instance_valid(_blue_decoy):
		_blue_decoy.visible = true
		if _blue_decoy is CharacterVisual:
			(_blue_decoy as CharacterVisual).show_emote("exclamation", 2.2)
	AudioManager.play_sfx("bop")
	GameState.mark_objective_item("open_cupboard")
	_play_dialogue_sequence(_get_ep3_dialogue("cupboard_decoy"), Callable(self, "_enter_stage_6_catch_chattermax"))


func _enter_stage_6_catch_chattermax() -> void:
	if current_stage != Stage.STAGE_5_CUPBOARD_DECOY:
		return
	current_stage = Stage.STAGE_6_CATCH_CHATTERMAX
	if is_instance_valid(_stair_guide_arrow):
		_stair_guide_arrow.visible = false

	GameState.set_objective(
		"Seguir o som lá embaixo e pegar o Chattermax Vermelho!",
		"Follow the chirps downstairs & catch Red Chattermax!",
		[{"id": "catch_chattermax", "icon": "star", "done": false}]
	)

	_chase_waypoints = [
		_markers.get("chase_wp_0", Vector3(2.4, 0.25, 1.8)),
		_markers.get("chase_wp_1", Vector3(6.8, 0.25, 0.4)),
		_markers.get("chase_wp_2", Vector3(10.2, 0.25, 1.4)),
		_markers.get("chase_wp_3", Vector3(1.6, 0.25, 0.2)),
		_markers.get("chase_wp_4", Vector3(5.5, 0.25, 2.1)),
	]
	_chase_wp_idx = 1
	_chase_pause_timer = 0.6

	_red_chase_node = Node3D.new()
	_red_chase_node.name = "RedChaseChattermax"
	_red_chase_node.position = _chase_waypoints[0]
	_dynamic_props.add_child(_red_chase_node)

	_red_chase_node.add_child(_build_chattermax_mesh(true, true))

	# Pulsing audio/chirp ring under Chattermax
	_sound_ring = _build_target_ring(Vector3(0.0, 0.04, 0.0), 0.7, Color(1.0, 0.36, 0.24, 0.75))
	_red_chase_node.add_child(_sound_ring)

	_red_chase_area = INTERACTABLE_SCRIPT.new()
	_red_chase_area.name = "CatchChattermaxArea"
	_red_chase_area.set("interact_id", "catch_chattermax")
	_red_chase_area.set("prompt_pt", "Pegar Chattermax!")
	_red_chase_area.set("prompt_en", "Catch Chattermax!")
	_red_chase_area.set("show_objective_arrow", true)
	_red_chase_area.set("auto_pickup", true)
	_red_chase_area.set("one_shot", true)
	_red_chase_area.set("indicator_height", 1.35)
	_red_chase_area.set("trigger_radius", 1.35)
	_red_chase_area.connect("interacted", _on_red_chattermax_caught)
	_red_chase_node.add_child(_red_chase_area)


func _on_red_chattermax_caught(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_6_CATCH_CHATTERMAX:
		return
	current_stage = Stage.STAGE_7_RAD_REWARD
	AudioManager.play_sfx("fanfare")
	AudioManager.play_sfx("sparkle")
	if _camera != null and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.16)
	_show_player_emote("star", 2.6)
	GameState.mark_objective_item("catch_chattermax")

	if is_instance_valid(_red_chase_node):
		_red_chase_node.queue_free()

	# Move Uncle Rad to Living Room for the Map Piece 3/3 celebration!
	if is_instance_valid(_uncle_rad):
		_uncle_rad.move_to_anchor(Vector3(4.2, 0.2, -0.3))
		_uncle_rad.wander_radius = 1.4
		if _uncle_rad._visual != null:
			_uncle_rad._visual.show_emote("heart", 3.0)

	GameState.unlock_map_piece("rad")
	GameState.unlock_location("creek")
	GameState.unlock_sticker("chattermax_red")
	GameState.complete_episode("ep3_chattermax", "chattermax_chase")
	SaveSync.sync_with_cloud()

	var end_lines: Array = []
	end_lines.append_array(_get_ep3_dialogue("chattermax_caught"))
	end_lines.append_array(_get_ep3_dialogue("rad_reward"))
	_play_dialogue_sequence(end_lines, Callable(self, "_finish_episode_3"))
	_finish_timer = 14.0


func _finish_episode_3() -> void:
	if current_stage == Stage.COMPLETED:
		return
	current_stage = Stage.COMPLETED
	SceneRouter.goto_episode_complete("ep3_chattermax", "chattermax_chase")


# ==============================================================================
# PER-FRAME ANIMATIONS & TICK LOGIC
# ==============================================================================

func _tick_stage_logic(delta: float) -> void:
	_update_dynamic_backdrop()
	if is_instance_valid(_chattermax_perch_vis) and _chattermax_perch_vis.visible and is_instance_valid(_player):
		_chattermax_perch_vis.update_motion(0.0, _player.global_position.x >= _chattermax_perch.global_position.x, true, delta)

	# Spin active sprinkler water sprays
	for sp in _sprinklers:
		if is_instance_valid(sp):
			var spray := (sp as Node3D).get_node_or_null("WaterSpray") as Node3D
			if spray != null and spray.visible:
				spray.rotation.y += delta * 5.2

	# Animate Bush Gate opening smoothly when Stage 1 finishes
	if _bush_gate_open and _bush_gate_t < 1.0:
		_bush_gate_t = minf(1.0, _bush_gate_t + delta * 1.8)
		var gate := _refs.get("bush_gate", null) as Node3D
		if is_instance_valid(gate):
			gate.position.y = lerpf(0.0, -2.2, _bush_gate_t)
			if _bush_gate_t >= 1.0:
				gate.visible = false

	# Animate Bathtub Water rising & Rubber Ducky floating up
	if _bath_filling and _bath_fill_t < 1.0:
		_bath_fill_t = minf(1.0, _bath_fill_t + delta * 0.85)
		var water := _refs.get("bath_water", null) as MeshInstance3D
		if is_instance_valid(water):
			water.scale.y = lerpf(0.05, 1.0, _bath_fill_t)
			water.position.y = lerpf(0.24, 0.48, _bath_fill_t)
		if is_instance_valid(_ducky_area):
			var low_p: Vector3 = _markers.get("ducky_tub_low", Vector3(-7.8, 0.30, -1.8))
			var high_p: Vector3 = _markers.get("ducky_tub_high", Vector3(-7.8, 0.86, -1.8))
			_ducky_area.position.y = lerpf(low_p.y, high_p.y, _bath_fill_t)
		if _bath_fill_t >= 1.0:
			AudioManager.play_sfx("sparkle")
			if is_instance_valid(_ducky_area):
				_ducky_area.call("set_enabled", true)
				_ducky_area.set("show_objective_arrow", true)
			_play_dialogue_sequence(_get_ep3_dialogue("bathtub_filled"))

	# Gentle bob for Rubber Ducky once filled
	if current_stage == Stage.STAGE_3_FETCH_SQUEAKY and _bath_fill_t >= 1.0 and is_instance_valid(_ducky_area):
		var base_y: float = float(_markers.get("ducky_tub_high", Vector3(-7.8, 0.86, -1.8)).y)
		_ducky_area.position.y = base_y + sin(Time.get_ticks_msec() * 0.005) * 0.04

	# Animate Flower blooming scale bounce
	if _flower_bloom_anim >= 0.0 and _flower_bloom_anim < 1.0:
		_flower_bloom_anim = minf(1.0, _flower_bloom_anim + delta * 2.0)
		var bloomed := _refs.get("flower_bloomed", null) as Node3D
		if is_instance_valid(bloomed):
			var s := lerpf(0.25, 1.0, _flower_bloom_anim)
			bloomed.scale = Vector3.ONE * s

	# Stair guide arrow in Stage 5
	if current_stage == Stage.STAGE_5_CUPBOARD_DECOY and is_instance_valid(_stair_guide_arrow):
		_stair_guide_arrow.visible = _player.global_position.y < 2.2
		_stair_guide_arrow.position.y = 1.6 + sin(Time.get_ticks_msec() * 0.005) * 0.16

	# Cupboard door swing animation
	if _cupboard_opening and _cupboard_open_t < 1.0:
		_cupboard_open_t = minf(1.0, _cupboard_open_t + delta * 2.4)
		var door := _refs.get("cupboard_door_pivot", null) as Node3D
		if is_instance_valid(door):
			door.rotation.y = lerpf(0.0, -1.35, _cupboard_open_t)

	# Stage 6 Red Chattermax zipping between downstairs waypoints + sound chirp pulse
	if current_stage == Stage.STAGE_6_CATCH_CHATTERMAX and is_instance_valid(_red_chase_node):
		_chirp_timer += delta
		if is_instance_valid(_sound_ring):
			var pulse := 0.8 + fmod(_chirp_timer * 1.6, 1.0) * 0.9
			_sound_ring.scale = Vector3(pulse, 1.0, pulse)
		if _chirp_timer >= 2.3:
			_chirp_timer = 0.0
			AudioManager.play_sfx("bop")

		if _chase_pause_timer > 0.0:
			_chase_pause_timer -= delta
			_red_chase_node.position.y = 0.25 + absf(sin(Time.get_ticks_msec() * 0.01)) * 0.16
			var chase_vis := _red_chase_node.get_node_or_null("ChattermaxSprite") as CharacterVisual
			if chase_vis != null:
				chase_vis.update_motion(0.0, true, true, delta)
		elif not _chase_waypoints.is_empty():
			var target: Vector3 = _chase_waypoints[_chase_wp_idx]
			var diff := target - _red_chase_node.position
			diff.y = 0.0
			var dist := diff.length()
			if dist < 0.25:
				_chase_wp_idx = (_chase_wp_idx + 1) % _chase_waypoints.size()
				_chase_pause_timer = 0.85
			else:
				var dir := diff / dist
				_red_chase_node.position += dir * (3.1 * delta)
				_red_chase_node.position.y = 0.25 + absf(sin(Time.get_ticks_msec() * 0.014)) * 0.22
				var chase_vis := _red_chase_node.get_node_or_null("ChattermaxSprite") as CharacterVisual
				if chase_vis != null:
					chase_vis.update_motion(0.75, dir.x >= 0.0, true, delta)

	# Stage 7 fallback finish timer
	if current_stage == Stage.STAGE_7_RAD_REWARD and _finish_timer > 0.0:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finish_episode_3()


# ==============================================================================
# DIALOGUE QUEUE & CARRIED ITEM VISUALS
# ==============================================================================

func _get_ep3_dialogue(key: String) -> Array:
	var ep3: Dictionary = _dialogues.get("episode_3", {})
	var arr: Variant = ep3.get(key, [])
	return arr if arr is Array else []


func _play_dialogue_sequence(lines: Array, on_done: Callable = Callable()) -> void:
	_dialogue_queue = lines.duplicate(true)
	_dialogue_timer = 0.0
	_dialogue_done_cb = on_done
	_advance_dialogue()


func _tick_dialogue_queue(delta: float) -> void:
	if _dialogue_timer <= 0.0:
		return
	_dialogue_timer -= delta
	if _dialogue_timer <= 0.0:
		_advance_dialogue()


func _advance_dialogue() -> void:
	if _dialogue_queue.is_empty():
		if _dialogue_done_cb.is_valid():
			var cb := _dialogue_done_cb
			_dialogue_done_cb = Callable()
			cb.call()
		return
	var entry: Variant = _dialogue_queue.pop_front()
	if entry is Dictionary:
		var speaker := str(entry.get("speaker", "Bluey"))
		var pt := str(entry.get("pt", ""))
		var en := str(entry.get("en", ""))
		var dur := float(entry.get("duration", 3.4))
		GameState.emit_subtitle(speaker, pt, en, dur)
		_dialogue_timer = dur
	else:
		_dialogue_timer = 0.1


func _set_carried_item(item_id: String) -> void:
	_clear_carried_item()
	_carrying_item = item_id
	if not is_instance_valid(_carried_item_root):
		return
	match item_id:
		"strawberries":
			_carried_item_root.add_child(_build_strawberries_mesh())
		"ducky":
			_carried_item_root.add_child(_build_rubber_ducky_mesh())
		"flower":
			_carried_item_root.add_child(_build_flower_hand_mesh())


func _clear_carried_item() -> void:
	_carrying_item = ""
	if is_instance_valid(_carried_item_root):
		for c in _carried_item_root.get_children():
			c.queue_free()


# ==============================================================================
# PROCEDURAL CHARACTER & PROP MESHES
# ==============================================================================

func _spawn_uncle_rad() -> void:
	_uncle_rad = FAMILY_NPC_SCRIPT.new()
	_uncle_rad.name = "UncleRadNPC"
	_uncle_rad.character_id = "uncle_rad"
	_uncle_rad.display_name_pt = "Tio Rad"
	_uncle_rad.display_name_en = "Uncle Rad"
	_uncle_rad.position = _markers.get("rad_backyard", Vector3(30.2, 0.2, 0.3))
	_uncle_rad.wander_radius = 0.65
	_uncle_rad.dialogue_lines = [
		{"speaker": "Tio Rad", "pt": "Meu topete levou duas horas de secador! Não posso molhar!", "en": "My blowout took two hours! I can't get wet!"},
		{"speaker": "Tio Rad", "pt": "Esse Chattermax não para de piar um segundo!", "en": "That Chattermax won't stop squawking for one second!"},
		{"speaker": "Tio Rad", "pt": "Ainda bem que meu pedaço do mapa está bem guardado na carteira!", "en": "Good thing my map piece is safe inside my wallet!"},
	]
	_uncle_rad.hint_provider = Callable(self, "_get_uncle_rad_hint")
	_dynamic_props.add_child(_uncle_rad)
	if _uncle_rad._visual != null:
		_uncle_rad._visual.show_emote("exclamation", 2.4)


func _spawn_parents() -> void:
	_bandit_npc = FAMILY_NPC_SCRIPT.new()
	_bandit_npc.name = "BanditNPC"
	_bandit_npc.character_id = "bandit"
	_bandit_npc.display_name_pt = "Papai"
	_bandit_npc.display_name_en = "Dad"
	_bandit_npc.position = Vector3(3.2, 0.2, 0.6)
	_bandit_npc.wander_radius = 2.0
	_bandit_npc.dialogue_lines = [
		{"speaker": "Papai", "pt": "Aquele Chattermax faz mais barulho que o Bingo no xilofone!", "en": "That Chattermax is louder than Bingo on the xylophone!"},
		{"speaker": "Papai", "pt": "O nosso Chattermax antigo azul ficava lá em cima no armário!", "en": "Our old blue Chattermax used to live in the upstairs cupboard!"},
	]
	_bandit_npc.hint_provider = Callable(self, "_get_parent_hint").bind("Papai")
	_dynamic_props.add_child(_bandit_npc)

	_chilli_npc = FAMILY_NPC_SCRIPT.new()
	_chilli_npc.name = "ChilliNPC"
	_chilli_npc.character_id = "chilli"
	_chilli_npc.display_name_pt = "Mamãe"
	_chilli_npc.display_name_en = "Mum"
	_chilli_npc.position = Vector3(-14.0, 0.2, 0.5)
	_chilli_npc.wander_radius = 2.2
	_chilli_npc.dialogue_lines = [
		{"speaker": "Mamãe", "pt": "Tem morangos fresquinhos na ilha da cozinha!", "en": "There are fresh strawberries on the kitchen island!"},
		{"speaker": "Mamãe", "pt": "Empurrem o banquinho do banheiro para alcançar a torneira da banheira!", "en": "Push the bath step stool to reach the bathtub tap!"},
	]
	_chilli_npc.hint_provider = Callable(self, "_get_parent_hint").bind("Mamãe")
	_dynamic_props.add_child(_chilli_npc)


func _get_uncle_rad_hint() -> Dictionary:
	match current_stage:
		Stage.STAGE_1_SPRINKLERS:
			return {"speaker": "Tio Rad", "pt": "Fechem os registros e empurrem o banco para pular os arbustos!", "en": "Shut off the valves and push the bench to jump over the bushes!"}
		Stage.STAGE_2_FETCH_HEALTHY:
			return {"speaker": "Tio Rad", "pt": "Chattermax quer algo saudável! Procurem morangos na Cozinha!", "en": "Chattermax wants something healthy! Check the Kitchen for strawberries!"}
		Stage.STAGE_3_FETCH_SQUEAKY:
			return {"speaker": "Tio Rad", "pt": "Algo que faz barulho? O Patinho está na banheira lá no Banheiro!", "en": "Something squeaky? Check the Rubber Ducky in the Bathroom tub!"}
		Stage.STAGE_4_FETCH_PRETTY:
			return {"speaker": "Tio Rad", "pt": "Usem o regador e a torneira no Deck para a florzinha florescer!", "en": "Use the tap on the Back Deck to make that wilted flower bloom!"}
		Stage.STAGE_5_CUPBOARD_DECOY:
			return {"speaker": "Tio Rad", "pt": "Minha carteira! Subam a escada e olhem dentro do armário!", "en": "My wallet! Head upstairs and check inside the hallway cupboard!"}
		Stage.STAGE_6_CATCH_CHATTERMAX:
			return {"speaker": "Tio Rad", "pt": "Sigam o barulho lá embaixo na sala para pegar o Chattermax vermelho!", "en": "Follow the chirps downstairs in the living room to catch Red Chattermax!"}
		_:
			return {}


func _get_parent_hint(speaker_name: String) -> Dictionary:
	match current_stage:
		Stage.STAGE_2_FETCH_HEALTHY:
			return {"speaker": speaker_name, "pt": "Os morangos estão na ilha da Cozinha, bem à esquerda!", "en": "The strawberries are on the Kitchen island to the left!"}
		Stage.STAGE_3_FETCH_SQUEAKY:
			return {"speaker": speaker_name, "pt": "No Banheiro, empurrem o banquinho até a banheira e abram a torneira!", "en": "In the Bathroom, push the step stool to the tub and turn the tap!"}
		Stage.STAGE_5_CUPBOARD_DECOY:
			return {"speaker": speaker_name, "pt": "Subam a escada da sala para olhar no armário do corredor!", "en": "Go up the living room stairs to check the upstairs cupboard!"}
		Stage.STAGE_6_CATCH_CHATTERMAX:
			return {"speaker": speaker_name, "pt": "Olha o Chattermax vermelho correndo aqui embaixo com a carteira!", "en": "Look! Red Chattermax is zooming around downstairs with the wallet!"}
		_:
			return {}


func _build_chattermax_mesh(is_red: bool, with_wallet: bool) -> Node3D:
	var vis: CharacterVisual = CHARACTER_VISUAL_SCRIPT.new()
	vis.name = "ChattermaxSprite"
	vis.character_id = "chattermax"
	vis.show_active_ring = false
	vis.ready.connect(func() -> void:
		if not is_red and vis._sprite != null:
			vis._sprite.modulate = Color(0.42, 0.74, 1.0, 1.0)
	, CONNECT_ONE_SHOT)

	if with_wallet:
		_add_part_box(vis, Vector3(0.28, 0.45, 0.10), Vector3(0.26, 0.16, 0.06), Color(0.48, 0.28, 0.14))
	return vis


func _update_dynamic_backdrop() -> void:
	if not is_instance_valid(_player):
		return
	var want_zone := "house" if _player.global_position.x < 12.0 else "backyard"
	if want_zone == _current_bg_zone:
		return
	_current_bg_zone = want_zone
	var backdrop := _refs.get("backdrop", null) as BackdropDiorama
	if is_instance_valid(backdrop) and backdrop._bg_sprite != null:
		var target_tex := _bg_tex_house if want_zone == "house" else _bg_tex_backyard
		if target_tex != null:
			backdrop._bg_sprite.texture = target_tex


func _show_player_emote(emote_name: String, duration: float = 1.6) -> void:
	if not is_instance_valid(_player):
		return
	for c in _player.get_children():
		if c is CharacterVisual:
			(c as CharacterVisual).show_emote(emote_name, duration)
			return


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var im := Image.load_from_file(abs_path)
		if im != null and not im.is_empty():
			return ImageTexture.create_from_image(im)
	return null


func _build_valve_mesh(wheel_col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "ValveVisual"
	_add_part_box(root, Vector3(0.0, 0.24, 0.0), Vector3(0.16, 0.48, 0.16), Color(0.55, 0.60, 0.66))
	var wheel := MeshInstance3D.new()
	wheel.name = "Wheel"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.26
	cyl.height = 0.07
	wheel.mesh = cyl
	wheel.position = Vector3(0.0, 0.50, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = wheel_col
	mat.roughness = 0.65
	wheel.material_override = mat
	root.add_child(wheel)
	return root


func _build_garden_bench_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "GardenBenchVisual"
	_add_part_box(root, Vector3(0.0, 0.64, 0.0), Vector3(1.50, 0.14, 0.95), Color(0.76, 0.52, 0.30))
	_add_part_box(root, Vector3(-0.58, 0.30, 0.0), Vector3(0.16, 0.60, 0.80), Color(0.42, 0.36, 0.32))
	_add_part_box(root, Vector3(0.58, 0.30, 0.0), Vector3(0.16, 0.60, 0.80), Color(0.42, 0.36, 0.32))
	return root


func _build_bath_stool_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "BathStoolVisual"
	_add_part_box(root, Vector3(0.0, 0.48, 0.0), Vector3(0.88, 0.12, 0.72), Color(0.32, 0.74, 0.94))
	_add_part_box(root, Vector3(-0.34, 0.22, 0.0), Vector3(0.12, 0.44, 0.58), Color(0.96, 0.96, 0.98))
	_add_part_box(root, Vector3(0.34, 0.22, 0.0), Vector3(0.12, 0.44, 0.58), Color(0.96, 0.96, 0.98))
	return root


func _build_strawberries_mesh() -> Node3D:
	var root := Node3D.new()
	_add_part_box(root, Vector3(0.0, 0.08, 0.0), Vector3(0.48, 0.16, 0.40), Color(0.98, 0.96, 0.92))
	for off in [Vector3(-0.10, 0.22, 0.0), Vector3(0.10, 0.22, 0.05), Vector3(0.0, 0.26, -0.07)]:
		_add_part_sphere(root, off, 0.11, Color(0.94, 0.18, 0.24))
		_add_part_box(root, off + Vector3(0.0, 0.10, 0.0), Vector3(0.08, 0.04, 0.08), Color(0.24, 0.72, 0.30))
	return root


func _build_rubber_ducky_mesh() -> Node3D:
	var root := Node3D.new()
	_add_part_sphere(root, Vector3(0.0, 0.18, 0.0), 0.20, Color(0.99, 0.85, 0.16))
	_add_part_sphere(root, Vector3(0.0, 0.36, 0.10), 0.13, Color(0.99, 0.85, 0.16))
	_add_part_box(root, Vector3(0.0, 0.34, 0.22), Vector3(0.11, 0.05, 0.11), Color(0.97, 0.52, 0.14))
	return root


func _build_flower_hand_mesh() -> Node3D:
	var root := Node3D.new()
	_add_part_box(root, Vector3(0.0, 0.14, 0.0), Vector3(0.06, 0.30, 0.06), Color(0.26, 0.72, 0.32))
	_add_part_sphere(root, Vector3(0.0, 0.32, 0.0), 0.10, Color(0.99, 0.84, 0.20))
	for i in range(5):
		var ang := float(i) * TAU / 5.0
		_add_part_sphere(root, Vector3(cos(ang) * 0.14, 0.32, sin(ang) * 0.14), 0.08, Color(0.96, 0.36, 0.64))
	return root


func _build_target_ring(pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.78
	torus.outer_radius = radius
	mi.mesh = torus
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi


func _add_part_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	m.material_override = mat
	parent.add_child(m)


func _add_part_sphere(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	m.mesh = sph
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	m.material_override = mat
	parent.add_child(m)
