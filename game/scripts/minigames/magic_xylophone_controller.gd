extends Node3D

const DIALOGUE_JSON_PATH := "res://data/dialogues_ep4.json"
const HUD_OVERLAY_SCENE_PATH := "res://scenes/ui/hud_overlay.tscn"

const CREEK_BUILDER_SCRIPT := preload("res://scripts/episodes/creek_builder.gd")
const PLAYER_SCRIPT := preload("res://scripts/core/player_controller.gd")
const CAMERA_SCRIPT := preload("res://scripts/core/camera_diorama.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/core/interactable.gd")
const CHARACTER_VISUAL_SCRIPT := preload("res://scripts/core/character_visual.gd")
const BACKDROP_SCRIPT := preload("res://scripts/core/backdrop_diorama.gd")
const WONDER_BLOCK_SCRIPT := preload("res://scripts/core/wonder_block.gd")
const WONDER_STAR_SCRIPT := preload("res://scripts/core/wonder_star.gd")
const SPRING_PAD_SCRIPT := preload("res://scripts/core/spring_pad_3d.gd")

const ARENA_MIN := Vector2(-5.8, -2.8)
const ARENA_MAX := Vector2(5.8, 2.8)
const ROUND_DURATION := 60.0
const FREEZE_RADIUS := 6.5
const FREEZE_DURATION := 8.0

var score: int = 0
var best_score: int = 0
var time_left: float = ROUND_DURATION
var freeze_count: int = 0
var unfreeze_count: int = 0
var round_active: bool = true

var _dialogues: Dictionary = {}
var _player: CharacterBody3D
var _camera: Camera3D
var _xylophone_node: Node3D
var _xylophone_interactable: Area3D
var _wave_ring: MeshInstance3D
var _wave_progress: float = -1.0
var _xylo_cooldown: float = 0.0
var _unfreeze_combo: int = 0
var _burst_particles: CPUParticles3D

var _targets: Array[Dictionary] = []

var _hud_layer: CanvasLayer
var _score_label: Label
var _timer_label: Label
var _best_label: Label
var _replay_btn: Button
var _hint_label: Label


func _ready() -> void:
	_load_dialogues()
	_setup_environment_and_camera()
	BACKDROP_SCRIPT.attach(self, "res://assets/art/bg_heeler_playroom.png", "house", -4.3)
	_build_arena()
	_spawn_player()
	_spawn_xylophone()
	_spawn_arena_wonder_toys()
	_spawn_family_targets()
	_mount_shared_hud()
	_build_minigame_hud()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("minigame")

	best_score = int(GameState.minigame_high_scores.get("magic_xylophone", 0))
	GameState.language_changed.connect(_on_language_changed)

	_refresh_objective()
	_refresh_hud()

	var intro: Array = _dialogues.get("magic_xylophone", {}).get("intro", [])
	if not intro.is_empty():
		var line: Dictionary = intro[0]
		GameState.emit_subtitle(str(line.get("speaker", "Bluey")), str(line.get("pt", "")), str(line.get("en", "")), float(line.get("duration", 4.0)))


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)


func _process(delta: float) -> void:
	if _xylo_cooldown > 0.0:
		_xylo_cooldown = maxf(0.0, _xylo_cooldown - delta)

	_tick_wave_ring(delta)
	_tick_targets(delta)

	if round_active:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_finish_round()
		_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not round_active:
		return
	var click_pos := Vector2.ZERO
	var is_click := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		click_pos = event.position
		is_click = true
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
		is_click = true
	if not is_click or _camera == null:
		return

	var ray_origin := _camera.project_ray_origin(click_pos)
	var ray_dir := _camera.project_ray_normal(click_pos)
	if absf(ray_dir.y) < 0.001:
		return
	var t := -ray_origin.y / ray_dir.y
	if t <= 0.0:
		return
	var hit_world := ray_origin + ray_dir * t

	# Check if user tapped a frozen character tail or the xylophone directly
	for i in _targets.size():
		var tgt: Dictionary = _targets[i]
		if bool(tgt["frozen"]):
			var node: Node3D = tgt["node"]
			if is_instance_valid(node) and hit_world.distance_to(node.global_position) <= 1.45:
				_unfreeze_target(i)
				return

	if is_instance_valid(_xylophone_node) and hit_world.distance_to(_xylophone_node.global_position) <= 1.6:
		strike_xylophone()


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


func _setup_environment_and_camera() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.84, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.96, 0.92)
	env.ambient_light_energy = 0.76
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.97, 0.88)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-46.0, 24.0, 0.0)
	add_child(sun)

	_camera = get_node_or_null("CameraDiorama")
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "CameraDiorama"
		_camera.set_script(CAMERA_SCRIPT)
		add_child(_camera)
	_camera.current = true
	_camera.position = Vector3(0.0, 3.0, 9.2)
	if _camera.has_method("set_room_bounds"):
		_camera.set("offset", Vector3(0.0, 3.0, 9.2))
		_camera.set("pitch_degrees", -13.0)
		_camera.call("set_room_bounds", Vector3(-1.5, 2.4, 7.8), Vector3(1.5, 5.2, 10.2))


func _build_arena() -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	add_child(arena)

	# Warm timber floor + open-stage low timber baseboards (so painted backdrop fills background)
	var floor_mesh := _add_box(arena, "Floor", Vector3(0.0, -0.25, 0.0), Vector3(15.0, 0.5, 9.0), Color(0.86, 0.70, 0.49), true)
	floor_mesh.material_override = BACKDROP_SCRIPT.make_textured_floor_material("wood")
	var apron := _add_box(arena, "FloorFrontApron", Vector3(0.0, -0.82, 4.1), Vector3(16.0, 1.15, 0.6), Color(0.68, 0.50, 0.32), false)
	apron.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.68, 0.50, 0.32), "soft")
	var back_trim := _add_box(arena, "BackBaseboard", Vector3(0.0, 0.22, -3.7), Vector3(15.0, 0.45, 0.28), Color(0.92, 0.84, 0.68), true)
	back_trim.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.92, 0.84, 0.68), "soft")
	var left_trim := _add_box(arena, "LeftBaseboard", Vector3(-6.7, 0.22, 0.0), Vector3(0.28, 0.45, 9.0), Color(0.88, 0.80, 0.64), true)
	left_trim.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.88, 0.80, 0.64), "soft")
	var right_trim := _add_box(arena, "RightBaseboard", Vector3(6.7, 0.22, 0.0), Vector3(0.28, 0.45, 9.0), Color(0.88, 0.80, 0.64), true)
	right_trim.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.88, 0.80, 0.64), "soft")

	# Center star rug
	var rug := _add_cylinder(arena, "CenterRug", Vector3(0.0, 0.02, 0.0), 2.5, 0.04, Color(0.38, 0.72, 0.92), false)
	rug.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.38, 0.72, 0.92), "dots")
	var rug_in := _add_cylinder(arena, "CenterRugInner", Vector3(0.0, 0.03, 0.0), 1.9, 0.04, Color(0.98, 0.88, 0.42), false)
	rug_in.material_override = BACKDROP_SCRIPT.make_painted_prop_material(Color(0.98, 0.88, 0.42), "soft")

	# Invisible front/back boundaries
	var bounds := StaticBody3D.new()
	bounds.name = "Bounds"
	arena.add_child(bounds)
	_add_col_box(bounds, Vector3(0.0, 2.0, 3.45), Vector3(15.0, 5.0, 0.5))
	_add_col_box(bounds, Vector3(0.0, 2.0, -3.45), Vector3(15.0, 5.0, 0.5))
	_add_col_box(bounds, Vector3(-6.4, 2.0, 0.0), Vector3(0.5, 5.0, 9.0))
	_add_col_box(bounds, Vector3(6.4, 2.0, 0.0), Vector3(0.5, 5.0, 9.0))


func _spawn_player() -> void:
	_player = get_node_or_null("Player")
	if _player == null:
		_player = CharacterBody3D.new()
		_player.name = "Player"
		_player.set_script(PLAYER_SCRIPT)
		add_child(_player)
	_player.position = Vector3(-1.8, 0.15, 0.0)
	_player.set("side_scroll_2d", true)
	_player.set("bounds_min", Vector3(ARENA_MIN.x, -1.0, -0.5))
	_player.set("bounds_max", Vector3(ARENA_MAX.x, 8.0, 0.5))

	if is_instance_valid(_camera):
		_camera.set("target_path", _camera.get_path_to(_player))
		if _camera.has_method("snap_to_target"):
			_camera.call("snap_to_target")


func _spawn_xylophone() -> void:
	_xylophone_node = Node3D.new()
	_xylophone_node.name = "MagicXylophone"
	_xylophone_node.position = Vector3(0.0, 0.0, 0.0)
	add_child(_xylophone_node)

	var stand := _add_box(_xylophone_node, "Stand", Vector3(0.0, 0.25, 0.0), Vector3(1.5, 0.5, 0.7), Color(0.68, 0.48, 0.28), false)
	stand.material_override = BACKDROP_SCRIPT.make_textured_floor_material("wood")
	var bar_colors := [
		Color(0.95, 0.26, 0.26),
		Color(0.98, 0.58, 0.20),
		Color(0.99, 0.85, 0.20),
		Color(0.32, 0.78, 0.36),
		Color(0.24, 0.64, 0.94),
		Color(0.62, 0.40, 0.88),
	]
	for i in bar_colors.size():
		var bx := -0.55 + float(i) * 0.22
		var bl := 0.62 - float(i) * 0.03
		var bar := _add_box(_xylophone_node, "Bar_%d" % i, Vector3(bx, 0.55, 0.0), Vector3(0.16, 0.07, bl), bar_colors[i], false)
		bar.material_override = BACKDROP_SCRIPT.make_painted_prop_material(bar_colors[i], "soft")

	_xylophone_interactable = INTERACTABLE_SCRIPT.new()
	_xylophone_interactable.name = "XylophoneInteractable"
	_xylophone_interactable.position = Vector3(0.0, 0.45, 0.0)
	_xylophone_interactable.set("interact_id", "minigame_xylophone")
	_xylophone_interactable.set("action_kind", "use")
	_xylophone_interactable.set("prompt_pt", "Tocar!")
	_xylophone_interactable.set("prompt_en", "Strike!")
	_xylophone_interactable.set("show_objective_arrow", true)
	_xylophone_interactable.set("auto_pickup", false)
	_xylophone_interactable.set("one_shot", false)
	_xylophone_interactable.set("indicator_height", 1.35)
	_xylophone_interactable.set("trigger_radius", 2.0)
	_xylophone_interactable.connect("interacted", func(_p: Node) -> void:
		strike_xylophone()
	)
	_xylophone_node.add_child(_xylophone_interactable)

	# Expanding rainbow freeze ring
	_wave_ring = MeshInstance3D.new()
	_wave_ring.name = "FreezeWaveRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	_wave_ring.mesh = torus
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = Color(0.45, 0.86, 1.0, 0.85)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wave_ring.material_override = wmat
	_wave_ring.position = Vector3(0.0, 0.12, 0.0)
	_wave_ring.visible = false
	_xylophone_node.add_child(_wave_ring)

	_burst_particles = CPUParticles3D.new()
	_burst_particles.name = "MagicBurstParticles"
	_burst_particles.emitting = false
	_burst_particles.one_shot = true
	_burst_particles.amount = 18
	_burst_particles.lifetime = 0.65
	_burst_particles.explosiveness = 0.9
	var sp := SphereMesh.new()
	sp.radius = 0.08
	sp.height = 0.16
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.55, 0.92, 1.0)
	sp.material = smat
	_burst_particles.mesh = sp
	_burst_particles.direction = Vector3(0.0, 1.0, 0.0)
	_burst_particles.spread = 85.0
	_burst_particles.initial_velocity_min = 2.0
	_burst_particles.initial_velocity_max = 4.2
	_burst_particles.gravity = Vector3(0.0, -4.5, 0.0)
	add_child(_burst_particles)


func _spawn_arena_wonder_toys() -> void:
	for wb_pos in [Vector3(-4.0, 3.0, 0.0), Vector3(4.0, 3.0, 0.0)]:
		var wb: StaticBody3D = WONDER_BLOCK_SCRIPT.new()
		wb.position = wb_pos
		add_child(wb)

	for sp_pos in [Vector3(-5.2, 0.02, 0.0), Vector3(5.2, 0.02, 0.0)]:
		var pad: Area3D = SPRING_PAD_SCRIPT.new()
		pad.position = sp_pos
		pad.set("launch_power", 14.5)
		pad.set("pad_color", Color(0.28, 0.72, 0.94))
		add_child(pad)

	for star_pos in [
		Vector3(-5.2, 1.8, 0.0), Vector3(-2.6, 2.5, 0.0),
		Vector3(2.6, 2.5, 0.0), Vector3(5.2, 1.8, 0.0),
	]:
		var st: Area3D = WONDER_STAR_SCRIPT.new()
		st.position = star_pos
		add_child(st)


func _spawn_family_targets() -> void:
	_targets.clear()
	var specs := [
		{"id": "bandit", "pos": Vector3(-3.6, 0.1, -1.35)},
		{"id": "chilli", "pos": Vector3(3.6, 0.1, -1.35)},
		{"id": "bingo", "pos": Vector3(-1.8, 0.1, -1.55)},
		{"id": "mort", "pos": Vector3(1.8, 0.1, -1.55)},
	]

	for i in specs.size():
		var spec: Dictionary = specs[i]
		var cid: String = spec["id"]
		var node := Node3D.new()
		node.name = "Target_" + cid.capitalize()
		node.position = spec["pos"]
		add_child(node)

		var visual: Node3D
		var ice_overlay: MeshInstance3D
		if cid == "mort":
			var rig: Dictionary = CREEK_BUILDER_SCRIPT.create_granddad_mort_rig()
			var rig_root: Node3D = rig["root"]
			visual = rig["visual"]
			ice_overlay = rig["ice_overlay"]
			node.add_child(rig_root)
		else:
			visual = CHARACTER_VISUAL_SCRIPT.new()
			visual.set("character_id", cid)
			node.add_child(visual)

			ice_overlay = MeshInstance3D.new()
			var ice_box := BoxMesh.new()
			ice_box.size = Vector3(0.95, 1.75, 0.85)
			ice_overlay.mesh = ice_box
			ice_overlay.position = Vector3(0.0, 0.88, 0.0)
			var imat := StandardMaterial3D.new()
			imat.albedo_color = Color(0.58, 0.88, 1.0, 0.48)
			imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			imat.roughness = 0.12
			ice_overlay.material_override = imat
			ice_overlay.visible = false
			node.add_child(ice_overlay)

		var tail_area := INTERACTABLE_SCRIPT.new()
		tail_area.name = "TailInteractable_" + cid
		tail_area.position = Vector3(0.0, 0.45, 1.2)
		tail_area.set("interact_id", "tail_" + cid)
		tail_area.set("action_kind", "play")
		tail_area.set("prompt_pt", "Descongelar Rabo!")
		tail_area.set("prompt_en", "Unfreeze Tail!")
		tail_area.set("show_objective_arrow", false)
		tail_area.set("auto_pickup", false)
		tail_area.set("one_shot", false)
		tail_area.set("indicator_height", 1.55)
		tail_area.set("trigger_radius", 2.4)
		tail_area.call("set_enabled", false)
		tail_area.connect("interacted", _on_tail_interacted.bind(i))
		node.add_child(tail_area)

		_targets.append({
			"id": cid,
			"node": node,
			"visual": visual,
			"ice_overlay": ice_overlay,
			"tail_area": tail_area,
			"frozen": false,
			"freeze_timer": 0.0,
			"wander_target": _pick_wander_point(),
			"speed": 2.1 + float(i) * 0.22,
		})


func strike_xylophone() -> void:
	if not round_active or _xylo_cooldown > 0.0:
		return
	_xylo_cooldown = 1.05
	_wave_progress = 0.0
	_unfreeze_combo = 0
	if is_instance_valid(_wave_ring):
		_wave_ring.visible = true
		_wave_ring.scale = Vector3.ONE * 0.4

	AudioManager.play_sfx("sparkle")
	AudioManager.play_sfx("bop")
	if is_instance_valid(_camera) and _camera.has_method("add_trauma"):
		_camera.call("add_trauma", 0.15)
	_trigger_burst(Vector3(0.0, 0.7, 0.0), Color(0.55, 0.92, 1.0))

	var newly_frozen := 0
	for i in _targets.size():
		var tgt: Dictionary = _targets[i]
		if bool(tgt["frozen"]):
			continue
		var node: Node3D = tgt["node"]
		if is_instance_valid(node) and node.global_position.distance_to(_xylophone_node.global_position) <= FREEZE_RADIUS:
			tgt["frozen"] = true
			tgt["freeze_timer"] = FREEZE_DURATION
			newly_frozen += 1
			freeze_count += 1
			score += 25
			var vis: Node3D = tgt["visual"]
			if is_instance_valid(vis):
				if vis.has_method("set_tint"):
					vis.call("set_tint", Color(0.62, 0.88, 1.0))
				if vis.has_method("show_emote"):
					vis.call("show_emote", "music", 1.8)
			var ice: MeshInstance3D = tgt["ice_overlay"]
			if is_instance_valid(ice):
				ice.visible = true
			var tail: Area3D = tgt["tail_area"]
			if is_instance_valid(tail):
				tail.call("set_enabled", true)
				tail.call("set_objective_arrow", true)

	if newly_frozen >= 3:
		score += 50
		var combo_lines: Array = _dialogues.get("magic_xylophone", {}).get("combo_bonus", [])
		if not combo_lines.is_empty():
			var ln: Dictionary = combo_lines[0]
			GameState.emit_subtitle(str(ln.get("speaker", "Chilli")), str(ln.get("pt", "")), str(ln.get("en", "")), 2.8)
	elif newly_frozen > 0:
		var freeze_lines: Array = _dialogues.get("magic_xylophone", {}).get("freeze_hit", [])
		if not freeze_lines.is_empty():
			var ln: Dictionary = freeze_lines[0]
			GameState.emit_subtitle(str(ln.get("speaker", "Bingo")), str(ln.get("pt", "")), str(ln.get("en", "")), 2.4)

	_record_score()
	_refresh_objective()
	_refresh_hud()


func _on_tail_interacted(_by_player: Node, target_idx: int) -> void:
	_unfreeze_target(target_idx)


func _unfreeze_target(target_idx: int) -> void:
	if not round_active or target_idx < 0 or target_idx >= _targets.size():
		return
	var tgt: Dictionary = _targets[target_idx]
	if not bool(tgt["frozen"]):
		return

	tgt["frozen"] = false
	tgt["freeze_timer"] = 0.0
	var vis: Node3D = tgt["visual"]
	if is_instance_valid(vis):
		if vis.has_method("set_tint"):
			vis.call("set_tint", Color.WHITE)
		if vis.has_method("show_emote"):
			vis.call("show_emote", "heart", 1.8)
	var tgt_node: Node3D = tgt["node"]
	if is_instance_valid(tgt_node):
		_trigger_burst(tgt_node.global_position + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.86, 0.25))
	var ice: MeshInstance3D = tgt["ice_overlay"]
	if is_instance_valid(ice):
		ice.visible = false
	var tail: Area3D = tgt["tail_area"]
	if is_instance_valid(tail):
		tail.call("set_enabled", false)
		tail.call("set_objective_arrow", false)

	_unfreeze_combo += 1
	unfreeze_count += 1
	score += 100 + (_unfreeze_combo - 1) * 25
	AudioManager.play_sfx("fanfare")
	AudioManager.play_sfx("pickup")

	var unfreeze_lines: Array = _dialogues.get("magic_xylophone", {}).get("tail_unfreeze", [])
	if not unfreeze_lines.is_empty():
		var ln: Dictionary = unfreeze_lines[0]
		GameState.emit_subtitle(str(ln.get("speaker", "Bandit")), str(ln.get("pt", "")), str(ln.get("en", "")), 2.4)

	_record_score()
	_refresh_objective()
	_refresh_hud()


func _tick_wave_ring(delta: float) -> void:
	if _wave_progress < 0.0 or not is_instance_valid(_wave_ring):
		return
	_wave_progress += delta * 2.2
	var s := lerpf(0.5, FREEZE_RADIUS, clampf(_wave_progress, 0.0, 1.0))
	_wave_ring.scale = Vector3(s, 1.0, s)
	if _wave_progress >= 1.0:
		_wave_progress = -1.0
		_wave_ring.visible = false


func _tick_targets(delta: float) -> void:
	for i in _targets.size():
		var tgt: Dictionary = _targets[i]
		var node: Node3D = tgt["node"]
		if not is_instance_valid(node):
			continue

		if bool(tgt["frozen"]):
			tgt["freeze_timer"] = float(tgt["freeze_timer"]) - delta
			if float(tgt["freeze_timer"]) <= 0.0:
				tgt["frozen"] = false
				var vis_thaw: Node3D = tgt["visual"]
				if is_instance_valid(vis_thaw) and vis_thaw.has_method("set_tint"):
					vis_thaw.call("set_tint", Color.WHITE)
				var ice: MeshInstance3D = tgt["ice_overlay"]
				if is_instance_valid(ice):
					ice.visible = false
				var tail: Area3D = tgt["tail_area"]
				if is_instance_valid(tail):
					tail.call("set_enabled", false)
					tail.call("set_objective_arrow", false)
			continue

		if not round_active:
			continue

		var goal: Vector3 = tgt["wander_target"]
		var diff := goal - node.position
		diff.y = 0.0
		if diff.length() < 0.45:
			tgt["wander_target"] = _pick_wander_point()
			continue
		var dir := diff.normalized()
		var spd := float(tgt["speed"])
		node.position += dir * spd * delta
		# Keep away from xylophone stand center
		var flat := Vector2(node.position.x, node.position.z)
		if flat.length() < 1.35:
			var push_out := flat.normalized() if flat.length() > 0.05 else Vector2(1.0, 0.0)
			node.position.x = push_out.x * 1.35
			node.position.z = push_out.y * 1.35

		var vis: Node3D = tgt["visual"]
		if vis is CharacterVisual:
			vis.set_facing_dir(dir)
			vis.update_walk_anim(delta, spd, false)
		elif is_instance_valid(vis):
			node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))


func _pick_wander_point() -> Vector3:
	for _attempt in 6:
		var pt := Vector3(randf_range(-4.8, 4.8), 0.1, randf_range(-1.65, -1.05))
		if absf(pt.x) >= 1.2:
			return pt
	return Vector3(3.2, 0.1, -1.35)


func _finish_round() -> void:
	round_active = false
	_record_score()
	SaveSync.sync_with_cloud()
	AudioManager.play_sfx("fanfare")
	if is_instance_valid(_replay_btn):
		_replay_btn.visible = true
	GameState.emit_subtitle(
		"Bluey",
		"Fim da rodada! Pontuação final: %d!" % score,
		"Time's up! Final score: %d!" % score,
		4.0
	)
	_refresh_hud()


func _restart_round() -> void:
	AudioManager.play_sfx("ui_click")
	score = 0
	freeze_count = 0
	unfreeze_count = 0
	time_left = ROUND_DURATION
	round_active = true
	_unfreeze_combo = 0
	if is_instance_valid(_replay_btn):
		_replay_btn.visible = false
	for tgt in _targets:
		tgt["frozen"] = false
		tgt["freeze_timer"] = 0.0
		var vis_rst: Node3D = tgt["visual"]
		if is_instance_valid(vis_rst) and vis_rst.has_method("set_tint"):
			vis_rst.call("set_tint", Color.WHITE)
		var ice: MeshInstance3D = tgt["ice_overlay"]
		if is_instance_valid(ice):
			ice.visible = false
		var tail: Area3D = tgt["tail_area"]
		if is_instance_valid(tail):
			tail.call("set_enabled", false)
			tail.call("set_objective_arrow", false)
	_refresh_objective()
	_refresh_hud()


func _record_score() -> void:
	if score > best_score:
		best_score = score
	GameState.record_minigame_score("magic_xylophone", score)


func _mount_shared_hud() -> void:
	if get_node_or_null("HudOverlay") != null:
		return
	if ResourceLoader.exists(HUD_OVERLAY_SCENE_PATH):
		var packed := load(HUD_OVERLAY_SCENE_PATH) as PackedScene
		if packed != null:
			var hud := packed.instantiate()
			hud.name = "HudOverlay"
			add_child(hud)


func _build_minigame_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "MagicXylophoneHUD"
	_hud_layer.layer = 15
	add_child(_hud_layer)

	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.5
	top_bar.anchor_right = 0.5
	top_bar.anchor_top = 0.0
	top_bar.offset_left = -240.0
	top_bar.offset_right = 240.0
	top_bar.offset_top = 18.0
	top_bar.offset_bottom = 78.0
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	_hud_layer.add_child(top_bar)

	var pill := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.25, 0.48, 0.92)
	sb.border_color = Color(0.98, 0.85, 0.25, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	top_bar.add_child(pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	pill.add_child(row)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 22)
	_score_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))
	row.add_child(_score_label)

	_timer_label = Label.new()
	_timer_label.add_theme_font_size_override("font_size", 20)
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(_timer_label)

	_best_label = Label.new()
	_best_label.add_theme_font_size_override("font_size", 18)
	_best_label.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0))
	row.add_child(_best_label)

	_replay_btn = Button.new()
	_replay_btn.visible = false
	_replay_btn.add_theme_font_size_override("font_size", 18)
	_replay_btn.add_theme_color_override("font_color", Color.WHITE)
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color(0.24, 0.72, 0.38)
	r_sb.set_corner_radius_all(18)
	r_sb.content_margin_left = 14
	r_sb.content_margin_right = 14
	_replay_btn.add_theme_stylebox_override("normal", r_sb)
	_replay_btn.pressed.connect(_restart_round)
	top_bar.add_child(_replay_btn)

	_hint_label = Label.new()
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_top = 0.0
	_hint_label.offset_left = -320.0
	_hint_label.offset_right = 320.0
	_hint_label.offset_top = 86.0
	_hint_label.offset_bottom = 114.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_color", Color.WHITE)
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.08, 0.14, 0.26, 0.85))
	_hint_label.add_theme_constant_override("shadow_offset_x", 2)
	_hint_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud_layer.add_child(_hint_label)


func _on_language_changed(_lang: String) -> void:
	_refresh_objective()
	_refresh_hud()


func _refresh_objective() -> void:
	GameState.set_objective(
		"Xilofone Mágico — Congele e Descongele!",
		"Magic Xylophone — Freeze & Tail-Tap!",
		[
			{"id": "freeze_3", "icon": "balloon", "done": freeze_count >= 3},
			{"id": "unfreeze_3", "icon": "star", "done": unfreeze_count >= 3},
			{"id": "score_500", "icon": "box", "done": score >= 500},
		]
	)


func _refresh_hud() -> void:
	if _score_label != null:
		_score_label.text = GameState.tr_text("Pontos: %d" % score, "Score: %d" % score)
	if _timer_label != null:
		_timer_label.text = "⏱ %ds" % ceili(time_left)
	if _best_label != null:
		_best_label.text = GameState.tr_text("Recorde: %d" % best_score, "Best: %d" % best_score)
	if _replay_btn != null:
		_replay_btn.text = GameState.tr_text("Jogar de Novo", "Play Again")
	if _hint_label != null:
		_hint_label.text = GameState.tr_text(
			"Aperte Interagir (E) no Xilofone para congelar, depois no rabo!",
			"Press Interact (E) at the Xylophone to freeze, then tap their tails!"
		)


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color, has_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	mi.material_override = mat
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
	cyl.radial_segments = 24
	mi.mesh = cyl
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	mi.material_override = mat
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


func _add_col_box(parent: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)


func _trigger_burst(pos: Vector3, col: Color) -> void:
	if not is_instance_valid(_burst_particles):
		return
	_burst_particles.global_position = pos
	if _burst_particles.mesh != null and _burst_particles.mesh.material is StandardMaterial3D:
		(_burst_particles.mesh.material as StandardMaterial3D).albedo_color = col
	_burst_particles.restart()
	_burst_particles.emitting = true
