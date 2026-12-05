class_name CompanionAI
extends CharacterBody3D

@export var character_id: String = "bingo"
@export var target_player_path: NodePath
@export var follow_distance: float = 1.9
@export var move_speed: float = 5.6
@export var gravity: float = 22.0
@export var assist_radius: float = 5.0

var _visual: CharacterVisual
var _base_character_id: String = "bingo"


func _ready() -> void:
	add_to_group("companions")
	_base_character_id = character_id
	_ensure_collider()
	_ensure_visual()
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
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var goal := _compute_goal_position(player)
	var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := diff.length()

	if dist > 0.35:
		var dir := diff / dist
		var speed_scale := clampf(dist / 1.5, 0.4, 1.05)
		velocity.x = dir.x * move_speed * speed_scale
		velocity.z = dir.z * move_speed * speed_scale
		if _visual != null:
			_visual.set_facing_dir(dir)
	else:
		velocity.x = lerpf(velocity.x, 0.0, delta * 12.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 12.0)

	# Hop up if player climbed to a higher platform (e.g. upstairs)
	if is_on_floor() and player.global_position.y - global_position.y > 0.7 and dist < 4.5:
		velocity.y = 8.2

	# Snap gently if separated by a long distance or floor change
	if global_position.distance_to(player.global_position) > 14.0:
		global_position = player.global_position + Vector3(-follow_distance, 0.2, 0.0)
		velocity = Vector3.ZERO

	move_and_slide()

	if _visual != null:
		_visual.update_walk_anim(delta, Vector2(velocity.x, velocity.z).length(), not is_on_floor())


func is_assisting_push(pushable: PushableObject) -> bool:
	if pushable == null:
		return false
	return global_position.distance_to(pushable.global_position) <= 3.0


func _compute_goal_position(player: Node3D) -> Vector3:
	# Prioritize helping with any nearby teamwork pushable when player approaches it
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
			_visual.set_character(character_id)
			_visual.show_active_ring = false
			return
	_visual = CharacterVisual.new()
	_visual.character_id = character_id
	_visual.show_active_ring = false
	add_child(_visual)
