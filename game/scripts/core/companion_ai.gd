class_name CompanionAI
extends CharacterBody3D

@export var character_id: String = "bingo"
@export var target_player_path: NodePath
@export var follow_distance: float = 1.9
@export var move_speed: float = 6.4
@export var gravity: float = 22.0
@export var assist_radius: float = 5.0

var _visual: CharacterVisual
var _interactable: Interactable
var _base_character_id: String = "bingo"
var _facing_right: bool = true
var _connected_player: Node = null


func _ready() -> void:
	add_to_group("companions")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.25
	_base_character_id = character_id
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
		velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)
		move_and_slide()
		return

	if _connected_player != player:
		_connected_player = player
		if player.has_signal("interacted_with") and not player.interacted_with.is_connected(_on_player_interacted):
			player.interacted_with.connect(_on_player_interacted)

	var goal := _compute_goal_position(player)
	var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := diff.length()

	if dist > 0.35:
		var dir := diff / dist
		var speed_scale := clampf(dist / 1.35, 0.35, 1.05)
		velocity.x = move_toward(velocity.x, dir.x * move_speed * speed_scale, 36.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * move_speed * speed_scale, 36.0 * delta)
		if absf(dir.x) > 0.05:
			_facing_right = dir.x >= 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 32.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 32.0 * delta)
		var dx := player.global_position.x - global_position.x
		if absf(dx) > 0.18:
			_facing_right = dx >= 0.0

	# Hop up playfully if player climbed to a higher platform
	if is_on_floor() and player.global_position.y - global_position.y > 0.65 and dist < 4.5:
		velocity.y = 8.4
		if _visual != null:
			_visual.trigger_jump_squash()

	# Snap gently if separated across rooms/floors
	if global_position.distance_to(player.global_position) > 14.0:
		global_position = player.global_position + Vector3(-follow_distance, 0.2, 0.0)
		velocity = Vector3.ZERO

	move_and_slide()

	if _visual != null:
		var flat_spd := Vector2(velocity.x, velocity.z).length()
		_visual.update_motion(clampf(flat_spd / maxf(move_speed, 0.1), 0.0, 1.0), _facing_right, is_on_floor(), delta)


func is_assisting_push(pushable: PushableObject) -> bool:
	if pushable == null:
		return false
	return global_position.distance_to(pushable.global_position) <= 3.0


func _on_player_interacted(_target: Node) -> void:
	if _visual != null:
		_visual.trigger_happy_hop("star")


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


func _compute_goal_position(player: Node3D) -> Vector3:
	if "current_push_target" in player and player.current_push_target is PushableObject:
		var pushable := player.current_push_target as PushableObject
		if pushable.requires_teamwork:
			return pushable.get_assist_position(player.current_push_dir)

	for node in get_tree().get_nodes_in_group("pushables"):
		if node is PushableObject:
			var p: PushableObject = node
			if p.requires_teamwork and not p.locked:
				if p.global_position.distance_to(player.global_position) <= assist_radius:
					var dir: Vector3 = p.global_position - player.global_position
					return p.get_assist_position(dir)

	var offset := Vector3(-follow_distance, 0.0, 0.65)
	return player.global_position + offset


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
	var label_name := character_id.capitalize()
	_interactable.prompt_pt = "Brincar com " + label_name
	_interactable.prompt_en = "Play with " + label_name
	_interactable.trigger_radius = 1.45
	_interactable.indicator_height = 1.65
	_interactable.interacted.connect(_on_high_five)
	add_child(_interactable)
