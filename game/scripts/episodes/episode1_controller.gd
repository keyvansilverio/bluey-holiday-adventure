extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_pt_en.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const HOUSE_BUILDER_SCRIPT := preload("res://scripts/episodes/heeler_house_builder.gd")
const COLLECTIBLE_SCRIPT := preload("res://scripts/episodes/collectible_item.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const PUSHABLE_SCRIPT := preload("res://scripts/core/pushable_object.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

enum Stage {
	FREE_ROAM,
	STAGE_1_INTRO,
	STAGE_2_CRITTERS,
	STAGE_3_KEEPY_PLAYROOM,
	STAGE_3_KEEPY_BACKYARD,
	STAGE_3_BALLOON_FLIGHT,
	STAGE_4_NURSERY_PUZZLE,
	STAGE_5_REWARD,
	COMPLETED,
}

var current_stage: Stage = Stage.STAGE_1_INTRO
var _dialogues: Dictionary = {}
var _markers: Dictionary = {}
var _room_bounds: Dictionary = {}

var _builder: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _dynamic_props: Node3D

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _dialogue_done_cb: Callable = Callable()

# Stage 2 state
var _critter_nodes: Dictionary = {}
var _collected_critters: Array[String] = []

# Stage 3 state
var _story_balloon: Node3D
var _balloon_shadow: MeshInstance3D
var _balloon_interactable: Area3D
var _balloon_base_pos: Vector3 = Vector3.ZERO
var _balloon_vel_y: float = 0.0
var _balloon_offset_y: float = 0.0
var _balloon_bop_cooldown: float = 0.0
var _keepy_hits: int = 0
var _flight_progress: float = 0.0
var _flight_start: Vector3 = Vector3.ZERO
var _flight_end: Vector3 = Vector3.ZERO

# Stage 4 state
var _stair_guide_arrow: Node3D
var _stripey_box: CharacterBody3D
var _stripey_spawn: Vector3 = Vector3.ZERO
var _stripey_cleared: bool = false
var _baby_pram: CharacterBody3D
var _pram_spawn: Vector3 = Vector3.ZERO
var _pram_cleared: bool = false
var _teamwork_line_spoken: bool = false

# Stage 5 state
var _reward_interactable: Area3D
var _reward_visual: Node3D
var _finish_timer: float = -1.0

# Free-Roam state
var _free_roam_remaining: int = 0
var _free_roam_spawn_loc: String = "heeler_house"

# Wave 7 visuals & family state
var _backdrop: BackdropDiorama
var _pickup_burst: CPUParticles3D
var _sister_npc: FamilyNPC
var _bandit_npc: FamilyNPC
var _chilli_npc: FamilyNPC
var _bandit_hint_toggle: bool = false
var _chilli_hint_toggle: bool = false


func _ready() -> void:
	_load_dialogues()
	_ensure_scene_nodes()
	_mount_hud_overlay()

	var layout: Dictionary = _builder.call("build_house")
	_markers = layout.get("markers", {})
	_room_bounds = layout.get("room_bounds", {})
	_backdrop = layout.get("backdrop", null)
	_init_sparkle_burst()

	_configure_player_and_camera()
	AudioManager.play_music("house")

	var is_story := _consume_start_mode()
	if is_story:
		_start_story_mode()
	else:
		_start_free_roam_mode()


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


func _configure_player_and_camera() -> void:
	_player.set("side_scroll_2d", false)
	_player.set("bounds_min", Vector3(-23.2, -2.0, -2.35))
	_player.set("bounds_max", Vector3(36.0, 14.0, 2.55))
	_camera.set("target_path", _camera.get_path_to(_player))
	if _camera.has_method("set_room_bounds"):
		_camera.call("set_room_bounds", Vector3(-20.0, 2.8, 7.6), Vector3(33.5, 11.0, 12.2))
	if GameState.has_signal("active_character_changed") and not GameState.active_character_changed.is_connected(_on_active_character_changed):
		GameState.active_character_changed.connect(_on_active_character_changed)


func _consume_start_mode() -> bool:
	var loc_params: Dictionary = SceneRouter.pending_location_params.duplicate()
	var title_card: Dictionary = SceneRouter.pending_title_card.duplicate()
	SceneRouter.pending_location_params.clear()
	SceneRouter.pending_title_card.clear()

	var start_ep := str(loc_params.get("start_episode", ""))
	var loc_id := str(loc_params.get("location_id", ""))
	var title_ep := str(title_card.get("ep_id", ""))

	if start_ep == "ep1_holidays" or title_ep == "ep1_holidays":
		return true
	if not loc_id.is_empty():
		_free_roam_spawn_loc = loc_id
		return false
	return not GameState.completed_episodes.has("ep1_holidays")


# ==============================================================================
# STORY MODE — 5-STAGE EPISODE 1 STATE MACHINE
# ==============================================================================

func _start_story_mode() -> void:
	current_stage = Stage.STAGE_1_INTRO
	_player.global_position = _markers.get("player_spawn", Vector3(-16.5, 0.2, 0.4))
	_player.call("set_carried_item", "")
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	_spawn_bedroom_parents()
	_spawn_zoo_critters()

	var intro_lines: Array = _get_ep1_dialogue("bedroom_intro")
	_play_dialogue_sequence(intro_lines)
	_show_actor_emote(_bandit_npc, "music", 2.2)
	_show_actor_emote(_chilli_npc, "alert", 2.4)
	_show_actor_emote(_player, "star", 2.0)
	_enter_stage_2_critters()


func _spawn_bedroom_parents() -> void:
	var bandit_banter: Array[Dictionary] = _get_typed_dialogue_array("bandit_banter")
	var chilli_banter: Array[Dictionary] = _get_typed_dialogue_array("chilli_banter")

	_sister_npc = FAMILY_NPC_SCRIPT.new()
	_sister_npc.name = "SisterNPC"
	_sister_npc.wander_radius = 1.8
	_sister_npc.position = _markers.get("sister_spawn", Vector3(-14.8, 0.2, -0.7))
	_sister_npc.dialogue_lines = [
		{"speaker": "Bingo", "pt": "Vamos explorar os quartos e achar todos os 5 bichinhos do Zoológico!", "en": "Let's explore the rooms and find all 5 Zoo critters!"},
		{"speaker": "Bingo", "pt": "Olha que fofo o brinquedo que dá pra carregar nas patinhas!", "en": "Look how cute it is to carry the toy in our paws!"},
	]
	_dynamic_props.add_child(_sister_npc)
	_sync_sister_identity(GameState.active_character)

	_bandit_npc = FAMILY_NPC_SCRIPT.new()
	_bandit_npc.name = "BanditNPC"
	_bandit_npc.character_id = "bandit"
	_bandit_npc.display_name_pt = "Papai"
	_bandit_npc.display_name_en = "Dad"
	_bandit_npc.wander_radius = 3.2
	_bandit_npc.position = _markers.get("bandit_bedroom", Vector3(-18.8, 0.2, -0.4))
	_bandit_npc.dialogue_lines = bandit_banter
	_bandit_npc.hint_provider = Callable(self, "_get_bandit_stage_hint")
	_dynamic_props.add_child(_bandit_npc)

	_chilli_npc = FAMILY_NPC_SCRIPT.new()
	_chilli_npc.name = "ChilliNPC"
	_chilli_npc.character_id = "chilli"
	_chilli_npc.display_name_pt = "Mamãe"
	_chilli_npc.display_name_en = "Mum"
	_chilli_npc.wander_radius = 3.2
	_chilli_npc.position = _markers.get("chilli_bedroom", Vector3(-16.0, 0.2, -1.2))
	_chilli_npc.dialogue_lines = chilli_banter
	_chilli_npc.hint_provider = Callable(self, "_get_chilli_stage_hint")
	_dynamic_props.add_child(_chilli_npc)

	# Beat 0: Cozy bedroom patrol routes
	_assign_family_patrol(_bandit_npc, [Vector3(-18.8, 0.2, -0.4), Vector3(-16.2, 0.2, 0.6), Vector3(-17.4, 0.2, -1.3)])
	_assign_family_patrol(_chilli_npc, [Vector3(-16.0, 0.2, -1.2), Vector3(-19.5, 0.2, -0.2), Vector3(-14.2, 0.2, 0.4)])
	_assign_family_patrol(_sister_npc, [Vector3(-14.8, 0.2, -0.7), Vector3(-16.8, 0.2, 0.7), Vector3(-11.2, 0.2, -0.4)])


func _on_active_character_changed(new_char_id: String) -> void:
	_sync_sister_identity(new_char_id)


func _sync_sister_identity(active_id: String) -> void:
	if not is_instance_valid(_sister_npc):
		return
	var sister_id := "bluey" if active_id == "bingo" else "bingo"
	var s_name := "Bluey" if sister_id == "bluey" else "Bingo"
	_sister_npc.set_character_identity(sister_id, s_name, s_name)


func _enter_stage_2_critters() -> void:
	current_stage = Stage.STAGE_2_CRITTERS
	var items: Array = []
	for cid in ["lion", "penguin", "monkey", "spider", "duck"]:
		items.append({"id": cid, "icon": cid, "done": false})
	GameState.set_objective(
		"Pegar os 5 Bichinhos do Zoológico",
		"Catch all 5 Zoo Critters",
		items
	)


func _spawn_zoo_critters() -> void:
	_critter_nodes.clear()
	_collected_critters.clear()

	var specs := [
		{"id": "lion", "pos": _markers.get("critter_lion", Vector3(-4.6, 0.35, -0.2)), "pt": "Pegar Leão", "en": "Pick up Lion"},
		{"id": "penguin", "pos": _markers.get("critter_penguin", Vector3(5.5, 0.58, 0.4)), "pt": "Pegar Pinguim", "en": "Pick up Penguin"},
		{"id": "monkey", "pos": _markers.get("critter_monkey", Vector3(-8.0, 0.35, -0.1)), "pt": "Pegar Macaco", "en": "Pick up Monkey"},
		{"id": "spider", "pos": _markers.get("critter_spider", Vector3(11.4, 0.35, 1.2)), "pt": "Pegar Aranha", "en": "Pick up Spider"},
		{"id": "duck", "pos": _markers.get("critter_duck", Vector3(-1.3, 0.35, 1.2)), "pt": "Pegar Patinho", "en": "Pick up Duck"},
	]

	for spec in specs:
		var cid: String = spec["id"]
		var area: Area3D = INTERACTABLE_SCRIPT.new()
		area.name = "Critter_" + cid
		area.position = spec["pos"]
		area.set("interact_id", cid)
		area.set("action_kind", "pickup")
		area.set("prompt_pt", spec["pt"])
		area.set("prompt_en", spec["en"])
		area.set("show_objective_arrow", true)
		area.set("auto_pickup", true)
		area.set("one_shot", true)
		area.set("indicator_height", 1.25)
		area.set("trigger_radius", 1.25)
		area.add_child(_build_critter_mesh(cid))
		area.connect("interacted", _on_critter_collected.bind(cid, area))
		_dynamic_props.add_child(area)
		_critter_nodes[cid] = area


func _on_critter_collected(_by_player: Node, critter_id: String, node: Area3D) -> void:
	if _collected_critters.has(critter_id):
		return
	_collected_critters.append(critter_id)
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item(critter_id)
	_show_actor_emote(_player, "star", 1.5)
	var carry_map := {
		"lion": "plush_elephant",
		"penguin": "plush_penguin",
		"monkey": "plush_monkey",
		"spider": "plush_turtle",
		"duck": "ducky",
	}
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		_player.call("set_carried_item", carry_map.get(critter_id, "generic"))

	if is_instance_valid(node):
		_trigger_sparkle_burst(node.global_position + Vector3(0.0, 0.45, 0.0))
		node.queue_free()

	var pickups: Dictionary = _dialogues.get("episode_1", {}).get("critter_pickups", {})
	var lines: Array = pickups.get(critter_id, [])
	if not lines.is_empty():
		_play_dialogue_sequence(lines)

	if _collected_critters.size() == 1:
		# Beat 1: Family explores Playroom & Living Room around cozy furniture spots
		_assign_family_patrol(_sister_npc, [Vector3(-5.2, 0.2, 0.7), Vector3(-8.8, 0.2, -0.8), Vector3(-5.8, 0.2, -1.7), Vector3(-2.4, 0.2, -1.2)])
		_assign_family_patrol(_chilli_npc, [Vector3(-3.4, 0.2, -1.1), Vector3(-0.8, 0.2, 0.9), Vector3(3.8, 0.2, -0.8)])
		_assign_family_patrol(_bandit_npc, [Vector3(4.8, 0.2, -0.9), Vector3(6.4, 0.2, 1.1), Vector3(8.8, 0.2, -0.8)])

	if _collected_critters.size() >= 5:
		_enter_stage_3_keepy_playroom()


func _enter_stage_3_keepy_playroom() -> void:
	current_stage = Stage.STAGE_3_KEEPY_PLAYROOM
	_keepy_hits = 0
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		_player.call("set_carried_item", "")
	# Beat 2: Playroom Keepy Uppy patrol around watermelon rug, teepee, shelf & window
	_assign_family_patrol(_sister_npc, [Vector3(-6.4, 0.2, -0.8), Vector3(-4.2, 0.2, 1.0), Vector3(-8.2, 0.2, -0.6), Vector3(-2.6, 0.2, 0.5)])
	_assign_family_patrol(_chilli_npc, [Vector3(-2.6, 0.2, -1.1), Vector3(-5.6, 0.2, -1.6), Vector3(1.2, 0.2, 0.6)])
	_assign_family_patrol(_bandit_npc, [Vector3(-4.8, 0.2, 0.2), Vector3(-7.6, 0.2, 0.7), Vector3(-1.8, 0.2, -1.0)], true, Vector3(-4.5, 0.0, -1.0))

	var lines: Array = []
	lines.append_array(_get_ep1_dialogue("critters_complete"))
	lines.append_array(_get_ep1_dialogue("keepy_uppy_intro"))
	_play_dialogue_sequence(lines)

	GameState.set_objective(
		"Keepy Uppy na Sala (3 toques)",
		"Playroom Keepy Uppy (3 taps)",
		[
			{"id": "ku_p1", "icon": "balloon", "done": false},
			{"id": "ku_p2", "icon": "balloon", "done": false},
			{"id": "ku_p3", "icon": "balloon", "done": false},
		]
	)

	var spawn_pos: Vector3 = _markers.get("keepy_playroom_balloon", Vector3(-5.2, 1.9, 0.4))
	_spawn_story_balloon(spawn_pos)


func _spawn_story_balloon(pos: Vector3) -> void:
	if is_instance_valid(_story_balloon):
		_story_balloon.queue_free()
	if is_instance_valid(_balloon_shadow):
		_balloon_shadow.queue_free()

	_balloon_base_pos = pos
	_balloon_offset_y = 0.0
	_balloon_vel_y = 0.0
	_balloon_bop_cooldown = 0.25

	_story_balloon = Node3D.new()
	_story_balloon.name = "StoryBalloon"
	_story_balloon.position = pos
	_dynamic_props.add_child(_story_balloon)

	# Shiny red balloon mesh + knot
	var sph_mesh := SphereMesh.new()
	sph_mesh.radius = 0.42
	sph_mesh.height = 0.94
	var body := MeshInstance3D.new()
	body.mesh = sph_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.20, 0.24)
	mat.roughness = 0.22
	mat.metallic = 0.08
	body.material_override = mat
	_story_balloon.add_child(body)

	var knot := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.03
	km.bottom_radius = 0.08
	km.height = 0.1
	knot.mesh = km
	knot.position = Vector3(0.0, -0.49, 0.0)
	knot.material_override = mat
	_story_balloon.add_child(knot)

	# Interactable trigger (supports both jump-touch AND interact button!)
	_balloon_interactable = INTERACTABLE_SCRIPT.new()
	_balloon_interactable.name = "BalloonInteractable"
	_balloon_interactable.set("interact_id", "story_balloon")
	_balloon_interactable.set("action_kind", "use")
	_balloon_interactable.set("prompt_pt", "Rebater!")
	_balloon_interactable.set("prompt_en", "Bop!")
	_balloon_interactable.set("show_objective_arrow", true)
	_balloon_interactable.set("auto_pickup", true)
	_balloon_interactable.set("one_shot", false)
	_balloon_interactable.set("indicator_height", 1.15)
	_balloon_interactable.set("trigger_radius", 1.2)
	_balloon_interactable.connect("interacted", _on_story_balloon_bopped)
	_story_balloon.add_child(_balloon_interactable)

	# Ground shadow directly beneath balloon for 2.5D depth perception
	_balloon_shadow = MeshInstance3D.new()
	_balloon_shadow.name = "BalloonShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.36
	disc.bottom_radius = 0.36
	disc.height = 0.02
	_balloon_shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.08, 0.08, 0.12, 0.45)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_balloon_shadow.material_override = smat
	_balloon_shadow.position = Vector3(pos.x, 0.03, pos.z)
	_dynamic_props.add_child(_balloon_shadow)


func _on_story_balloon_bopped(_by_player: Node) -> void:
	if _balloon_bop_cooldown > 0.0:
		return
	if current_stage != Stage.STAGE_3_KEEPY_PLAYROOM and current_stage != Stage.STAGE_3_KEEPY_BACKYARD:
		return

	_balloon_bop_cooldown = 0.42
	_balloon_vel_y = 3.8
	AudioManager.play_sfx("bop")
	_keepy_hits += 1
	if is_instance_valid(_story_balloon):
		_trigger_sparkle_burst(_story_balloon.global_position)
	_show_actor_emote(_player, "heart", 1.2)

	if current_stage == Stage.STAGE_3_KEEPY_PLAYROOM:
		GameState.mark_objective_item("ku_p%d" % _keepy_hits)
		# Gentle horizontal/depth drift inside Playroom
		_balloon_base_pos.x = clampf(_balloon_base_pos.x + randf_range(-1.1, 1.1), -8.5, -2.0)
		_balloon_base_pos.z = clampf(_balloon_base_pos.z + randf_range(-0.6, 0.6), -1.2, 1.5)
		if _keepy_hits >= 3:
			_enter_stage_3_keepy_backyard()
	elif current_stage == Stage.STAGE_3_KEEPY_BACKYARD:
		GameState.mark_objective_item("ku_b%d" % _keepy_hits)
		_balloon_base_pos.x = clampf(_balloon_base_pos.x + randf_range(-1.3, 1.3), 21.5, 29.0)
		_balloon_base_pos.z = clampf(_balloon_base_pos.z + randf_range(-0.6, 0.6), -1.2, 1.5)
		if _keepy_hits >= 3:
			_enter_stage_3_window_escape()


func _enter_stage_3_keepy_backyard() -> void:
	current_stage = Stage.STAGE_3_KEEPY_BACKYARD
	_keepy_hits = 0
	AudioManager.play_sfx("sparkle")
	_show_actor_emote(_sister_npc, "star", 1.8)
	# Beat 3: Backyard patrol across lawn, Poinciana tree, sandbox & picnic table (wide room catch-up only)
	_assign_family_patrol(_sister_npc, [Vector3(22.5, 0.2, 0.6), Vector3(25.8, 0.2, -1.1), Vector3(28.5, 0.2, -0.4), Vector3(24.2, 0.2, 1.5)], true, Vector3(-3.8, 0.0, -0.9))
	_assign_family_patrol(_bandit_npc, [Vector3(24.0, 0.2, -0.8), Vector3(27.5, 0.2, 0.8), Vector3(31.2, 0.2, -0.4), Vector3(21.4, 0.2, 0.5)], true, Vector3(-4.6, 0.0, -1.1))
	_assign_family_patrol(_chilli_npc, [Vector3(26.5, 0.2, -1.2), Vector3(29.8, 0.2, 0.4), Vector3(22.8, 0.2, 1.2), Vector3(18.0, 0.2, -0.4)], true, Vector3(4.2, 0.0, -1.0))
	_play_dialogue_sequence(_get_ep1_dialogue("keepy_uppy_backyard"))

	GameState.set_objective(
		"Keepy Uppy no Quintal! (Outro 3 toques!)",
		"Backyard Keepy Uppy! (3 more taps!)",
		[
			{"id": "ku_b1", "icon": "balloon", "done": false},
			{"id": "ku_b2", "icon": "balloon", "done": false},
			{"id": "ku_b3", "icon": "balloon", "done": false},
		]
	)
	_balloon_base_pos = _markers.get("keepy_backyard_balloon", Vector3(25.0, 1.9, 0.2))
	_balloon_offset_y = 0.8
	_balloon_vel_y = 1.5


func _enter_stage_3_window_escape() -> void:
	current_stage = Stage.STAGE_3_BALLOON_FLIGHT
	_flight_progress = 0.0
	if is_instance_valid(_story_balloon):
		_flight_start = _story_balloon.global_position
	else:
		_flight_start = Vector3(25.0, 2.0, 0.2)
	_flight_end = _markers.get("nursery_window", Vector3(13.6, 4.9, 0.2))
	if is_instance_valid(_balloon_interactable):
		_balloon_interactable.call("set_enabled", false)
	if is_instance_valid(_balloon_shadow):
		_balloon_shadow.visible = false

	AudioManager.play_sfx("sparkle")
	_play_dialogue_sequence(_get_ep1_dialogue("keepy_uppy_window_escape"))


func _enter_stage_4_nursery_puzzle() -> void:
	current_stage = Stage.STAGE_4_NURSERY_PUZZLE
	if is_instance_valid(_story_balloon):
		_story_balloon.queue_free()
	if is_instance_valid(_balloon_shadow):
		_balloon_shadow.queue_free()

	# Beat 4: Sister patrols Upstairs Nursery (& assists BabyPram via ASSIST_PUSH); parents patrol Living Room / Backyard
	if is_instance_valid(_sister_npc):
		_sister_npc.move_to_anchor(Vector3(7.4, 3.45, -0.4))
	_assign_family_patrol(_sister_npc, [Vector3(7.4, 3.45, -0.4), Vector3(9.6, 3.45, 0.9), Vector3(5.2, 3.45, 1.1)])
	_assign_family_patrol(_bandit_npc, [Vector3(5.2, 0.2, -0.8), Vector3(7.6, 0.2, -1.0), Vector3(11.0, 0.2, 0.7)])
	_assign_family_patrol(_chilli_npc, [Vector3(6.2, 0.2, 0.6), Vector3(13.0, 0.2, -0.5), Vector3(17.2, 0.2, 0.3)])

	_play_dialogue_sequence(_get_ep1_dialogue("nursery_intro"))
	GameState.set_objective(
		"Subir ao Quarto do Bebê e resgatar o balão",
		"Go Upstairs & rescue the balloon",
		[
			{"id": "push_box", "icon": "box", "done": false},
			{"id": "push_pram", "icon": "teamwork", "done": false},
			{"id": "grab_photo", "icon": "star", "done": false},
		]
	)

	_spawn_stair_guide()
	_spawn_nursery_puzzle_props()


func _spawn_stair_guide() -> void:
	_stair_guide_arrow = Node3D.new()
	_stair_guide_arrow.name = "StairGuideArrow"
	_stair_guide_arrow.position = Vector3(7.4, 1.5, -1.9)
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


func _spawn_nursery_puzzle_props() -> void:
	_stripey_cleared = false
	_pram_cleared = false
	_teamwork_line_spoken = false

	# 1. Movable Stripey Box in Upstairs Nursery
	_stripey_spawn = _markers.get("stripey_box_spawn", Vector3(8.5, 3.45, 0.6))
	_stripey_box = PUSHABLE_SCRIPT.new()
	_stripey_box.name = "StripeyBox"
	_stripey_box.position = _stripey_spawn
	_stripey_box.set("object_id", "stripey_box")
	_stripey_box.set("requires_teamwork", false)
	_stripey_box.set("push_speed", 3.2)
	_stripey_box.set("box_size", Vector3(1.05, 0.95, 1.1))
	_stripey_box.set("bounds_min_x", 4.6)
	_stripey_box.set("bounds_max_x", 12.2)
	_stripey_box.set("bounds_min_z", -0.8)
	_stripey_box.set("bounds_max_z", 2.2)
	_stripey_box.add_child(_build_stripey_box_mesh())
	_dynamic_props.add_child(_stripey_box)

	# 2. Heavy Baby Pram (Bandit pushes solo, others get teamwork help from family!)
	_pram_spawn = _markers.get("baby_pram_spawn", Vector3(6.2, 3.45, 0.6))
	_baby_pram = PUSHABLE_SCRIPT.new()
	_baby_pram.name = "BabyPram"
	_baby_pram.position = _pram_spawn
	_baby_pram.set("object_id", "baby_pram")
	_baby_pram.set("requires_teamwork", true)
	_baby_pram.set("push_speed", 2.6)
	_baby_pram.set("box_size", Vector3(1.3, 1.05, 1.15))
	_baby_pram.set("bounds_min_x", 3.8)
	_baby_pram.set("bounds_max_x", 12.2)
	_baby_pram.set("bounds_min_z", -0.8)
	_baby_pram.set("bounds_max_z", 2.2)
	_baby_pram.set("locked", true)
	_baby_pram.add_child(_build_baby_pram_mesh())
	_baby_pram.connect("teamwork_needed", _on_pram_teamwork_needed)
	_baby_pram.connect("pushed", _on_pram_teamwork_pushed)
	_dynamic_props.add_child(_baby_pram)

	# 3. Balloon + Bandit's 80s Photo (enabled once both pushables are cleared!)
	var reward_pos: Vector3 = _markers.get("nursery_reward_balloon", Vector3(3.4, 3.45, 0.6))
	_reward_interactable = INTERACTABLE_SCRIPT.new()
	_reward_interactable.name = "NurseryReward"
	_reward_interactable.position = reward_pos
	_reward_interactable.set("interact_id", "nursery_reward")
	_reward_interactable.set("action_kind", "pickup")
	_reward_interactable.set("prompt_pt", "Pegar Foto e Balão")
	_reward_interactable.set("prompt_en", "Grab Photo & Balloon")
	_reward_interactable.set("show_objective_arrow", false)
	_reward_interactable.set("auto_pickup", true)
	_reward_interactable.set("one_shot", true)
	_reward_interactable.set("indicator_height", 1.7)
	_reward_interactable.set("trigger_radius", 1.45)
	_reward_interactable.call("set_enabled", false)
	_reward_interactable.connect("interacted", _on_nursery_reward_collected)

	_reward_visual = _build_reward_mesh()
	_reward_interactable.add_child(_reward_visual)
	_dynamic_props.add_child(_reward_interactable)


func _on_pram_teamwork_needed(_by_player: Node) -> void:
	AudioManager.play_sfx("oops")
	_show_actor_emote(_player, "alert", 1.8)
	_play_dialogue_sequence(_get_ep1_dialogue("nursery_pram_too_heavy"))


func _on_pram_teamwork_pushed(_by_player: Node, _dir: Vector3) -> void:
	if not _teamwork_line_spoken:
		_teamwork_line_spoken = true
		_show_actor_emote(_player, "heart", 1.8)
		_show_actor_emote(_sister_npc, "heart", 1.8)
		_show_actor_emote(_bandit_npc, "heart", 1.8)
		_play_dialogue_sequence(_get_ep1_dialogue("nursery_teamwork_push"))


func _on_nursery_reward_collected(_by_player: Node) -> void:
	if current_stage == Stage.STAGE_5_REWARD or current_stage == Stage.COMPLETED:
		return
	current_stage = Stage.STAGE_5_REWARD
	GameState.mark_objective_item("grab_photo")
	AudioManager.play_sfx("fanfare")
	AudioManager.play_sfx("sparkle")
	if is_instance_valid(_reward_interactable):
		_trigger_sparkle_burst(_reward_interactable.global_position + Vector3(0.0, 0.7, 0.0))
	_show_actor_emote(_player, "star", 2.5)
	_show_actor_emote(_sister_npc, "star", 2.5)
	_show_actor_emote(_bandit_npc, "star", 2.5)
	_show_actor_emote(_chilli_npc, "heart", 2.5)

	GameState.unlock_map_piece("bandit")
	GameState.unlock_sticker("balloon_red")
	GameState.complete_episode("ep1_holidays", "keepy_uppy")
	SaveSync.sync_with_cloud()

	if is_instance_valid(_reward_visual):
		_reward_visual.visible = false

	var end_lines: Array = []
	end_lines.append_array(_get_ep1_dialogue("treasure_reveal"))
	end_lines.append_array(_get_ep1_dialogue("sticker_book_tutorial"))
	_play_dialogue_sequence(end_lines, Callable(self, "_finish_episode_1"))
	_finish_timer = 14.0


func _finish_episode_1() -> void:
	if current_stage == Stage.COMPLETED:
		return
	current_stage = Stage.COMPLETED
	SceneRouter.goto_episode_complete("ep1_holidays", "keepy_uppy")


func _tick_stage_logic(delta: float) -> void:
	if _balloon_bop_cooldown > 0.0:
		_balloon_bop_cooldown -= delta

	# Keepy Uppy Story Balloon physics & flight
	if current_stage == Stage.STAGE_3_KEEPY_PLAYROOM or current_stage == Stage.STAGE_3_KEEPY_BACKYARD:
		if is_instance_valid(_story_balloon):
			_balloon_vel_y -= 6.5 * delta
			_balloon_offset_y += _balloon_vel_y * delta
			if _balloon_offset_y < -0.15:
				_balloon_offset_y = -0.15
				_balloon_vel_y = 1.65
			elif _balloon_offset_y > 1.8:
				_balloon_offset_y = 1.8
				_balloon_vel_y = minf(_balloon_vel_y, 0.0)
			var target_pos := _balloon_base_pos + Vector3(0.0, _balloon_offset_y, 0.0)
			_story_balloon.global_position = _story_balloon.global_position.lerp(target_pos, clampf(delta * 6.0, 0.0, 1.0))
			if is_instance_valid(_balloon_shadow):
				_balloon_shadow.global_position = Vector3(_story_balloon.global_position.x, 0.03, _story_balloon.global_position.z)

	elif current_stage == Stage.STAGE_3_BALLOON_FLIGHT:
		_flight_progress += delta * 0.55
		if is_instance_valid(_story_balloon):
			var t := clampf(_flight_progress, 0.0, 1.0)
			var arc := sin(t * PI) * 2.4
			_story_balloon.global_position = _flight_start.lerp(_flight_end, t) + Vector3(0.0, arc, 0.0)
		if _flight_progress >= 1.0:
			_enter_stage_4_nursery_puzzle()

	elif current_stage == Stage.STAGE_4_NURSERY_PUZZLE:
		if is_instance_valid(_stair_guide_arrow):
			_stair_guide_arrow.visible = _player.global_position.y < 2.2
			_stair_guide_arrow.position.y = 1.6 + sin(Time.get_ticks_msec() * 0.005) * 0.16

		if not _stripey_cleared and is_instance_valid(_stripey_box):
			if _stripey_box.global_position.distance_to(_stripey_spawn) >= 1.35:
				_stripey_cleared = true
				AudioManager.play_sfx("sparkle")
				_trigger_sparkle_burst(_stripey_box.global_position + Vector3(0.0, 0.5, 0.0))
				_show_actor_emote(_player, "star", 1.5)
				GameState.mark_objective_item("push_box")
				_play_dialogue_sequence(_get_ep1_dialogue("nursery_stripey_box_cleared"))
				if is_instance_valid(_baby_pram):
					_baby_pram.set("locked", false)

		if _stripey_cleared and not _pram_cleared and is_instance_valid(_baby_pram):
			if _baby_pram.global_position.distance_to(_pram_spawn) >= 1.35:
				_pram_cleared = true
				AudioManager.play_sfx("sparkle")
				_trigger_sparkle_burst(_baby_pram.global_position + Vector3(0.0, 0.6, 0.0))
				_show_actor_emote(_sister_npc, "star", 1.8)
				GameState.mark_objective_item("push_pram")
				_play_dialogue_sequence(_get_ep1_dialogue("nursery_pram_cleared"))
				if is_instance_valid(_reward_interactable):
					_reward_interactable.call("set_enabled", true)
					_reward_interactable.set("show_objective_arrow", true)

	elif current_stage == Stage.STAGE_5_REWARD and _finish_timer > 0.0:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finish_episode_1()


# ==============================================================================
# FREE-ROAM COLLECTIBLE MODE (heeler_house & backyard)
# ==============================================================================

func _start_free_roam_mode() -> void:
	current_stage = Stage.FREE_ROAM
	if _free_roam_spawn_loc == "backyard":
		_player.global_position = _markers.get("backyard_center", Vector3(22.5, 0.2, 0.2))
	else:
		_player.global_position = _markers.get("playroom_center", Vector3(-5.2, 0.2, 0.5))
	_player.call("set_carried_item", "")

	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	_spawn_bedroom_parents()
	if is_instance_valid(_sister_npc):
		_sister_npc.move_to_anchor(Vector3(-6.8, 0.2, -0.8))
	if is_instance_valid(_bandit_npc):
		_bandit_npc.move_to_anchor(Vector3(4.5, 0.2, -0.7))
	if is_instance_valid(_chilli_npc):
		_chilli_npc.move_to_anchor(Vector3(24.5, 0.2, -0.8))

	_assign_family_patrol(_sister_npc, [Vector3(-5.2, 0.2, 0.6), Vector3(-8.8, 0.2, -0.8), Vector3(-5.8, 0.2, -1.7), Vector3(-2.0, 0.2, 0.8)])
	_assign_family_patrol(_bandit_npc, [Vector3(4.8, 0.2, -0.8), Vector3(6.2, 0.2, 1.0), Vector3(10.8, 0.2, -0.5), Vector3(17.2, 0.2, 0.2)])
	_assign_family_patrol(_chilli_npc, [Vector3(22.8, 0.2, 0.5), Vector3(28.2, 0.2, -0.5), Vector3(31.6, 0.2, -0.2), Vector3(25.2, 0.2, 1.4)])

	_spawn_free_roam_collectibles()
	_play_dialogue_sequence(_get_ep1_dialogue("free_roam_intro"))
	_update_free_roam_objective()


func _spawn_free_roam_collectibles() -> void:
	_free_roam_remaining = 0
	var spots := {
		"heeler_house": {
			"books": [Vector3(-17.8, 0.2, -1.6), Vector3(-6.0, 0.2, -2.1), Vector3(11.6, 3.55, 1.5)],
			"toys": [Vector3(-9.0, 0.2, 1.2), Vector3(-2.4, 0.2, -1.2), Vector3(4.5, 3.55, 1.5)],
			"nature": [Vector3(-14.6, 0.2, -1.8), Vector3(3.6, 0.2, 1.8), Vector3(12.2, 0.2, 1.6)],
			"popsicles": [Vector3(-20.2, 0.2, 1.5), Vector3(5.5, 0.56, 0.4), Vector3(8.5, 3.55, 1.3)],
		},
		"backyard": {
			"books": [Vector3(17.5, 0.25, -1.4), Vector3(20.6, 0.2, 1.8), Vector3(31.0, 0.2, -1.4)],
			"toys": [Vector3(23.5, 0.35, 1.4), Vector3(26.8, 0.2, 1.7), Vector3(25.2, 0.2, -1.6)],
			"nature": [Vector3(28.0, 0.2, -0.6), Vector3(30.4, 0.2, 1.2), Vector3(26.0, 0.2, -2.0)],
			"popsicles": [Vector3(17.8, 0.25, 1.6), Vector3(25.4, 0.2, -1.1), Vector3(32.2, 0.2, 0.9)],
		},
	}

	for loc in spots.keys():
		var by_type: Dictionary = spots[loc]
		for ctype in by_type.keys():
			var existing := int(GameState.collectibles.get("%s_%s" % [loc, ctype], 0))
			var coords: Array = by_type[ctype]
			for idx in range(coords.size()):
				if idx < existing:
					continue
				var item: Area3D = COLLECTIBLE_SCRIPT.new()
				item.name = "Collectible_%s_%s_%d" % [loc, ctype, idx]
				item.position = coords[idx]
				item.call("setup", loc, ctype, idx)
				item.connect("collected", _on_free_roam_collectible_picked)
				_dynamic_props.add_child(item)
				_free_roam_remaining += 1


func _on_free_roam_collectible_picked(_loc: String, ctype: String, _idx: int) -> void:
	_free_roam_remaining = maxi(0, _free_roam_remaining - 1)
	if is_instance_valid(_player):
		_trigger_sparkle_burst(_player.global_position + Vector3(0.0, 0.8, 0.0))
		_show_actor_emote(_player, "star", 1.3)
	var lines_map: Dictionary = _dialogues.get("episode_1", {}).get("collectible_lines", {})
	if lines_map.has(ctype):
		_play_dialogue_sequence([lines_map[ctype]])
	_update_free_roam_objective()


func _init_sparkle_burst() -> void:
	_pickup_burst = CPUParticles3D.new()
	_pickup_burst.name = "PickupSparkleBurst"
	_pickup_burst.emitting = false
	_pickup_burst.one_shot = true
	_pickup_burst.explosiveness = 0.92
	_pickup_burst.amount = 16
	_pickup_burst.lifetime = 0.55
	_pickup_burst.direction = Vector3(0.0, 1.0, 0.0)
	_pickup_burst.spread = 85.0
	_pickup_burst.initial_velocity_min = 2.0
	_pickup_burst.initial_velocity_max = 4.2
	_pickup_burst.gravity = Vector3(0.0, -5.5, 0.0)
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.24)
	sph.material = mat
	_pickup_burst.mesh = sph
	_dynamic_props.add_child(_pickup_burst)


func _trigger_sparkle_burst(pos: Vector3) -> void:
	if not is_instance_valid(_pickup_burst):
		return
	_pickup_burst.global_position = pos
	_pickup_burst.restart()
	_pickup_burst.emitting = true


func _show_actor_emote(actor: Node, emote_name: String, duration: float = 1.6) -> void:
	if not is_instance_valid(actor):
		return
	if actor.has_method("show_emote"):
		actor.call("show_emote", emote_name, duration)
		return
	for c in actor.get_children():
		if c.has_method("show_emote"):
			c.call("show_emote", emote_name, duration)
			return


func _update_free_roam_objective() -> void:
	var types := ["books", "toys", "nature", "popsicles"]
	var items: Array = []
	for t in types:
		var total := int(GameState.collectibles.get("heeler_house_" + t, 0)) + int(GameState.collectibles.get("backyard_" + t, 0))
		items.append({"id": "fr_" + t, "icon": t, "done": total >= 6})
	GameState.set_objective(
		"Modo Livre: Colecionáveis (%d restantes)" % _free_roam_remaining,
		"Free Roam: Collectibles (%d left)" % _free_roam_remaining,
		items
	)


# ==============================================================================
# DIALOGUE QUEUE & PROCEDURAL PROPS
# ==============================================================================

func _get_ep1_dialogue(key: String) -> Array:
	var ep1: Dictionary = _dialogues.get("episode_1", {})
	var arr: Variant = ep1.get(key, [])
	return arr if arr is Array else []


func _get_typed_dialogue_array(key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _get_ep1_dialogue(key):
		if entry is Dictionary:
			out.append(entry)
	return out


func _assign_family_patrol(npc: FamilyNPC, raw_points: Array, wide_follow: bool = false, follow_off: Vector3 = Vector3(-4.2, 0.0, -1.0)) -> void:
	if not is_instance_valid(npc) or raw_points.is_empty():
		return
	var typed_pts: Array[Vector3] = []
	for p in raw_points:
		if p is Vector3:
			typed_pts.append(p)
	if typed_pts.is_empty():
		return
	npc.home_position = typed_pts[0]
	npc.set_patrol_points(typed_pts)
	if wide_follow and is_instance_valid(_player):
		npc.set_follow_target(_player, follow_off)
	else:
		npc.set_follow_target(null)


func _get_bandit_stage_hint() -> Dictionary:
	_bandit_hint_toggle = not _bandit_hint_toggle
	if not _bandit_hint_toggle:
		return {}
	match current_stage:
		Stage.STAGE_2_CRITTERS:
			return {
				"speaker": "Bandit",
				"pt": "Faltam %d bichinhos do Zoológico! Dê uma olhada na Sala de Brincar e na Sala de Estar." % (5 - _collected_critters.size()),
				"en": "There are %d Zoo critters left! Check the Playroom and Living Room." % (5 - _collected_critters.size()),
			}
		Stage.STAGE_3_KEEPY_PLAYROOM, Stage.STAGE_3_KEEPY_BACKYARD:
			return {
				"speaker": "Bandit",
				"pt": "Não deixa o balão vermelho cair! Pula ou aperta Interagir perto dele!",
				"en": "Don't let the red balloon drop! Jump or press Interact near it!",
			}
		Stage.STAGE_4_NURSERY_PUZZLE:
			return {
				"speaker": "Bandit",
				"pt": "Sobe a escada da Sala de Estar! Empurra a caixa listrada e depois o carrinho com Trabalho em equipe!",
				"en": "Head up the Living Room stairs! Push the stripey box, then push the pram with Teamwork!",
			}
		Stage.FREE_ROAM:
			return {
				"speaker": "Bandit",
				"pt": "Explora tudo pela casa e pelo quintal pra achar os %d colecionáveis que faltam!" % _free_roam_remaining,
				"en": "Explore the house and backyard to find the remaining %d collectibles!" % _free_roam_remaining,
			}
		_:
			return {}


func _get_chilli_stage_hint() -> Dictionary:
	_chilli_hint_toggle = not _chilli_hint_toggle
	if not _chilli_hint_toggle:
		return {}
	match current_stage:
		Stage.STAGE_2_CRITTERS:
			return {
				"speaker": "Chilli",
				"pt": "O Leão, o Macaco e o Patinho adoram a Sala de Brincar, e o Pinguim e a Aranha foram pra Sala!",
				"en": "The Lion, Monkey and Duck love the Playroom, while the Penguin and Spider snuck into the Living Room!",
			}
		Stage.STAGE_3_KEEPY_PLAYROOM, Stage.STAGE_3_KEEPY_BACKYARD:
			return {
				"speaker": "Chilli",
				"pt": "Uau, que reflexos! Rebatam o balão bem alto, meninas!",
				"en": "Whoa, great reflexes! Keep that balloon high in the air, girls!",
			}
		Stage.STAGE_4_NURSERY_PUZZLE:
			return {
				"speaker": "Chilli",
				"pt": "A Bingo ajuda você a empurrar o carrinho pesado no Quarto do Bebê lá em cima!",
				"en": "Bingo will help you push the heavy baby pram in the Upstairs Nursery!",
			}
		Stage.FREE_ROAM:
			return {
				"speaker": "Chilli",
				"pt": "Toque no Livro de Adesivos no canto inferior esquerdo para ver seus tesouros e chapéus!",
				"en": "Tap the Sticker Book in the bottom-left to see your treasures and dress-up hats!",
			}
		_:
			return {}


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


func _build_critter_mesh(critter_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "CritterMesh_" + critter_id
	match critter_id:
		"lion":
			_add_part_sphere(root, Vector3(0.0, 0.28, 0.0), 0.26, Color(0.95, 0.72, 0.22))
			_add_part_sphere(root, Vector3(0.0, 0.48, 0.18), 0.24, Color(0.76, 0.40, 0.12))
			_add_part_sphere(root, Vector3(0.0, 0.48, 0.25), 0.17, Color(0.95, 0.72, 0.22))
		"penguin":
			_add_part_sphere(root, Vector3(0.0, 0.30, 0.0), 0.24, Color(0.14, 0.17, 0.26))
			_add_part_sphere(root, Vector3(0.0, 0.28, 0.11), 0.16, Color(0.96, 0.97, 0.99))
			_add_part_box(root, Vector3(0.0, 0.42, 0.24), Vector3(0.10, 0.06, 0.14), Color(0.98, 0.60, 0.16))
		"monkey":
			_add_part_sphere(root, Vector3(0.0, 0.28, 0.0), 0.22, Color(0.55, 0.34, 0.18))
			_add_part_sphere(root, Vector3(0.0, 0.50, 0.06), 0.17, Color(0.55, 0.34, 0.18))
			_add_part_sphere(root, Vector3(-0.19, 0.52, 0.04), 0.08, Color(0.88, 0.72, 0.55))
			_add_part_sphere(root, Vector3(0.19, 0.52, 0.04), 0.08, Color(0.88, 0.72, 0.55))
		"spider":
			_add_part_sphere(root, Vector3(0.0, 0.24, 0.0), 0.22, Color(0.32, 0.22, 0.46))
			for side in [-1.0, 1.0]:
				for leg_i in range(3):
					_add_part_box(root, Vector3(side * 0.24, 0.16, (leg_i - 1) * 0.14), Vector3(0.24, 0.05, 0.05), Color(0.22, 0.16, 0.32))
		"duck":
			_add_part_sphere(root, Vector3(0.0, 0.22, 0.0), 0.22, Color(0.99, 0.85, 0.16))
			_add_part_sphere(root, Vector3(0.0, 0.42, 0.10), 0.14, Color(0.99, 0.85, 0.16))
			_add_part_box(root, Vector3(0.0, 0.40, 0.24), Vector3(0.12, 0.06, 0.12), Color(0.97, 0.52, 0.14))
	return root


func _build_stripey_box_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "StripeyBoxVisual"
	_add_part_box(root, Vector3(0.0, 0.50, 0.0), Vector3(1.08, 1.0, 1.08), Color(0.96, 0.92, 0.78))
	_add_part_box(root, Vector3(0.0, 0.50, 0.0), Vector3(1.10, 0.22, 1.10), Color(0.26, 0.58, 0.88))
	_add_part_box(root, Vector3(0.0, 0.84, 0.0), Vector3(1.10, 0.18, 1.10), Color(0.95, 0.40, 0.36))
	return root


func _build_baby_pram_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "BabyPramVisual"
	_add_part_box(root, Vector3(0.0, 0.58, 0.0), Vector3(1.25, 0.50, 0.88), Color(0.32, 0.58, 0.84))
	_add_part_box(root, Vector3(-0.34, 0.95, 0.0), Vector3(0.55, 0.46, 0.88), Color(0.96, 0.94, 0.88))
	_add_part_box(root, Vector3(0.64, 0.86, 0.0), Vector3(0.08, 0.55, 0.78), Color(0.68, 0.68, 0.72))
	for x_off in [-0.42, 0.42]:
		for z_off in [-0.46, 0.46]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.19
			cyl.bottom_radius = 0.19
			cyl.height = 0.08
			wheel.mesh = cyl
			wheel.rotation.x = PI * 0.5
			wheel.position = Vector3(x_off, 0.20, z_off)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.18, 0.18, 0.22)
			wheel.material_override = mat
			root.add_child(wheel)
	return root


func _build_reward_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "RewardVisual"
	# Red balloon
	_add_part_sphere(root, Vector3(-0.22, 1.05, 0.0), 0.34, Color(0.94, 0.20, 0.24))
	# Framed 80s Bandit photo + Treasure Map scroll
	_add_part_box(root, Vector3(0.28, 0.35, 0.0), Vector3(0.55, 0.64, 0.08), Color(0.98, 0.96, 0.90))
	_add_part_box(root, Vector3(0.28, 0.40, 0.045), Vector3(0.42, 0.42, 0.02), Color(0.33, 0.53, 0.82))
	_add_part_box(root, Vector3(0.28, 0.52, 0.06), Vector3(0.26, 0.09, 0.02), Color(0.96, 0.38, 0.62))
	return root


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
