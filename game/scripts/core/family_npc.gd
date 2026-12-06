class_name FamilyNPC
extends CharacterBody3D

signal talked(npc_id: String, by_player: Node)

enum AIState { RELAX, STROLL, CHAT_FAMILY, ASSIST_PUSH, CATCH_UP_ROOM }

@export var character_id: String = "bandit"
@export var display_name_pt: String = "Papai"
@export var display_name_en: String = "Dad"
@export var home_position: Vector3 = Vector3.ZERO
@export var wander_radius: float = 4.2
@export var move_speed: float = 2.6
@export var gravity: float = 24.0
@export var follow_target: Node3D = null
@export var follow_offset: Vector3 = Vector3(-2.6, 0.0, -0.8)

var dialogue_lines: Array[Dictionary] = []
var hint_provider: Callable = Callable()
var patrol_points: Array[Vector3] = []

var _visual: CharacterVisual
var _interactable: Interactable
var _rng := RandomNumberGenerator.new()
var _state: AIState = AIState.STROLL
var _state_timer: float = 1.5
var _wander_goal: Vector3 = Vector3.ZERO
var _wave_cooldown: float = 4.0
var _chat_cooldown: float = 6.0
var _chat_partner: Node3D = null
var _assist_target: PushableObject = null
var _line_index: int = 0
var _facing_right: bool = true
var _has_home: bool = false


func _ready() -> void:
	add_to_group("family_npcs")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.25
	if not _has_home:
		home_position = global_position
		_has_home = true
	_rng.seed = int(character_id.hash()) + int(absf(home_position.x) * 31.0)
	_wander_goal = _pick_stroll_point()
	_state = AIState.STROLL
	_state_timer = _rng.randf_range(2.2, 4.4)
	_wave_cooldown = _rng.randf_range(5.0, 9.0)
	_chat_cooldown = _rng.randf_range(5.0, 10.0)

	_ensure_collider()
	_ensure_visual()
	_ensure_interactable()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	_wave_cooldown = maxf(0.0, _wave_cooldown - delta)
	_chat_cooldown = maxf(0.0, _chat_cooldown - delta)
	_state_timer -= delta

	var player := _find_player()
	var is_pushing_now := false

	# Priority 1: Assist player when they actively push a teamwork object nearby
	var nearby_push := _find_assist_pushable(player)
	if nearby_push != null:
		_state = AIState.ASSIST_PUSH
		_assist_target = nearby_push
	elif _state == AIState.ASSIST_PUSH:
		_assist_target = null
		_enter_stroll()

	# Priority 2: Room-level catch-up ONLY when horizontally far (> 9.5m); ignore Y completely!
	if _state != AIState.ASSIST_PUSH and is_instance_valid(follow_target):
		var h_dist := Vector2(follow_target.global_position.x - global_position.x, follow_target.global_position.z - global_position.z).length()
		if h_dist > 9.5:
			_state = AIState.CATCH_UP_ROOM
			home_position = Vector3(follow_target.global_position.x + follow_offset.x, global_position.y, clampf(follow_target.global_position.z + follow_offset.z, -2.0, 2.0))
			_wander_goal = home_position
			if h_dist > 18.0:
				global_position = Vector3(home_position.x, follow_target.global_position.y + 0.15, home_position.z)
				velocity = Vector3.ZERO
				_enter_relax()

	var goal := global_position
	var desired_speed := move_speed

	match _state:
		AIState.ASSIST_PUSH:
			if is_instance_valid(_assist_target):
				var pdir := Vector3.RIGHT
				if player != null and "current_push_dir" in player and player.current_push_dir.length_squared() > 0.01:
					pdir = player.current_push_dir
				goal = _assist_target.get_assist_position(pdir)
				desired_speed = 4.6
				var dist_to_push := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
				if dist_to_push < 0.75:
					is_pushing_now = true
					_facing_right = _assist_target.global_position.x >= global_position.x
			else:
				_enter_stroll()

		AIState.CATCH_UP_ROOM:
			if is_instance_valid(follow_target):
				goal = Vector3(follow_target.global_position.x + follow_offset.x, global_position.y, clampf(follow_target.global_position.z + follow_offset.z, -2.0, 2.0))
				desired_speed = 3.6
				var h_dist := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
				if h_dist <= 4.5:
					home_position = Vector3(global_position.x, home_position.y, clampf(global_position.z, -1.8, 1.8))
					_enter_relax()
			else:
				_enter_stroll()

		AIState.CHAT_FAMILY:
			goal = global_position
			if is_instance_valid(_chat_partner):
				_facing_right = _chat_partner.global_position.x >= global_position.x
			if _state_timer <= 0.0:
				_chat_partner = null
				if _visual != null:
					_visual.set_talking(false)
				_enter_stroll()

		AIState.RELAX:
			goal = global_position
			if player != null and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() < 3.5:
				_facing_right = player.global_position.x >= global_position.x
				if _wave_cooldown <= 0.0:
					_wave_cooldown = _rng.randf_range(7.0, 12.0)
					if _visual != null:
						var carrying := "carried_item" in player and not str(player.carried_item).is_empty()
						_visual.show_emote("star" if carrying else "heart", 1.3)
			elif _chat_cooldown <= 0.0:
				var partner := _find_chat_partner()
				if partner != null:
					_enter_chat(partner)
			if _state_timer <= 0.0 and _state == AIState.RELAX:
				_enter_stroll()

		AIState.STROLL:
			goal = _wander_goal
			desired_speed = move_speed
			var diff_s := Vector2(goal.x - global_position.x, goal.z - global_position.z)
			if diff_s.length() < 0.45 or _state_timer <= 0.0:
				_enter_relax()
			elif _chat_cooldown <= 0.0:
				var partner := _find_chat_partner()
				if partner != null:
					_enter_chat(partner)

	var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := diff.length()
	if dist > 0.35:
		var dir := diff / dist
		var spd := desired_speed * clampf(dist / 0.9, 0.55, 1.0)
		velocity.x = move_toward(velocity.x, dir.x * spd, 16.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * spd, 16.0 * delta)
		if absf(dir.x) > 0.06:
			_facing_right = dir.x >= 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)

	move_and_slide()

	if _visual != null:
		_visual.set_pushing(is_pushing_now)
		var flat_spd := Vector2(velocity.x, velocity.z).length()
		_visual.update_motion(clampf(flat_spd / maxf(desired_speed, 0.1), 0.0, 1.15), _facing_right, is_on_floor(), delta)


func move_to_anchor(pos: Vector3) -> void:
	home_position = pos
	_has_home = true
	_wander_goal = pos
	global_position = pos


func set_follow_target(tgt: Node3D, offset: Vector3 = Vector3(-2.6, 0.0, -0.8)) -> void:
	follow_target = tgt
	follow_offset = offset


func set_patrol_points(points: Array[Vector3]) -> void:
	patrol_points = points.duplicate()
	if not patrol_points.is_empty():
		_wander_goal = patrol_points[_rng.randi_range(0, patrol_points.size() - 1)]


func set_character_identity(new_char_id: String, new_name_pt: String, new_name_en: String) -> void:
	character_id = new_char_id
	display_name_pt = new_name_pt
	display_name_en = new_name_en
	if _visual != null:
		_visual.set_character(new_char_id)
	if _interactable != null:
		_interactable.interact_id = "talk_" + new_char_id
		_interactable.prompt_pt = "Falar com " + new_name_pt
		_interactable.prompt_en = "Talk to " + new_name_en
		if _interactable.has_method("_refresh_prompt_text"):
			_interactable._refresh_prompt_text("")


func _enter_stroll() -> void:
	_state = AIState.STROLL
	_state_timer = _rng.randf_range(3.0, 5.8)
	_wander_goal = _pick_stroll_point()
	move_speed = _rng.randf_range(2.2, 3.1)


func _enter_relax() -> void:
	_state = AIState.RELAX
	_state_timer = _rng.randf_range(2.0, 4.5)


func _enter_chat(partner: Node3D) -> void:
	_state = AIState.CHAT_FAMILY
	_chat_partner = partner
	_chat_cooldown = 14.0
	_state_timer = _rng.randf_range(2.0, 3.0)
	if _visual != null:
		_visual.set_talking(true, 2.2)
		_visual.show_emote("heart" if _rng.randf() > 0.45 else "music", 1.8)


func _pick_stroll_point() -> Vector3:
	if not patrol_points.is_empty():
		var pt: Vector3 = patrol_points[_rng.randi_range(0, patrol_points.size() - 1)]
		return Vector3(pt.x, home_position.y, clampf(pt.z, -2.2, 2.2))
	var ang := _rng.randf_range(0.0, TAU)
	var rad := _rng.randf_range(1.2, maxf(1.5, wander_radius))
	var target_z := clampf(home_position.z + sin(ang) * rad * 0.55, -2.2, 2.2)
	return Vector3(home_position.x + cos(ang) * rad, home_position.y, target_z)


func _find_chat_partner() -> Node3D:
	for node in get_tree().get_nodes_in_group("family_npcs"):
		if node == self or not is_instance_valid(node) or not (node is Node3D):
			continue
		var other := node as Node3D
		if Vector2(other.global_position.x - global_position.x, other.global_position.z - global_position.z).length() < 2.3:
			return other
	return null


func _find_assist_pushable(player: Node3D) -> PushableObject:
	if player == null:
		return null
	if "current_push_target" in player and player.current_push_target is PushableObject:
		var p: PushableObject = player.current_push_target
		if p.requires_teamwork and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() <= 6.5:
			return p
	return null


func _on_talk_interacted(by_player: Node) -> void:
	if _visual != null:
		_visual.trigger_happy_hop("heart")
	if by_player != null:
		var pvis := by_player.get_node_or_null("CharacterVisual")
		if pvis is CharacterVisual:
			(pvis as CharacterVisual).trigger_happy_hop("star")
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx("sparkle")

	var spoken := false
	if hint_provider.is_valid():
		var hint_res: Variant = hint_provider.call()
		if hint_res is Dictionary and not hint_res.is_empty():
			var pt := str(hint_res.get("pt", ""))
			var en := str(hint_res.get("en", pt))
			var spk := str(hint_res.get("speaker", display_name_pt))
			if has_node("/root/GameState") and not pt.is_empty():
				get_node("/root/GameState").emit_subtitle(spk, pt, en, 3.6)
				spoken = true

	if not spoken and not dialogue_lines.is_empty():
		var entry: Dictionary = dialogue_lines[_line_index % dialogue_lines.size()]
		_line_index += 1
		var pt := str(entry.get("pt", ""))
		var en := str(entry.get("en", pt))
		var spk := str(entry.get("speaker", display_name_pt))
		if has_node("/root/GameState") and not pt.is_empty():
			get_node("/root/GameState").emit_subtitle(spk, pt, en, 3.6)

	talked.emit(character_id, by_player)


func _find_player() -> Node3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		return players[0] as Node3D
	return null


func _ensure_collider() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			return
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)


func _ensure_visual() -> void:
	for c in get_children():
		if c is CharacterVisual:
			_visual = c
			_visual.name = "CharacterVisual"
			_visual.set_character(character_id)
			return
	_visual = CharacterVisual.new()
	_visual.name = "CharacterVisual"
	_visual.character_id = character_id
	_visual.show_active_ring = false
	add_child(_visual)


func _ensure_interactable() -> void:
	_interactable = Interactable.new()
	_interactable.name = "TalkInteractable"
	_interactable.interact_id = "talk_" + character_id
	_interactable.action_kind = "talk"
	_interactable.show_prompt_badge = false
	_interactable.prompt_pt = "Falar com " + display_name_pt
	_interactable.prompt_en = "Talk to " + display_name_en
	_interactable.trigger_radius = 2.5
	_interactable.indicator_height = 1.85
	_interactable.interacted.connect(_on_talk_interacted)
	add_child(_interactable)
