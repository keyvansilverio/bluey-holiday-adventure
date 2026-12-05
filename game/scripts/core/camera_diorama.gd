class_name CameraDiorama
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 4.6, 10.2)
@export var look_ahead_x: float = 1.0
@export var follow_speed: float = 5.5
@export var min_bounds: Vector3 = Vector3(-35.0, 2.5, 6.0)
@export var max_bounds: Vector3 = Vector3(55.0, 15.0, 15.0)
@export var pitch_degrees: float = -18.0

var _target: Node3D = null


func _ready() -> void:
	fov = 44.0
	rotation_degrees.x = pitch_degrees
	snap_to_target()


func _process(delta: float) -> void:
	var tgt := _resolve_target()
	if tgt == null:
		return

	var vel_x := 0.0
	if "velocity" in tgt:
		vel_x = clampf(float(tgt.velocity.x) * 0.16, -look_ahead_x, look_ahead_x)

	var desired := tgt.global_position + offset + Vector3(vel_x, 0.0, 0.0)
	desired.x = clampf(desired.x, min_bounds.x, max_bounds.x)
	desired.y = clampf(desired.y, min_bounds.y, max_bounds.y)
	desired.z = clampf(desired.z, min_bounds.z, max_bounds.z)

	global_position = global_position.lerp(desired, clampf(delta * follow_speed, 0.0, 1.0))
	rotation_degrees.x = lerpf(rotation_degrees.x, pitch_degrees, clampf(delta * follow_speed, 0.0, 1.0))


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
