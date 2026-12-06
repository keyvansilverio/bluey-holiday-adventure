extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")

const START_POS := Vector3(-8.4, 0.7, 0.2)
const RESET_DELAY := 1.1

var score: int = 0
var streak: int = 0
var wave: int = 1
var best_score: int = 0

var _round_ending: bool = false
var _reset_timer: float = 0.0
var _lava_time: float = 0.0

var _player: CharacterBody3D
var _sister_npc: CharacterBody3D
var _camera: Camera3D
var _env: WorldEnvironment
var _sun_light: DirectionalLight3D

var _lava_area: Area3D
var _lava_meshes: Array[MeshInstance3D] = []
var _spring_frogs: Array[Dictionary] = []
var _moving_platforms: Array[Dictionary] = []
var _star_nodes: Array[Area3D] = []
var _stars_remaining: int = 0
var _sparkle_burst: CPUParticles3D = null

var _hud_layer: CanvasLayer
var _score_label: Label
var _streak_label: Label
var _best_label: Label
var _stickers_btn: Button
var _menu_btn: Button
var _hint_label: Label


func _ready() -> void:
	_setup_lighting_and_camera()
	BackdropDiorama.attach(self, "res://assets/art/bg_backyard.png", "house", -5.8)
	_build_arena()
	_spawn_characters()
	_build_sparkle_burst()
	_load_shared_hud()
	_build_minigame_hud()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("minigame")

	best_score = int(GameState.minigame_high_scores.get("ground_is_lava", 0))
	GameState.language_changed.connect(_on_language_changed)
	GameState.active_character_changed.connect(_on_active_character_changed)

	_spawn_star_wave()
	_refresh_objective()
	_refresh_hud_texts()

	GameState.emit_subtitle(
		"Bluey",
		"O chão é lava! Pule nos sapinhos de mola e pegue as estrelas!",
		"The ground is lava! Bounce on the spring frogs and collect the stars!",
		3.6
	)


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	if GameState.active_character_changed.is_connected(_on_active_character_changed):
		GameState.active_character_changed.disconnect(_on_active_character_changed)
	if has_node("/root/AudioManager"):
		var am := get_node("/root/AudioManager")
		if am.has_method("play_music"):
			am.call("play_music", "stop")


func _process(delta: float) -> void:
	_lava_time += delta * 2.8
	for lm in _lava_meshes:
		if is_instance_valid(lm) and lm.material_override is StandardMaterial3D:
			var mat := lm.material_override as StandardMaterial3D
			if mat.emission_enabled:
				mat.emission_energy_multiplier = 0.78 + sin(_lava_time) * 0.22

	for frog in _spring_frogs:
		var cd := float(frog.get("cooldown", 0.0))
		if cd > 0.0:
			frog["cooldown"] = maxf(0.0, cd - delta)
		var sq := float(frog.get("squash", 0.0))
		var top: Node3D = frog.get("top", null)
		if sq > 0.0 and is_instance_valid(top):
			sq = maxf(0.0, sq - delta)
			frog["squash"] = sq
			var p := 1.0 - (sq / 0.26)
			var s := sin(p * PI)
			top.position.y = 0.28 + s * 0.20
			top.scale = Vector3(1.0 - s * 0.14, 1.0 + s * 0.30, 1.0 - s * 0.14)
		elif is_instance_valid(top):
			top.position.y = 0.28
			top.scale = Vector3.ONE

	for mp in _moving_platforms:
		var node: Node3D = mp.get("node", null)
		if is_instance_valid(node):
			var base: Vector3 = mp["base_pos"]
			var amp: Vector3 = mp["amp"]
			var spd: float = mp["speed"]
			var phase: float = mp["phase"]
			node.position = base + amp * sin(_lava_time * spd * 0.45 + phase)

	for star in _star_nodes:
		if is_instance_valid(star):
			star.rotation.y += delta * 2.2


func _physics_process(delta: float) -> void:
	if _round_ending:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			_reset_to_start()
		return

	if _player == null:
		return

	_check_lava_touch()


func _setup_lighting_and_camera() -> void:
	_env = WorldEnvironment.new()
	_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.99, 0.72, 0.50)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.84)
	env.ambient_light_energy = 0.78
	_env.environment = env
	add_child(_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-48.0, 26.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.94, 0.82)
	_sun_light.light_energy = 1.1
	_sun_light.shadow_enabled = true
	add_child(_sun_light)

	_camera = Camera3D.new()
	_camera.set_script(CAMERA_SCRIPT)
	_camera.name = "DioramaCamera"
	_camera.fov = 40.0
	_camera.position = Vector3(-4.0, 3.8, 9.0)
	_camera.current = true
	_camera.set("offset", Vector3(0.0, 3.8, 9.0))
	_camera.set("pitch_degrees", -16.0)
	_camera.call("set_room_bounds", Vector3(-6.0, 2.6, 8.2), Vector3(6.0, 8.5, 10.6))
	add_child(_camera)


func _build_arena() -> void:
	var arena := Node3D.new()
	arena.name = "LavaArena"
	add_child(arena)

	var mat_grass := BackdropDiorama.make_textured_floor_material("grass")
	var mat_wood := BackdropDiorama.make_textured_floor_material("wood")
	var mat_lava := BackdropDiorama.make_textured_floor_material("lava")
	var mat_cushion := BackdropDiorama.make_cozy_rug_material("pastel_stripes")
	var mat_rug := BackdropDiorama.make_cozy_rug_material("chevron")

	# Full-depth Living Room hardwood border & subfloor extending z = -4.2 .. +13.0 with wide X wings (zero bottom void!)
	_add_box(arena, "SubFloor", Vector3(0.0, -0.35, 4.4), Vector3(36.0, 0.5, 17.2), Color(0.84, 0.66, 0.42), true, mat_wood)
	_add_box(arena, "ForegroundOakDeck", Vector3(0.0, -0.02, 8.1), Vector3(36.0, 0.08, 9.8), Color(0.86, 0.68, 0.44), false, mat_wood)
	_add_box(arena, "LeftWingOak", Vector3(-14.5, -0.02, 0.0), Vector3(7.0, 0.08, 9.0), Color(0.86, 0.68, 0.44), false, mat_wood)
	_add_box(arena, "RightWingOak", Vector3(14.5, -0.02, 0.0), Vector3(7.0, 0.08, 9.0), Color(0.86, 0.68, 0.44), false, mat_wood)

	# Cohesive Queenslander sage-green Living Room wall (height 5.4) with sunny windows looking onto backyard
	BackdropDiorama.build_queenslander_wall(
		arena, "LivingRoomWall", 0.0, 32.0, 5.4, 0.0, -3.8,
		Color(0.66, 0.81, 0.71), [-7.5, -2.5, 2.5, 7.5], "vj_panel"
	)

	# Glowing Play-Pretend Lava Surface inside Living Room play zone
	var lava_mesh := MeshInstance3D.new()
	lava_mesh.name = "LavaFloorMesh"
	var lbox := BoxMesh.new()
	lbox.size = Vector3(22.0, 0.14, 6.4)
	lava_mesh.mesh = lbox
	lava_mesh.material_override = mat_lava
	lava_mesh.position = Vector3(0.0, 0.02, 0.0)
	arena.add_child(lava_mesh)
	_lava_meshes.append(lava_mesh)

	var embers := _make_lava_particles()
	arena.add_child(embers)

	for i in range(8):
		var bx := -7.5 + float(i) * 2.1
		var bz := -1.4 if i % 2 == 0 else 1.4
		var bubble := _add_sphere(arena, "LavaBubble_%d" % i, Vector3(bx, 0.06, bz), 0.36, Color(1.0, 0.65, 0.14), false)
		bubble.scale = Vector3(1.25, 0.42, 1.25)
		_lava_meshes.append(bubble)

	# Lava Hazard Trigger
	_lava_area = Area3D.new()
	_lava_area.name = "LavaHazardTrigger"
	_lava_area.position = Vector3(0.0, 0.12, 0.0)
	_lava_area.monitoring = true
	_lava_area.monitorable = false
	var lcol := CollisionShape3D.new()
	var lshape := BoxShape3D.new()
	lshape.size = Vector3(21.6, 0.42, 6.2)
	lcol.shape = lshape
	_lava_area.add_child(lcol)
	arena.add_child(_lava_area)

	# Perimeter invisible walls keeping cozy 2.5D play inside z in [-2.2, 2.4]
	_add_invisible_wall(arena, "BackWall", Vector3(0.0, 4.0, -2.85), Vector3(24.0, 10.0, 0.5))
	_add_invisible_wall(arena, "FrontWall", Vector3(0.0, 4.0, 2.95), Vector3(24.0, 10.0, 0.5))
	_add_invisible_wall(arena, "LeftWall", Vector3(-10.5, 4.0, 0.0), Vector3(0.5, 10.0, 9.0))
	_add_invisible_wall(arena, "RightWall", Vector3(10.5, 4.0, 0.0), Vector3(0.5, 10.0, 9.0))

	# Tier 1: Cozy Safe Rug Islands, Sofa Cushions & Wooden Ottomans in 2.5D
	_add_box(arena, "StartDeck", Vector3(-7.8, 0.30, 0.2), Vector3(3.4, 0.6, 4.2), Color(0.42, 0.78, 0.38), true, mat_rug)
	_add_box(arena, "MidSteppingA", Vector3(-4.2, 0.45, -0.7), Vector3(2.4, 0.6, 2.2), Color(0.80, 0.60, 0.36), true, mat_wood)
	_add_box(arena, "MidSteppingB", Vector3(-1.2, 0.58, 0.7), Vector3(2.4, 0.75, 2.2), Color(0.95, 0.78, 0.48), true, mat_cushion)
	_add_box(arena, "EastDeck", Vector3(7.6, 0.48, 0.0), Vector3(3.2, 0.7, 4.0), Color(0.42, 0.78, 0.38), true, mat_grass)

	# Tier 2: Raised Cushions & Table Platforms in 2.5D
	_add_box(arena, "HighLeftTower", Vector3(-4.0, 1.45, 0.8), Vector3(2.5, 0.38, 2.2), Color(0.32, 0.66, 0.92), true, mat_cushion)
	_add_box(arena, "HighCenterDeck", Vector3(2.2, 1.55, -0.6), Vector3(2.8, 0.38, 2.2), Color(0.96, 0.58, 0.28), true)
	_add_box(arena, "HighEastTower", Vector3(7.5, 1.95, -0.4), Vector3(2.6, 0.38, 2.2), Color(0.95, 0.76, 0.26), true)

	# Tier 3: Top Cushion Bridge & X-Sliding Ottoman
	_add_box(arena, "SkyBridgeTop", Vector3(2.0, 2.65, 0.5), Vector3(3.0, 0.34, 2.1), Color(0.62, 0.44, 0.88), true, mat_rug)

	var mover := _add_moving_platform(arena, "MovingPlank", Vector3(4.8, 0.95, 0.6), Vector3(2.2, 0.32, 2.0), Color(0.32, 0.78, 0.58), mat_wood)
	_moving_platforms.append({
		"node": mover,
		"base_pos": Vector3(4.8, 0.95, 0.6),
		"amp": Vector3(1.1, 0.0, 0.0),
		"speed": 2.0,
		"phase": 0.0,
	})

	# Authentic Green Spring-Rider Frogs (NO Mario SpringPad3D!)
	_build_spring_frog(arena, "FrogStart", Vector3(-6.4, 0.62, 0.4), 11.8)
	_build_spring_frog(arena, "FrogMid", Vector3(-1.2, 0.96, 0.7), 12.2)
	_build_spring_frog(arena, "FrogEast", Vector3(7.5, 0.84, 0.2), 11.8)

	# Cozy non-colliding foreground props at z = +3.5 .. +6.0
	for spec in [
		{"kind": "potted_plant", "pos": Vector3(-8.5, 0.0, 4.0)},
		{"kind": "floor_cushion", "pos": Vector3(-5.2, 0.0, 4.3)},
		{"kind": "toy_blocks", "pos": Vector3(-1.8, 0.0, 5.0)},
		{"kind": "book_stack", "pos": Vector3(1.6, 0.0, 4.4)},
		{"kind": "floor_cushion", "pos": Vector3(4.8, 0.0, 3.9)},
		{"kind": "potted_plant", "pos": Vector3(8.2, 0.0, 4.6)},
	]:
		BackdropDiorama.build_cozy_foreground_prop(arena, str(spec["kind"]), spec["pos"])


func _spawn_characters() -> void:
	var active_id := String(GameState.active_character)
	if active_id.is_empty():
		active_id = "bluey"

	_player = CharacterBody3D.new()
	_player.set_script(PLAYER_SCRIPT)
	_player.name = "Player"
	_player.position = START_POS
	_player.set("character_id", active_id)
	_player.set("side_scroll_2d", false)
	_player.set("bounds_min", Vector3(-10.0, -1.0, -2.2))
	_player.set("bounds_max", Vector3(10.0, 12.0, 2.4))
	add_child(_player)

	if _camera != null:
		_camera.set("target_path", _camera.get_path_to(_player))
		if _camera.has_method("snap_to_target"):
			_camera.call("snap_to_target")

	var companion_id := "bingo" if active_id != "bingo" else "bluey"
	_sister_npc = FAMILY_NPC_SCRIPT.new()
	_sister_npc.name = "SisterCheerNPC"
	_sister_npc.set("character_id", companion_id)
	_sister_npc.set("display_name_pt", "Bingo" if companion_id == "bingo" else "Bluey")
	_sister_npc.set("display_name_en", "Bingo" if companion_id == "bingo" else "Bluey")
	_sister_npc.set("wander_radius", 0.5)
	_sister_npc.position = START_POS + Vector3(-0.2, 0.0, -1.35)
	_sister_npc.set("dialogue_lines", [
		{"speaker": "Bingo" if companion_id == "bingo" else "Bluey", "pt": "Não pise na lava! Pegue todas as estrelas!", "en": "Don't touch the lava! Grab all the stars!"},
	])
	add_child(_sister_npc)
	_sister_npc.call("move_to_anchor", START_POS + Vector3(-0.2, 0.0, -1.35))


func _on_active_character_changed(new_id: String) -> void:
	if is_instance_valid(_sister_npc) and _sister_npc.has_method("set_character_identity"):
		var comp_id := "bingo" if new_id != "bingo" else "bluey"
		var cname := "Bingo" if comp_id == "bingo" else "Bluey"
		_sister_npc.call("set_character_identity", comp_id, cname, cname)


func _spawn_star_wave() -> void:
	for s in _star_nodes:
		if is_instance_valid(s):
			s.queue_free()
	_star_nodes.clear()

	var star_positions := [
		Vector3(-4.2, 1.05, -0.7),
		Vector3(-4.0, 2.00, 0.8),
		Vector3(2.2, 2.15, -0.6),
		Vector3(2.0, 3.20, 0.5),
		Vector3(7.5, 2.50, -0.4),
	]
	_stars_remaining = star_positions.size()

	for i in range(star_positions.size()):
		var star: Area3D = INTERACTABLE_SCRIPT.new()
		star.name = "StarCheckpoint_%d" % i
		star.position = star_positions[i]
		star.set("interact_id", "star_%d" % i)
		star.set("show_objective_arrow", false)
		star.set("show_prompt_badge", false)
		star.set("auto_pickup", true)
		star.set("one_shot", true)
		star.set("trigger_radius", 1.15)
		star.add_child(_build_star_mesh())
		star.connect("interacted", _on_star_collected.bind(star))
		add_child(star)
		_star_nodes.append(star)


func _on_star_collected(_by_player: Node, star: Area3D) -> void:
	if _round_ending:
		return
	score += 10 * wave
	streak += 1
	_stars_remaining = maxi(0, _stars_remaining - 1)
	AudioManager.play_sfx("pickup")

	if is_instance_valid(star):
		_emit_sparkle_burst(star.global_position)
		star.queue_free()
	var p_vis := _get_player_visual()
	if p_vis != null and p_vis.has_method("show_emote"):
		p_vis.call("show_emote", "star", 1.1)
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.12)

	if score > best_score:
		best_score = score
		GameState.record_minigame_score("ground_is_lava", best_score)

	if _stars_remaining <= 0:
		wave += 1
		score += 25
		if score > best_score:
			best_score = score
			GameState.record_minigame_score("ground_is_lava", best_score)
		SaveSync.sync_with_cloud()
		AudioManager.play_sfx("fanfare")
		GameState.mark_objective_item("clear_wave")
		GameState.emit_subtitle(
			"Bingo",
			"Onda completa! Mais estrelas brilhantes!",
			"Wave cleared! More shiny stars!",
			2.6
		)
		_spawn_star_wave()

	_refresh_hud_texts()


func _on_spring_frog_bounced(_by_player: Node, pad: Area3D) -> void:
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.18)
	if is_instance_valid(pad):
		_emit_sparkle_burst(pad.global_position + Vector3(0.0, 0.35, 0.0))


func _check_lava_touch() -> void:
	if not is_instance_valid(_lava_area):
		return
	if _lava_area.overlaps_body(_player) and _player.global_position.y < 0.34:
		_round_ending = true
		_reset_timer = RESET_DELAY
		AudioManager.play_sfx("oops")
		var p_vis := _get_player_visual()
		if p_vis != null and p_vis.has_method("show_emote"):
			p_vis.call("show_emote", "alert", 1.6)
		if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
			_camera.call("add_trauma", 0.30)
		GameState.emit_subtitle(
			"Bluey",
			"Pare, você está na lava!",
			"Stop, you're in the lava!",
			2.4
		)
		if score > 0:
			GameState.record_minigame_score("ground_is_lava", score)
			best_score = maxi(best_score, int(GameState.minigame_high_scores.get("ground_is_lava", 0)))
			SaveSync.sync_with_cloud()
		_refresh_hud_texts()


func _reset_to_start() -> void:
	_round_ending = false
	score = 0
	streak = 0
	wave = 1
	_player.global_position = START_POS
	_player.velocity = Vector3.ZERO
	_spawn_star_wave()
	_refresh_hud_texts()


func _load_shared_hud() -> void:
	var hud_path := "res://scenes/ui/hud_overlay.tscn"
	if ResourceLoader.exists(hud_path):
		var packed := load(hud_path) as PackedScene
		if packed != null:
			add_child(packed.instantiate())


func _build_minigame_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "GroundIsLavaHUD"
	_hud_layer.layer = 22
	add_child(_hud_layer)

	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.5
	top_bar.anchor_right = 0.5
	top_bar.anchor_top = 0.0
	top_bar.offset_left = -310.0
	top_bar.offset_right = 160.0
	top_bar.offset_top = 16.0
	top_bar.offset_bottom = 78.0
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	_hud_layer.add_child(top_bar)

	var pill := PanelContainer.new()
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.14, 0.22, 0.42, 0.90)
	pill_style.corner_radius_top_left = 22
	pill_style.corner_radius_top_right = 22
	pill_style.corner_radius_bottom_left = 22
	pill_style.corner_radius_bottom_right = 22
	pill_style.content_margin_left = 18
	pill_style.content_margin_right = 18
	pill_style.content_margin_top = 8
	pill_style.content_margin_bottom = 8
	pill_style.border_width_left = 2
	pill_style.border_width_right = 2
	pill_style.border_width_top = 2
	pill_style.border_width_bottom = 2
	pill_style.border_color = Color(0.98, 0.55, 0.22)
	pill.add_theme_stylebox_override("panel", pill_style)
	top_bar.add_child(pill)

	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 16)
	pill.add_child(pill_row)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 22)
	_score_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))
	pill_row.add_child(_score_label)

	_streak_label = Label.new()
	_streak_label.add_theme_font_size_override("font_size", 20)
	_streak_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.72))
	pill_row.add_child(_streak_label)

	_best_label = Label.new()
	_best_label.add_theme_font_size_override("font_size", 20)
	_best_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	pill_row.add_child(_best_label)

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
	_hint_label.offset_left = -320.0
	_hint_label.offset_right = 320.0
	_hint_label.offset_top = 84.0
	_hint_label.offset_bottom = 114.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_color", Color.WHITE)
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.14, 0.24, 0.85))
	_hint_label.add_theme_constant_override("shadow_offset_x", 2)
	_hint_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud_layer.add_child(_hint_label)


func _make_hud_button(bg: Color) -> Button:
	var btn := Button.new()
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.corner_radius_top_left = 16
	st.corner_radius_top_right = 16
	st.corner_radius_bottom_left = 16
	st.corner_radius_bottom_right = 16
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", st)
	var st_hover := st.duplicate() as StyleBoxFlat
	st_hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", st_hover)
	return btn


func _on_stickers_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.open_sticker_book()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if score > 0:
		GameState.record_minigame_score("ground_is_lava", score)
		SaveSync.sync_with_cloud()
	SceneRouter.goto_main_menu()


func _on_language_changed(_lang: String) -> void:
	_refresh_objective()
	_refresh_hud_texts()


func _refresh_objective() -> void:
	GameState.set_objective(
		"O Chão é Lava — Pegue Estrelas!",
		"Ground is Lava — Collect Stars!",
		[{"id": "clear_wave", "icon": "star", "done": wave > 1}]
	)


func _refresh_hud_texts() -> void:
	if _score_label != null:
		_score_label.text = GameState.tr_text("Pontos: %d" % score, "Score: %d" % score)
	if _streak_label != null:
		_streak_label.text = GameState.tr_text("Estrelas: %d" % streak, "Stars: %d" % streak)
	if _best_label != null:
		_best_label.text = GameState.tr_text("Recorde: %d" % best_score, "Best: %d" % best_score)
	if _stickers_btn != null:
		_stickers_btn.text = GameState.tr_text("Adesivos", "Stickers")
	if _menu_btn != null:
		_menu_btn.text = GameState.tr_text("Menu", "Menu")
	if _hint_label != null:
		_hint_label.text = GameState.tr_text(
			"Pule nas plataformas e nos sapinhos de mola sem tocar na lava!",
			"Jump across platforms & spring frogs without touching the lava!"
		)


func _build_spring_frog(parent: Node3D, frog_name: String, pos: Vector3, bounce_vel: float) -> void:
	var frog_area := Area3D.new()
	frog_area.name = frog_name
	frog_area.position = pos
	frog_area.monitoring = true
	frog_area.monitorable = false
	frog_area.collision_layer = 0
	frog_area.collision_mask = 1
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.72
	cyl.height = 0.52
	col.shape = cyl
	col.position.y = 0.24
	frog_area.add_child(col)
	parent.add_child(frog_area)

	_add_cylinder(frog_area, "Base", Vector3(0.0, 0.05, 0.0), 0.72, 0.10, Color(0.24, 0.30, 0.44), false)
	_add_cylinder(frog_area, "SpringCoil", Vector3(0.0, 0.18, 0.0), 0.30, 0.20, Color(0.96, 0.84, 0.22), false)

	var top := Node3D.new()
	top.name = "FrogBody"
	top.position.y = 0.28
	frog_area.add_child(top)
	_add_cylinder(top, "Seat", Vector3(0.0, 0.0, 0.0), 0.64, 0.16, Color(0.28, 0.80, 0.36), false)
	_add_sphere(top, "EyeL", Vector3(0.20, 0.14, -0.20), 0.10, Color.WHITE, false)
	_add_sphere(top, "EyeR", Vector3(0.20, 0.14, 0.20), 0.10, Color.WHITE, false)
	_add_sphere(top, "PupilL", Vector3(0.26, 0.16, -0.20), 0.05, Color(0.10, 0.12, 0.18), false)
	_add_sphere(top, "PupilR", Vector3(0.26, 0.16, 0.20), 0.05, Color(0.10, 0.12, 0.18), false)

	var frog_idx := _spring_frogs.size()
	_spring_frogs.append({"area": frog_area, "top": top, "cooldown": 0.0, "squash": 0.0})
	frog_area.body_entered.connect(func(body: Node) -> void:
		if not body.is_in_group("player"):
			return
		var entry: Dictionary = _spring_frogs[frog_idx]
		if float(entry.get("cooldown", 0.0)) > 0.0:
			return
		entry["cooldown"] = 0.22
		entry["squash"] = 0.26
		if "velocity" in body:
			body.velocity.y = bounce_vel
		var vis := body.get_node_or_null("CharacterVisual")
		if vis != null and vis.has_method("trigger_jump_squash"):
			vis.call("trigger_jump_squash")
		AudioManager.play_sfx("jump")
		AudioManager.play_sfx("bop")
		_on_spring_frog_bounced(body, frog_area)
	)


func _build_star_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "StarVisual"
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.86, 0.18)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.78, 0.12)
	gold.emission_energy_multiplier = 0.55

	var b1 := MeshInstance3D.new()
	var m1 := BoxMesh.new()
	m1.size = Vector3(0.46, 0.46, 0.14)
	b1.mesh = m1
	b1.material_override = gold
	root.add_child(b1)

	var b2 := MeshInstance3D.new()
	b2.mesh = m1
	b2.rotation_degrees.z = 45.0
	b2.material_override = gold
	root.add_child(b2)
	return root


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


func _make_lava_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "LavaEmberParticles"
	p.amount = 28
	p.lifetime = 1.6
	p.preprocess = 1.0
	p.position = Vector3(0.0, 0.22, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9.5, 0.15, 3.2)
	var sph := SphereMesh.new()
	sph.radius = 0.085
	sph.height = 0.17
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


func _add_moving_platform(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, override_mat: Material = null) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	if override_mat != null:
		mi.material_override = override_mat
	else:
		mi.material_override = BackdropDiorama.make_painted_prop_material(color, "soft")
	body.add_child(mi)
	return body


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool, override_mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	if override_mat != null:
		mi.material_override = override_mat
	else:
		mi.material_override = BackdropDiorama.make_painted_prop_material(color, "soft")
	mi.position = pos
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
	cyl.radial_segments = 16
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.84
	mi.material_override = mat
	mi.position = pos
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


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.80
	mi.material_override = mat
	mi.position = pos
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
