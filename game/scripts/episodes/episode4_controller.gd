extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_ep4.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const CREEK_BUILDER_SCRIPT := preload("res://scripts/episodes/creek_builder.gd")
const COLLECTIBLE_SCRIPT := preload("res://scripts/episodes/collectible_item.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const PUSHABLE_SCRIPT := preload("res://scripts/core/pushable_object.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")
const BACKDROP_SCRIPT := preload("res://scripts/core/backdrop_diorama.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

enum Stage {
	FREE_ROAM,
	STAGE_1_XYLOPHONE,
	STAGE_2_SUPPLIES,
	STAGE_3_CROSSING_AND_MOSQUITO,
	STAGE_4_CREEK_CLEANUP,
	STAGE_5_STONE_STEPS,
	STAGE_6_GIANT_BOULDER,
	STAGE_7_DIG_POWER_BLOKE,
	STAGE_8_FINALE,
	COMPLETED,
}

var current_stage: Stage = Stage.STAGE_1_XYLOPHONE
var _dialogues: Dictionary = {}
var _markers: Dictionary = {}
var _water_material: StandardMaterial3D
var _stepping_stones: Array = []

var _builder: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _dynamic_props: Node3D
var _sibling_npc: Node3D

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _dialogue_done_cb: Callable = Callable()

# Stage 1: Magic Xylophone + Granddad Mort
var _mort_node: Node3D
var _mort_visual: Node3D
var _mort_ice_overlay: MeshInstance3D
var _mort_frozen: bool = false
var _xylophone_node: Node3D
var _xylophone_interactable: Area3D
var _mort_tail_interactable: Area3D
var _burst_particles: CPUParticles3D

# Stage 2: 3-Item Supply Hunt
var _stool_pushable: CharacterBody3D
var _collected_supplies: Array[String] = []

# Stage 3: Creek Crossing & Mosquito Rescue
var _crossed_creek: bool = false
var _mosquito_swarm: Node3D
var _mosquito_interactable: Area3D
var _bandit_npc: Node3D

# Stage 4: 5-Item Creek Cleanup
var _rubbish_collected: int = 0
var _water_target_color: Color = Color(0.50, 0.48, 0.30, 0.88)

# Stage 5: Stone Steps
var _rock_1: CharacterBody3D
var _rock_2: CharacterBody3D
var _rock_ring_1: MeshInstance3D
var _rock_ring_2: MeshInstance3D
var _rocks_placed: int = 0

# Stage 6: Giant Boulder
var _giant_boulder: CharacterBody3D
var _boulder_spawn: Vector3 = Vector3.ZERO
var _boulder_cleared: bool = false
var _boulder_teamwork_spoken: bool = false

# Stage 7 & 8: Dig Power Bloke + Finale
var _dig_mound_node: Node3D
var _dig_interactable: Area3D
var _power_bloke_visual: Node3D
var _chilli_npc: Node3D
var _finish_timer: float = -1.0

# Free-Roam
var _free_roam_remaining: int = 0
var _carry_clear_timer: float = -1.0
var _bed_bounce_cooldown: float = 0.0


func _ready() -> void:
	_load_dialogues()
	_ensure_scene_nodes()
	_mount_hud_overlay()
	if GameState.has_signal("active_character_changed") and not GameState.active_character_changed.is_connected(_on_active_character_changed):
		GameState.active_character_changed.connect(_on_active_character_changed)

	var layout: Dictionary = _builder.call("build_creek")
	_markers = layout.get("markers", {})
	_water_material = layout.get("water_material", null)
	_stepping_stones = layout.get("stepping_stones", [])

	_configure_player_and_camera()
	_create_burst_particles()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("creek")

	if _consume_start_mode():
		_start_story_mode()
	else:
		_start_free_roam_mode()


func _process(delta: float) -> void:
	_tick_dialogue_queue(delta)
	_tick_ambient_animations(delta)
	_tick_stage_logic(delta)
	if _bed_bounce_cooldown > 0.0:
		_bed_bounce_cooldown = maxf(0.0, _bed_bounce_cooldown - delta)
	if _carry_clear_timer > 0.0:
		_carry_clear_timer -= delta
		if _carry_clear_timer <= 0.0:
			_set_player_carried_item("")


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
	_builder = get_node_or_null("CreekBuilder")
	if _builder == null:
		_builder = Node3D.new()
		_builder.name = "CreekBuilder"
		_builder.set_script(CREEK_BUILDER_SCRIPT)
		add_child(_builder)
	elif _builder.get_script() == null:
		_builder.set_script(CREEK_BUILDER_SCRIPT)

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
	_player.set("bounds_min", Vector3(-24.5, -1.5, -2.35))
	_player.set("bounds_max", Vector3(41.2, 14.0, 2.55))
	_camera.set("target_path", _camera.get_path_to(_player))
	if _camera.has_method("set_room_bounds"):
		_camera.call("set_room_bounds", Vector3(-20.0, 2.2, 7.6), Vector3(37.5, 11.0, 12.0))


func _consume_start_mode() -> bool:
	var loc_params: Dictionary = SceneRouter.pending_location_params.duplicate()
	var title_card: Dictionary = SceneRouter.pending_title_card.duplicate()
	SceneRouter.pending_location_params.clear()
	SceneRouter.pending_title_card.clear()

	var start_ep := str(loc_params.get("start_episode", ""))
	var loc_id := str(loc_params.get("location_id", ""))
	var title_ep := str(title_card.get("ep_id", ""))

	if start_ep == "ep4_treasure" or title_ep == "ep4_treasure":
		return true
	if not loc_id.is_empty():
		return false
	return not GameState.completed_episodes.has("ep4_treasure")


# ==============================================================================
# STORY MODE — EPISODE 4 STATE MACHINE
# ==============================================================================

func _start_story_mode() -> void:
	_player.global_position = _markers.get("player_spawn", Vector3(-22.0, 0.2, 0.0))
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	_water_target_color = Color(0.50, 0.48, 0.30, 0.88)
	_spawn_granddad_mort(_markers.get("mort_porch_pos", Vector3(-18.6, 0.2, -1.45)))
	_spawn_bandit_npc(Vector3(-15.5, 0.2, -1.55))
	_spawn_sibling_npc(Vector3(-21.0, 0.2, -1.50))
	_enter_stage_1_xylophone()


func _spawn_granddad_mort(pos: Vector3) -> void:
	if is_instance_valid(_mort_node):
		_mort_node.queue_free()

	var mort := FAMILY_NPC_SCRIPT.new()
	mort.name = "GranddadMort"
	mort.position = pos
	mort.set("character_id", "granddad")
	mort.set("display_name_pt", "Vovô Mort")
	mort.set("display_name_en", "Granddad Mort")
	mort.set("wander_radius", 0.0)
	mort.set("move_speed", 2.0)
	mort.set("hint_provider", Callable(self, "_get_mort_hint"))
	var mort_lines: Array[Dictionary] = [
		{"speaker": "Granddad Mort", "pt": "O riacho é o meu lugar favorito no mundo!", "en": "The creek is my favourite spot in the whole world!"},
		{"speaker": "Granddad Mort", "pt": "Vocês pequenas têm energia de sobra!", "en": "You little tackers sure have heaps of energy!"},
	]
	mort.set("dialogue_lines", mort_lines)
	_dynamic_props.add_child(mort)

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
	mort.add_child(ice_mesh)

	_mort_node = mort
	_mort_visual = mort.get_node_or_null("CharacterVisual")
	_mort_ice_overlay = ice_mesh


func _spawn_bandit_npc(pos: Vector3) -> void:
	if is_instance_valid(_bandit_npc):
		_bandit_npc.queue_free()
	var bandit := FAMILY_NPC_SCRIPT.new()
	bandit.name = "BanditCreekNPC"
	bandit.position = pos
	bandit.set("character_id", "bandit")
	bandit.set("display_name_pt", "Papai")
	bandit.set("display_name_en", "Dad")
	bandit.set("wander_radius", 1.5)
	bandit.set("move_speed", 2.2)
	bandit.set("hint_provider", Callable(self, "_get_bandit_hint"))
	var bandit_lines: Array[Dictionary] = [
		{"speaker": "Bandit", "pt": "Esse ar puro do riacho faz bem demais!", "en": "This fresh creek air feels great!"},
		{"speaker": "Bandit", "pt": "Vamos deixar o riacho limpinho e achar o tesouro!", "en": "Let's clean up the creek and find that treasure!"},
	]
	bandit.set("dialogue_lines", bandit_lines)
	_dynamic_props.add_child(bandit)
	_bandit_npc = bandit


func _spawn_sibling_npc(pos: Vector3) -> void:
	if is_instance_valid(_sibling_npc):
		_sibling_npc.queue_free()
	var sib_id := "bingo" if GameState.active_character != "bingo" else "bluey"
	var sib := FAMILY_NPC_SCRIPT.new()
	sib.name = "SiblingCreekNPC"
	sib.position = pos
	sib.set("character_id", sib_id)
	sib.set("display_name_pt", "Bingo" if sib_id == "bingo" else "Bluey")
	sib.set("display_name_en", "Bingo" if sib_id == "bingo" else "Bluey")
	sib.set("wander_radius", 1.2)
	sib.set("move_speed", 2.4)
	var sib_lines: Array[Dictionary] = [
		{"speaker": sib.get("display_name_pt"), "pt": "Uhuu! Vamos explorar a cabana do Vovô e o riacho!", "en": "Woohoo! Let's explore Granddad's cabin and the creek!"},
		{"speaker": sib.get("display_name_pt"), "pt": "Aposto que as camas elásticas dão um pulão até lá em cima!", "en": "Bet bouncing on those camp beds reaches way up high!"},
	]
	sib.set("dialogue_lines", sib_lines)
	_dynamic_props.add_child(sib)
	_sibling_npc = sib


func _on_active_character_changed(new_char_id: String) -> void:
	if not is_instance_valid(_sibling_npc):
		return
	var other_id := "bingo" if new_char_id != "bingo" else "bluey"
	var other_name := "Bingo" if other_id == "bingo" else "Bluey"
	if _sibling_npc.has_method("set_character_identity"):
		_sibling_npc.call("set_character_identity", other_id, other_name, other_name)


func _set_player_carried_item(item_kind: String, clear_after: float = -1.0) -> void:
	_carry_clear_timer = clear_after
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		_player.call("set_carried_item", item_kind)


func _get_mort_hint() -> Dictionary:
	match current_stage:
		Stage.STAGE_1_XYLOPHONE:
			return {"speaker": "Granddad Mort", "pt": "Toque no Xilofone Mágico ali do lado para me congelar!", "en": "Strike the Magic Xylophone next to me to freeze me!"}
		Stage.STAGE_2_SUPPLIES:
			return {"speaker": "Granddad Mort", "pt": "Peguem os Sacos de Lixo, a Pá e o Repelente antes de irmos ao riacho!", "en": "Grab the Garbage Bags, Shovel, and Bug Spray before we head to the creek!"}
		Stage.STAGE_4_CREEK_CLEANUP:
			return {"speaker": "Granddad Mort", "pt": "Vamos recolher os 5 lixos para a água voltar a ficar azul!", "en": "Let's collect all 5 pieces of rubbish so the creek turns blue again!"}
		Stage.FREE_ROAM:
			return {"speaker": "Granddad Mort", "pt": "O riacho está lindo! Procurem todos os colecionáveis pela trilha!", "en": "The creek looks lovely! Look for all the collectibles along the trail!"}
		_:
			return {}


func _get_bandit_hint() -> Dictionary:
	match current_stage:
		Stage.STAGE_2_SUPPLIES:
			return {"speaker": "Bandit", "pt": "Empurra o banquinho pra prateleira, sobe nos tapetes e pula nas camas!", "en": "Push the stool to the shelf, climb Rug Island, and bounce on the beds!"}
		Stage.STAGE_4_CREEK_CLEANUP:
			return {"speaker": "Bandit", "pt": "Tragam os 5 lixos do riacho pro meu saco de lixo!", "en": "Bring the 5 bits of creek litter to my garbage bag!"}
		Stage.STAGE_5_STONE_STEPS:
			return {"speaker": "Bandit", "pt": "Empurrem as duas pedras para os círculos dourados para fazer degraus!", "en": "Push both rocks onto the golden rings to build stair steps!"}
		Stage.STAGE_6_GIANT_BOULDER:
			return {"speaker": "Bandit", "pt": "A Pedra Gigante precisa da Bluey e da Bingo empurrando juntas!", "en": "That Giant Boulder needs Bluey and Bingo pushing together!"}
		Stage.STAGE_7_DIG_POWER_BLOKE:
			return {"speaker": "Bandit", "pt": "Usem a Pá no X vermelho onde estava a pedra!", "en": "Use the Shovel on the red X where the boulder was!"}
		_:
			return {}


func _enter_stage_1_xylophone() -> void:
	current_stage = Stage.STAGE_1_XYLOPHONE
	_mort_frozen = false

	_xylophone_node = _build_xylophone_prop()
	_xylophone_node.position = _markers.get("xylophone_pos", Vector3(-20.0, 0.0, 0.0))
	_dynamic_props.add_child(_xylophone_node)

	_xylophone_interactable = INTERACTABLE_SCRIPT.new()
	_xylophone_interactable.name = "XylophoneInteractable"
	_xylophone_interactable.position = Vector3(0.0, 0.35, 0.0)
	_xylophone_interactable.set("interact_id", "magic_xylophone_tutorial")
	_xylophone_interactable.set("action_kind", "use")
	_xylophone_interactable.set("prompt_pt", "Tocar Xilofone!")
	_xylophone_interactable.set("prompt_en", "Play Xylophone!")
	_xylophone_interactable.set("show_objective_arrow", true)
	_xylophone_interactable.set("auto_pickup", false)
	_xylophone_interactable.set("one_shot", false)
	_xylophone_interactable.set("indicator_height", 1.35)
	_xylophone_interactable.set("trigger_radius", 1.8)
	_xylophone_interactable.connect("interacted", _on_xylophone_struck)
	_xylophone_node.add_child(_xylophone_interactable)

	# Tail unfreeze interactable aligned to z=0 right in front of Granddad Mort
	_mort_tail_interactable = INTERACTABLE_SCRIPT.new()
	_mort_tail_interactable.name = "MortTailInteractable"
	_mort_tail_interactable.position = Vector3(0.0, 0.45, 1.45)
	_mort_tail_interactable.set("interact_id", "mort_tail_unfreeze")
	_mort_tail_interactable.set("action_kind", "play")
	_mort_tail_interactable.set("prompt_pt", "Descongelar Rabo!")
	_mort_tail_interactable.set("prompt_en", "Unfreeze Tail!")
	_mort_tail_interactable.set("show_objective_arrow", false)
	_mort_tail_interactable.set("auto_pickup", false)
	_mort_tail_interactable.set("one_shot", true)
	_mort_tail_interactable.set("indicator_height", 1.45)
	_mort_tail_interactable.set("trigger_radius", 2.0)
	_mort_tail_interactable.call("set_enabled", false)
	_mort_tail_interactable.connect("interacted", _on_mort_tail_unfrozen)
	_mort_node.add_child(_mort_tail_interactable)

	GameState.set_objective(
		"Xilofone Mágico com Vovô Mort",
		"Magic Xylophone with Granddad Mort",
		[
			{"id": "freeze_mort", "icon": "balloon", "done": false},
			{"id": "unfreeze_tail", "icon": "star", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep4_dialogue("xylophone_intro"))


func _on_xylophone_struck(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_1_XYLOPHONE or _mort_frozen:
		return
	_mort_frozen = true
	AudioManager.play_sfx("sparkle")
	AudioManager.play_sfx("bop")
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.16)
	if is_instance_valid(_mort_visual):
		if _mort_visual.has_method("set_tint"):
			_mort_visual.call("set_tint", Color(0.62, 0.88, 1.0))
		if _mort_visual.has_method("show_emote"):
			_mort_visual.call("show_emote", "music", 2.0)
	if is_instance_valid(_mort_node):
		_mort_node.set_physics_process(false)
		var talk := _mort_node.get_node_or_null("TalkInteractable")
		if talk != null:
			talk.call("set_enabled", false)
		_trigger_burst(_mort_node.global_position + Vector3(0.0, 1.0, 0.0), Color(0.55, 0.90, 1.0))
	if is_instance_valid(_mort_ice_overlay):
		_mort_ice_overlay.visible = true
	if is_instance_valid(_xylophone_interactable):
		_xylophone_interactable.call("set_objective_arrow", false)
		_xylophone_interactable.call("set_enabled", false)
	if is_instance_valid(_mort_tail_interactable):
		_mort_tail_interactable.call("set_enabled", true)
		_mort_tail_interactable.call("set_objective_arrow", true)
	GameState.mark_objective_item("freeze_mort")
	_play_dialogue_sequence(_get_ep4_dialogue("xylophone_frozen"))


func _on_mort_tail_unfrozen(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_1_XYLOPHONE or not _mort_frozen:
		return
	_mort_frozen = false
	AudioManager.play_sfx("fanfare")
	if is_instance_valid(_mort_ice_overlay):
		_mort_ice_overlay.visible = false
	if is_instance_valid(_mort_visual):
		if _mort_visual.has_method("set_tint"):
			_mort_visual.call("set_tint", Color.WHITE)
		if _mort_visual.has_method("show_emote"):
			_mort_visual.call("show_emote", "heart", 2.0)
	if is_instance_valid(_mort_node):
		_mort_node.set_physics_process(true)
		_mort_node.set("wander_radius", 1.4)
		var talk := _mort_node.get_node_or_null("TalkInteractable")
		if talk != null:
			talk.call("set_enabled", true)
		_trigger_burst(_mort_node.global_position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.88, 0.30))
	GameState.mark_objective_item("unfreeze_tail")
	GameState.unlock_sticker("magic_xylophone")
	_play_dialogue_sequence(_get_ep4_dialogue("xylophone_unfrozen"))
	_enter_stage_2_supplies()


func _enter_stage_2_supplies() -> void:
	current_stage = Stage.STAGE_2_SUPPLIES
	_collected_supplies.clear()

	# Movable Stool to reach the high shelf (cozy 2.5D X/Z pushable)
	_stool_pushable = PUSHABLE_SCRIPT.new()
	_stool_pushable.name = "MovableStool"
	_stool_pushable.position = _markers.get("stool_spawn", Vector3(-13.9, 0.05, 0.0))
	_stool_pushable.set("object_id", "movable_stool")
	_stool_pushable.set("requires_teamwork", false)
	_stool_pushable.set("push_speed", 3.4)
	_stool_pushable.set("box_size", Vector3(1.0, 0.78, 1.0))
	_stool_pushable.set("bounds_min_x", -15.2)
	_stool_pushable.set("bounds_max_x", -10.8)
	_stool_pushable.set("bounds_min_z", -1.6)
	_stool_pushable.set("bounds_max_z", 1.6)
	_stool_pushable.add_child(_build_stool_mesh())
	_dynamic_props.add_child(_stool_pushable)

	# 3 Supply items on z=0
	var supply_specs := [
		{
			"id": "garbage_bags",
			"pos": _markers.get("shelf_garbage_bags", Vector3(-12.0, 2.02, 0.0)),
			"pt": "Sacos de Lixo",
			"en": "Garbage Bags",
		},
		{
			"id": "shovel",
			"pos": _markers.get("rug_island_shovel", Vector3(-16.6, 1.55, 0.0)),
			"pt": "Pá",
			"en": "Shovel",
		},
		{
			"id": "bug_spray",
			"pos": _markers.get("bed_bounce_spray", Vector3(-9.4, 2.95, 0.0)),
			"pt": "Repelente",
			"en": "Bug Spray",
		},
	]

	for spec in supply_specs:
		var sid: String = spec["id"]
		var item := INTERACTABLE_SCRIPT.new()
		item.name = "Supply_" + sid
		item.position = spec["pos"]
		item.set("interact_id", sid)
		item.set("action_kind", "pickup")
		item.set("prompt_pt", spec["pt"])
		item.set("prompt_en", spec["en"])
		item.set("show_objective_arrow", true)
		item.set("auto_pickup", true)
		item.set("one_shot", true)
		item.set("indicator_height", 1.2)
		item.set("trigger_radius", 1.35)
		item.add_child(_build_supply_mesh(sid))
		item.connect("interacted", _on_supply_collected.bind(sid, item))
		_dynamic_props.add_child(item)

	GameState.set_objective(
		"Pegar 3 Suprimentos para o Riacho",
		"Find 3 Creek Supplies",
		[
			{"id": "garbage_bags", "icon": "box", "done": false},
			{"id": "shovel", "icon": "star", "done": false},
			{"id": "bug_spray", "icon": "balloon", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep4_dialogue("supply_hunt_intro"))


func _on_supply_collected(_by_player: Node, supply_id: String, node: Area3D) -> void:
	if _collected_supplies.has(supply_id):
		return
	_collected_supplies.append(supply_id)
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item(supply_id)
	if supply_id == "shovel":
		_set_player_carried_item("generic", 3.0)
	else:
		_set_player_carried_item("generic", 2.4)
	if is_instance_valid(node):
		node.queue_free()

	_play_dialogue_sequence(_get_ep4_dialogue("supply_" + supply_id))

	if _collected_supplies.size() >= 3:
		_enter_stage_3_creek_mosquito()


func _enter_stage_3_creek_mosquito() -> void:
	current_stage = Stage.STAGE_3_CROSSING_AND_MOSQUITO
	_crossed_creek = false

	# Move Granddad Mort & Bandit ahead to the creek bank
	if is_instance_valid(_mort_node):
		_mort_node.call("move_to_anchor", _markers.get("mort_creek_pos", Vector3(10.6, 0.2, -0.3)))
		_mort_node.set("wander_radius", 0.25)
		var talk := _mort_node.get_node_or_null("TalkInteractable")
		if talk != null:
			talk.call("set_enabled", false)
		if is_instance_valid(_mort_visual) and _mort_visual.has_method("show_emote"):
			_mort_visual.call("show_emote", "alert", 3.5)

	if is_instance_valid(_bandit_npc):
		_bandit_npc.call("move_to_anchor", _markers.get("bandit_bag_pos", Vector3(13.2, 0.2, -1.55)))
		_bandit_npc.set("wander_radius", 0.8)
		if _bandit_npc.get_node_or_null("BanditGarbageBag") == null:
			_bandit_npc.add_child(_build_bandit_bag_prop())
	if is_instance_valid(_sibling_npc):
		_sibling_npc.call("move_to_anchor", Vector3(9.2, 0.2, -1.55))

	# Buzzing mosquito swarm around Granddad Mort
	_mosquito_swarm = _build_mosquito_swarm()
	_mosquito_swarm.position = _mort_node.position + Vector3(0.0, 1.35, 0.0)
	_dynamic_props.add_child(_mosquito_swarm)

	_mosquito_interactable = INTERACTABLE_SCRIPT.new()
	_mosquito_interactable.name = "MosquitoRescueInteractable"
	_mosquito_interactable.position = Vector3(_mort_node.position.x, 0.5, 0.0)
	_mosquito_interactable.set("interact_id", "rescue_mort_spray")
	_mosquito_interactable.set("action_kind", "use")
	_mosquito_interactable.set("prompt_pt", "Usar Repelente!")
	_mosquito_interactable.set("prompt_en", "Use Bug Spray!")
	_mosquito_interactable.set("show_objective_arrow", true)
	_mosquito_interactable.set("auto_pickup", false)
	_mosquito_interactable.set("one_shot", true)
	_mosquito_interactable.set("indicator_height", 1.85)
	_mosquito_interactable.set("trigger_radius", 2.2)
	_mosquito_interactable.connect("interacted", _on_mosquito_rescued)
	_dynamic_props.add_child(_mosquito_interactable)

	GameState.set_objective(
		"Atravesse o Riacho e ajude o Vovô Mort",
		"Cross the Creek & help Granddad Mort",
		[
			{"id": "cross_creek", "icon": "leaf", "done": false},
			{"id": "rescue_mort", "icon": "balloon", "done": false},
		]
	)
	var lines: Array = []
	lines.append_array(_get_ep4_dialogue("supply_complete"))
	lines.append_array(_get_ep4_dialogue("creek_arrival"))
	_play_dialogue_sequence(lines)


func _on_mosquito_rescued(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_3_CROSSING_AND_MOSQUITO:
		return
	if not _crossed_creek:
		_crossed_creek = true
		GameState.mark_objective_item("cross_creek")

	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("rescue_mort")
	if is_instance_valid(_mort_visual) and _mort_visual.has_method("show_emote"):
		_mort_visual.call("show_emote", "heart", 2.2)
	if is_instance_valid(_mort_node):
		_mort_node.set("wander_radius", 1.8)
		var talk := _mort_node.get_node_or_null("TalkInteractable")
		if talk != null:
			talk.call("set_enabled", true)
		_trigger_burst(_mort_node.global_position + Vector3(0.0, 1.1, 0.0), Color(0.55, 0.96, 0.65))
	if is_instance_valid(_mosquito_swarm):
		_mosquito_swarm.queue_free()
	if is_instance_valid(_mosquito_interactable):
		_mosquito_interactable.queue_free()

	_play_dialogue_sequence(_get_ep4_dialogue("creek_mosquito_rescued"))
	_enter_stage_4_creek_cleanup()


func _enter_stage_4_creek_cleanup() -> void:
	current_stage = Stage.STAGE_4_CREEK_CLEANUP
	_rubbish_collected = 0

	var spots: Array = _markers.get("rubbish_spots", [
		Vector3(12.2, 0.12, 0.0),
		Vector3(14.8, 0.12, 0.0),
		Vector3(17.5, 0.12, 0.0),
		Vector3(20.0, 0.12, 0.0),
		Vector3(22.4, 0.12, 0.0),
	])
	var items: Array = []
	for i in spots.size():
		var rid := "rub_%d" % i
		items.append({"id": rid, "icon": "box", "done": false})
		var area := INTERACTABLE_SCRIPT.new()
		area.name = "Rubbish_" + rid
		area.position = spots[i]
		area.set("interact_id", rid)
		area.set("action_kind", "pickup")
		area.set("prompt_pt", "Recolher Lixo")
		area.set("prompt_en", "Pick Up Litter")
		area.set("show_objective_arrow", true)
		area.set("auto_pickup", true)
		area.set("one_shot", true)
		area.set("indicator_height", 1.15)
		area.set("trigger_radius", 1.3)
		area.add_child(_build_rubbish_mesh(i))
		area.connect("interacted", _on_rubbish_collected.bind(rid, area))
		_dynamic_props.add_child(area)

	GameState.set_objective(
		"Limpar o Riacho (5 lixos)",
		"Clean the Creek (5 rubbish items)",
		items
	)


func _on_rubbish_collected(_by_player: Node, rid: String, node: Area3D) -> void:
	if current_stage != Stage.STAGE_4_CREEK_CLEANUP:
		return
	_rubbish_collected += 1
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item(rid)
	_set_player_carried_item("rubbish")
	if is_instance_valid(node):
		node.queue_free()

	# Gradually brighten creek water toward crystal blue with every item collected
	var frac := clampf(float(_rubbish_collected) / 5.0, 0.0, 1.0)
	_water_target_color = Color(0.50, 0.48, 0.30, 0.88).lerp(Color(0.95, 1.0, 1.0, 0.84), frac)
	_trigger_burst(node.global_position + Vector3(0.0, 0.4, 0.0) if is_instance_valid(node) else Vector3(16.0, 0.4, 0.0), Color(0.45, 0.92, 1.0))

	if _rubbish_collected < 5:
		if _rubbish_collected == 2:
			_play_dialogue_sequence(_get_ep4_dialogue("creek_cleanup_progress"))
	else:
		AudioManager.play_sfx("fanfare")
		AudioManager.play_sfx("sparkle")
		_enter_stage_5_stone_steps()


func _enter_stage_5_stone_steps() -> void:
	current_stage = Stage.STAGE_5_STONE_STEPS
	_rocks_placed = 0
	_set_player_carried_item("")

	var t1: Vector3 = _markers.get("rock_step_1_target", Vector3(27.2, 0.05, 0.0))
	var t2: Vector3 = _markers.get("rock_step_2_target", Vector3(28.7, 0.05, 0.0))

	_rock_ring_1 = _build_target_ring(t1)
	_rock_ring_2 = _build_target_ring(t2)
	_dynamic_props.add_child(_rock_ring_1)
	_dynamic_props.add_child(_rock_ring_2)

	_rock_1 = _spawn_step_rock("RockStep1", _markers.get("rock_step_1_spawn", Vector3(24.4, 0.05, 0.0)), t1, Vector3(1.4, 0.65, 1.65))
	_rock_2 = _spawn_step_rock("RockStep2", _markers.get("rock_step_2_spawn", Vector3(25.8, 0.05, 0.0)), t2, Vector3(1.4, 1.20, 1.65))

	GameState.set_objective(
		"Mover 2 Pedras para fazer degraus",
		"Push 2 Rocks into stair steps",
		[
			{"id": "rock_1", "icon": "box", "done": false},
			{"id": "rock_2", "icon": "box", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep4_dialogue("creek_cleanup_complete"))


func _spawn_step_rock(node_name: String, spawn_pos: Vector3, tgt_pos: Vector3, sz: Vector3) -> CharacterBody3D:
	var rock := PUSHABLE_SCRIPT.new()
	rock.name = node_name
	rock.position = spawn_pos
	rock.set("object_id", node_name.to_lower())
	rock.set("requires_teamwork", false)
	rock.set("push_speed", 2.9)
	rock.set("box_size", sz)
	rock.set("bounds_min_x", 22.5)
	rock.set("bounds_max_x", 29.2)
	rock.set("bounds_min_z", -1.4)
	rock.set("bounds_max_z", 1.4)
	rock.set("has_target", true)
	rock.set("target_position", tgt_pos)
	rock.set("target_radius", 1.55)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mesh.mesh = box
	mesh.position = Vector3(0.0, sz.y * 0.5, 0.0)
	mesh.material_override = BACKDROP_SCRIPT.make_textured_floor_material("stone")
	rock.add_child(mesh)

	rock.connect("reached_target", _on_rock_step_placed.bind(rock, tgt_pos))
	_dynamic_props.add_child(rock)
	return rock


func _on_rock_step_placed(_obj_id: String, rock: CharacterBody3D, tgt_pos: Vector3) -> void:
	if current_stage != Stage.STAGE_5_STONE_STEPS:
		return
	if rock.get("locked"):
		return
	rock.set("locked", true)
	rock.global_position = Vector3(tgt_pos.x, 0.0, tgt_pos.z)
	AudioManager.play_sfx("sparkle")
	_rocks_placed += 1

	if rock == _rock_1:
		GameState.mark_objective_item("rock_1")
		if is_instance_valid(_rock_ring_1):
			_rock_ring_1.visible = false
	else:
		GameState.mark_objective_item("rock_2")
		if is_instance_valid(_rock_ring_2):
			_rock_ring_2.visible = false

	if _rocks_placed >= 2:
		_enter_stage_6_giant_boulder()


func _enter_stage_6_giant_boulder() -> void:
	current_stage = Stage.STAGE_6_GIANT_BOULDER
	_boulder_cleared = false
	_boulder_teamwork_spoken = false
	_boulder_spawn = _markers.get("boulder_spawn", Vector3(33.5, 1.65, 0.0))

	# Prepare dig mound underneath boulder (hidden/disabled until boulder moves)
	_dig_mound_node = _build_dig_mound_visual()
	_dig_mound_node.position = _markers.get("dig_spot", Vector3(33.7, 1.66, 0.0))
	_dig_mound_node.visible = false
	_dynamic_props.add_child(_dig_mound_node)

	_dig_interactable = INTERACTABLE_SCRIPT.new()
	_dig_interactable.name = "DigSpotInteractable"
	_dig_interactable.position = Vector3(0.0, 0.3, 0.0)
	_dig_interactable.set("interact_id", "dig_power_bloke")
	_dig_interactable.set("action_kind", "use")
	_dig_interactable.set("prompt_pt", "Cavar com a Pá!")
	_dig_interactable.set("prompt_en", "Dig with Shovel!")
	_dig_interactable.set("show_objective_arrow", false)
	_dig_interactable.set("auto_pickup", false)
	_dig_interactable.set("one_shot", true)
	_dig_interactable.set("indicator_height", 1.45)
	_dig_interactable.set("trigger_radius", 1.55)
	_dig_interactable.call("set_enabled", false)
	_dig_interactable.connect("interacted", _on_power_bloke_dug)
	_dig_mound_node.add_child(_dig_interactable)

	# Giant Boulder requiring teamwork!
	_giant_boulder = PUSHABLE_SCRIPT.new()
	_giant_boulder.name = "GiantBoulder"
	_giant_boulder.position = _boulder_spawn
	_giant_boulder.set("object_id", "giant_boulder")
	_giant_boulder.set("requires_teamwork", true)
	_giant_boulder.set("push_speed", 2.3)
	_giant_boulder.set("box_size", Vector3(1.85, 1.65, 1.85))
	_giant_boulder.set("bounds_min_x", 30.8)
	_giant_boulder.set("bounds_max_x", 40.5)
	_giant_boulder.set("bounds_min_z", -1.3)
	_giant_boulder.set("bounds_max_z", 1.3)
	_giant_boulder.add_child(_build_boulder_mesh())
	_giant_boulder.connect("teamwork_needed", _on_boulder_teamwork_needed)
	_giant_boulder.connect("pushed", _on_boulder_pushed)
	_dynamic_props.add_child(_giant_boulder)

	GameState.set_objective(
		"Empurrar a Pedra Gigante em equipe!",
		"Push the Giant Boulder together!",
		[{"id": "push_boulder", "icon": "teamwork", "done": false}]
	)
	_play_dialogue_sequence(_get_ep4_dialogue("creek_stone_steps_done"))


func _on_boulder_teamwork_needed(_by_player: Node) -> void:
	AudioManager.play_sfx("oops")
	_play_dialogue_sequence(_get_ep4_dialogue("creek_boulder_too_heavy"))


func _on_boulder_pushed(_by_player: Node, _dir: Vector3) -> void:
	if not _boulder_teamwork_spoken:
		_boulder_teamwork_spoken = true
		_play_dialogue_sequence(_get_ep4_dialogue("creek_boulder_teamwork"))


func _enter_stage_7_dig_power_bloke() -> void:
	current_stage = Stage.STAGE_7_DIG_POWER_BLOKE
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("push_boulder")

	if is_instance_valid(_dig_mound_node):
		_dig_mound_node.visible = true
	if is_instance_valid(_dig_interactable):
		_dig_interactable.call("set_enabled", true)
		_dig_interactable.call("set_objective_arrow", true)

	GameState.set_objective(
		"Cavar o Tesouro com a Pá!",
		"Dig up the Treasure with Shovel!",
		[{"id": "dig_treasure", "icon": "star", "done": false}]
	)
	_play_dialogue_sequence(_get_ep4_dialogue("creek_boulder_cleared"))


func _on_power_bloke_dug(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_7_DIG_POWER_BLOKE:
		return
	current_stage = Stage.STAGE_8_FINALE
	GameState.mark_objective_item("dig_treasure")
	AudioManager.play_sfx("fanfare")
	AudioManager.play_sfx("sparkle")
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.22)
	_trigger_burst(_markers.get("dig_spot", Vector3(33.7, 1.66, 0.2)) + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.88, 0.28))

	_power_bloke_visual = _build_power_bloke_mesh()
	_power_bloke_visual.position = _markers.get("dig_spot", Vector3(33.7, 1.66, 0.2)) + Vector3(0.0, 0.25, 0.0)
	_dynamic_props.add_child(_power_bloke_visual)

	var chilli := FAMILY_NPC_SCRIPT.new()
	chilli.name = "ChilliFinaleNPC"
	chilli.position = _markers.get("chilli_creek_pos", Vector3(36.8, 1.66, -0.9))
	chilli.set("character_id", "chilli")
	chilli.set("display_name_pt", "Mamãe")
	chilli.set("display_name_en", "Mum")
	chilli.set("wander_radius", 1.2)
	var chilli_lines: Array[Dictionary] = [
		{"speaker": "Chilli", "pt": "O verdadeiro tesouro são as memórias que criamos juntos!", "en": "The real treasure is the memories we made together!"},
	]
	chilli.set("dialogue_lines", chilli_lines)
	_dynamic_props.add_child(chilli)
	_chilli_npc = chilli
	var chilli_vis := chilli.get_node_or_null("CharacterVisual")
	if chilli_vis != null and chilli_vis.has_method("show_emote"):
		chilli_vis.call("show_emote", "heart", 3.5)

	GameState.unlock_location("beach")
	GameState.unlock_sticker("power_bloke")
	GameState.complete_episode("ep4_treasure", "magic_xylophone")
	SaveSync.sync_with_cloud()

	var end_lines: Array = []
	end_lines.append_array(_get_ep4_dialogue("power_bloke_reveal"))
	end_lines.append_array(_get_ep4_dialogue("chilli_treasure_memories"))
	_play_dialogue_sequence(end_lines, Callable(self, "_finish_episode_4"))
	_finish_timer = 17.5


func _finish_episode_4() -> void:
	if current_stage == Stage.COMPLETED:
		return
	current_stage = Stage.COMPLETED
	SceneRouter.goto_episode_complete("ep4_treasure", "magic_xylophone")


func _tick_ambient_animations(delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001

	if _water_material != null:
		_water_material.albedo_color = _water_material.albedo_color.lerp(_water_target_color, clampf(delta * 2.5, 0.0, 1.0))

	for i in _stepping_stones.size():
		var st: Node3D = _stepping_stones[i]
		if is_instance_valid(st):
			st.position.y = 0.08 + sin(t * 2.2 + float(i) * 1.4) * 0.035

	if is_instance_valid(_mosquito_swarm):
		_mosquito_swarm.rotation.y += delta * 3.4
		for idx in _mosquito_swarm.get_child_count():
			var m := _mosquito_swarm.get_child(idx)
			if m is Node3D:
				m.position.y = sin(t * 7.5 + float(idx)) * 0.16

	if is_instance_valid(_power_bloke_visual):
		_power_bloke_visual.rotation.y += delta * 1.6
		_power_bloke_visual.position.y = 1.95 + sin(t * 3.2) * 0.10


func _tick_stage_logic(delta: float) -> void:
	# Cozy camp-bed rebound physics (authentic Episode 4 bounce without Mario springs)
	if is_instance_valid(_player) and _bed_bounce_cooldown <= 0.0 and _player.velocity.y <= 0.5:
		var pp := _player.global_position
		for bed_key in ["bed_a", "bed_b"]:
			var bed_pos: Vector3 = _markers.get(bed_key, Vector3(-9.4, 0.56, 0.0 if bed_key == "bed_a" else -2.0))
			if absf(pp.x - bed_pos.x) < 1.15 and absf(pp.z - bed_pos.z) < 0.85 and pp.y >= bed_pos.y - 0.15 and pp.y <= bed_pos.y + 0.55:
				_bed_bounce_cooldown = 0.30
				_player.global_position.y = maxf(pp.y + 0.12, bed_pos.y + 0.20)
				_player.velocity.y = 14.8
				_player.move_and_slide()
				var pvis := _player.get_node_or_null("CharacterVisual")
				if pvis != null and pvis.has_method("trigger_jump_squash"):
					pvis.call("trigger_jump_squash")
				AudioManager.play_sfx("jump")
				break

	if is_instance_valid(_player) and _player.global_position.y < -0.22:
		var px := _player.global_position.x
		if px > -6.5 and px < 7.2:
			AudioManager.play_sfx("drop")
			if px < 0.5:
				_player.global_position = _markers.get("creek_bank_west", Vector3(-7.4, 0.35, 0.0))
			else:
				_player.global_position = _markers.get("creek_bank_east", Vector3(7.6, 0.35, 0.0))
			_player.velocity = Vector3.ZERO

	if current_stage == Stage.STAGE_3_CROSSING_AND_MOSQUITO and not _crossed_creek and is_instance_valid(_player):
		if _player.global_position.x >= 6.8:
			_crossed_creek = true
			AudioManager.play_sfx("sparkle")
			GameState.mark_objective_item("cross_creek")
			_play_dialogue_sequence(_get_ep4_dialogue("creek_mosquito_help"))

	elif current_stage == Stage.STAGE_6_GIANT_BOULDER and not _boulder_cleared and is_instance_valid(_giant_boulder):
		if _giant_boulder.global_position.distance_to(_boulder_spawn) >= 1.85:
			_boulder_cleared = true
			_enter_stage_7_dig_power_bloke()

	elif current_stage == Stage.STAGE_8_FINALE and _finish_timer > 0.0:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finish_episode_4()


# ==============================================================================
# FREE-ROAM MODE (12 creek collectibles)
# ==============================================================================

func _start_free_roam_mode() -> void:
	current_stage = Stage.FREE_ROAM
	_player.global_position = _markers.get("free_roam_spawn", Vector3(12.0, 0.25, 0.0))
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	# Crystal-blue creek water and stone steps already placed for exploration
	_water_target_color = Color(0.95, 1.0, 1.0, 0.84)
	if _water_material != null:
		_water_material.albedo_color = _water_target_color

	_spawn_granddad_mort(_markers.get("mort_porch_pos", Vector3(-18.6, 0.2, -1.45)))
	if is_instance_valid(_mort_node):
		_mort_node.set("wander_radius", 1.6)
	_spawn_bandit_npc(Vector3(12.8, 0.2, -1.55))
	_spawn_sibling_npc(Vector3(10.5, 0.2, -1.50))
	_spawn_step_rock("FreeRoamStep1", _markers.get("rock_step_1_target", Vector3(27.2, 0.0, 0.0)), Vector3.ZERO, Vector3(1.4, 0.65, 1.65)).set("locked", true)
	_spawn_step_rock("FreeRoamStep2", _markers.get("rock_step_2_target", Vector3(28.7, 0.0, 0.0)), Vector3.ZERO, Vector3(1.4, 1.20, 1.65)).set("locked", true)

	_spawn_free_roam_collectibles()
	_play_dialogue_sequence(_get_ep4_dialogue("free_roam_intro"))
	_update_free_roam_objective()


func _spawn_free_roam_collectibles() -> void:
	_free_roam_remaining = 0
	var spots := {
		"books": [Vector3(-20.5, 0.2, 0.0), Vector3(9.8, 0.2, 0.0), Vector3(31.5, 1.75, 0.0)],
		"toys": [Vector3(-16.6, 1.55, 0.0), Vector3(16.8, 0.2, 0.0), Vector3(35.8, 1.75, 0.0)],
		"nature": [Vector3(-2.1, 0.45, 0.0), Vector3(21.2, 0.2, 0.0), Vector3(38.5, 1.75, 0.0)],
		"popsicles": [Vector3(-9.4, 2.75, 0.0), Vector3(13.5, 0.2, 0.0), Vector3(33.7, 1.75, 0.0)],
	}

	for ctype in spots.keys():
		var existing := int(GameState.collectibles.get("creek_%s" % ctype, 0))
		var coords: Array = spots[ctype]
		for idx in range(coords.size()):
			if idx < existing:
				continue
			var item: Area3D = COLLECTIBLE_SCRIPT.new()
			item.name = "Collectible_creek_%s_%d" % [ctype, idx]
			item.position = coords[idx]
			item.call("setup", "creek", ctype, idx)
			item.connect("collected", _on_free_roam_collectible_picked)
			_dynamic_props.add_child(item)
			_free_roam_remaining += 1


func _on_free_roam_collectible_picked(_loc: String, ctype: String, _idx: int) -> void:
	_free_roam_remaining = maxi(0, _free_roam_remaining - 1)
	_set_player_carried_item("flower" if ctype == "nature" else "generic", 2.8)
	var lines_map: Dictionary = _dialogues.get("episode_4", {}).get("collectible_lines", {})
	if lines_map.has(ctype):
		_play_dialogue_sequence([lines_map[ctype]])
	SaveSync.sync_with_cloud()
	_update_free_roam_objective()


func _update_free_roam_objective() -> void:
	var items: Array = []
	for t in ["books", "toys", "nature", "popsicles"]:
		var count := int(GameState.collectibles.get("creek_" + t, 0))
		items.append({"id": "creek_" + t, "icon": t, "done": count >= 3})
	GameState.set_objective(
		"Riacho (Modo Livre): %d restantes" % _free_roam_remaining,
		"The Creek (Free Roam): %d left" % _free_roam_remaining,
		items
	)


# ==============================================================================
# DIALOGUE QUEUE & PROCEDURAL PROPS
# ==============================================================================

func _get_ep4_dialogue(key: String) -> Array:
	var ep4: Dictionary = _dialogues.get("episode_4", {})
	var arr: Variant = ep4.get(key, [])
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


func _build_xylophone_prop() -> Node3D:
	var root := Node3D.new()
	root.name = "MagicXylophoneProp"
	_add_box(root, Vector3(0.0, 0.24, 0.0), Vector3(1.4, 0.48, 0.62), Color(0.68, 0.48, 0.28))
	var colors := [
		Color(0.95, 0.26, 0.26),
		Color(0.98, 0.58, 0.20),
		Color(0.99, 0.85, 0.20),
		Color(0.32, 0.78, 0.36),
		Color(0.24, 0.64, 0.94),
		Color(0.62, 0.40, 0.88),
	]
	for i in colors.size():
		var x_off := -0.50 + float(i) * 0.20
		var bar_len := 0.56 - float(i) * 0.03
		_add_box(root, Vector3(x_off, 0.52, 0.0), Vector3(0.15, 0.06, bar_len), colors[i])
	# Golden mallet resting beside bars
	_add_box(root, Vector3(0.15, 0.60, 0.26), Vector3(0.45, 0.04, 0.04), Color(0.88, 0.72, 0.45))
	_add_sphere(root, Vector3(0.38, 0.60, 0.26), 0.07, Color(0.99, 0.85, 0.22))
	return root


func _build_stool_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "StoolVisual"
	_add_box(root, Vector3(0.0, 0.72, 0.0), Vector3(0.96, 0.14, 0.96), Color(0.88, 0.54, 0.24))
	for lx in [-0.36, 0.36]:
		for lz in [-0.36, 0.36]:
			_add_box(root, Vector3(lx, 0.34, lz), Vector3(0.14, 0.68, 0.14), Color(0.62, 0.42, 0.25))
	return root


func _build_supply_mesh(supply_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "SupplyMesh_" + supply_id
	match supply_id:
		"garbage_bags":
			_add_box(root, Vector3(0.0, 0.22, 0.0), Vector3(0.42, 0.38, 0.30), Color(0.22, 0.62, 0.88))
			_add_box(root, Vector3(0.0, 0.42, 0.0), Vector3(0.18, 0.10, 0.18), Color(0.96, 0.82, 0.22))
		"shovel":
			var handle := _add_box(root, Vector3(0.0, 0.36, 0.0), Vector3(0.07, 0.66, 0.07), Color(0.76, 0.54, 0.30))
			handle.rotation.z = 0.25
			_add_box(root, Vector3(0.08, 0.10, 0.0), Vector3(0.26, 0.24, 0.08), Color(0.76, 0.80, 0.86))
			_add_box(root, Vector3(-0.08, 0.68, 0.0), Vector3(0.18, 0.08, 0.08), Color(0.92, 0.30, 0.28))
		"bug_spray":
			_add_cylinder(root, Vector3(0.0, 0.24, 0.0), 0.14, 0.42, Color(0.24, 0.78, 0.48))
			_add_cylinder(root, Vector3(0.0, 0.49, 0.0), 0.08, 0.12, Color(0.98, 0.82, 0.22))
	return root


func _build_bandit_bag_prop() -> Node3D:
	var root := Node3D.new()
	root.name = "BanditGarbageBag"
	_add_sphere(root, Vector3(0.45, 0.32, 0.25), 0.28, Color(0.16, 0.22, 0.32))
	_add_cylinder(root, Vector3(0.45, 0.56, 0.25), 0.18, 0.10, Color(0.95, 0.82, 0.25))
	return root


func _build_mosquito_swarm() -> Node3D:
	var root := Node3D.new()
	root.name = "MosquitoSwarm"
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var r := 0.75 + float(i % 2) * 0.25
		var bug := _add_sphere(root, Vector3(cos(ang) * r, 0.0, sin(ang) * r), 0.08, Color(0.18, 0.16, 0.22))
		_add_box(bug, Vector3(0.0, 0.06, 0.0), Vector3(0.18, 0.02, 0.08), Color(0.88, 0.92, 0.98))
	return root


func _build_rubbish_mesh(idx: int) -> Node3D:
	var root := Node3D.new()
	root.name = "RubbishVisual_%d" % idx
	var colors := [
		Color(0.84, 0.28, 0.26),
		Color(0.32, 0.72, 0.92),
		Color(0.52, 0.36, 0.22),
		Color(0.94, 0.78, 0.24),
		Color(0.92, 0.92, 0.96),
	]
	var col: Color = colors[idx % colors.size()]
	if idx % 2 == 0:
		_add_cylinder(root, Vector3(0.0, 0.22, 0.0), 0.16, 0.34, col)
	else:
		_add_box(root, Vector3(0.0, 0.20, 0.0), Vector3(0.34, 0.28, 0.24), col)
	return root


func _build_target_ring(pos: Vector3) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.92
	cyl.bottom_radius = 0.92
	cyl.height = 0.04
	ring.mesh = cyl
	ring.position = Vector3(pos.x, 0.03, pos.z)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.20, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	return ring


func _build_boulder_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "BoulderVisual"
	_add_sphere(root, Vector3(0.0, 0.82, 0.0), 0.95, Color(0.54, 0.52, 0.48))
	_add_sphere(root, Vector3(-0.35, 0.65, 0.25), 0.58, Color(0.48, 0.46, 0.42))
	_add_sphere(root, Vector3(0.42, 0.62, -0.20), 0.54, Color(0.60, 0.58, 0.53))
	return root


func _build_dig_mound_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "DigMound"
	_add_cylinder(root, Vector3(0.0, 0.06, 0.0), 0.85, 0.12, Color(0.68, 0.48, 0.26))
	var x1 := _add_box(root, Vector3(0.0, 0.14, 0.0), Vector3(0.95, 0.05, 0.18), Color(0.98, 0.24, 0.20))
	x1.rotation.y = deg_to_rad(45.0)
	var x2 := _add_box(root, Vector3(0.0, 0.14, 0.0), Vector3(0.95, 0.05, 0.18), Color(0.98, 0.24, 0.20))
	x2.rotation.y = deg_to_rad(-45.0)
	return root


func _build_power_bloke_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "PowerBlokeFigure"
	# Iconic retro hero action figure
	_add_box(root, Vector3(0.0, 0.36, 0.0), Vector3(0.32, 0.40, 0.20), Color(0.18, 0.46, 0.90))
	_add_box(root, Vector3(0.0, 0.24, 0.0), Vector3(0.34, 0.08, 0.22), Color(0.98, 0.82, 0.18))
	_add_box(root, Vector3(0.0, 0.36, -0.14), Vector3(0.34, 0.42, 0.04), Color(0.92, 0.20, 0.22))
	_add_sphere(root, Vector3(0.0, 0.68, 0.0), 0.16, Color(0.96, 0.80, 0.62))
	_add_box(root, Vector3(0.0, 0.78, 0.0), Vector3(0.24, 0.12, 0.22), Color(0.98, 0.82, 0.18))
	return root


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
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
	return m


func _add_sphere(parent: Node3D, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	m.mesh = sph
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.76
	m.material_override = mat
	parent.add_child(m)
	return m


func _add_cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	m.mesh = cyl
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	m.material_override = mat
	parent.add_child(m)
	return m


func _create_burst_particles() -> void:
	_burst_particles = CPUParticles3D.new()
	_burst_particles.name = "SparkleBurst"
	_burst_particles.emitting = false
	_burst_particles.one_shot = true
	_burst_particles.amount = 18
	_burst_particles.lifetime = 0.65
	_burst_particles.explosiveness = 0.9
	var quad := SphereMesh.new()
	quad.radius = 0.08
	quad.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.35)
	quad.material = mat
	_burst_particles.mesh = quad
	_burst_particles.direction = Vector3(0.0, 1.0, 0.0)
	_burst_particles.spread = 85.0
	_burst_particles.initial_velocity_min = 2.2
	_burst_particles.initial_velocity_max = 4.4
	_burst_particles.gravity = Vector3(0.0, -5.0, 0.0)
	_dynamic_props.add_child(_burst_particles)


func _trigger_burst(pos: Vector3, col: Color) -> void:
	if not is_instance_valid(_burst_particles):
		return
	_burst_particles.global_position = pos
	if _burst_particles.mesh != null and _burst_particles.mesh.material is StandardMaterial3D:
		(_burst_particles.mesh.material as StandardMaterial3D).albedo_color = col
	_burst_particles.restart()
	_burst_particles.emitting = true
