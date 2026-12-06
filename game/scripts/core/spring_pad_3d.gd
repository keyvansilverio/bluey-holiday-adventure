class_name SpringPad3D
extends Area3D

signal bounced(by_player: Node)

@export var launch_power: float = 15.0
@export var pad_color: Color = Color(0.95, 0.25, 0.24)

var _top_cushion: Node3D
var _squash_timer: float = 0.0
var _cooldown: float = 0.0


func _ready() -> void:
	add_to_group("spring_pads")
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1

	if not _has_collider():
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.72
		cyl.height = 0.48
		col.shape = cyl
		col.position.y = 0.24
		add_child(col)

	_build_visual()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
	if _squash_timer > 0.0 and _top_cushion != null:
		_squash_timer = maxf(0.0, _squash_timer - delta)
		var p := 1.0 - (_squash_timer / 0.26)
		var s := sin(p * PI)
		_top_cushion.position.y = 0.28 + s * 0.22
		_top_cushion.scale = Vector3(1.0 - s * 0.14, 1.0 + s * 0.32, 1.0 - s * 0.14)
	elif _top_cushion != null:
		_top_cushion.position.y = 0.28
		_top_cushion.scale = Vector3.ONE


func _on_body_entered(body: Node) -> void:
	if _cooldown > 0.0 or not body.is_in_group("player"):
		return
	_cooldown = 0.20
	_squash_timer = 0.26

	if "velocity" in body:
		body.velocity.y = launch_power
	if body.has_method("reset_air_actions"):
		body.reset_air_actions()

	var vis := body.get_node_or_null("CharacterVisual")
	if vis != null and vis.has_method("trigger_jump_squash"):
		vis.trigger_jump_squash()

	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx("jump")
		get_node("/root/AudioManager").play_sfx("bop")

	bounced.emit(body)


func _has_collider() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false


func _build_visual() -> void:
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.24, 0.30, 0.44)
	base_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.72
	bm.bottom_radius = 0.78
	bm.height = 0.10
	base.mesh = bm
	base.position.y = 0.05
	base.material_override = base_mat
	add_child(base)

	var spring_mat := StandardMaterial3D.new()
	spring_mat.albedo_color = Color(0.96, 0.84, 0.22)
	spring_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var coil := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 0.20
	coil.mesh = cm
	coil.position.y = 0.18
	coil.material_override = spring_mat
	add_child(coil)

	_top_cushion = Node3D.new()
	_top_cushion.position.y = 0.28
	add_child(_top_cushion)

	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = pad_color
	pad_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var cushion := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.66
	pm.bottom_radius = 0.70
	pm.height = 0.14
	cushion.mesh = pm
	cushion.material_override = pad_mat
	_top_cushion.add_child(cushion)

	var star_ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.36
	rm.bottom_radius = 0.36
	rm.height = 0.15
	star_ring.mesh = rm
	star_ring.material_override = spring_mat
	_top_cushion.add_child(star_ring)
