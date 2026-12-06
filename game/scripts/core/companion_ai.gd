class_name CompanionAI
extends CharacterBody3D

@export var character_id: String = "bingo"
@export var target_player_path: NodePath
@export var follow_distance: float = 2.6
@export var move_speed: float = 4.2
@export var gravity: float = 24.0
@export var assist_radius: float = 5.5

var _visual: CharacterVisual
var _interactable: Interactable
var _base_character_id: String = "bingo"
var _facing_right: bool = true
var _connected_player: Node = null
var _rng := RandomNumberGenerator.new()
var _wander_goal: Vector3 = Vector3.ZERO
var _pause_timer: float = 0.0
var _retarget_timer: float = 0.0


func _ready() -> void:
	add_to_group("companions")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.25
	_base_character_id = character_id
	_rng.seed = 9001 + character_id.hash()
	_wander_goal = global_position
	_pause_timer = _rng.randf_range(1.2, 2.5)
	_ensure_collider()
	_ensure_visual()
	_ensure_interactable()
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("active_character_changed") and not gs.active_character_changed.is_connected(_on_active_character_changed):
			gs.active_character_changed.connect(_on_active_character_changed)
		_on_active_character_changed(gs.active_character)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var player := _get_target_player()
	if player == null:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		move_and_slide()
		return

	if _connected_player != player:
		_connected_player = player
		if player.has_signal("interacted_with") and not player.interacted_with.is_connected(_on_player_interacted):
			player.interacted_with.connect(_on_player_interacted)

	var assist_pushable := _find_assist_pushable(player)
	var is_pushing_now := false
	var goal := global_position
	var desired_speed := 3.2

	if assist_pushable != null:
		var pdir := Vector3.RIGHT
		if "current_push_dir" in player and player.current_push_dir.length_squared() > 0.01:
			pdir = player.current_push_dir
		goal = assist_pushable.get_assist_position(pdir)
		desired_speed = 4.6
		if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.75:
			is_pushing_now = true
			_facing_right = assist_pushable.global_position.x >= global_position.x
	else:
		var h_dist := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if h_dist > 8.0:
			# Calmly catch up to the player's room without synced jumping
			goal = Vector3(player.global_position.x - follow_distance, global_position.y, clampf(player.global_position.z + 0.5, -2.0, 2.0))
			_wander_goal = goal
			desired_speed = move_speed
			if h_dist > 18.0:
				global_position = Vector3(player.global_position.x - follow_distance, player.global_position.y + 0.15, clampf(player.global_position.z, -2.0, 2.0))
				velocity = Vector3.ZERO
		else:
			# Curious independent room exploration
			if _pause_timer > 0.0:
				_pause_timer -= delta
				goal = global_position
				if _pause_timer <= 0.0:
					_wander_goal = _pick_explore_point(player.global_position)
					_retarget_timer = _rng.randf_range(3.0, 5.2)
			else:
				_retarget_timer -= delta
				goal = _wander_goal
				desired_speed = 2.8
				var d := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
				if d < 0.45 or _retarget_timer <= 0.0:
					_pause_timer = _rng.randf_range(1.8, 3.8)

	var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := diff.length()
	if dist > 0.35:
		var dir := diff / dist
		var speed_scale := clampf(dist / 1.1, 0.50, 1.0)
		velocity.x = move_toward(velocity.x, dir.x * desired_speed * speed_scale, 22.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * desired_speed * speed_scale, 22.0 * delta)
		if absf(dir.x) > 0.05:
			_facing_right = dir.x >= 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)

	move_and_slide()

	if _visual != null:
		_visual.set_pushing(is_pushing_now)
		var flat_spd := Vector2(velocity.x, velocity.z).length()
		_visual.update_motion(clampf(flat_spd / maxf(desired_speed, 0.1), 0.0, 1.2), _facing_right, is_on_floor(), delta)


func is_assisting_push(pushable: PushableObject) -> bool:
	if pushable == null:
		return false
	return global_position.distance_to(pushable.global_position) <= 3.0


func _pick_explore_point(anchor: Vector3) -> Vector3:
	var ang := _rng.randf_range(0.0, TAU)
	var rad := _rng.randf_range(2.2, 4.8)
	return Vector3(anchor.x + cos(ang) * rad, anchor.y, clampf(sin(ang) * 2.1, -2.2, 2.2))


func _find_assist_pushable(player: Node3D) -> PushableObject:
	if "current_push_target" in player and player.current_push_target is PushableObject:
		var pushable := player.current_push_target as PushableObject
		if pushable.requires_teamwork:
			return pushable
	for node in get_tree().get_nodes_in_group("pushables"):
		if node is PushableObject:
			var p: PushableObject = node
			if p.requires_teamwork and not p.locked:
				if p.global_position.distance_to(player.global_position) <= assist_radius:
					return p
	return null


func _on_player_interacted(_target: Node) -> void:
	if _visual != null:
		_visual.show_emote("star", 1.3)


func _on_high_five(by_player: Node) -> void:
	if _visual != null:
		_visual.trigger_happy_hop("heart")
	if by_player != null:
		var pvis := by_player.get_node_or_null("CharacterVisual")
		if pvis is CharacterVisual:
			(pvis as CharacterVisual).trigger_happy_hop("heart")
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx("sparkle")
	if has_node("/root/GameState"):
		var display_name := character_id.capitalize()
		get_node("/root/GameState").emit_subtitle(
			display_name,
			"Toca aqui! Estamos juntos nessa!",
			"High five! We've got this together!",
			2.4
		)


func _get_target_player() -> Node3D:
	if not target_player_path.is_empty():
		var node := get_node_or_null(target_player_path)
		if node is Node3D:
			return node
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		return players[0] as Node3D
	return null


func _on_active_character_changed(active_id: String) -> void:
	var target_id := _base_character_id
	if active_id == _base_character_id:
		target_id = "bluey" if _base_character_id != "bluey" else "bingo"
	character_id = target_id
	if _visual != null:
		_visual.set_character(character_id)
	if _interactable != null:
		var label_name := character_id.capitalize()
		_interactable.prompt_pt = "Brincar com " + label_name
		_interactable.prompt_en = "Play with " + label_name


func _ensure_collider() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			return
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.15
	col.shape = cap
	col.position = Vector3(0.0, 0.60, 0.0)
	add_child(col)


func _ensure_visual() -> void:
	for c in get_children():
		if c is CharacterVisual:
			_visual = c
			_visual.name = "CharacterVisual"
			_visual.set_character(character_id)
			_visual.show_active_ring = false
			return
	_visual = CharacterVisual.new()
	_visual.name = "CharacterVisual"
	_visual.character_id = character_id
	_visual.show_active_ring = false
	add_child(_visual)


func _ensure_interactable() -> void:
	_interactable = Interactable.new()
	_interactable.name = "CompanionPlayInteractable"
	_interactable.interact_id = "play_companion"
	_interactable.action_kind = "play"
	_interactable.show_prompt_badge = false
	var label_name := character_id.capitalize()
	_interactable.prompt_pt = "Brincar com " + label_name
	_interactable.prompt_en = "Play with " + label_name
	_interactable.trigger_radius = 1.45
	_interactable.indicator_height = 1.65
	_interactable.interacted.connect(_on_high_five)
	add_child(_interactable)
