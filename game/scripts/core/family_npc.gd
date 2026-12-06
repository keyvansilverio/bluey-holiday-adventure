class_name FamilyNPC
extends CharacterBody3D

signal talked(npc_id: String, by_player: Node)

@export var character_id: String = "bandit"
@export var display_name_pt: String = "Papai"
@export var display_name_en: String = "Dad"
@export var home_position: Vector3 = Vector3.ZERO
@export var wander_radius: float = 2.4
@export var move_speed: float = 2.4
@export var gravity: float = 22.0
@export var follow_target: Node3D = null
@export var follow_offset: Vector3 = Vector3(-2.6, 0.0, -0.8)

var dialogue_lines: Array[Dictionary] = []
var hint_provider: Callable = Callable()

var _visual: CharacterVisual
var _interactable: Interactable
var _wander_goal: Vector3 = Vector3.ZERO
var _wander_wait: float = 1.4
var _wave_timer: float = 3.5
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
	_wander_goal = home_position

	_ensure_collider()
	_ensure_visual()
	_ensure_interactable()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var player := _find_player()
	var goal := _wander_goal
	var target_speed := move_speed

	if is_instance_valid(follow_target):
		goal = follow_target.global_position + follow_offset
		target_speed = 5.4
		if is_on_floor() and follow_target.global_position.y - global_position.y > 0.7 and global_position.distance_to(follow_target.global_position) < 4.5:
			velocity.y = 8.0
		if global_position.distance_to(follow_target.global_position) > 15.0:
			global_position = follow_target.global_position + follow_offset + Vector3(0.0, 0.2, 0.0)
			velocity = Vector3.ZERO
	elif player != null and global_position.distance_to(player.global_position) <= 4.2:
		var dx := player.global_position.x - global_position.x
		if absf(dx) > 0.12:
			_facing_right = dx >= 0.0
		goal = global_position
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_wave_timer = randf_range(3.5, 6.5)
			if _visual != null:
				var carrying := "carried_item" in player and not str(player.carried_item).is_empty()
				_visual.show_emote("star" if carrying else "heart", 1.2)
	else:
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(2.2, 4.5)
			var ang := randf_range(0.0, TAU)
			var rad := randf_range(0.4, maxf(0.6, wander_radius))
			_wander_goal = home_position + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.45)

	var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := diff.length()
	if dist > 0.35:
		var dir := diff / dist
		var spd := target_speed * clampf(dist / 1.1, 0.45, 1.0)
		velocity.x = move_toward(velocity.x, dir.x * spd, 18.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * spd, 18.0 * delta)
		if absf(dir.x) > 0.06:
			_facing_right = dir.x >= 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)

	move_and_slide()

	if _visual != null:
		var flat_spd := Vector2(velocity.x, velocity.z).length()
		_visual.update_motion(clampf(flat_spd / maxf(target_speed, 0.1), 0.0, 1.0), _facing_right, is_on_floor(), delta)


func move_to_anchor(pos: Vector3) -> void:
	home_position = pos
	_has_home = true
	_wander_goal = pos
	global_position = pos


func set_follow_target(tgt: Node3D, offset: Vector3 = Vector3(-2.6, 0.0, -0.8)) -> void:
	follow_target = tgt
	follow_offset = offset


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
	_interactable.prompt_pt = "Falar com " + display_name_pt
	_interactable.prompt_en = "Talk to " + display_name_en
	_interactable.trigger_radius = 2.5
	_interactable.indicator_height = 1.85
	_interactable.interacted.connect(_on_talk_interacted)
	add_child(_interactable)
