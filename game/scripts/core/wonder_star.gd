class_name WonderStar
extends Area3D

signal collected(value: int, by_player: Node)

@export var value: int = 1
@export var spin_speed: float = 2.8

var _collected: bool = false
var _bob_phase: float = 0.0
var _visual: Node3D
var _burst: CPUParticles3D
var _base_y: float = 0.0


func _ready() -> void:
	add_to_group("wonder_stars")
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1
	_base_y = position.y

	if not _has_collider():
		var col := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.65
		col.shape = sphere
		add_child(col)

	_build_visual()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_bob_phase += delta * 3.4
	if _visual != null:
		_visual.rotation.y += delta * spin_speed
		_visual.position.y = sin(_bob_phase) * 0.12


func _on_body_entered(body: Node) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	set_deferred("monitoring", false)
	if _visual != null:
		_visual.visible = false
	if _burst != null:
		_burst.restart()
		_burst.emitting = true

	if has_node("/root/GameState"):
		get_node("/root/GameState").add_star(value)
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx("pickup")

	var pvis := body.get_node_or_null("CharacterVisual")
	if pvis != null and pvis.has_method("show_emote"):
		pvis.show_emote("star", 1.0)

	collected.emit(value, body)
	get_tree().create_timer(0.6).timeout.connect(queue_free)


func _has_collider() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.86, 0.16)
	gold.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	gold.specular_mode = BaseMaterial3D.SPECULAR_TOON
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.78, 0.12)
	gold.emission_energy_multiplier = 0.38

	for rot_z in [0.0, 45.0]:
		var arm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.46, 0.46, 0.16)
		arm.mesh = bm
		arm.rotation_degrees.z = rot_z
		arm.material_override = gold
		_visual.add_child(arm)

	var center := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	center.mesh = sm
	center.material_override = gold
	_visual.add_child(center)

	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 0.92
	_burst.amount = 14
	_burst.lifetime = 0.45
	var pm := SphereMesh.new()
	pm.radius = 0.07
	pm.height = 0.14
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.92, 0.35)
	pm.material = pmat
	_burst.mesh = pm
	_burst.direction = Vector3(0.0, 1.0, 0.0)
	_burst.spread = 110.0
	_burst.initial_velocity_min = 2.0
	_burst.initial_velocity_max = 4.2
	add_child(_burst)
