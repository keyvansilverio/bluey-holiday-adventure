class_name PlayerController
extends CharacterBody3D

signal character_switched(new_char_id: String)
signal jumped()
signal interacted_with(target: Node)
signal push_attempted(pushable: Node, success: bool)

const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const ACCEL := 58.0
const DECEL := 48.0
const Z_SPEED_RATIO := 0.84

@export var character_id: String = "bluey"
@export var move_speed: float = 7.8
@export var jump_velocity: float = 8.6
@export var gravity: float = 22.0
@export var bounds_min: Vector3 = Vector3(-40.0, -5.0, -7.5)
@export var bounds_max: Vector3 = Vector3(60.0, 20.0, 7.5)

var virtual_move_vector: Vector2 = Vector2.ZERO
var movement_locked: bool = false
var current_push_dir: Vector3 = Vector3.ZERO
var current_push_target: Node = null

var _visual: CharacterVisual
var _interact_area: Area3D
var _nearby_interactables: Array[Node] = []
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _facing_right: bool = true


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.28
	wall_min_slide_angle = deg_to_rad(10.0)
	max_slides = 6

	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		character_id = gs.active_character
		if gs.has_signal("active_character_changed") and not gs.active_character_changed.is_connected(_on_active_character_changed):
			gs.active_character_changed.connect(_on_active_character_changed)

	_ensure_collider()
	_ensure_visual()
	_ensure_interact_area()


func _physics_process(delta: float) -> void:
	current_push_target = null
	current_push_dir = Vector3.ZERO

	var floored := is_on_floor()
	if floored:
		if not _was_on_floor and velocity.y < -1.5 and _visual != null:
			_visual.trigger_land_squash()
		_coyote_timer = COYOTE_TIME
		velocity.y = 0.0
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= gravity * delta
	_was_on_floor = floored

	var input_vec := Vector2.ZERO
	if not movement_locked:
		input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if virtual_move_vector.length_squared() > input_vec.length_squared():
			input_vec = virtual_move_vector
		if input_vec.length() > 1.0:
			input_vec = input_vec.normalized()

		if Input.is_action_just_pressed("jump"):
			_jump_buffer_timer = JUMP_BUFFER_TIME
		else:
			_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

		if Input.is_action_just_released("jump") and velocity.y > 0.0:
			velocity.y *= 0.55

		if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			velocity.y = jump_velocity
			jumped.emit()
			if _visual != null:
				_visual.trigger_jump_squash()
			if has_node("/root/AudioManager"):
				get_node("/root/AudioManager").play_sfx("jump")

		if Input.is_action_just_pressed("interact"):
			_trigger_interact()

		if Input.is_action_just_pressed("switch_char"):
			_trigger_switch_character()

		if Input.is_action_just_pressed("open_sticker_book"):
			if has_node("/root/SceneRouter"):
				get_node("/root/SceneRouter").open_sticker_book()
	else:
		_jump_buffer_timer = 0.0

	var target_vx := input_vec.x * move_speed
	var target_vz := input_vec.y * move_speed * Z_SPEED_RATIO
	var rate := ACCEL if input_vec.length_squared() > 0.01 else DECEL
	velocity.x = move_toward(velocity.x, target_vx, rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, rate * delta)

	move_and_slide()
	_clamp_to_bounds()
	_handle_push_collisions(input_vec)

	if absf(input_vec.x) > 0.05:
		_facing_right = input_vec.x >= 0.0

	if _visual != null:
		var flat_speed := Vector2(velocity.x, velocity.z).length()
		_visual.update_motion(clampf(flat_speed / maxf(move_speed, 0.1), 0.0, 1.0), _facing_right, is_on_floor(), delta)


func set_character(char_id: String) -> void:
	character_id = char_id
	if _visual != null:
		_visual.set_character(char_id)


func get_nearest_interactable() -> Node:
	var best: Node = null
	var best_dist := INF
	for item in _nearby_interactables:
		if not is_instance_valid(item):
			continue
		if item.has_method("interact"):
			if "enabled" in item and not item.enabled:
				continue
			var d := global_position.distance_squared_to(item.global_position)
			if d < best_dist:
				best_dist = d
				best = item
	return best


func _trigger_interact() -> void:
	var best := get_nearest_interactable()
	if best != null:
		best.interact(self)
		interacted_with.emit(best)


func _trigger_switch_character() -> void:
	if has_node("/root/GameState"):
		var new_char: String = get_node("/root/GameState").cycle_character()
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_sfx("ui_click")
		if _visual != null:
			_visual.trigger_happy_hop("star")
		character_switched.emit(new_char)


func _on_active_character_changed(new_char_id: String) -> void:
	set_character(new_char_id)
	if _visual != null:
		_visual.trigger_happy_hop("star")


func _handle_push_collisions(input_vec: Vector2) -> void:
	if input_vec.length_squared() < 0.04:
		return
	var move_dir := Vector3(input_vec.x, 0.0, input_vec.y).normalized()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is PushableObject:
			var pushable := collider as PushableObject
			current_push_target = pushable
			current_push_dir = move_dir
			var has_help := _has_companion_assist(pushable)
			var ok := pushable.try_push(move_dir, self, has_help)
			push_attempted.emit(pushable, ok)
			break


func _has_companion_assist(pushable: PushableObject) -> bool:
	for comp in get_tree().get_nodes_in_group("companions"):
		if not is_instance_valid(comp):
			continue
		if comp.has_method("is_assisting_push") and comp.is_assisting_push(pushable):
			return true
		if comp.global_position.distance_to(pushable.global_position) <= 2.9:
			return true
	return false


func _clamp_to_bounds() -> void:
	global_position.x = clampf(global_position.x, bounds_min.x, bounds_max.x)
	global_position.z = clampf(global_position.z, bounds_min.z, bounds_max.z)
	if global_position.y < bounds_min.y:
		global_position.y = bounds_min.y
		velocity.y = 0.0


func _ensure_collider() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			return
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.25
	col.shape = cap
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)


func _ensure_visual() -> void:
	for c in get_children():
		if c is CharacterVisual:
			_visual = c
			_visual.name = "CharacterVisual"
			_visual.set_character(character_id)
			_visual.show_active_ring = true
			return
	_visual = CharacterVisual.new()
	_visual.name = "CharacterVisual"
	_visual.character_id = character_id
	_visual.show_active_ring = true
	add_child(_visual)


func _ensure_interact_area() -> void:
	for c in get_children():
		if c is Area3D and c.name == "InteractSensor":
			_interact_area = c
			break
	if _interact_area == null:
		_interact_area = Area3D.new()
		_interact_area.name = "InteractSensor"
		_interact_area.monitoring = true
		_interact_area.monitorable = false
		var col := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 1.65
		col.shape = sphere
		col.position = Vector3(0.0, 0.6, 0.0)
		_interact_area.add_child(col)
		add_child(_interact_area)
	if not _interact_area.area_entered.is_connected(_on_interact_area_entered):
		_interact_area.area_entered.connect(_on_interact_area_entered)
	if not _interact_area.area_exited.is_connected(_on_interact_area_exited):
		_interact_area.area_exited.connect(_on_interact_area_exited)


func _on_interact_area_entered(area: Area3D) -> void:
	if area is Interactable and not _nearby_interactables.has(area):
		_nearby_interactables.append(area)


func _on_interact_area_exited(area: Area3D) -> void:
	_nearby_interactables.erase(area)
