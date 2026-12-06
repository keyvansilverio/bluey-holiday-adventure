class_name WonderBlock
extends StaticBody3D

signal bonked(by_player: Node)

@export var reward_stars: int = 1
@export var block_color: Color = Color(1.0, 0.78, 0.14)
@export var used_color: Color = Color(0.68, 0.45, 0.24)

var used: bool = false

var _visual_root: Node3D
var _box_mesh: MeshInstance3D
var _box_mat: StandardMaterial3D
var _emblems: Array[MeshInstance3D] = []
var _burst: CPUParticles3D
var _pop_star: Node3D
var _pop_timer: float = 0.0
var _bounce_timer: float = 0.0


func _ready() -> void:
	add_to_group("wonder_blocks")
	collision_layer = 1
	collision_mask = 0
	_ensure_collider()
	_build_visual()


func _process(delta: float) -> void:
	if _bounce_timer > 0.0:
		_bounce_timer = maxf(0.0, _bounce_timer - delta)
		var t := 1.0 - (_bounce_timer / 0.22)
		if _visual_root != null:
			_visual_root.position.y = sin(t * PI) * 0.42
	elif _visual_root != null:
		_visual_root.position.y = 0.0

	if _pop_timer > 0.0 and _pop_star != null:
		_pop_timer = maxf(0.0, _pop_timer - delta)
		var p := 1.0 - (_pop_timer / 0.65)
		_pop_star.position.y = 0.75 + sin(p * PI) * 1.45
		_pop_star.rotation.y += delta * 11.0
		_pop_star.scale = Vector3.ONE * (1.0 - p * 0.45)
		if _pop_timer <= 0.0:
			_pop_star.visible = false


func bonk(by_player: Node) -> void:
	if used:
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_sfx("bop")
		_bounce_timer = 0.14
		return

	used = true
	_bounce_timer = 0.22
	_pop_timer = 0.65
	if _pop_star != null:
		_pop_star.visible = true
		_pop_star.position = Vector3(0.0, 0.75, 0.0)
	if _box_mat != null:
		_box_mat.albedo_color = used_color
	for em in _emblems:
		if is_instance_valid(em):
			em.visible = false

	if _burst != null:
		_burst.restart()
		_burst.emitting = true

	if has_node("/root/GameState"):
		get_node("/root/GameState").add_star(reward_stars)
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx("sparkle")

	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.has_method("add_trauma"):
		cam.add_trauma(0.14)

	bonked.emit(by_player)


func _ensure_collider() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			return
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 1.0, 1.0)
	col.shape = shape
	add_child(col)


func _build_visual() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	_box_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	_box_mesh.mesh = bm
	_box_mat = StandardMaterial3D.new()
	_box_mat.albedo_color = block_color
	_box_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_box_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	_box_mat.roughness = 0.45
	_box_mesh.material_override = _box_mat
	_visual_root.add_child(_box_mesh)

	# Raised glossy trim corners + 3D '?' emblems on front & back
	var q_mat := StandardMaterial3D.new()
	q_mat.albedo_color = Color(1.0, 0.98, 0.90)
	q_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	q_mat.roughness = 0.35

	for z_sign: float in [-1.0, 1.0]:
		var z_off: float = z_sign * 0.52
		var top_arc := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.11
		tm.outer_radius = 0.18
		top_arc.mesh = tm
		top_arc.rotation.x = PI * 0.5
		top_arc.position = Vector3(0.0, 0.14, z_off)
		top_arc.material_override = q_mat
		_visual_root.add_child(top_arc)
		_emblems.append(top_arc)

		var stem := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.11, 0.14, 0.06)
		stem.mesh = sm
		stem.position = Vector3(0.02, -0.02, z_off)
		stem.material_override = q_mat
		_visual_root.add_child(stem)
		_emblems.append(stem)

		var dot := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.065
		dm.height = 0.13
		dot.mesh = dm
		dot.position = Vector3(0.02, -0.20, z_off)
		dot.material_override = q_mat
		_visual_root.add_child(dot)
		_emblems.append(dot)

	# Pop-up spinning star visual
	_pop_star = Node3D.new()
	_pop_star.visible = false
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.88, 0.18)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.82, 0.16)
	star_mat.emission_energy_multiplier = 0.5
	for rot_z in [0.0, 45.0]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.36, 0.36, 0.12)
		arm.mesh = am
		arm.rotation_degrees.z = rot_z
		arm.material_override = star_mat
		_pop_star.add_child(arm)
	_visual_root.add_child(_pop_star)

	# Sparkle particle burst
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 0.9
	_burst.amount = 16
	_burst.lifetime = 0.55
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.90, 0.25)
	pm.material = pmat
	_burst.mesh = pm
	_burst.direction = Vector3(0.0, 1.0, 0.0)
	_burst.spread = 80.0
	_burst.initial_velocity_min = 2.6
	_burst.initial_velocity_max = 5.2
	_visual_root.add_child(_burst)
