class_name PushableObject
extends CharacterBody3D

signal pushed(by_player: Node, dir: Vector3)
signal teamwork_needed(by_player: Node)
signal reached_target(object_id: String)

@export var object_id: String = ""
@export var requires_teamwork: bool = false
@export var push_speed: float = 2.6
@export var gravity: float = 20.0
@export var bounds_min_x: float = -50.0
@export var bounds_max_x: float = 50.0
@export var bounds_min_z: float = -12.0
@export var bounds_max_z: float = 12.0
@export var has_target: bool = false
@export var target_position: Vector3 = Vector3.ZERO
@export var target_radius: float = 1.25
@export var box_size: Vector3 = Vector3(1.1, 1.0, 1.1)

var locked: bool = false
var _reached_sent: bool = false
var _last_teamwork_msg_msec: int = 0
var _last_push_sfx_msec: int = 0
var _push_decay_timer: float = 0.0
var _solo_push_timer: float = 0.0
var _active_push_frame: bool = false


func _ready() -> void:
	add_to_group("pushables")
	collision_layer = 1
	collision_mask = 1
	if not _has_collision_shape():
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box_size
		col.shape = shape
		col.position.y = box_size.y * 0.5
		add_child(col)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if _push_decay_timer > 0.0:
		_push_decay_timer -= delta
	else:
		velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 14.0)

	if not _active_push_frame:
		_solo_push_timer = maxf(0.0, _solo_push_timer - delta * 1.5)
	_active_push_frame = false

	move_and_slide()

	# Clamp inside room movement bounds
	if global_position.x < bounds_min_x:
		global_position.x = bounds_min_x
	elif global_position.x > bounds_max_x:
		global_position.x = bounds_max_x
	if global_position.z < bounds_min_z:
		global_position.z = bounds_min_z
	elif global_position.z > bounds_max_z:
		global_position.z = bounds_max_z

	if has_target and not _reached_sent:
		var flat_dist := Vector2(global_position.x - target_position.x, global_position.z - target_position.z).length()
		if flat_dist <= target_radius:
			_reached_sent = true
			reached_target.emit(object_id)


func try_push(
	dir: Vector3,
	by_player: Node,
	has_companion_help: bool = false,
	solo_heavy_push: bool = false,
	delta: float = 0.016
) -> bool:
	if locked:
		return false
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.01:
		return false
	flat = flat.normalized()

	_active_push_frame = true
	if requires_teamwork and not has_companion_help and not solo_heavy_push:
		_solo_push_timer += delta
		if _solo_push_timer < 0.55:
			var now := Time.get_ticks_msec()
			if now - _last_teamwork_msg_msec > 2200:
				_last_teamwork_msg_msec = now
				teamwork_needed.emit(by_player)
			return false

	velocity.x = flat.x * push_speed
	velocity.z = 0.0 if absf(flat.z) < 0.05 else flat.z * push_speed
	_push_decay_timer = 0.14
	pushed.emit(by_player, flat)

	var now_sfx := Time.get_ticks_msec()
	if now_sfx - _last_push_sfx_msec > 360:
		_last_push_sfx_msec = now_sfx
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_sfx("push")

	return true


func get_assist_position(push_dir: Vector3) -> Vector3:
	var flat := Vector3(push_dir.x, 0.0, push_dir.z)
	if flat.length_squared() < 0.01:
		flat = Vector3.RIGHT
	flat = flat.normalized()
	var side := Vector3(-flat.z, 0.0, flat.x)
	return global_position - flat * (maxf(box_size.x, box_size.z) * 0.7 + 0.55) + side * 0.55


func _has_collision_shape() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false
