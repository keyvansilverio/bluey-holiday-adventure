extends Node3D

const BalloonActorScript := preload("res://scripts/minigames/balloon_actor.gd")
const BackdropDioramaScript := preload("res://scripts/core/backdrop_diorama.gd")
const FamilyNPCScript := preload("res://scripts/core/family_npc.gd")

const ARENA_MIN := Vector3(-5.8, 0.48, -2.1)
const ARENA_MAX := Vector3(5.8, 5.4, 2.2)
const BACKYARD_STREAK_THRESHOLD := 5
const RESET_DELAY := 1.55

var streak: int = 0
var best_score: int = 0
var current_arena: String = "playroom" # "playroom" | "backyard"
var manual_arena_locked: bool = false

var _round_ending: bool = false
var _reset_timer: float = 0.0
var _milestone_backyard_done: bool = false
var _milestone_ten_done: bool = false

var _balloon: BalloonActorScript
var _player: Node3D
var _cheer_npcs: Array[Node3D] = []
var _camera: Camera3D
var _env: WorldEnvironment
var _sun_light: DirectionalLight3D

var _playroom_root: Node3D
var _backyard_root: Node3D

var _hud_layer: CanvasLayer
var _streak_label: Label
var _best_label: Label
var _arena_btn: Button
var _stickers_btn: Button
var _menu_btn: Button
var _hint_label: Label


func _ready() -> void:
	process_physics_priority = 10
	_setup_lighting_and_camera()
	_build_arenas()
	_build_arena_walls()
	_spawn_characters()
	_spawn_balloon()
	_load_shared_hud()
	_build_minigame_hud()
	_connect_signals()

	best_score = int(GameState.minigame_high_scores.get("keepy_uppy", 0))
	_set_arena("playroom", false)
	_refresh_objective()
	_refresh_hud_texts()
	if AudioManager.has_method("play_music"):
		AudioManager.play_music("minigame")

	GameState.emit_subtitle(
		"Bluey",
		"Não deixe o balão vermelho tocar o chão!",
		"Don't let the red balloon touch the ground!",
		3.5
	)


func _exit_tree() -> void:
	if has_node("/root/AudioManager"):
		var am := get_node("/root/AudioManager")
		if am.has_method("play_music"):
			am.call("play_music", "stop")


func _setup_lighting_and_camera() -> void:
	_env = WorldEnvironment.new()
	_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.83, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 1.0)
	env.ambient_light_energy = 0.72
	_env.environment = env
	add_child(_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-46.0, 26.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.97, 0.90)
	_sun_light.light_energy = 1.05
	_sun_light.shadow_enabled = true
	add_child(_sun_light)

	var cam_script_path := "res://scripts/core/camera_diorama.gd"
	if ResourceLoader.exists(cam_script_path):
		var cam_script := load(cam_script_path)
		if cam_script != null:
			_camera = Camera3D.new()
			_camera.set_script(cam_script)
	if _camera == null:
		_camera = Camera3D.new()

	_camera.name = "DioramaCamera"
	_camera.fov = 40.0
	_camera.position = Vector3(0.0, 3.8, 9.0)
	_camera.current = true
	if _camera.has_method("set_room_bounds"):
		_camera.set("offset", Vector3(0.0, 3.8, 9.0))
		_camera.set("pitch_degrees", -16.0)
		_camera.call("set_room_bounds", Vector3(-1.8, 3.2, 8.2), Vector3(1.8, 5.2, 10.0))
	add_child(_camera)
	if _camera.has_method("snap_to_target"):
		_camera.call("snap_to_target")


func _build_arenas() -> void:
	BackdropDioramaScript.attach(self, "res://assets/art/bg_backyard.png", "house", -5.8)

	_playroom_root = Node3D.new()
	_playroom_root.name = "PlayroomArena"
	add_child(_playroom_root)
	_populate_playroom(_playroom_root)

	_backyard_root = Node3D.new()
	_backyard_root.name = "BackyardArena"
	_backyard_root.visible = false
	add_child(_backyard_root)
	_populate_backyard(_backyard_root)


func _populate_playroom(root: Node3D) -> void:
	# Full-depth honey-oak Queenslander floor extending z = -4.2 .. +13.0 with wide X wings (zero bottom void!)
	var floor_mesh := _add_box(root, "Floor", Vector3(28.0, 0.4, 17.2), Vector3(0.0, -0.2, 4.4), Color(0.86, 0.68, 0.44), 0.72)
	floor_mesh.material_override = BackdropDioramaScript.make_textured_floor_material("wood")

	# Cohesive Queenslander VJ-paneled Playroom wall (height 5.4) with sunny French windows looking out to backyard
	BackdropDioramaScript.build_queenslander_wall(
		root, "PlayroomWall", 0.0, 24.0, 5.4, 0.0, -3.8,
		Color(0.98, 0.94, 0.76), [-4.2, 0.2, 4.4], "vj_panel"
	)

	# Iconic Watermelon Circular Rug in center of playroom + pastel foreground runner
	var melon_mat := BackdropDioramaScript.make_cozy_rug_material("watermelon")
	var rug := _add_cylinder(root, "WatermelonRug", 2.45, 0.036, Vector3(0.0, 0.018, 0.35), Color(0.96, 0.45, 0.54), 0.9)
	rug.material_override = melon_mat
	var fg_rug := _add_box(root, "ForegroundRunner", Vector3(5.6, 0.028, 2.2), Vector3(0.0, 0.014, 4.5), Color(0.98, 0.80, 0.54), 0.9)
	fg_rug.material_override = BackdropDioramaScript.make_cozy_rug_material("pastel_stripes")

	# Cozy blue striped teepee tent in back-left
	var tent_mat := BackdropDioramaScript.make_painted_prop_material(Color(0.26, 0.56, 0.88), "stripes")
	var tent_mesh := CylinderMesh.new()
	tent_mesh.top_radius = 0.05
	tent_mesh.bottom_radius = 1.25
	tent_mesh.height = 2.1
	tent_mesh.radial_segments = 6
	var tent := MeshInstance3D.new()
	tent.name = "BlueTent"
	tent.mesh = tent_mesh
	tent.material_override = tent_mat
	tent.position = Vector3(-4.8, 1.05, -2.55)
	root.add_child(tent)

	# Low wooden toy shelf + colorful blocks in back-right
	_add_box(root, "ToyShelf", Vector3(2.4, 1.05, 0.75), Vector3(4.5, 0.52, -3.05), Color(0.84, 0.64, 0.40), 0.75)
	_add_box(root, "BlockRed", Vector3(0.35, 0.35, 0.35), Vector3(3.9, 1.22, -3.05), Color(0.92, 0.28, 0.28), 0.55)
	_add_box(root, "BlockYellow", Vector3(0.35, 0.35, 0.35), Vector3(4.4, 1.22, -3.05), Color(0.98, 0.82, 0.20), 0.55)
	_add_box(root, "BlockBlue", Vector3(0.35, 0.35, 0.35), Vector3(4.9, 1.22, -3.05), Color(0.26, 0.62, 0.94), 0.55)

	# Cozy non-colliding foreground props filling z = +3.3 .. +6.0
	for spec in [
		{"kind": "potted_plant", "pos": Vector3(-5.8, 0.0, 3.6)},
		{"kind": "floor_cushion", "pos": Vector3(-3.2, 0.0, 4.2)},
		{"kind": "toy_blocks", "pos": Vector3(-0.8, 0.0, 5.2)},
		{"kind": "book_stack", "pos": Vector3(2.1, 0.0, 4.6)},
		{"kind": "floor_cushion", "pos": Vector3(4.4, 0.0, 3.8)},
		{"kind": "potted_plant", "pos": Vector3(6.2, 0.0, 4.8)},
	]:
		BackdropDioramaScript.build_cozy_foreground_prop(root, str(spec["kind"]), spec["pos"])


func _populate_backyard(root: Node3D) -> void:
	# Full-depth lush meadow lawn extending z = -4.2 .. +13.0 with wide X wings
	var lawn := _add_box(root, "GrassLawn", Vector3(30.0, 0.4, 17.2), Vector3(0.0, -0.2, 4.4), Color(0.36, 0.74, 0.34), 0.92)
	lawn.material_override = BackdropDioramaScript.make_textured_floor_material("grass")

	# Warm timber veranda deck & steps on back-left
	var deck := _add_box(root, "VerandaDeck", Vector3(5.0, 0.5, 1.8), Vector3(-4.1, 0.25, -3.2), Color(0.74, 0.52, 0.32), 0.78)
	deck.material_override = BackdropDioramaScript.make_textured_floor_material("wood")
	var step := _add_box(root, "VerandaStep", Vector3(2.4, 0.22, 0.65), Vector3(-3.6, 0.11, -2.1), Color(0.78, 0.56, 0.36), 0.78)
	step.material_override = BackdropDioramaScript.make_textured_floor_material("wood")

	# Low backyard picket fence along back
	for i in range(-8, 9):
		_add_box(root, "FencePost_%d" % i, Vector3(0.20, 0.82, 0.12), Vector3(float(i) * 1.05, 0.41, -3.75), Color(0.96, 0.95, 0.90), 0.75)
	_add_box(root, "FenceRail", Vector3(17.6, 0.14, 0.10), Vector3(0.0, 0.58, -3.75), Color(0.94, 0.93, 0.88), 0.75)

	# Iconic Poinciana Tree in back-right corner with pink-red blossoms
	_add_cylinder(root, "TreeTrunk", 0.34, 2.7, Vector3(5.2, 1.35, -2.65), Color(0.52, 0.34, 0.20), 0.88)
	_add_sphere(root, "CanopyMain", 1.65, Vector3(5.1, 3.1, -2.65), Color(0.24, 0.62, 0.26), 0.85)
	_add_sphere(root, "CanopyLeft", 1.15, Vector3(4.0, 2.85, -2.45), Color(0.28, 0.66, 0.28), 0.85)
	_add_sphere(root, "CanopyRight", 1.1, Vector3(6.1, 2.75, -2.55), Color(0.22, 0.58, 0.25), 0.85)

	var blossom_positions := [
		Vector3(4.3, 3.5, -1.85),
		Vector3(5.0, 3.8, -1.75),
		Vector3(5.8, 3.4, -1.95),
		Vector3(4.6, 3.2, -1.55),
		Vector3(5.5, 3.1, -1.65),
	]
	for i in blossom_positions.size():
		_add_sphere(root, "Blossom_%d" % i, 0.40, blossom_positions[i], Color(0.95, 0.26, 0.40), 0.6)

	# Cozy sandbox + woven picnic blanket in foreground
	var sb_frame := _add_box(root, "SandboxFrame", Vector3(2.4, 0.24, 1.8), Vector3(-4.8, 0.12, 2.2), Color(0.76, 0.52, 0.30), 0.82)
	sb_frame.material_override = BackdropDioramaScript.make_textured_floor_material("wood")
	var sb_sand := _add_box(root, "SandboxSand", Vector3(2.1, 0.26, 1.5), Vector3(-4.8, 0.13, 2.2), Color(0.95, 0.86, 0.60), 0.95)
	sb_sand.material_override = BackdropDioramaScript.make_textured_floor_material("sand")

	var blanket := _add_box(root, "PicnicBlanket", Vector3(3.4, 0.025, 2.2), Vector3(1.6, 0.015, 4.4), Color(0.95, 0.86, 0.64), 0.92)
	blanket.material_override = BackdropDioramaScript.make_cozy_rug_material("chevron")

	for spec in [
		{"kind": "wildflowers", "pos": Vector3(-6.0, 0.0, 4.2)},
		{"kind": "grass_tuft", "pos": Vector3(-2.6, 0.0, 4.9)},
		{"kind": "picnic_basket", "pos": Vector3(1.8, 0.0, 4.6)},
		{"kind": "pebbles", "pos": Vector3(4.2, 0.0, 4.1)},
		{"kind": "wildflowers", "pos": Vector3(5.9, 0.0, 5.1)},
	]:
		BackdropDioramaScript.build_cozy_foreground_prop(root, str(spec["kind"]), spec["pos"])


func _build_arena_walls() -> void:
	var static_body := StaticBody3D.new()
	static_body.name = "ArenaCollider"
	add_child(static_body)

	# Solid ground plane extending under full stage
	_add_collision_box(static_body, Vector3(30.0, 1.0, 18.0), Vector3(0.0, -0.5, 4.0))
	# Perimeter walls keeping players inside the cozy 2.5D room
	_add_collision_box(static_body, Vector3(20.0, 5.0, 0.6), Vector3(0.0, 2.5, -2.75))
	_add_collision_box(static_body, Vector3(20.0, 5.0, 0.6), Vector3(0.0, 2.5, 2.85))
	_add_collision_box(static_body, Vector3(0.6, 5.0, 12.0), Vector3(-6.45, 2.5, 0.0))
	_add_collision_box(static_body, Vector3(0.6, 5.0, 12.0), Vector3(6.45, 2.5, 0.0))


func _spawn_characters() -> void:
	var active_id := String(GameState.active_character)
	if active_id.is_empty():
		active_id = "bluey"

	var player_script_path := "res://scripts/core/player_controller.gd"
	if ResourceLoader.exists(player_script_path):
		var ps := load(player_script_path)
		if ps != null:
			_player = CharacterBody3D.new()
			_player.set_script(ps)
	if _player == null:
		_player = CharacterBody3D.new()

	_player.name = "Player"
	_player.position = Vector3(-1.2, 0.1, 0.4)
	_player.set("character_id", active_id)
	_player.set("side_scroll_2d", false)
	_player.set("bounds_min", Vector3(-6.1, -1.0, -2.2))
	_player.set("bounds_max", Vector3(6.1, 12.0, 2.4))
	add_child(_player)

	if _camera != null and _camera.has_method("snap_to_target"):
		_camera.set("target_path", _player.get_path())
		_camera.call("snap_to_target")

	_rebuild_cheering_family(active_id)


func _rebuild_cheering_family(active_id: String) -> void:
	for npc in _cheer_npcs:
		if is_instance_valid(npc):
			npc.queue_free()
	_cheer_npcs.clear()

	var family_meta := {
		"bandit": {
			"pt": "Papai", "en": "Dad",
			"lines": [
				{"speaker_pt": "Papai", "speaker_en": "Dad", "pt": "Não deixa o balão cair! Vai com o giro no ar!", "en": "Don't let it touch the ground! Use your mid-air twirl!"},
				{"speaker_pt": "Papai", "speaker_en": "Dad", "pt": "Uhuu! Essa jogada foi incrível!", "en": "Woohoo! What a save!"},
			]
		},
		"chilli": {
			"pt": "Mamãe", "en": "Mum",
			"lines": [
				{"speaker_pt": "Mamãe", "speaker_en": "Mum", "pt": "Use as almofadas elásticas nos cantos para alcançar alto!", "en": "Use the bouncy spring pads on the sides to reach high!"},
				{"speaker_pt": "Mamãe", "speaker_en": "Mum", "pt": "Continue assim! Vamos bater o recorde!", "en": "Keep it going! Let's beat the high score!"},
			]
		},
		"bingo": {
			"pt": "Bingo", "en": "Bingo",
			"lines": [
				{"speaker_pt": "Bingo", "speaker_en": "Bingo", "pt": "Oba! Mantenha o balão vermelho no ar!", "en": "Hooray! Keep the red balloon up!"},
				{"speaker_pt": "Bingo", "speaker_en": "Bingo", "pt": "Com 5 toques a gente vai pro quintal!", "en": "5 hits takes us out to the backyard!"},
			]
		},
		"bluey": {
			"pt": "Bluey", "en": "Bluey",
			"lines": [
				{"speaker_pt": "Bluey", "speaker_en": "Bluey", "pt": "É hora do Keepy Uppy! Pule para rebater!", "en": "Keepy Uppy time! Jump to bop it!"},
				{"speaker_pt": "Bluey", "speaker_en": "Bluey", "pt": "Cada combo traz estrelas douradas!", "en": "Combos spawn golden stars!"},
			]
		},
	}

	var slots := [-3.3, 0.0, 3.3]
	var slot_idx := 0
	for cid in ["bandit", "chilli", "bingo", "bluey"]:
		if cid == active_id or slot_idx >= slots.size():
			continue
		var meta: Dictionary = family_meta[cid]
		var npc := FamilyNPCScript.new()
		npc.name = "CheerNPC_%s" % cid
		npc.character_id = cid
		npc.display_name_pt = String(meta["pt"])
		npc.display_name_en = String(meta["en"])
		var pos := Vector3(slots[slot_idx], 0.05, -2.15)
		npc.position = pos
		npc.home_position = pos
		npc.wander_radius = 0.45
		npc.move_speed = 1.6
		var lines: Array[Dictionary] = []
		for l in meta["lines"]:
			lines.append(l)
		npc.dialogue_lines = lines
		add_child(npc)
		_cheer_npcs.append(npc)
		slot_idx += 1


func _spawn_balloon() -> void:
	_balloon = BalloonActorScript.new()
	_balloon.name = "RedBalloon"
	add_child(_balloon)
	_balloon.set_arena_bounds(ARENA_MIN, ARENA_MAX)
	_balloon.reset_balloon(Vector3(0.0, 2.15, 0.25), false)


func _load_shared_hud() -> void:
	var hud_path := "res://scenes/ui/hud_overlay.tscn"
	if ResourceLoader.exists(hud_path):
		var packed := load(hud_path) as PackedScene
		if packed != null:
			var hud_inst := packed.instantiate()
			add_child(hud_inst)


func _build_minigame_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "KeepyUppyHUD"
	_hud_layer.layer = 22
	add_child(_hud_layer)

	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.5
	top_bar.anchor_right = 0.5
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = -315.0
	top_bar.offset_right = 175.0
	top_bar.offset_top = 18.0
	top_bar.offset_bottom = 74.0
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	_hud_layer.add_child(top_bar)

	var pill := PanelContainer.new()
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.11, 0.25, 0.48, 0.92)
	pill_style.corner_radius_top_left = 20
	pill_style.corner_radius_top_right = 20
	pill_style.corner_radius_bottom_left = 20
	pill_style.corner_radius_bottom_right = 20
	pill_style.content_margin_left = 14
	pill_style.content_margin_right = 14
	pill_style.content_margin_top = 6
	pill_style.content_margin_bottom = 6
	pill_style.border_width_left = 2
	pill_style.border_width_right = 2
	pill_style.border_width_top = 2
	pill_style.border_width_bottom = 2
	pill_style.border_color = Color(0.98, 0.85, 0.25, 0.95)
	pill.add_theme_stylebox_override("panel", pill_style)
	top_bar.add_child(pill)

	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 12)
	pill.add_child(pill_row)

	_streak_label = Label.new()
	_streak_label.add_theme_font_size_override("font_size", 20)
	_streak_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))
	pill_row.add_child(_streak_label)

	_best_label = Label.new()
	_best_label.add_theme_font_size_override("font_size", 17)
	_best_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	pill_row.add_child(_best_label)

	_arena_btn = _make_hud_button(Color(0.24, 0.65, 0.42))
	_arena_btn.pressed.connect(_on_toggle_arena_pressed)
	top_bar.add_child(_arena_btn)

	_stickers_btn = _make_hud_button(Color(0.20, 0.46, 0.82))
	_stickers_btn.pressed.connect(_on_stickers_pressed)
	top_bar.add_child(_stickers_btn)

	_menu_btn = _make_hud_button(Color(0.86, 0.36, 0.28))
	_menu_btn.pressed.connect(_on_menu_pressed)
	top_bar.add_child(_menu_btn)

	_hint_label = Label.new()
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_top = 0.0
	_hint_label.offset_left = -300.0
	_hint_label.offset_right = 300.0
	_hint_label.offset_top = 84.0
	_hint_label.offset_bottom = 114.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.08, 0.14, 0.26, 0.85))
	_hint_label.add_theme_constant_override("shadow_offset_x", 2)
	_hint_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud_layer.add_child(_hint_label)


func _make_hud_button(bg: Color) -> Button:
	var btn := Button.new()
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.corner_radius_top_left = 14
	st.corner_radius_top_right = 14
	st.corner_radius_bottom_left = 14
	st.corner_radius_bottom_right = 14
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", st)
	var st_hover := st.duplicate() as StyleBoxFlat
	st_hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", st_hover)
	return btn


func _connect_signals() -> void:
	if _balloon != null:
		_balloon.touched_ground.connect(_on_balloon_touched_ground)
		_balloon.bopped.connect(_on_balloon_bopped)
	GameState.language_changed.connect(_on_language_changed)
	GameState.active_character_changed.connect(_on_active_character_changed)


func _on_active_character_changed(new_id: String) -> void:
	_rebuild_cheering_family(new_id)


func _physics_process(delta: float) -> void:
	if _round_ending:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			_reset_round()
		return

	if _balloon == null or _player == null:
		return

	_check_player_bop()


func _check_player_bop() -> void:
	if not _balloon.can_be_bopped():
		return

	var p_pos := _player.global_position
	var b_pos := _balloon.global_position
	var horiz_dist := Vector2(b_pos.x - p_pos.x, b_pos.z - p_pos.z).length()
	var vert_diff := b_pos.y - p_pos.y

	var body_overlap := false
	for body in _balloon.get_overlapping_bodies():
		if body == _player:
			body_overlap = true
			break

	var player_airborne := p_pos.y > 0.20
	if _player is CharacterBody3D:
		player_airborne = player_airborne or (_player as CharacterBody3D).velocity.y > 0.25

	var interact_pressed := Input.is_action_just_pressed("interact")
	var close_jump_hit := (body_overlap or (horiz_dist < 1.25 and vert_diff > -0.15 and vert_diff < 1.80)) and player_airborne
	var close_interact_hit := interact_pressed and horiz_dist < 2.15 and vert_diff > -0.25 and vert_diff < 2.65
	var first_serve_bump := (not _balloon.active) and horiz_dist < 1.25 and vert_diff < 2.35 and (player_airborne or interact_pressed)

	if close_jump_hit or close_interact_hit or first_serve_bump:
		var dir := Vector3(b_pos.x - p_pos.x, 1.38, b_pos.z - p_pos.z)
		if _player is CharacterBody3D:
			var p_vel := (_player as CharacterBody3D).velocity
			dir.x += p_vel.x * 0.18
			dir.z += p_vel.z * 0.18
		var power := 6.35 if close_interact_hit else 6.10
		_balloon.bop(dir, power, "player")


func _on_balloon_bopped(_by_who: String) -> void:
	streak += 1
	_balloon.set_streak_difficulty(streak)
	AudioManager.play_sfx("bop")
	if _camera != null and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.18)
	_trigger_actor_squash(_player)

	if streak > best_score:
		best_score = streak
		GameState.record_minigame_score("keepy_uppy", best_score)

	if streak % 3 == 0:
		_cheer_family("heart")

	if streak == BACKYARD_STREAK_THRESHOLD:
		if not _milestone_backyard_done:
			_milestone_backyard_done = true
			GameState.mark_objective_item("streak_5")
		AudioManager.play_sfx("sparkle")
		_show_actor_emote(_player, "star", 1.8)
		_cheer_family("star")
		if not manual_arena_locked and current_arena != "backyard":
			_set_arena("backyard", true)

	if streak == 10 and not _milestone_ten_done:
		_milestone_ten_done = true
		GameState.mark_objective_item("streak_10")
		AudioManager.play_sfx("fanfare")
		_show_actor_emote(_player, "heart", 2.0)
		_cheer_family("heart")
		GameState.emit_subtitle(
			"Bandit",
			"Dez toques seguidos! Vocês são demais!",
			"Ten hits in a row! You kids are awesome!",
			2.8
		)

	_refresh_hud_texts()


func _cheer_family(emote_name: String) -> void:
	for npc in _cheer_npcs:
		if not is_instance_valid(npc):
			continue
		var vis := npc.get_node_or_null("CharacterVisual")
		if vis != null and vis.has_method("trigger_happy_hop"):
			vis.call("trigger_happy_hop", emote_name)


func _on_balloon_touched_ground() -> void:
	if _round_ending:
		return
	_round_ending = true
	_reset_timer = RESET_DELAY

	AudioManager.play_sfx("oops")
	if _camera != null and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.28)
	_show_actor_emote(_player, "oops", 1.5)
	GameState.emit_subtitle(
		"Bluey",
		"Ops! O balão tocou o chão!",
		"Oh no! It touched the ground!",
		3.2
	)

	if streak > 0:
		GameState.record_minigame_score("keepy_uppy", streak)
		best_score = maxi(best_score, int(GameState.minigame_high_scores.get("keepy_uppy", 0)))
		SaveSync.sync_with_cloud()

	_refresh_hud_texts()


func _show_actor_emote(actor: Node3D, emote_name: String, duration: float) -> void:
	if actor == null:
		return
	for child in actor.get_children():
		if child.has_method("show_emote"):
			child.call("show_emote", emote_name, duration)
			return


func _trigger_actor_squash(actor: Node3D) -> void:
	if actor == null:
		return
	for child in actor.get_children():
		if child.has_method("trigger_jump_squash"):
			child.call("trigger_jump_squash")
			return


func _reset_round() -> void:
	_round_ending = false
	streak = 0
	if not manual_arena_locked and current_arena != "playroom":
		_set_arena("playroom", false)
	if _balloon != null:
		_balloon.reset_balloon(Vector3(0.0, 2.15, 0.25), false)
	_refresh_hud_texts()


func _set_arena(arena_id: String, announce: bool) -> void:
	current_arena = arena_id
	var is_backyard := (arena_id == "backyard")
	if _playroom_root != null:
		_playroom_root.visible = not is_backyard
	if _backyard_root != null:
		_backyard_root.visible = is_backyard

	if _env != null and _env.environment != null:
		_env.environment.background_color = Color(0.46, 0.80, 0.99) if is_backyard else Color(0.68, 0.88, 0.98)

	if announce:
		if is_backyard:
			GameState.emit_subtitle(
				"Bluey",
				"Oba! O balão voou para o quintal!",
				"Hooray! The balloon floated to the backyard!",
				3.0
			)
		else:
			GameState.emit_subtitle(
				"Bluey",
				"De volta à sala de brinquedos!",
				"Back inside the playroom!",
				2.5
			)
	_refresh_hud_texts()


func _on_toggle_arena_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	manual_arena_locked = true
	var next_arena := "backyard" if current_arena == "playroom" else "playroom"
	_set_arena(next_arena, true)


func _on_stickers_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.open_sticker_book()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if streak > 0:
		GameState.record_minigame_score("keepy_uppy", streak)
		SaveSync.sync_with_cloud()
	SceneRouter.goto_main_menu()


func _on_language_changed(_lang: String) -> void:
	_refresh_objective()
	_refresh_hud_texts()


func _refresh_objective() -> void:
	var items := [
		{"id": "streak_5", "icon": "balloon", "done": _milestone_backyard_done},
		{"id": "streak_10", "icon": "star", "done": _milestone_ten_done},
	]
	GameState.set_objective(
		"Keepy Uppy — Não deixe cair!",
		"Keepy Uppy — Keep it up!",
		items
	)


func _refresh_hud_texts() -> void:
	if _streak_label != null:
		_streak_label.text = GameState.tr_text("Sequência: %d" % streak, "Streak: %d" % streak)
	if _best_label != null:
		_best_label.text = GameState.tr_text("Recorde: %d" % best_score, "Best: %d" % best_score)
	if _arena_btn != null:
		if current_arena == "playroom":
			_arena_btn.text = GameState.tr_text("Arena: Sala", "Arena: Playroom")
		else:
			_arena_btn.text = GameState.tr_text("Arena: Quintal", "Arena: Backyard")
	if _stickers_btn != null:
		_stickers_btn.text = GameState.tr_text("Adesivos", "Stickers")
	if _menu_btn != null:
		_menu_btn.text = GameState.tr_text("Menu", "Menu")
	if _hint_label != null:
		if streak == 0 and not _round_ending:
			_hint_label.text = GameState.tr_text(
				"Pule ou aperte Interagir (E) perto do balão para mantê-lo no ar!",
				"Jump or press Interact (E) near the balloon to keep it up!"
			)
		else:
			_hint_label.text = ""


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _spawn_mesh(parent, node_name, box, pos, color, roughness)


func _add_cylinder(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	return _spawn_mesh(parent, node_name, cyl, pos, color, roughness)


func _add_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	return _spawn_mesh(parent, node_name, sph, pos, color, roughness)


func _spawn_mesh(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var mat := BackdropDioramaScript.make_painted_prop_material(color, "soft")
	mat.roughness = roughness
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_collision_box(parent: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)
