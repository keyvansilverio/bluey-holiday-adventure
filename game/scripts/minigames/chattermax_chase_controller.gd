extends Node3D

const ROUND_DURATION := 45.0
const ARENA_MIN := Vector3(-6.2, -1.0, -2.2)
const ARENA_MAX := Vector3(6.2, 8.0, 2.4)

const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")
const FAMILY_NPC_SCRIPT := preload("res://scripts/core/family_npc.gd")

var score: int = 0
var combo: int = 0
var best_score: int = 0
var time_left: float = ROUND_DURATION
var round_over: bool = false

var _combo_timer: float = 0.0
var _player: Node3D
var _cheering_npcs: Array[FamilyNPC] = []
var _camera: Camera3D
var _env: WorldEnvironment
var _sun_light: DirectionalLight3D

var _waypoints: Array[Vector3] = [
	Vector3(-4.6, 0.15, -1.2),
	Vector3(-2.4, 0.95, 0.6),
	Vector3(0.0, 0.15, 0.2),
	Vector3(2.4, 0.95, -0.8),
	Vector3(4.6, 0.15, 1.2),
	Vector3(-3.6, 0.15, 1.4),
	Vector3(3.6, 0.15, -1.4),
	Vector3(0.0, 0.15, 1.5),
]

var _red_node: Node3D
var _red_vis: CharacterVisual
var _red_area: Area3D
var _red_target: Vector3 = Vector3(2.0, 0.25, 0.5)
var _red_pause: float = 0.0
var _red_catch_cooldown: float = 0.0
var _catch_burst: CPUParticles3D

var _decoys: Array[Dictionary] = []

var _hud_layer: CanvasLayer
var _score_label: Label
var _combo_label: Label
var _best_label: Label
var _timer_label: Label
var _stickers_btn: Button
var _menu_btn: Button
var _restart_btn: Button

var _end_panel: PanelContainer
var _end_title_label: Label
var _end_summary_label: Label
var _end_play_btn: Button
var _end_stickers_btn: Button
var _end_menu_btn: Button


func _ready() -> void:
	_setup_lighting_and_camera()
	_build_arena()
	_build_arena_walls()
	_spawn_characters()
	_spawn_chattermax_actors()
	_load_shared_hud()
	_build_minigame_hud()
	_connect_signals()

	best_score = int(GameState.minigame_high_scores.get("chattermax_chase", 0))
	_start_new_round()
	if DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy":
		AudioManager.play_music("minigame")


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	if has_node("/root/AudioManager"):
		var am := get_node("/root/AudioManager")
		if am.has_method("play_music"):
			am.call("play_music", "stop")


func _process(delta: float) -> void:
	if round_over:
		return

	time_left = maxf(0.0, time_left - delta)
	if combo > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			combo = 0

	if _red_catch_cooldown > 0.0:
		_red_catch_cooldown -= delta

	_tick_red_chattermax(delta)
	_tick_decoys(delta)
	_refresh_hud_texts()

	if time_left <= 0.0:
		_finish_round()


func _setup_lighting_and_camera() -> void:
	_env = WorldEnvironment.new()
	_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.84, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.96, 0.94)
	env.ambient_light_energy = 0.75
	_env.environment = env
	add_child(_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-46.0, 24.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.97, 0.90)
	_sun_light.light_energy = 1.08
	_sun_light.shadow_enabled = true
	add_child(_sun_light)

	BackdropDiorama.attach(self, "res://assets/art/bg_backyard.png", "backyard", -5.8)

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
		_camera.call("set_room_bounds", Vector3(-1.8, 2.6, 8.2), Vector3(1.8, 5.2, 10.2))
	add_child(_camera)


func _build_arena() -> void:
	var root := Node3D.new()
	root.name = "ChaseArena"
	add_child(root)

	var grass_mat := BackdropDiorama.make_textured_floor_material("grass")
	var wood_mat := BackdropDiorama.make_textured_floor_material("wood")
	var cushion_mat := BackdropDiorama.make_painted_prop_material(Color(0.92, 0.48, 0.34), "stripes")
	var bench_mat := BackdropDiorama.make_painted_prop_material(Color(0.96, 0.78, 0.24), "dots")

	# Full-depth backyard lawn extending z = -4.2 .. +13.0 with wide X wings (zero empty bottom strip!)
	_add_box(root, "Floor", Vector3(28.0, 0.4, 17.2), Vector3(0.0, -0.2, 4.4), Color(0.45, 0.78, 0.34), false, grass_mat)

	# Queenslander veranda porch + low white picket fence behind playfield
	_add_box(root, "VerandaDeck", Vector3(7.0, 0.4, 1.6), Vector3(-4.5, 0.2, -3.3), Color(0.84, 0.66, 0.44), false, wood_mat)
	for i in range(-8, 9):
		_add_box(root, "FencePost_%d" % i, Vector3(0.20, 0.84, 0.12), Vector3(float(i) * 1.05, 0.42, -3.75), Color(0.96, 0.95, 0.90), false)
	_add_box(root, "FenceRail", Vector3(17.6, 0.14, 0.10), Vector3(0.0, 0.58, -3.75), Color(0.94, 0.93, 0.88), false)

	# Center cozy Watermelon Rug & backyard picnic props
	var rug_mat := BackdropDiorama.make_cozy_rug_material("watermelon")
	_add_cylinder(root, "WatermelonRug", 2.25, 0.035, Vector3(0.0, 0.018, 0.25), Color(0.95, 0.42, 0.52), false, rug_mat)
	var fg_blanket := _add_box(root, "PicnicBlanket", Vector3(4.2, 0.028, 2.2), Vector3(0.2, 0.014, 4.4), Color(0.95, 0.86, 0.64), false)
	fg_blanket.material_override = BackdropDiorama.make_cozy_rug_material("chevron")

	# Jumpable cozy garden benches / low tables in 2.5D
	_add_box(root, "GardenBenchL", Vector3(2.0, 0.72, 1.15), Vector3(-2.4, 0.36, 0.6), Color(0.96, 0.78, 0.24), true, bench_mat)
	_add_box(root, "GardenBenchR", Vector3(2.0, 0.72, 1.15), Vector3(2.4, 0.36, -0.8), Color(0.92, 0.48, 0.34), true, cushion_mat)
	_add_box(root, "CupboardProp", Vector3(1.5, 1.8, 0.9), Vector3(5.2, 0.9, -2.8), Color(0.84, 0.66, 0.44), false, wood_mat)

	# Cozy non-colliding foreground props at z = +3.3 .. +6.0
	for spec in [
		{"kind": "wildflowers", "pos": Vector3(-5.8, 0.0, 3.8)},
		{"kind": "floor_cushion", "pos": Vector3(-3.0, 0.0, 4.2)},
		{"kind": "toy_blocks", "pos": Vector3(-0.8, 0.0, 5.1)},
		{"kind": "picnic_basket", "pos": Vector3(1.6, 0.0, 4.6)},
		{"kind": "grass_tuft", "pos": Vector3(4.2, 0.0, 3.9)},
		{"kind": "wildflowers", "pos": Vector3(6.0, 0.0, 4.9)},
	]:
		BackdropDiorama.build_cozy_foreground_prop(root, str(spec["kind"]), spec["pos"])


func _build_arena_walls() -> void:
	var static_body := StaticBody3D.new()
	static_body.name = "ArenaCollider"
	add_child(static_body)
	_add_collision_box(static_body, Vector3(30.0, 1.0, 18.0), Vector3(0.0, -0.5, 4.0))
	_add_collision_box(static_body, Vector3(20.0, 5.0, 0.6), Vector3(0.0, 2.5, -2.75))
	_add_collision_box(static_body, Vector3(20.0, 5.0, 0.6), Vector3(0.0, 2.5, 2.85))
	_add_collision_box(static_body, Vector3(0.6, 5.0, 12.0), Vector3(-6.75, 2.5, 0.0))
	_add_collision_box(static_body, Vector3(0.6, 5.0, 12.0), Vector3(6.75, 2.5, 0.0))


func _spawn_characters() -> void:
	var active_id := String(GameState.active_character)
	if active_id.is_empty():
		active_id = "bluey"

	var ps := load("res://scripts/core/player_controller.gd")
	_player = CharacterBody3D.new()
	if ps != null:
		_player.set_script(ps)
	_player.name = "Player"
	_player.position = Vector3(-1.5, 0.15, 0.5)
	_player.set("character_id", active_id)
	_player.set("side_scroll_2d", false)
	_player.set("bounds_min", ARENA_MIN)
	_player.set("bounds_max", ARENA_MAX)
	add_child(_player)

	if _camera != null and _camera.has_method("snap_to_target"):
		_camera.set("target_path", _player.get_path())
		_camera.call("snap_to_target")

	# Cheering 3D FamilyNPCs behind the z = 0.0 lane (no companion crowding!)
	_cheering_npcs.clear()
	for spec in [
		{"id": "bandit", "pt": "Papai", "en": "Dad", "x": -3.4},
		{"id": "uncle_rad", "pt": "Tio Rad", "en": "Uncle Rad", "x": 0.2},
		{"id": "chilli", "pt": "Mamãe", "en": "Mum", "x": 3.4},
	]:
		var npc: FamilyNPC = FAMILY_NPC_SCRIPT.new()
		npc.name = "Cheer_" + str(spec["id"])
		npc.character_id = str(spec["id"])
		npc.display_name_pt = str(spec["pt"])
		npc.display_name_en = str(spec["en"])
		npc.position = Vector3(float(spec["x"]), 0.15, -1.55)
		npc.wander_radius = 0.65
		add_child(npc)
		_cheering_npcs.append(npc)


func _spawn_chattermax_actors() -> void:
	# Red Chattermax (the real target!)
	_red_node = Node3D.new()
	_red_node.name = "RedChattermax"
	_red_node.position = _waypoints[2]
	add_child(_red_node)
	_red_vis = _build_chattermax_mesh(true) as CharacterVisual
	_red_node.add_child(_red_vis)

	_catch_burst = _make_catch_burst()
	add_child(_catch_burst)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.45
	torus.outer_radius = 0.58
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.04, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.86, 0.20, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	_red_node.add_child(ring)

	_red_area = INTERACTABLE_SCRIPT.new()
	_red_area.name = "RedCatchArea"
	_red_area.set("interact_id", "red_chattermax")
	_red_area.set("prompt_pt", "Pegar!")
	_red_area.set("prompt_en", "Catch!")
	_red_area.set("show_objective_arrow", true)
	_red_area.set("auto_pickup", true)
	_red_area.set("one_shot", false)
	_red_area.set("indicator_height", 1.25)
	_red_area.set("trigger_radius", 1.15)
	_red_area.connect("interacted", _on_red_caught)
	_red_node.add_child(_red_area)

	# 3 Blue Decoy Chattermaxes
	_decoys.clear()
	for i in range(3):
		var d_node := Node3D.new()
		d_node.name = "BlueDecoy_%d" % i
		d_node.position = _waypoints[(i * 2 + 1) % _waypoints.size()]
		add_child(d_node)
		var d_vis := _build_chattermax_mesh(false) as CharacterVisual
		d_node.add_child(d_vis)

		var d_area := INTERACTABLE_SCRIPT.new()
		d_area.name = "DecoyArea_%d" % i
		d_area.set("interact_id", "blue_decoy_%d" % i)
		d_area.set("show_objective_arrow", false)
		d_area.set("show_prompt_badge", false)
		d_area.set("auto_pickup", true)
		d_area.set("one_shot", false)
		d_area.set("trigger_radius", 0.95)
		d_area.connect("interacted", _on_decoy_touched.bind(i))
		d_node.add_child(d_area)

		_decoys.append({
			"node": d_node,
			"vis": d_vis,
			"target": _waypoints[(i + 3) % _waypoints.size()],
			"pause": float(i) * 0.4,
			"cooldown": 0.0,
		})


func _on_red_caught(_by_player: Node) -> void:
	if round_over or _red_catch_cooldown > 0.0:
		return
	_red_catch_cooldown = 0.45
	combo += 1
	_combo_timer = 5.5
	var points := 100 + (combo - 1) * 50
	score += points

	if combo >= 3:
		AudioManager.play_sfx("fanfare")
	else:
		AudioManager.play_sfx("sparkle")

	if is_instance_valid(_catch_burst) and is_instance_valid(_red_node):
		_catch_burst.global_position = _red_node.global_position + Vector3(0.0, 0.5, 0.0)
		_catch_burst.restart()
		_catch_burst.emitting = true
	if _camera != null and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.16)
	if is_instance_valid(_player):
		for c in _player.get_children():
			if c is CharacterVisual:
				(c as CharacterVisual).show_emote("star", 1.1)
				break
	for npc in _cheering_npcs:
		if is_instance_valid(npc) and npc._visual != null:
			npc._visual.trigger_happy_hop("heart")

	if score > best_score:
		best_score = score
		GameState.record_minigame_score("chattermax_chase", best_score)

	if combo == 3:
		GameState.emit_subtitle("Bluey", "Combo x3! Você é super rápido!", "3x Combo! You're super fast!", 2.2)

	GameState.mark_objective_item("catch_1")
	if score >= 500:
		GameState.mark_objective_item("score_500")

	_relocate_red_and_decoys()
	_refresh_hud_texts()


func _on_decoy_touched(_by_player: Node, decoy_idx: int) -> void:
	if round_over or decoy_idx < 0 or decoy_idx >= _decoys.size():
		return
	var d: Dictionary = _decoys[decoy_idx]
	if float(d.get("cooldown", 0.0)) > 0.0:
		return
	d["cooldown"] = 1.4
	combo = 0
	_combo_timer = 0.0
	AudioManager.play_sfx("oops")
	GameState.emit_subtitle(
		"Bingo",
		"Ops! Esse é o Chattermax azul antigo!",
		"Oops! That's the old blue Chattermax!",
		2.2
	)
	d["target"] = _pick_far_waypoint((d["node"] as Node3D).position)
	_refresh_hud_texts()


func _relocate_red_and_decoys() -> void:
	if is_instance_valid(_red_node):
		var new_spot := _pick_far_waypoint(_player.global_position if is_instance_valid(_player) else _red_node.position)
		_red_node.position = new_spot
		_red_target = _pick_far_waypoint(new_spot)
		_red_pause = 0.35

	# Spawn a blue decoy near Red Chattermax in 2.5D to keep the twist playful!
	if not _decoys.is_empty():
		var d0: Dictionary = _decoys[0]
		var dn := d0["node"] as Node3D
		if is_instance_valid(dn):
			dn.position = Vector3(
				clampf(_red_node.position.x + randf_range(-1.8, 1.8), -5.6, 5.6),
				_red_node.position.y,
				clampf(_red_node.position.z + randf_range(-0.9, 0.9), -1.8, 1.8)
			)
			d0["target"] = _pick_far_waypoint(dn.position)


func _pick_far_waypoint(from_pos: Vector3) -> Vector3:
	var best_wp := _waypoints[0]
	var best_dist := -1.0
	for wp in _waypoints:
		var d := wp.distance_to(from_pos) + randf_range(0.0, 2.2)
		if d > best_dist:
			best_dist = d
			best_wp = wp
	return best_wp


func _tick_red_chattermax(delta: float) -> void:
	if not is_instance_valid(_red_node):
		return
	if _red_pause > 0.0:
		_red_pause -= delta
		_red_node.position.y = _red_target.y + absf(sin(Time.get_ticks_msec() * 0.012)) * 0.16
		if is_instance_valid(_red_vis):
			_red_vis.update_motion(0.0, true, true, delta)
		return

	var flat_diff := Vector2(_red_target.x - _red_node.position.x, _red_target.z - _red_node.position.z)
	var dist := flat_diff.length()
	_red_node.position.y = lerpf(_red_node.position.y, _red_target.y, clampf(delta * 7.5, 0.0, 1.0))
	if dist < 0.25:
		_red_target = _pick_far_waypoint(_red_node.position)
		_red_pause = 0.45
	else:
		var dir2 := flat_diff / dist
		var speed := 3.6 + minf(float(combo) * 0.25, 1.6)
		_red_node.position.x += dir2.x * (speed * delta)
		_red_node.position.z += dir2.y * (speed * delta)
		if is_instance_valid(_red_vis):
			_red_vis.update_motion(0.85, dir2.x >= 0.0, true, delta)


func _tick_decoys(delta: float) -> void:
	for d in _decoys:
		if float(d.get("cooldown", 0.0)) > 0.0:
			d["cooldown"] = maxf(0.0, float(d["cooldown"]) - delta)
		var dn := d["node"] as Node3D
		var dvis := d.get("vis", null) as CharacterVisual
		if not is_instance_valid(dn):
			continue
		var tgt: Vector3 = d["target"]
		if float(d["pause"]) > 0.0:
			d["pause"] = float(d["pause"]) - delta
			dn.position.y = tgt.y + absf(sin(Time.get_ticks_msec() * 0.009)) * 0.12
			if is_instance_valid(dvis):
				dvis.update_motion(0.0, true, true, delta)
			continue
		var flat_diff := Vector2(tgt.x - dn.position.x, tgt.z - dn.position.z)
		var dist := flat_diff.length()
		dn.position.y = lerpf(dn.position.y, tgt.y, clampf(delta * 6.0, 0.0, 1.0))
		if dist < 0.25:
			d["target"] = _pick_far_waypoint(dn.position)
			d["pause"] = randf_range(0.4, 0.9)
		else:
			var dir2 := flat_diff / dist
			dn.position.x += dir2.x * (2.6 * delta)
			dn.position.z += dir2.y * (2.6 * delta)
			if is_instance_valid(dvis):
				dvis.update_motion(0.65, dir2.x >= 0.0, true, delta)


func _start_new_round() -> void:
	score = 0
	combo = 0
	_combo_timer = 0.0
	time_left = ROUND_DURATION
	round_over = false
	_red_catch_cooldown = 0.0

	if is_instance_valid(_end_panel):
		_end_panel.visible = false
	if is_instance_valid(_player) and "movement_locked" in _player:
		_player.set("movement_locked", false)

	_relocate_red_and_decoys()
	_refresh_objective()
	_refresh_hud_texts()
	GameState.emit_subtitle(
		"Bluey",
		"Pegue o Chattermax vermelho! Cuidado com os azuis antigos!",
		"Catch the red Chattermax! Watch out for the old blue decoys!",
		3.5
	)


func _finish_round() -> void:
	round_over = true
	AudioManager.play_sfx("fanfare")
	if is_instance_valid(_player) and "movement_locked" in _player:
		_player.set("movement_locked", true)

	GameState.record_minigame_score("chattermax_chase", score)
	best_score = maxi(best_score, int(GameState.minigame_high_scores.get("chattermax_chase", 0)))
	SaveSync.sync_with_cloud()

	_refresh_hud_texts()
	if is_instance_valid(_end_panel):
		_end_panel.visible = true


func _load_shared_hud() -> void:
	var hud_path := "res://scenes/ui/hud_overlay.tscn"
	if ResourceLoader.exists(hud_path):
		var packed := load(hud_path) as PackedScene
		if packed != null:
			add_child(packed.instantiate())


func _build_minigame_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ChattermaxChaseHUD"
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
	pill_style.bg_color = Color(0.14, 0.24, 0.46, 0.92)
	pill_style.set_corner_radius_all(20)
	pill_style.set_border_width_all(2)
	pill_style.border_color = Color(0.98, 0.85, 0.25, 0.95)
	pill_style.content_margin_left = 18
	pill_style.content_margin_right = 18
	pill_style.content_margin_top = 8
	pill_style.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", pill_style)
	top_bar.add_child(pill)

	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 16)
	pill.add_child(pill_row)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 21)
	_score_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))
	pill_row.add_child(_score_label)

	_combo_label = Label.new()
	_combo_label.add_theme_font_size_override("font_size", 20)
	_combo_label.add_theme_color_override("font_color", Color(0.98, 0.54, 0.46))
	pill_row.add_child(_combo_label)

	_best_label = Label.new()
	_best_label.add_theme_font_size_override("font_size", 19)
	_best_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	pill_row.add_child(_best_label)

	_timer_label = Label.new()
	_timer_label.add_theme_font_size_override("font_size", 21)
	_timer_label.add_theme_color_override("font_color", Color(0.60, 0.96, 0.66))
	pill_row.add_child(_timer_label)

	_restart_btn = _make_hud_button(Color(0.24, 0.65, 0.42))
	_restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_new_round()
	)
	top_bar.add_child(_restart_btn)

	_stickers_btn = _make_hud_button(Color(0.20, 0.46, 0.82))
	_stickers_btn.pressed.connect(_on_stickers_pressed)
	top_bar.add_child(_stickers_btn)

	_menu_btn = _make_hud_button(Color(0.86, 0.36, 0.28))
	_menu_btn.pressed.connect(_on_menu_pressed)
	top_bar.add_child(_menu_btn)

	# Round-over overlay card
	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -280.0
	_end_panel.offset_right = 280.0
	_end_panel.offset_top = -150.0
	_end_panel.offset_bottom = 150.0
	var end_sb := StyleBoxFlat.new()
	end_sb.bg_color = Color(0.99, 0.97, 0.91, 0.98)
	end_sb.border_color = Color(0.14, 0.28, 0.52)
	end_sb.set_border_width_all(4)
	end_sb.set_corner_radius_all(24)
	end_sb.content_margin_left = 28
	end_sb.content_margin_right = 28
	end_sb.content_margin_top = 24
	end_sb.content_margin_bottom = 24
	_end_panel.add_theme_stylebox_override("panel", end_sb)
	_hud_layer.add_child(_end_panel)

	var end_vbox := VBoxContainer.new()
	end_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vbox.add_theme_constant_override("separation", 16)
	_end_panel.add_child(end_vbox)

	_end_title_label = Label.new()
	_end_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title_label.add_theme_font_size_override("font_size", 32)
	_end_title_label.add_theme_color_override("font_color", Color(0.12, 0.24, 0.44))
	end_vbox.add_child(_end_title_label)

	_end_summary_label = Label.new()
	_end_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_summary_label.add_theme_font_size_override("font_size", 22)
	_end_summary_label.add_theme_color_override("font_color", Color(0.22, 0.34, 0.52))
	end_vbox.add_child(_end_summary_label)

	var end_btns := HBoxContainer.new()
	end_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	end_btns.add_theme_constant_override("separation", 14)
	end_vbox.add_child(end_btns)

	_end_play_btn = _make_hud_button(Color(0.24, 0.65, 0.42))
	_end_play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_new_round()
	)
	end_btns.add_child(_end_play_btn)

	_end_stickers_btn = _make_hud_button(Color(0.20, 0.46, 0.82))
	_end_stickers_btn.pressed.connect(_on_stickers_pressed)
	end_btns.add_child(_end_stickers_btn)

	_end_menu_btn = _make_hud_button(Color(0.86, 0.36, 0.28))
	_end_menu_btn.pressed.connect(_on_menu_pressed)
	end_btns.add_child(_end_menu_btn)


func _make_hud_button(bg: Color) -> Button:
	var btn := Button.new()
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(16)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", st)
	var st_hover := st.duplicate() as StyleBoxFlat
	st_hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", st_hover)
	return btn


func _connect_signals() -> void:
	GameState.language_changed.connect(_on_language_changed)


func _on_language_changed(_lang: String) -> void:
	_refresh_objective()
	_refresh_hud_texts()


func _on_stickers_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.open_sticker_book()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if score > 0:
		GameState.record_minigame_score("chattermax_chase", score)
		SaveSync.sync_with_cloud()
	SceneRouter.goto_main_menu()


func _refresh_objective() -> void:
	GameState.set_objective(
		"Caça ao Chattermax — Pegue o Vermelho!",
		"Chattermax Chase — Catch the Red One!",
		[
			{"id": "catch_1", "icon": "star", "done": score >= 100},
			{"id": "score_500", "icon": "star", "done": score >= 500},
		]
	)


func _refresh_hud_texts() -> void:
	if _score_label != null:
		_score_label.text = GameState.tr_text("Pontos: %d" % score, "Score: %d" % score)
	if _combo_label != null:
		_combo_label.text = "Combo x%d" % maxi(1, combo) if combo > 1 else GameState.tr_text("Combo x1", "Combo x1")
	if _best_label != null:
		_best_label.text = GameState.tr_text("Recorde: %d" % best_score, "Best: %d" % best_score)
	if _timer_label != null:
		_timer_label.text = "%ds" % ceili(time_left)
	if _restart_btn != null:
		_restart_btn.text = GameState.tr_text("Reiniciar", "Restart")
	if _stickers_btn != null:
		_stickers_btn.text = GameState.tr_text("Adesivos", "Stickers")
	if _menu_btn != null:
		_menu_btn.text = GameState.tr_text("Menu", "Menu")
	if _end_title_label != null:
		_end_title_label.text = GameState.tr_text("Tempo Esgotado!", "Time's Up!")
	if _end_summary_label != null:
		_end_summary_label.text = GameState.tr_text(
			"Pontuação: %d   •   Recorde: %d" % [score, best_score],
			"Score: %d   •   Best: %d" % [score, best_score]
		)
	if _end_play_btn != null:
		_end_play_btn.text = GameState.tr_text("Jogar de Novo", "Play Again")
	if _end_stickers_btn != null:
		_end_stickers_btn.text = GameState.tr_text("Adesivos", "Stickers")
	if _end_menu_btn != null:
		_end_menu_btn.text = GameState.tr_text("Menu", "Menu")


func _build_chattermax_mesh(is_red: bool) -> Node3D:
	var vis: CharacterVisual = CHARACTER_VISUAL_SCRIPT.new()
	vis.name = "ChattermaxSprite"
	vis.character_id = "chattermax"
	vis.show_active_ring = false
	vis.ready.connect(func() -> void:
		if not is_red:
			vis.set_tint(Color(0.32, 0.68, 1.0, 1.0))
	, CONNECT_ONE_SHOT)
	return vis


func _make_catch_burst() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "CatchBurst"
	p.amount = 20
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	var sph := SphereMesh.new()
	sph.radius = 0.08
	sph.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.86, 0.22, 0.95)
	sph.material = mat
	p.mesh = sph
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 80.0
	p.gravity = Vector3(0.0, -3.5, 0.0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.2
	return p


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, with_col: bool, mat_override: Material = null) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = box
	mi.material_override = mat_override if mat_override != null else mat
	mi.position = pos
	parent.add_child(mi)
	if with_col:
		var body := StaticBody3D.new()
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)
	return mi


func _add_cylinder(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, color: Color, _with_col: bool, mat_override: Material = null) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 22
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = cyl
	mi.material_override = mat_override if mat_override != null else mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = sph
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
