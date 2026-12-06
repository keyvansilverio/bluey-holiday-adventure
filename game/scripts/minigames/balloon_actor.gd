class_name BalloonActor
extends Node3D

signal touched_ground
signal bopped(by_who: String)

@export var bounds_min: Vector3 = Vector3(-5.8, 0.48, -2.1)
@export var bounds_max: Vector3 = Vector3(5.8, 5.4, 2.2)
@export var gravity_accel: float = 4.2
@export var terminal_fall_speed: float = 2.9
@export var air_drag: float = 1.1
@export var bop_cooldown: float = 0.2

var velocity: Vector3 = Vector3.ZERO
var active: bool = false
var streak_level: int = 0

var _bop_timer: float = 0.0
var _squash_timer: float = 0.0
var _bob_time: float = 0.0
var _breeze_timer: float = 0.0
var _breeze_target: Vector3 = Vector3.ZERO
var _breeze_current: Vector3 = Vector3.ZERO
var _hover_base_y: float = 2.0

var _visual_root: Node3D
var _balloon_mesh: MeshInstance3D
var _arrow_root: Node3D
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _hit_area: Area3D
var _sparkles: CPUParticles3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_visuals()
	_update_shadow_and_arrow()


func _build_visuals() -> void:
	if _visual_root != null:
		return

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Shiny red balloon body (slightly egg-shaped sphere)
	var sphere := SphereMesh.new()
	sphere.radius = 0.44
	sphere.height = 0.98
	sphere.radial_segments = 24
	sphere.rings = 16

	var balloon_mat := StandardMaterial3D.new()
	balloon_mat.albedo_color = Color(0.95, 0.14, 0.17)
	balloon_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	balloon_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	balloon_mat.roughness = 0.14
	balloon_mat.metallic = 0.04
	balloon_mat.rim_enabled = true
	balloon_mat.rim = 0.35
	balloon_mat.rim_tint = 0.6

	_balloon_mesh = MeshInstance3D.new()
	_balloon_mesh.name = "BalloonBody"
	_balloon_mesh.mesh = sphere
	_balloon_mesh.material_override = balloon_mat
	_visual_root.add_child(_balloon_mesh)

	# Glossy white highlight dot on upper-left side
	var gloss_sphere := SphereMesh.new()
	gloss_sphere.radius = 0.1
	gloss_sphere.height = 0.16
	var gloss_mat := StandardMaterial3D.new()
	gloss_mat.albedo_color = Color(1.0, 0.92, 0.92, 0.85)
	gloss_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gloss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gloss_mesh := MeshInstance3D.new()
	gloss_mesh.name = "GlossSpot"
	gloss_mesh.mesh = gloss_sphere
	gloss_mesh.material_override = gloss_mat
	gloss_mesh.position = Vector3(-0.18, 0.24, 0.32)
	gloss_mesh.rotation_degrees = Vector3(-18.0, -25.0, 20.0)
	_visual_root.add_child(gloss_mesh)

	# Balloon tie knot at the bottom
	var knot_cone := CylinderMesh.new()
	knot_cone.top_radius = 0.03
	knot_cone.bottom_radius = 0.09
	knot_cone.height = 0.11
	var knot_mesh := MeshInstance3D.new()
	knot_mesh.name = "TieKnot"
	knot_mesh.mesh = knot_cone
	knot_mesh.material_override = balloon_mat
	knot_mesh.position = Vector3(0.0, -0.51, 0.0)
	_visual_root.add_child(knot_mesh)

	# Short cream-white dangling string
	var string_cyl := CylinderMesh.new()
	string_cyl.top_radius = 0.012
	string_cyl.bottom_radius = 0.012
	string_cyl.height = 0.42
	var string_mat := StandardMaterial3D.new()
	string_mat.albedo_color = Color(0.98, 0.96, 0.90)
	string_mat.roughness = 0.7
	var string_mesh := MeshInstance3D.new()
	string_mesh.name = "BalloonString"
	string_mesh.mesh = string_cyl
	string_mesh.material_override = string_mat
	string_mesh.position = Vector3(0.0, -0.75, 0.0)
	_visual_root.add_child(string_mesh)

	# Floating yellow downward indicator arrow above the balloon
	_arrow_root = Node3D.new()
	_arrow_root.name = "FloatingArrow"
	_arrow_root.position = Vector3(0.0, 0.92, 0.0)
	add_child(_arrow_root)

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(1.0, 0.87, 0.15)
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color(1.0, 0.82, 0.10)
	arrow_mat.emission_energy_multiplier = 0.45
	arrow_mat.roughness = 0.3

	var stem := CylinderMesh.new()
	stem.top_radius = 0.055
	stem.bottom_radius = 0.055
	stem.height = 0.18
	var stem_mesh := MeshInstance3D.new()
	stem_mesh.mesh = stem
	stem_mesh.material_override = arrow_mat
	stem_mesh.position = Vector3(0.0, 0.12, 0.0)
	_arrow_root.add_child(stem_mesh)

	var head := CylinderMesh.new()
	head.top_radius = 0.14
	head.bottom_radius = 0.005
	head.height = 0.18
	var head_mesh := MeshInstance3D.new()
	head_mesh.mesh = head
	head_mesh.material_override = arrow_mat
	head_mesh.position = Vector3(0.0, -0.04, 0.0)
	_arrow_root.add_child(head_mesh)

	# Ground shadow decal disc locked to y = 0.02 directly beneath the balloon
	var shadow_disc := CylinderMesh.new()
	shadow_disc.top_radius = 0.52
	shadow_disc.bottom_radius = 0.52
	shadow_disc.height = 0.01
	shadow_disc.radial_segments = 24

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_color = Color(0.06, 0.08, 0.16, 0.45)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "GroundShadow"
	_shadow_mesh.mesh = shadow_disc
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.top_level = true
	add_child(_shadow_mesh)

	# Hit detection Area3D for jump/interact bops
	_hit_area = Area3D.new()
	_hit_area.name = "HitArea"
	_hit_area.monitoring = true
	_hit_area.monitorable = true
	var col := CollisionShape3D.new()
	var hit_sphere := SphereShape3D.new()
	hit_sphere.radius = 0.68
	col.shape = hit_sphere
	_hit_area.add_child(col)
	add_child(_hit_area)

	# Colorful confetti & sparkle burst on hit (CPUParticles3D works across gl_compatibility & mobile)
	_sparkles = CPUParticles3D.new()
	_sparkles.name = "SparkleBurst"
	_sparkles.emitting = false
	_sparkles.one_shot = true
	_sparkles.explosiveness = 0.94
	_sparkles.amount = 22
	_sparkles.lifetime = 0.62
	_sparkles.direction = Vector3(0.0, 1.0, 0.0)
	_sparkles.spread = 180.0
	_sparkles.gravity = Vector3(0.0, -4.4, 0.0)
	_sparkles.initial_velocity_min = 2.8
	_sparkles.initial_velocity_max = 5.2
	_sparkles.scale_amount_min = 0.65
	_sparkles.scale_amount_max = 1.35

	var init_ramp := Gradient.new()
	init_ramp.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	init_ramp.colors = PackedColorArray([
		Color(1.0, 0.90, 0.22),
		Color(0.98, 0.36, 0.56),
		Color(0.32, 0.78, 1.0),
		Color(0.45, 0.92, 0.52),
	])
	_sparkles.color_initial_ramp = init_ramp

	var fade_ramp := Gradient.new()
	fade_ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	fade_ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0)])
	_sparkles.color_ramp = fade_ramp

	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.058
	spark_mesh.height = 0.115
	var spark_mat := StandardMaterial3D.new()
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.albedo_color = Color.WHITE
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mesh.material = spark_mat
	_sparkles.mesh = spark_mesh
	add_child(_sparkles)


func set_arena_bounds(min_b: Vector3, max_b: Vector3) -> void:
	bounds_min = min_b
	bounds_max = max_b


func set_streak_difficulty(streak: int) -> void:
	streak_level = maxi(streak, 0)


func reset_balloon(start_pos: Vector3, start_active: bool = false) -> void:
	global_position = Vector3(start_pos.x, start_pos.y, clampf(start_pos.z, bounds_min.z, bounds_max.z))
	_hover_base_y = start_pos.y
	velocity = Vector3.ZERO
	active = start_active
	streak_level = 0
	_bop_timer = 0.0
	_squash_timer = 0.0
	_breeze_timer = 0.0
	_breeze_target = Vector3.ZERO
	_breeze_current = Vector3.ZERO
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE
		_visual_root.rotation = Vector3.ZERO
	_update_shadow_and_arrow()


func can_be_bopped() -> bool:
	return _bop_timer <= 0.0


func bop(impulse_dir: Vector3, power: float = 6.2, by_who: String = "player") -> bool:
	if _bop_timer > 0.0:
		return false

	_bop_timer = bop_cooldown
	active = true

	var dir := impulse_dir
	if dir.length_squared() < 0.001:
		dir = Vector3.UP
	else:
		dir = dir.normalized()

	# Always guarantee a satisfying floaty upward pop in 2.5D
	dir.y = maxf(dir.y, 0.74)
	dir = dir.normalized()

	var horiz_scale := 0.72
	velocity.x = clampf(dir.x * power * horiz_scale + _rng.randf_range(-0.42, 0.42), -5.4, 5.4)
	velocity.z = clampf(dir.z * power * horiz_scale + _rng.randf_range(-0.32, 0.32), -3.8, 3.8)
	velocity.y = clampf(dir.y * power, 4.7, 8.0)

	_squash_timer = 0.34
	if _sparkles != null:
		_sparkles.restart()
		_sparkles.emitting = true

	bopped.emit(by_who)
	return true


func get_overlapping_bodies() -> Array[Node3D]:
	if _hit_area == null:
		return []
	return _hit_area.get_overlapping_bodies()


func _physics_process(delta: float) -> void:
	_bob_time += delta
	if _bop_timer > 0.0:
		_bop_timer = maxf(_bop_timer - delta, 0.0)

	if _squash_timer > 0.0:
		_squash_timer = maxf(_squash_timer - delta, 0.0)
		var progress := 1.0 - (_squash_timer / 0.34)
		var elastic := sin(progress * TAU * 1.45) * exp(-progress * 3.4) * 0.34
		var stretch := maxf(1.0 + elastic, 0.68)
		var squash := 1.0 / sqrt(stretch)
		if _visual_root != null:
			_visual_root.scale = Vector3(squash, stretch, squash)
	elif _visual_root != null:
		_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, clampf(delta * 14.0, 0.0, 1.0))

	if not active:
		global_position.y = _hover_base_y + sin(_bob_time * 2.4) * 0.14
		if _visual_root != null:
			_visual_root.rotation.z = sin(_bob_time * 1.6) * 0.06
		_update_shadow_and_arrow()
		return

	# Gentle random 2.5D breeze drift that scales smoothly above streak 5
	_breeze_timer -= delta
	if _breeze_timer <= 0.0:
		_breeze_timer = _rng.randf_range(1.6, 2.8)
		var breeze_strength := 0.22
		if streak_level > 5:
			breeze_strength = minf(0.42 + float(streak_level - 5) * 0.16, 1.95)
		_breeze_target = Vector3(
			_rng.randf_range(-breeze_strength, breeze_strength),
			0.0,
			_rng.randf_range(-breeze_strength * 0.60, breeze_strength * 0.60)
		)

	_breeze_current = _breeze_current.lerp(_breeze_target, clampf(delta * 1.4, 0.0, 1.0))

	# Soft balloon gravity + terminal fall speed + air drag toward breeze
	velocity.y = maxf(velocity.y - gravity_accel * delta, -terminal_fall_speed)
	var drag_t := clampf(air_drag * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, _breeze_current.x, drag_t)
	velocity.z = lerpf(velocity.z, _breeze_current.z, drag_t)

	global_position += velocity * delta

	# Wall / ceiling / boundary bounces
	var bounced := false
	if global_position.x < bounds_min.x:
		global_position.x = bounds_min.x
		velocity.x = absf(velocity.x) * 0.8 + 0.55
		bounced = true
	elif global_position.x > bounds_max.x:
		global_position.x = bounds_max.x
		velocity.x = -absf(velocity.x) * 0.8 - 0.55
		bounced = true

	if global_position.z < bounds_min.z:
		global_position.z = bounds_min.z
		velocity.z = absf(velocity.z) * 0.8 + 0.4
		bounced = true
	elif global_position.z > bounds_max.z:
		global_position.z = bounds_max.z
		velocity.z = -absf(velocity.z) * 0.8 - 0.4
		bounced = true

	if global_position.y > bounds_max.y:
		global_position.y = bounds_max.y
		velocity.y = -absf(velocity.y) * 0.55 - 0.35
		bounced = true

	if bounced:
		_squash_timer = 0.16

	# Subtle sway tilt in direction of travel
	if _visual_root != null:
		var target_tilt_z := clampf(-velocity.x * 0.08, -0.28, 0.28)
		var target_tilt_x := clampf(velocity.z * 0.08, -0.24, 0.24)
		_visual_root.rotation.z = lerpf(_visual_root.rotation.z, target_tilt_z, clampf(delta * 8.0, 0.0, 1.0))
		_visual_root.rotation.x = lerpf(_visual_root.rotation.x, target_tilt_x, clampf(delta * 8.0, 0.0, 1.0))

	# Floor contact check
	if global_position.y <= bounds_min.y:
		global_position.y = bounds_min.y
		velocity = Vector3.ZERO
		active = false
		_update_shadow_and_arrow()
		touched_ground.emit()
		return

	_update_shadow_and_arrow()


func _update_shadow_and_arrow() -> void:
	if _shadow_mesh != null:
		var height := maxf(global_position.y - 0.48, 0.0)
		_shadow_mesh.global_position = Vector3(global_position.x, 0.018, global_position.z)
		var scale_factor := clampf(1.15 - height * 0.11, 0.36, 1.15)
		_shadow_mesh.scale = Vector3(scale_factor, 1.0, scale_factor)
		if _shadow_mat != null:
			var alpha := clampf(0.46 - height * 0.055, 0.16, 0.46)
			_shadow_mat.albedo_color = Color(0.06, 0.08, 0.16, alpha)

	if _arrow_root != null:
		_arrow_root.position.y = 0.88 + sin(_bob_time * 4.5) * 0.1
		_arrow_root.rotation.y += 0.03
