extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_ep2.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const BUILDER_SCRIPT := preload("res://scripts/episodes/playground_builder.gd")
const COLLECTIBLE_SCRIPT := preload("res://scripts/episodes/collectible_item.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

const DRESSUP_HATS := [
	{"id": "princess_tiara", "pt": "Coroa de Princesa", "en": "Princess Tiara", "color": Color(0.97, 0.82, 0.27)},
	{"id": "floral_hat", "pt": "Chapéu Floral", "en": "Floral Hat", "color": Color(0.95, 0.55, 0.70)},
	{"id": "wizard_cone", "pt": "Chapéu de Mago", "en": "Wizard Cone", "color": Color(0.48, 0.39, 0.85)},
	{"id": "camo_hat", "pt": "Chapéu Camuflado", "en": "Camo Hat", "color": Color(0.36, 0.62, 0.38)},
	{"id": "bonnet", "pt": "Touca de Bebê", "en": "Baby Bonnet", "color": Color(0.62, 0.85, 0.96)},
]

enum Stage {
	FREE_ROAM,
	STAGE_1_SLIDE_HILL,
	STAGE_2_GROUND_IS_LAVA,
	STAGE_3_DRESS_UP_BOX,
	STAGE_4_RESCUE_MUFFIN,
	STAGE_5_REWARD,
	COMPLETED,
}

var current_stage: Stage = Stage.STAGE_1_SLIDE_HILL
var _dialogues: Dictionary = {}
var _markers: Dictionary = {}
var _spring_frog_pads: Array[Dictionary] = []
var _lava_visuals: Array[MeshInstance3D] = []
var _lava_area: Area3D = null
var _lava_particles: CPUParticles3D = null
var _sparkle_burst: CPUParticles3D = null

var _builder: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _dynamic_props: Node3D

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _dialogue_done_cb: Callable = Callable()

# Stage 1 state
var _hill_climbed: bool = false
var _piggyback_interactable: Area3D
var _cam_look_target: Node3D = null

# Stage 2 state
var _dressup_items: Dictionary = {}
var _collected_dressup: Array[String] = []
var _frog_cooldown: float = 0.0
var _first_frog_bounce_spoken: bool = false
var _lava_reset_cooldown: float = 0.0
var _lava_pulse_time: float = 0.0

# Stage 3 state
var _dressup_box_interactable: Area3D
var _hat_equipped_this_visit: bool = false
var _dressup_modal_layer: CanvasLayer = null
var _dressup_title_label: Label = null
var _dressup_ready_btn: Button = null
var _dressup_hat_buttons: Array[Dictionary] = []

# Stage 4 & 5 state
var _stripe_npc: CharacterBody3D
var _muffin_npc: CharacterBody3D
var _sister_npc: CharacterBody3D
var _rescue_interactable: Area3D
var _finish_timer: float = -1.0

# Free-Roam state
var _free_roam_remaining: int = 0


func _ready() -> void:
	_load_dialogues()
	_ensure_scene_nodes()
	_mount_hud_overlay()

	var layout: Dictionary = _builder.call("build_playground")
	_markers = layout.get("markers", {})
	_spring_frog_pads = layout.get("spring_frog_pads", [])
	_lava_visuals = layout.get("lava_visuals", [])
	_lava_area = layout.get("lava_area", null)
	_lava_particles = layout.get("lava_particles", null)

	_configure_player_and_camera()
	_build_sparkle_burst()
	_build_dressup_modal()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("playground")

	var is_story := _consume_start_mode()
	if is_story:
		_start_story_mode()
	else:
		_start_free_roam_mode()


func _process(delta: float) -> void:
	_tick_dialogue_queue(delta)
	_tick_stage_logic(delta)


func _physics_process(delta: float) -> void:
	if _frog_cooldown > 0.0:
		_frog_cooldown -= delta
	if _lava_reset_cooldown > 0.0:
		_lava_reset_cooldown -= delta

	_check_spring_frog_pads()
	_check_lava_hazard()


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
	_builder = get_node_or_null("PlaygroundBuilder")
	if _builder == null:
		_builder = Node3D.new()
		_builder.name = "PlaygroundBuilder"
		_builder.set_script(BUILDER_SCRIPT)
		add_child(_builder)
	elif _builder.get_script() == null:
		_builder.set_script(BUILDER_SCRIPT)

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

	var leftover_comp := get_node_or_null("Companion")
	if leftover_comp != null:
		leftover_comp.queue_free()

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
	_player.set("bounds_max", Vector3(33.8, 14.0, 2.55))
	_camera.set("target_path", _camera.get_path_to(_player))
	_camera.set("offset", Vector3(0.0, 3.8, 9.0))
	_camera.set("pitch_degrees", -16.0)
	if _camera.has_method("set_room_bounds"):
		_camera.call("set_room_bounds", Vector3(-20.0, 2.2, 7.0), Vector3(30.0, 12.0, 14.0))


func _consume_start_mode() -> bool:
	var loc_params: Dictionary = SceneRouter.pending_location_params.duplicate()
	var title_card: Dictionary = SceneRouter.pending_title_card.duplicate()
	SceneRouter.pending_location_params.clear()
	SceneRouter.pending_title_card.clear()

	var start_ep := str(loc_params.get("start_episode", ""))
	var loc_id := str(loc_params.get("location_id", ""))
	var title_ep := str(title_card.get("ep_id", ""))

	if start_ep == "ep2_rescue" or title_ep == "ep2_rescue":
		return true
	if not loc_id.is_empty():
		return false
	return not GameState.completed_episodes.has("ep2_rescue")


# ==============================================================================
# STORY MODE — 4-STAGE EPISODE 2 STATE MACHINE
# ==============================================================================

func _start_story_mode() -> void:
	_player.global_position = _markers.get("player_spawn", Vector3(-20.4, 0.25, 0.3))
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	_spawn_castle_npcs()
	_spawn_sister_npc(_markers.get("sister_hill", Vector3(-21.8, 0.25, -1.25)))
	_spawn_piggyback_interactable()
	_spawn_dressup_box_interactable(false)
	_spawn_rescue_interactable(false)
	_enter_stage_1_slide_hill()


func _enter_stage_1_slide_hill() -> void:
	current_stage = Stage.STAGE_1_SLIDE_HILL
	_hill_climbed = false
	GameState.set_objective(
		"Subir o Morro do Escorregador e Espiar",
		"Climb Slide Hill & Piggyback Scan",
		[
			{"id": "climb_hill", "icon": "hill", "done": false},
			{"id": "piggyback_scan", "icon": "binoculars", "done": false},
		]
	)
	_play_dialogue_sequence(_get_ep2_dialogue("playground_intro"))


func _spawn_castle_npcs() -> void:
	# Living Uncle Stripe FamilyNPC on Castle Fort Tower
	_stripe_npc = FAMILY_NPC_SCRIPT.new()
	_stripe_npc.name = "UncleStripeNPC"
	_stripe_npc.set("character_id", "bandit")
	_stripe_npc.set("display_name_pt", "Tio Stripe")
	_stripe_npc.set("display_name_en", "Uncle Stripe")
	_stripe_npc.set("wander_radius", 0.65)
	_stripe_npc.set("move_speed", 1.8)
	_stripe_npc.position = _markers.get("stripe_tower", Vector3(28.9, 4.05, -1.1))
	_stripe_npc.set("dialogue_lines", _build_stripe_banter())
	_stripe_npc.set("hint_provider", Callable(self, "_get_stripe_stage_hint"))
	_stripe_npc.connect("talked", _on_family_npc_talked)
	_dynamic_props.add_child(_stripe_npc)
	_stripe_npc.call("move_to_anchor", _markers.get("stripe_tower", Vector3(28.9, 4.05, -1.1)))

	# Living Princess Muffin FamilyNPC on Castle Fort Tower (wearing Princess Tiara!)
	_muffin_npc = FAMILY_NPC_SCRIPT.new()
	_muffin_npc.name = "PrincessMuffinNPC"
	_muffin_npc.set("character_id", "muffin")
	_muffin_npc.set("display_name_pt", "Princesa Muffin")
	_muffin_npc.set("display_name_en", "Princess Muffin")
	_muffin_npc.set("wander_radius", 0.65)
	_muffin_npc.set("move_speed", 1.8)
	_muffin_npc.position = _markers.get("muffin_tower", Vector3(27.1, 4.05, -0.9))
	_muffin_npc.set("dialogue_lines", _build_muffin_banter())
	_muffin_npc.connect("talked", _on_muffin_talked)
	_dynamic_props.add_child(_muffin_npc)
	_muffin_npc.call("move_to_anchor", _markers.get("muffin_tower", Vector3(27.1, 4.05, -0.9)))
	_keep_muffin_tiara()
	if not GameState.state_changed.is_connected(_keep_muffin_tiara):
		GameState.state_changed.connect(_keep_muffin_tiara)


func _spawn_sister_npc(anchor_pos: Vector3) -> void:
	var sis_id := "bingo" if GameState.active_character != "bingo" else "bluey"
	var sis_name := "Bingo" if sis_id == "bingo" else "Bluey"
	_sister_npc = FAMILY_NPC_SCRIPT.new()
	_sister_npc.name = "SisterNPC"
	_sister_npc.set("character_id", sis_id)
	_sister_npc.set("display_name_pt", sis_name)
	_sister_npc.set("display_name_en", sis_name)
	_sister_npc.set("wander_radius", 1.1)
	_sister_npc.set("move_speed", 2.2)
	_sister_npc.position = anchor_pos
	_sister_npc.set("dialogue_lines", [
		{"speaker": sis_name, "pt": "Uhuu! Pule nos sapinhos de mola do parquinho!", "en": "Woohoo! Bounce on the playground spring-rider frogs!"},
		{"speaker": sis_name, "pt": "O chão virou lava! Vamos resgatar a Princesa Muffin!", "en": "The ground is lava! Let's rescue Princess Muffin!"},
	])
	_sister_npc.set("hint_provider", Callable(self, "_get_stripe_stage_hint"))
	_sister_npc.connect("talked", _on_family_npc_talked)
	_dynamic_props.add_child(_sister_npc)
	_sister_npc.call("move_to_anchor", anchor_pos)
	if not GameState.active_character_changed.is_connected(_on_active_char_changed_for_sister):
		GameState.active_character_changed.connect(_on_active_char_changed_for_sister)


func _on_active_char_changed_for_sister(new_char: String) -> void:
	if not is_instance_valid(_sister_npc):
		return
	var sis_id := "bingo" if new_char != "bingo" else "bluey"
	var sis_name := "Bingo" if sis_id == "bingo" else "Bluey"
	if _sister_npc.has_method("set_character_identity"):
		_sister_npc.call("set_character_identity", sis_id, sis_name, sis_name)


func _on_family_npc_talked(_npc_id: String, _by_player: Node) -> void:
	if is_instance_valid(_player) and _player.has_method("set_carried_item") and not str(_player.get("carried_item")).is_empty():
		_player.call("set_carried_item", "")


func _keep_muffin_tiara() -> void:
	if is_instance_valid(_muffin_npc):
		var vis := _muffin_npc.get_node_or_null("CharacterVisual")
		if vis != null and vis.has_method("set_hat"):
			vis.call("set_hat", "princess_tiara")


func _build_stripe_banter() -> Array[Dictionary]:
	return [
		{"speaker": "Stripe", "pt": "Ufa! Ainda bem que vocês usaram os sapinhos de mola para chegar aqui!", "en": "Phew! Good thing you used the spring-rider frogs to get up here!"},
		{"speaker": "Stripe", "pt": "A Princesa Muffin insiste que o Forte do Castelo é o palácio dela!", "en": "Princess Muffin insists the Castle Fort is her royal palace!"},
		{"speaker": "Stripe", "pt": "O segundo pedaço do mapa do tesouro está bem guardado comigo!", "en": "The second piece of the treasure map is safe right here with me!"},
	]


func _build_muffin_banter() -> Array[Dictionary]:
	return [
		{"speaker": "Muffin", "pt": "EU SOU A PRINCESA MUFFIN! Olha a minha coroa brilhante!", "en": "I AM PRINCESS MUFFIN! Look at my sparkly tiara!"},
		{"speaker": "Muffin", "pt": "Todo o chão do parquinho virou LAVA mágica!", "en": "The whole playground floor turned into magic LAVA!"},
		{"speaker": "Muffin", "pt": "Adoro o Baú de Fantasias! Qual chapéu você escolheu?", "en": "I love the Dress-Up Box! Which hat did you pick?"},
	]


func _get_stripe_stage_hint() -> Dictionary:
	match current_stage:
		Stage.STAGE_2_GROUND_IS_LAVA:
			return {"speaker": "Stripe", "pt": "Peguem as 3 fantasias na zona da lava usando os sapinhos de mola!", "en": "Grab the 3 dress-up items in the lava zone using the spring frogs!"}
		Stage.STAGE_3_DRESS_UP_BOX:
			return {"speaker": "Stripe", "pt": "Passem no Baú de Fantasias para escolher um chapéu incrível!", "en": "Stop by the Dress-Up Box to pick an awesome hat!"}
		Stage.STAGE_4_RESCUE_MUFFIN:
			return {"speaker": "Stripe", "pt": "Chegaram! Agora interajam com a Princesa Muffin para completar o resgate!", "en": "You made it! Now interact with Princess Muffin to complete the rescue!"}
	return {}


func _on_muffin_talked(_npc_id: String, by_player: Node) -> void:
	if current_stage == Stage.STAGE_4_RESCUE_MUFFIN:
		_on_rescue_muffin_interacted(by_player)


func _spawn_piggyback_interactable() -> void:
	_piggyback_interactable = INTERACTABLE_SCRIPT.new()
	_piggyback_interactable.name = "PiggybackScan"
	_piggyback_interactable.position = _markers.get("piggyback_spot", Vector3(-12.4, 2.85, 0.0))
	_piggyback_interactable.set("interact_id", "piggyback_scan")
	_piggyback_interactable.set("action_kind", "use")
	_piggyback_interactable.set("prompt_pt", "Fazer Cavalinho")
	_piggyback_interactable.set("prompt_en", "Piggyback Scan")
	_piggyback_interactable.set("show_objective_arrow", true)
	_piggyback_interactable.set("one_shot", true)
	_piggyback_interactable.set("indicator_height", 1.7)
	_piggyback_interactable.set("trigger_radius", 1.7)
	_piggyback_interactable.connect("interacted", _on_piggyback_scan_interacted)
	_dynamic_props.add_child(_piggyback_interactable)


func _on_piggyback_scan_interacted(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_1_SLIDE_HILL:
		return
	AudioManager.play_sfx("sparkle")
	GameState.mark_objective_item("climb_hill")
	GameState.mark_objective_item("piggyback_scan")
	_show_player_emote("alert", 2.0)
	_show_npc_emote(_muffin_npc, "alert", 3.0)
	_show_npc_emote(_stripe_npc, "alert", 3.0)

	# Pan camera briefly toward the Castle Fort to spotlight Uncle Stripe & Muffin!
	if _cam_look_target == null:
		_cam_look_target = Node3D.new()
		_cam_look_target.name = "CameraLookPan"
		_dynamic_props.add_child(_cam_look_target)
	_cam_look_target.global_position = Vector3(25.5, 4.4, 0.0)
	_camera.set("target_path", _camera.get_path_to(_cam_look_target))
	_player.set("movement_locked", true)

	_play_dialogue_sequence(_get_ep2_dialogue("piggyback_scan"), Callable(self, "_finish_piggyback_scan"))


func _finish_piggyback_scan() -> void:
	_player.set("movement_locked", false)
	_camera.set("target_path", _camera.get_path_to(_player))
	_enter_stage_2_ground_is_lava()


func _enter_stage_2_ground_is_lava() -> void:
	current_stage = Stage.STAGE_2_GROUND_IS_LAVA
	_collected_dressup.clear()
	_dressup_items.clear()
	if is_instance_valid(_sister_npc):
		_sister_npc.call("move_to_anchor", _markers.get("sister_lava", Vector3(-4.2, 0.25, -1.35)))

	var specs := [
		{"id": "tiara_prop", "pos": _markers.get("dressup_tiara_prop", Vector3(3.8, 1.78, -0.9)), "color": Color(0.99, 0.84, 0.22), "pt": "Pegar Coroa", "en": "Grab Crown"},
		{"id": "cape_prop", "pos": _markers.get("dressup_cape_prop", Vector3(7.3, 1.84, -1.0)), "color": Color(0.66, 0.34, 0.90), "pt": "Pegar Capa", "en": "Grab Cape"},
		{"id": "wand_prop", "pos": _markers.get("dressup_wand_prop", Vector3(9.2, 0.94, 0.1)), "color": Color(0.96, 0.45, 0.72), "pt": "Pegar Varinha", "en": "Grab Wand"},
	]
	var obj_items: Array = []
	for spec in specs:
		var did: String = spec["id"]
		obj_items.append({"id": did, "icon": "star", "done": false})

		var area: Area3D = INTERACTABLE_SCRIPT.new()
		area.name = "DressUpProp_" + did
		area.position = spec["pos"]
		area.set("interact_id", did)
		area.set("prompt_pt", spec["pt"])
		area.set("prompt_en", spec["en"])
		area.set("show_objective_arrow", true)
		area.set("auto_pickup", true)
		area.set("one_shot", true)
		area.set("indicator_height", 1.3)
		area.set("trigger_radius", 1.25)
		area.add_child(_build_dressup_prop_mesh(did, spec["color"]))
		area.connect("interacted", _on_dressup_prop_picked.bind(did))
		_dynamic_props.add_child(area)
		_dressup_items[did] = area

	GameState.set_objective(
		"O Chão é Lava: Pegar 3 Fantasias",
		"Ground is Lava: Collect 3 Dress-Up Items",
		obj_items
	)
	_play_dialogue_sequence(_get_ep2_dialogue("lava_zone_intro"))


func _on_dressup_prop_picked(_by_player: Node, prop_id: String) -> void:
	if current_stage != Stage.STAGE_2_GROUND_IS_LAVA:
		return
	if _collected_dressup.has(prop_id):
		return
	_collected_dressup.append(prop_id)
	AudioManager.play_sfx("pickup")
	GameState.mark_objective_item(prop_id)
	_show_player_emote("star", 1.4)

	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		var carry_kind := "flower"
		if prop_id == "cape_prop":
			carry_kind = "ducky"
		elif prop_id == "wand_prop":
			carry_kind = "strawberry"
		_player.call("set_carried_item", carry_kind)

	var node: Node = _dressup_items.get(prop_id)
	if is_instance_valid(node):
		_emit_sparkle_burst(node.global_position + Vector3(0.0, 0.4, 0.0))
		node.queue_free()

	var pickups: Dictionary = _dialogues.get("episode_2", {}).get("dressup_item_pickups", {})
	var lines: Variant = pickups.get(prop_id, [])
	if _collected_dressup.size() >= 3:
		_play_dialogue_sequence(lines if lines is Array else [], Callable(self, "_enter_stage_3_dressup_box"))
	elif lines is Array and not lines.is_empty():
		_play_dialogue_sequence(lines)


func _enter_stage_3_dressup_box() -> void:
	current_stage = Stage.STAGE_3_DRESS_UP_BOX
	_hat_equipped_this_visit = false
	if is_instance_valid(_sister_npc):
		_sister_npc.call("move_to_anchor", _markers.get("sister_plaza", Vector3(12.4, 0.25, -1.35)))
	if is_instance_valid(_dressup_box_interactable):
		_dressup_box_interactable.call("set_enabled", true)
		_dressup_box_interactable.set("show_objective_arrow", true)

	GameState.set_objective(
		"Escolher Chapéu no Baú de Fantasias",
		"Pick a Hat at the Dress-Up Box",
		[{"id": "equip_hat", "icon": "hat", "done": false}]
	)
	_play_dialogue_sequence(_get_ep2_dialogue("dressup_box_intro"))


func _spawn_dressup_box_interactable(enabled_now: bool) -> void:
	_dressup_box_interactable = INTERACTABLE_SCRIPT.new()
	_dressup_box_interactable.name = "DressUpBoxInteractable"
	_dressup_box_interactable.position = _markers.get("dressup_box", Vector3(14.2, 0.35, -0.3))
	_dressup_box_interactable.set("interact_id", "dressup_box")
	_dressup_box_interactable.set("action_kind", "use")
	_dressup_box_interactable.set("prompt_pt", "Baú de Fantasias")
	_dressup_box_interactable.set("prompt_en", "Dress-Up Box")
	_dressup_box_interactable.set("show_objective_arrow", enabled_now)
	_dressup_box_interactable.set("one_shot", false)
	_dressup_box_interactable.set("indicator_height", 1.7)
	_dressup_box_interactable.set("trigger_radius", 2.0)
	_dressup_box_interactable.call("set_enabled", enabled_now)
	_dressup_box_interactable.connect("interacted", _on_dressup_box_interacted)
	_dynamic_props.add_child(_dressup_box_interactable)


func _on_dressup_box_interacted(_by_player: Node) -> void:
	AudioManager.play_sfx("ui_click")
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		_player.call("set_carried_item", "")
	_open_dressup_modal()


func _open_dressup_modal() -> void:
	if _dressup_modal_layer == null:
		return
	_refresh_dressup_modal_texts()
	_dressup_modal_layer.visible = true
	_player.set("movement_locked", true)


func _on_hat_chosen(hat_id: String) -> void:
	AudioManager.play_sfx("sparkle")
	GameState.set_equipped_hat(GameState.active_character, hat_id)
	var player_vis := _get_player_visual()
	if player_vis != null and player_vis.has_method("sync_hat_from_state"):
		player_vis.call("sync_hat_from_state")
		player_vis.call("show_emote", "heart", 1.6)
	_emit_sparkle_burst(_player.global_position + Vector3(0.0, 1.0, 0.0))
	_hat_equipped_this_visit = true
	_refresh_dressup_modal_texts()

	var reactions: Dictionary = _dialogues.get("episode_2", {}).get("hat_reactions", {})
	var lines: Variant = reactions.get(hat_id, [])
	if lines is Array and not lines.is_empty():
		_play_dialogue_sequence(lines)


func _on_dressup_ready_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if not _hat_equipped_this_visit and str(GameState.equipped_hats.get(GameState.active_character, "none")) == "none":
		GameState.set_equipped_hat(GameState.active_character, "princess_tiara")
	if _dressup_modal_layer != null:
		_dressup_modal_layer.visible = false
	_player.set("movement_locked", false)

	if current_stage == Stage.STAGE_3_DRESS_UP_BOX:
		GameState.mark_objective_item("equip_hat")
		_enter_stage_4_rescue_muffin()


func _enter_stage_4_rescue_muffin() -> void:
	current_stage = Stage.STAGE_4_RESCUE_MUFFIN
	if is_instance_valid(_sister_npc):
		_sister_npc.call("move_to_anchor", _markers.get("sister_fort", Vector3(23.6, 2.15, -1.35)))
	if is_instance_valid(_dressup_box_interactable):
		_dressup_box_interactable.set("show_objective_arrow", false)
	if is_instance_valid(_muffin_npc):
		var talk_node := _muffin_npc.get_node_or_null("TalkInteractable")
		if talk_node != null and talk_node.has_method("set_enabled"):
			talk_node.call("set_enabled", false)
	if is_instance_valid(_rescue_interactable):
		_rescue_interactable.call("set_enabled", true)
		_rescue_interactable.set("show_objective_arrow", true)

	GameState.set_objective(
		"Escalar o Forte e Resgatar Muffin",
		"Climb Castle Fort & Rescue Muffin",
		[{"id": "rescue_muffin", "icon": "crown", "done": false}]
	)
	_play_dialogue_sequence(_get_ep2_dialogue("castle_fort_ready"))


func _spawn_rescue_interactable(enabled_now: bool) -> void:
	_rescue_interactable = INTERACTABLE_SCRIPT.new()
	_rescue_interactable.name = "RescuePrincessMuffin"
	_rescue_interactable.position = _markers.get("muffin_rescue_spot", Vector3(27.1, 4.15, 0.4))
	_rescue_interactable.set("interact_id", "rescue_muffin")
	_rescue_interactable.set("action_kind", "talk")
	_rescue_interactable.set("prompt_pt", "Resgatar Muffin")
	_rescue_interactable.set("prompt_en", "Rescue Muffin")
	_rescue_interactable.set("show_objective_arrow", enabled_now)
	_rescue_interactable.set("one_shot", true)
	_rescue_interactable.set("indicator_height", 2.0)
	_rescue_interactable.set("trigger_radius", 2.4)
	_rescue_interactable.call("set_enabled", enabled_now)
	_rescue_interactable.connect("interacted", _on_rescue_muffin_interacted)
	_dynamic_props.add_child(_rescue_interactable)


func _on_rescue_muffin_interacted(_by_player: Node) -> void:
	if current_stage != Stage.STAGE_4_RESCUE_MUFFIN:
		return
	current_stage = Stage.STAGE_5_REWARD
	GameState.mark_objective_item("rescue_muffin")
	AudioManager.play_sfx("fanfare")
	AudioManager.play_sfx("sparkle")
	_emit_sparkle_burst(_muffin_npc.global_position + Vector3(0.0, 1.0, 0.0))
	_show_player_emote("heart", 2.4)
	_show_npc_emote(_muffin_npc, "heart", 2.8)
	_show_npc_emote(_stripe_npc, "star", 2.8)
	var p_vis := _get_player_visual()
	if p_vis != null and p_vis.has_method("trigger_happy_hop"):
		p_vis.call("trigger_happy_hop", "heart")
	_trigger_npc_happy_hop(_muffin_npc, "heart")
	_trigger_npc_happy_hop(_stripe_npc, "star")
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.22)

	GameState.unlock_map_piece("stripe")
	GameState.unlock_location("playground")
	GameState.unlock_sticker("tiara_princess")
	GameState.complete_episode("ep2_rescue", "ground_is_lava")
	SaveSync.sync_with_cloud()

	_play_dialogue_sequence(_get_ep2_dialogue("rescue_complete"), Callable(self, "_finish_episode_2"))
	_finish_timer = 16.5


func _finish_episode_2() -> void:
	if current_stage == Stage.COMPLETED:
		return
	current_stage = Stage.COMPLETED
	SceneRouter.goto_episode_complete("ep2_rescue", "ground_is_lava")


func _tick_stage_logic(delta: float) -> void:
	_lava_pulse_time += delta * 2.5

	if current_stage == Stage.STAGE_1_SLIDE_HILL:
		if not _hill_climbed and _player.global_position.x > -15.2 and _player.global_position.y >= 2.35:
			_hill_climbed = true
			AudioManager.play_sfx("sparkle")
			GameState.mark_objective_item("climb_hill")
			_play_dialogue_sequence(_get_ep2_dialogue("hill_summit_reached"))

	elif current_stage == Stage.STAGE_5_REWARD and _finish_timer > 0.0:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finish_episode_2()

	if current_stage != Stage.FREE_ROAM:
		for lv in _lava_visuals:
			if is_instance_valid(lv) and lv.material_override is StandardMaterial3D:
				var mat := lv.material_override as StandardMaterial3D
				if mat.emission_enabled:
					mat.emission_energy_multiplier = 0.72 + sin(_lava_pulse_time) * 0.22


func _check_spring_frog_pads() -> void:
	if _frog_cooldown > 0.0:
		return
	for pad in _spring_frog_pads:
		var area: Area3D = pad.get("area", null)
		if not is_instance_valid(area):
			continue
		if area.overlaps_body(_player) and _player.velocity.y <= 1.0:
			_frog_cooldown = 0.28
			_player.velocity.y = float(pad.get("bounce_velocity", 13.0))
			AudioManager.play_sfx("jump")
			AudioManager.play_sfx("bop")
			_animate_spring_frog(pad)
			var p_vis := _get_player_visual()
			if p_vis != null and p_vis.has_method("trigger_jump_squash"):
				p_vis.call("trigger_jump_squash")
			if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
				_camera.call("add_trauma", 0.16)
			_emit_sparkle_burst(area.global_position + Vector3(0.0, 0.3, 0.0))
			if current_stage == Stage.STAGE_2_GROUND_IS_LAVA and not _first_frog_bounce_spoken:
				_first_frog_bounce_spoken = true
				_play_dialogue_sequence(_get_ep2_dialogue("spring_frog_first_bounce"))
			break


func _animate_spring_frog(pad: Dictionary) -> void:
	var vis: Node3D = pad.get("visual", null)
	if not is_instance_valid(vis):
		return
	var tw := create_tween()
	tw.tween_property(vis, "scale", Vector3(1.18, 0.72, 1.18), 0.08)
	tw.tween_property(vis, "scale", Vector3(0.94, 1.18, 0.94), 0.12)
	tw.tween_property(vis, "scale", Vector3.ONE, 0.12)


func _check_lava_hazard() -> void:
	if current_stage == Stage.FREE_ROAM or current_stage == Stage.STAGE_5_REWARD or current_stage == Stage.COMPLETED:
		return
	if _lava_reset_cooldown > 0.0 or not is_instance_valid(_lava_area):
		return
	if _lava_area.overlaps_body(_player) and _player.global_position.y < 0.35:
		_lava_reset_cooldown = 0.95
		AudioManager.play_sfx("oops")
		_show_player_emote("alert", 1.8)
		if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
			_camera.call("add_trauma", 0.28)
		GameState.emit_subtitle(
			"Bluey",
			"Pare, você está na lava!",
			"Stop, you're in the lava!",
			2.4
		)
		var ckpt: Vector3 = _markers.get("lava_checkpoint", Vector3(-3.0, 0.25, 0.2))
		_player.global_position = ckpt
		_player.velocity = Vector3.ZERO


# ==============================================================================
# FREE-ROAM COLLECTIBLE MODE (playground: 12 collectibles)
# ==============================================================================

func _start_free_roam_mode() -> void:
	current_stage = Stage.FREE_ROAM
	_player.global_position = Vector3(-5.0, 0.25, 0.3)
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")

	# Turn lava zone into a safe cool-blue rubber park mat in Free-Roam!
	if is_instance_valid(_lava_area):
		_lava_area.monitoring = false
	if is_instance_valid(_lava_particles):
		_lava_particles.emitting = false
		_lava_particles.visible = false
	var safe_mat := BackdropDiorama.make_textured_floor_material("water")
	for lv in _lava_visuals:
		if is_instance_valid(lv):
			lv.material_override = safe_mat

	_spawn_castle_npcs()
	_spawn_sister_npc(_markers.get("sister_lava", Vector3(-4.2, 0.25, -1.35)))
	_spawn_dressup_box_interactable(true)
	_spawn_free_roam_collectibles()
	_play_dialogue_sequence(_get_ep2_dialogue("free_roam_intro"))
	_update_free_roam_objective()


func _spawn_free_roam_collectibles() -> void:
	_free_roam_remaining = 0
	var spots := {
		"books": [Vector3(-12.6, 2.95, 0.0), Vector3(-7.2, 0.45, -1.2), Vector3(15.2, 0.4, 1.3)],
		"toys": [Vector3(3.8, 1.78, -0.9), Vector3(13.2, 0.4, -0.4), Vector3(23.8, 2.25, -0.3)],
		"nature": [Vector3(-18.2, 0.3, 1.4), Vector3(3.9, 0.92, 1.5), Vector3(31.2, 0.3, -1.2)],
		"popsicles": [Vector3(7.3, 1.84, -1.0), Vector3(9.2, 0.94, 0.1), Vector3(27.8, 4.18, 0.0)],
	}

	for ctype in spots.keys():
		var existing := int(GameState.collectibles.get("playground_%s" % ctype, 0))
		var coords: Array = spots[ctype]
		for idx in range(coords.size()):
			if idx < existing:
				continue
			var item: Area3D = COLLECTIBLE_SCRIPT.new()
			item.name = "Collectible_playground_%s_%d" % [ctype, idx]
			item.position = coords[idx]
			item.call("setup", "playground", ctype, idx)
			item.connect("collected", _on_free_roam_collectible_picked)
			_dynamic_props.add_child(item)
			_free_roam_remaining += 1


func _on_free_roam_collectible_picked(_loc: String, ctype: String, _idx: int) -> void:
	_free_roam_remaining = maxi(0, _free_roam_remaining - 1)
	if is_instance_valid(_player) and _player.has_method("set_carried_item"):
		var carry_map := {"nature": "flower", "toys": "ducky", "popsicles": "strawberry", "books": "generic"}
		_player.call("set_carried_item", carry_map.get(ctype, "generic"))
	var lines_map: Dictionary = _dialogues.get("episode_2", {}).get("collectible_lines", {})
	if lines_map.has(ctype):
		_play_dialogue_sequence([lines_map[ctype]])
	_update_free_roam_objective()


func _update_free_roam_objective() -> void:
	var types := ["books", "toys", "nature", "popsicles"]
	var items: Array = []
	for t in types:
		var total := int(GameState.collectibles.get("playground_" + t, 0))
		items.append({"id": "fr_" + t, "icon": t, "done": total >= 3})
	GameState.set_objective(
		"Modo Livre Parquinho (%d restantes)" % _free_roam_remaining,
		"Playground Free Roam (%d left)" % _free_roam_remaining,
		items
	)


# ==============================================================================
# DRESS-UP BOX HAT MODAL UI
# ==============================================================================

func _build_dressup_modal() -> void:
	_dressup_modal_layer = CanvasLayer.new()
	_dressup_modal_layer.name = "DressUpModal"
	_dressup_modal_layer.layer = 35
	_dressup_modal_layer.visible = false
	add_child(_dressup_modal_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.08, 0.16, 0.30, 0.55)
	_dressup_modal_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dressup_modal_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 390)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.96, 0.89)
	st.corner_radius_top_left = 28
	st.corner_radius_top_right = 28
	st.corner_radius_bottom_left = 28
	st.corner_radius_bottom_right = 28
	st.border_width_left = 5
	st.border_width_right = 5
	st.border_width_top = 5
	st.border_width_bottom = 5
	st.border_color = Color(0.24, 0.54, 0.88)
	st.content_margin_left = 26
	st.content_margin_right = 26
	st.content_margin_top = 22
	st.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	_dressup_title_label = Label.new()
	_dressup_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dressup_title_label.add_theme_font_size_override("font_size", 30)
	_dressup_title_label.add_theme_color_override("font_color", Color(0.14, 0.28, 0.48))
	vbox.add_child(_dressup_title_label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(grid)

	_dressup_hat_buttons.clear()
	for hat in DRESSUP_HATS:
		var hid: String = hat["id"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 68)
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", Color(0.10, 0.18, 0.30))
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = (hat["color"] as Color).lightened(0.25)
		b_st.corner_radius_top_left = 18
		b_st.corner_radius_top_right = 18
		b_st.corner_radius_bottom_left = 18
		b_st.corner_radius_bottom_right = 18
		b_st.border_width_left = 3
		b_st.border_width_right = 3
		b_st.border_width_top = 3
		b_st.border_width_bottom = 3
		b_st.border_color = hat["color"]
		btn.add_theme_stylebox_override("normal", b_st)
		var b_hover := b_st.duplicate() as StyleBoxFlat
		b_hover.bg_color = (hat["color"] as Color).lightened(0.05)
		btn.add_theme_stylebox_override("hover", b_hover)
		btn.pressed.connect(_on_hat_chosen.bind(hid))
		grid.add_child(btn)
		_dressup_hat_buttons.append({"btn": btn, "spec": hat})

	_dressup_ready_btn = Button.new()
	_dressup_ready_btn.custom_minimum_size = Vector2(280, 56)
	_dressup_ready_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dressup_ready_btn.add_theme_font_size_override("font_size", 22)
	_dressup_ready_btn.add_theme_color_override("font_color", Color.WHITE)
	var r_st := StyleBoxFlat.new()
	r_st.bg_color = Color(0.22, 0.68, 0.36)
	r_st.corner_radius_top_left = 20
	r_st.corner_radius_top_right = 20
	r_st.corner_radius_bottom_left = 20
	r_st.corner_radius_bottom_right = 20
	_dressup_ready_btn.add_theme_stylebox_override("normal", r_st)
	var r_hover := r_st.duplicate() as StyleBoxFlat
	r_hover.bg_color = Color(0.28, 0.76, 0.42)
	_dressup_ready_btn.add_theme_stylebox_override("hover", r_hover)
	_dressup_ready_btn.pressed.connect(_on_dressup_ready_pressed)
	vbox.add_child(_dressup_ready_btn)


func _refresh_dressup_modal_texts() -> void:
	if _dressup_title_label != null:
		_dressup_title_label.text = GameState.tr_text(
			"Baú de Fantasias — Escolha um Chapéu!",
			"Dress-Up Box — Pick a Hat!"
		)
	var equipped_now := str(GameState.equipped_hats.get(GameState.active_character, "none"))
	for entry in _dressup_hat_buttons:
		var btn: Button = entry["btn"]
		var spec: Dictionary = entry["spec"]
		var lbl := GameState.tr_text(str(spec["pt"]), str(spec["en"]))
		if str(spec["id"]) == equipped_now:
			lbl = "✓ " + lbl
		btn.text = lbl
	if _dressup_ready_btn != null:
		_dressup_ready_btn.text = GameState.tr_text(
			"Pronto para o Resgate!",
			"Ready for Rescue!"
		)


# ==============================================================================
# DIALOGUE QUEUE & PROCEDURAL PROPS / NPCs
# ==============================================================================

func _get_ep2_dialogue(key: String) -> Array:
	var ep2: Dictionary = _dialogues.get("episode_2", {})
	var arr: Variant = ep2.get(key, [])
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


func _build_sparkle_burst() -> void:
	_sparkle_burst = CPUParticles3D.new()
	_sparkle_burst.name = "SparkleBurst"
	_sparkle_burst.emitting = false
	_sparkle_burst.one_shot = true
	_sparkle_burst.explosiveness = 0.9
	_sparkle_burst.amount = 18
	_sparkle_burst.lifetime = 0.65
	var sph := SphereMesh.new()
	sph.radius = 0.08
	sph.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.90, 0.26)
	sph.material = mat
	_sparkle_burst.mesh = sph
	_sparkle_burst.direction = Vector3(0.0, 1.0, 0.0)
	_sparkle_burst.spread = 80.0
	_sparkle_burst.gravity = Vector3(0.0, -3.5, 0.0)
	_sparkle_burst.initial_velocity_min = 2.0
	_sparkle_burst.initial_velocity_max = 4.5
	add_child(_sparkle_burst)


func _emit_sparkle_burst(world_pos: Vector3) -> void:
	if is_instance_valid(_sparkle_burst):
		_sparkle_burst.global_position = world_pos
		_sparkle_burst.restart()
		_sparkle_burst.emitting = true


func _get_player_visual() -> Node3D:
	if not is_instance_valid(_player):
		return null
	for c in _player.get_children():
		if c is CharacterVisual:
			return c
	return null


func _show_player_emote(emote_name: String, duration: float = 1.6) -> void:
	var vis := _get_player_visual()
	if vis != null and vis.has_method("show_emote"):
		vis.call("show_emote", emote_name, duration)


func _show_npc_emote(npc: Node, emote_name: String, duration: float = 1.6) -> void:
	if not is_instance_valid(npc):
		return
	var vis := npc.get_node_or_null("CharacterVisual")
	if vis != null and vis.has_method("show_emote"):
		vis.call("show_emote", emote_name, duration)


func _trigger_npc_happy_hop(npc: Node, emote_name: String = "heart") -> void:
	if not is_instance_valid(npc):
		return
	var vis := npc.get_node_or_null("CharacterVisual")
	if vis != null and vis.has_method("trigger_happy_hop"):
		vis.call("trigger_happy_hop", emote_name)


func _build_dressup_prop_mesh(prop_id: String, color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "PropVisual_" + prop_id
	match prop_id:
		"tiara_prop":
			_add_part_box(root, Vector3(0.0, 0.25, 0.0), Vector3(0.46, 0.14, 0.46), color)
			_add_part_box(root, Vector3(-0.14, 0.38, 0.14), Vector3(0.10, 0.16, 0.10), color)
			_add_part_box(root, Vector3(0.0, 0.42, 0.16), Vector3(0.12, 0.22, 0.10), Color(0.96, 0.28, 0.56))
			_add_part_box(root, Vector3(0.14, 0.38, 0.14), Vector3(0.10, 0.16, 0.10), color)
		"cape_prop":
			_add_part_box(root, Vector3(0.0, 0.32, 0.0), Vector3(0.56, 0.50, 0.12), color)
			_add_part_box(root, Vector3(0.0, 0.55, 0.0), Vector3(0.42, 0.12, 0.22), Color(0.99, 0.85, 0.24))
		"wand_prop":
			_add_part_box(root, Vector3(0.0, 0.28, 0.0), Vector3(0.08, 0.54, 0.08), Color(0.94, 0.86, 0.58))
			_add_part_sphere(root, Vector3(0.0, 0.60, 0.0), 0.20, color)
	return root


func _add_part_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.80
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
	mat.roughness = 0.78
	m.material_override = mat
	parent.add_child(m)
