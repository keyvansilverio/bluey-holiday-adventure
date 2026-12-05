class_name CollectibleItem
extends Area3D

signal collected(location_id: String, collectible_type: String, item_index: int)

@export var location_id: String = "heeler_house"
@export var collectible_type: String = "books"
@export var item_index: int = 0
@export var auto_collect_on_touch: bool = true

var _visual_root: Node3D
var _arrow_node: Node3D
var _bob_time: float = 0.0
var _is_collected: bool = false


func setup(p_location: String, p_type: String, p_index: int) -> void:
	location_id = p_location
	collectible_type = p_type
	item_index = p_index
	if is_inside_tree():
		_rebuild_visual()


func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_layer = 4
	collision_mask = 1 | 2
	body_entered.connect(_on_body_entered)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.75
	col.shape = sph
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

	_rebuild_visual()


func _process(delta: float) -> void:
	if _is_collected:
		return
	_bob_time += delta * 2.6
	if is_instance_valid(_visual_root):
		_visual_root.position.y = 0.45 + sin(_bob_time) * 0.12
		_visual_root.rotation.y += delta * 1.4
	if is_instance_valid(_arrow_node):
		_arrow_node.position.y = 1.35 + sin(_bob_time * 1.4) * 0.1


func interact(_actor: Node = null) -> void:
	_collect()


func _on_body_entered(body: Node) -> void:
	if not auto_collect_on_touch or _is_collected:
		return
	if body != null and (body.is_in_group("player") or body.name == "Player"):
		_collect()


func _collect() -> void:
	if _is_collected:
		return
	_is_collected = true
	if Engine.has_singleton("AudioManager") or get_node_or_null("/root/AudioManager") != null:
		AudioManager.play_sfx("sparkle")
	GameState.add_collectible(location_id, collectible_type)
	collected.emit(location_id, collectible_type, item_index)
	queue_free()


func _rebuild_visual() -> void:
	if is_instance_valid(_visual_root):
		_visual_root.queue_free()
	if is_instance_valid(_arrow_node):
		_arrow_node.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	_visual_root.position = Vector3(0.0, 0.45, 0.0)
	add_child(_visual_root)

	match collectible_type:
		"books":
			_build_book_mesh()
		"toys":
			_build_toy_mesh()
		"nature":
			_build_nature_mesh()
		"popsicles":
			_build_popsicle_mesh()
		_:
			_add_box(_visual_root, Vector3.ZERO, Vector3(0.45, 0.45, 0.45), Color(0.98, 0.82, 0.22))

	_arrow_node = Node3D.new()
	_arrow_node.name = "FloatingMarker"
	_arrow_node.position = Vector3(0.0, 1.35, 0.0)
	add_child(_arrow_node)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.01
	cm.height = 0.28
	cone.mesh = cm
	cone.material_override = _make_mat(Color(1.0, 0.88, 0.18), true)
	_arrow_node.add_child(cone)


func _build_book_mesh() -> void:
	_add_box(_visual_root, Vector3.ZERO, Vector3(0.48, 0.12, 0.36), Color(0.20, 0.56, 0.90))
	_add_box(_visual_root, Vector3(0.03, 0.0, 0.0), Vector3(0.42, 0.09, 0.32), Color(0.97, 0.96, 0.90))
	_add_box(_visual_root, Vector3(0.0, 0.07, 0.0), Vector3(0.16, 0.03, 0.16), Color(0.99, 0.84, 0.24))


func _build_toy_mesh() -> void:
	_add_box(_visual_root, Vector3(-0.12, -0.08, 0.0), Vector3(0.24, 0.24, 0.24), Color(0.94, 0.32, 0.30))
	_add_box(_visual_root, Vector3(0.14, -0.08, 0.05), Vector3(0.24, 0.24, 0.24), Color(0.26, 0.66, 0.92))
	_add_box(_visual_root, Vector3(0.0, 0.15, 0.0), Vector3(0.22, 0.22, 0.22), Color(0.98, 0.82, 0.22))


func _build_nature_mesh() -> void:
	var stem := _add_box(_visual_root, Vector3(0.0, -0.1, 0.0), Vector3(0.06, 0.28, 0.06), Color(0.30, 0.68, 0.28))
	stem.rotation_degrees = Vector3(0.0, 0.0, 10.0)
	_add_sphere(_visual_root, Vector3(0.0, 0.12, 0.0), 0.14, Color(0.98, 0.84, 0.25))
	for i in range(5):
		var a := float(i) * TAU / 5.0
		_add_sphere(_visual_root, Vector3(cos(a) * 0.18, 0.12, sin(a) * 0.18), 0.11, Color(0.96, 0.42, 0.56))


func _build_popsicle_mesh() -> void:
	_add_box(_visual_root, Vector3(0.0, -0.22, 0.0), Vector3(0.07, 0.24, 0.04), Color(0.84, 0.66, 0.42))
	_add_box(_visual_root, Vector3(0.0, 0.06, 0.0), Vector3(0.24, 0.36, 0.10), Color(0.96, 0.35, 0.45))
	_add_box(_visual_root, Vector3(0.0, -0.08, 0.0), Vector3(0.24, 0.08, 0.105), Color(0.32, 0.78, 0.40))


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _make_mat(color, false)
	m.position = pos
	parent.add_child(m)
	return m


func _add_sphere(parent: Node3D, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	m.mesh = sph
	m.material_override = _make_mat(color, false)
	m.position = pos
	parent.add_child(m)
	return m


func _make_mat(color: Color, unshaded: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
