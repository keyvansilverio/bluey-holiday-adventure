class_name CameraDiorama
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 3.8, 9.0)
@export var look_ahead_x: float = 1.1
@export var follow_speed: float = 5.8
@export var min_bounds: Vector3 = Vector3(-35.0, 2.2, 6.0)
@export var max_bounds: Vector3 = Vector3(55.0, 16.0, 16.0)
@export var pitch_degrees: float = -16.0

var _target: Node3D = null
var _look_ahead_curr: float = 0.0
var _trauma: float = 0.0
var _shake_phase: float = 0.0


func _ready() -> void:
	fov = 40.0
	rotation_degrees.x = pitch_degrees
	snap_to_target()


func _process(delta: float) -> void:
	var tgt := _resolve_target()
	if tgt == null:
		return

	var vel_x := 0.0
	if "velocity" in tgt:
		vel_x = clampf(float(tgt.velocity.x) * 0.20, -look_ahead_x, look_ahead_x)
	_look_ahead_curr = lerpf(_look_ahead_curr, vel_x, clampf(delta * 4.5, 0.0, 1.0))

	var desired := tgt.global_position + offset + Vector3(_look_ahead_curr, 0.0, 0.0)
	desired.x = clampf(desired.x, min_bounds.x, max_bounds.x)
	desired.y = clampf(desired.y, min_bounds.y, max_bounds.y)
	desired.z = clampf(desired.z, min_bounds.z, max_bounds.z)

	var base_pos := global_position
	base_pos.x = lerpf(base_pos.x, desired.x, clampf(delta * follow_speed, 0.0, 1.0))
	base_pos.y = lerpf(base_pos.y, desired.y, clampf(delta * 5.2, 0.0, 1.0))
	base_pos.z = lerpf(base_pos.z, desired.z, clampf(delta * follow_speed, 0.0, 1.0))
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 2.6)
		_shake_phase += delta * 55.0
		var shake := _trauma * _trauma * 0.24
		base_pos += Vector3(sin(_shake_phase) * shake, cos(_shake_phase * 1.37) * shake * 0.75, 0.0)

	global_position = base_pos
	rotation_degrees.x = lerpf(rotation_degrees.x, pitch_degrees, clampf(delta * follow_speed, 0.0, 1.0))


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func set_room_bounds(new_min: Vector3, new_max: Vector3) -> void:
	min_bounds = new_min
	max_bounds = new_max


func snap_to_target() -> void:
	var tgt := _resolve_target()
	if tgt == null:
		return
	var desired := tgt.global_position + offset
	desired.x = clampf(desired.x, min_bounds.x, max_bounds.x)
	desired.y = clampf(desired.y, min_bounds.y, max_bounds.y)
	desired.z = clampf(desired.z, min_bounds.z, max_bounds.z)
	global_position = desired


func _resolve_target() -> Node3D:
	if is_instance_valid(_target):
		return _target
	if not target_path.is_empty():
		var node := get_node_or_null(target_path)
		if node is Node3D:
			_target = node
			return _target
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		_target = players[0] as Node3D
		return _target
	return null
