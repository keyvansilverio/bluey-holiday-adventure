class_name CharacterVisual
extends Node3D

@export var character_id: String = "bluey":
	set(value):
		character_id = value
		if is_inside_tree():
			_rebuild_character()

@export var hat_id: String = "none":
	set(value):
		hat_id = value
		if is_inside_tree():
			_rebuild_hat()

@export var show_active_ring: bool = false:
	set(value):
		show_active_ring = value
		if _active_ring != null:
			_active_ring.visible = value

const OUTLINE_SHADER := preload("res://shaders/toon_outline.gdshader")

const PALETTES := {
	"bluey": {
		"primary": Color(0.30, 0.50, 0.78),
		"secondary": Color(0.58, 0.79, 0.96),
		"belly": Color(0.91, 0.80, 0.64),
		"dark": Color(0.17, 0.27, 0.49),
		"scale": 1.0,
	},
	"bingo": {
		"primary": Color(0.92, 0.56, 0.24),
		"secondary": Color(0.96, 0.75, 0.45),
		"belly": Color(0.97, 0.89, 0.73),
		"dark": Color(0.71, 0.32, 0.14),
		"scale": 0.86,
	},
	"bandit": {
		"primary": Color(0.33, 0.53, 0.82),
		"secondary": Color(0.64, 0.82, 0.96),
		"belly": Color(0.89, 0.91, 0.94),
		"dark": Color(0.13, 0.21, 0.37),
		"scale": 1.24,
	},
	"chilli": {
		"primary": Color(0.85, 0.48, 0.23),
		"secondary": Color(0.96, 0.72, 0.49),
		"belly": Color(0.95, 0.87, 0.76),
		"dark": Color(0.56, 0.26, 0.13),
		"scale": 1.16,
	},
}

var _rig: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _hat_mount: Node3D
var _tail_pivot: Node3D
var _leg_fl: Node3D
var _leg_fr: Node3D
var _leg_bl: Node3D
var _leg_br: Node3D
var _active_ring: MeshInstance3D

var _walk_phase: float = 0.0
var _tail_phase: float = 0.0
var _outline_mat: ShaderMaterial


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.16, 0.14, 0.22, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.022)
	if Engine.has_singleton("GameState") or has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("state_changed") and not gs.state_changed.is_connected(_on_game_state_changed):
			gs.state_changed.connect(_on_game_state_changed)
	_rebuild_character()
	sync_hat_from_state()


func set_character(new_id: String) -> void:
	if not PALETTES.has(new_id):
		return
	character_id = new_id
	sync_hat_from_state()
	if is_inside_tree():
		_rebuild_character()


func set_hat(new_hat: String) -> void:
	hat_id = new_hat
	if is_inside_tree():
		_rebuild_hat()


func sync_hat_from_state() -> void:
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		var equipped: Variant = gs.equipped_hats.get(character_id, "none")
		hat_id = str(equipped)


func set_facing_dir(dir: Vector3) -> void:
	if _rig == null:
		return
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(dir.x, dir.z)
	_rig.rotation.y = lerp_angle(_rig.rotation.y, target_yaw, 0.25)


func update_walk_anim(delta: float, horizontal_speed: float, is_airborne: bool) -> void:
	_tail_phase += delta * (7.5 if horizontal_speed > 0.2 else 3.2)
	if _tail_pivot != null:
		_tail_pivot.rotation.y = sin(_tail_phase) * 0.35

	if _body_pivot == null:
		return

	if is_airborne:
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.06, delta * 12.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 10.0)
		if _leg_fl:
			_leg_fl.rotation.x = -0.35
			_leg_fr.rotation.x = -0.2
			_leg_bl.rotation.x = 0.3
			_leg_br.rotation.x = 0.25
		return

	if horizontal_speed > 0.25:
		_walk_phase += delta * clampf(horizontal_speed * 2.3, 6.0, 14.0)
		var swing := sin(_walk_phase) * 0.55
		if _leg_fl:
			_leg_fl.rotation.x = swing
			_leg_fr.rotation.x = -swing
			_leg_bl.rotation.x = -swing * 0.85
			_leg_br.rotation.x = swing * 0.85
		_body_pivot.position.y = absf(sin(_walk_phase * 2.0)) * 0.05
		_body_pivot.rotation.z = sin(_walk_phase) * 0.05
	else:
		_walk_phase = 0.0
		for leg in [_leg_fl, _leg_fr, _leg_bl, _leg_br]:
			if leg != null:
				leg.rotation.x = lerpf(leg.rotation.x, 0.0, delta * 12.0)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, delta * 12.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 12.0)


func _on_game_state_changed() -> void:
	sync_hat_from_state()


func _rebuild_character() -> void:
	for child in get_children():
		child.queue_free()

	var pal: Dictionary = PALETTES.get(character_id, PALETTES["bluey"])
	var sc: float = float(pal["scale"])
	var mat_primary := _toon_mat(pal["primary"], true)
	var mat_secondary := _toon_mat(pal["secondary"], false)
	var mat_belly := _toon_mat(pal["belly"], false)
	var mat_dark := _toon_mat(pal["dark"], true)
	var mat_nose := _toon_mat(Color(0.11, 0.13, 0.20), false)
	var mat_white := _toon_mat(Color(0.99, 0.99, 1.0), false)

	_active_ring = _make_ring()
	_active_ring.visible = show_active_ring
	add_child(_active_ring)

	_rig = Node3D.new()
	_rig.scale = Vector3.ONE * sc
	add_child(_rig)

	_body_pivot = Node3D.new()
	_rig.add_child(_body_pivot)

	# Blocky-rounded Bluey torso
	var torso := _make_box(Vector3(0.56, 0.62, 0.42), mat_primary)
	torso.position = Vector3(0.0, 0.60, 0.0)
	_body_pivot.add_child(torso)

	# Belly patch
	var belly := _make_box(Vector3(0.38, 0.44, 0.08), mat_belly)
	belly.position = Vector3(0.0, 0.54, 0.20)
	_body_pivot.add_child(belly)

	# Back spots
	var spot := _make_box(Vector3(0.32, 0.22, 0.06), mat_dark)
	spot.position = Vector3(0.0, 0.68, -0.20)
	_body_pivot.add_child(spot)

	# Tail
	_tail_pivot = Node3D.new()
	_tail_pivot.position = Vector3(0.0, 0.42, -0.21)
	_body_pivot.add_child(_tail_pivot)
	var tail := _make_capsule(0.075, 0.34, mat_primary)
	tail.rotation.x = -0.85
	tail.position = Vector3(0.0, 0.08, -0.14)
	_tail_pivot.add_child(tail)
	var tail_tip := _make_sphere(0.08, mat_secondary)
	tail_tip.position = Vector3(0.0, 0.17, -0.26)
	_tail_pivot.add_child(tail_tip)

	# Legs
	_leg_fl = _make_leg(Vector3(-0.18, 0.34, 0.10), mat_primary, mat_belly)
	_leg_fr = _make_leg(Vector3(0.18, 0.34, 0.10), mat_primary, mat_belly)
	_leg_bl = _make_leg(Vector3(-0.18, 0.34, -0.10), mat_primary, mat_belly)
	_leg_br = _make_leg(Vector3(0.18, 0.34, -0.10), mat_primary, mat_belly)
	for leg in [_leg_fl, _leg_fr, _leg_bl, _leg_br]:
		_body_pivot.add_child(leg)

	# Head
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.94, 0.02)
	_body_pivot.add_child(_head_pivot)

	var head := _make_box(Vector3(0.58, 0.52, 0.46), mat_primary)
	head.position = Vector3(0.0, 0.24, 0.0)
	_head_pivot.add_child(head)

	# Muzzle / snout
	var snout := _make_box(Vector3(0.38, 0.22, 0.24), mat_belly)
	snout.position = Vector3(0.0, 0.16, 0.24)
	_head_pivot.add_child(snout)

	var nose := _make_sphere(0.075, mat_nose)
	nose.scale = Vector3(1.25, 0.85, 0.9)
	nose.position = Vector3(0.0, 0.23, 0.36)
	_head_pivot.add_child(nose)

	# Eyes & eyebrows
	for side in [-1.0, 1.0]:
		var eye_bg := _make_sphere(0.075, mat_white)
		eye_bg.scale = Vector3(0.85, 1.2, 0.5)
		eye_bg.position = Vector3(side * 0.13, 0.31, 0.22)
		_head_pivot.add_child(eye_bg)

		var pupil := _make_sphere(0.042, mat_nose)
		pupil.scale = Vector3(0.85, 1.15, 0.5)
		pupil.position = Vector3(side * 0.13, 0.31, 0.25)
		_head_pivot.add_child(pupil)

		var brow := _make_box(Vector3(0.13, 0.06, 0.05), mat_secondary)
		brow.position = Vector3(side * 0.13, 0.42, 0.23)
		brow.rotation.z = -side * 0.12
		_head_pivot.add_child(brow)

		# Pointy ears
		var ear := _make_prism_ear(mat_primary, mat_dark)
		ear.position = Vector3(side * 0.20, 0.54, -0.02)
		ear.rotation.z = -side * 0.14
		_head_pivot.add_child(ear)

	_hat_mount = Node3D.new()
	_hat_mount.position = Vector3(0.0, 0.52, 0.0)
	_head_pivot.add_child(_hat_mount)
	_rebuild_hat()


func _rebuild_hat() -> void:
	if _hat_mount == null:
		return
	for child in _hat_mount.get_children():
		child.queue_free()

	match hat_id:
		"princess_tiara":
			var gold := _toon_mat(Color(1.0, 0.83, 0.20), true)
			var gem := _toon_mat(Color(0.95, 0.25, 0.58), false)
			var band := _make_cylinder(0.18, 0.08, gold)
			band.position.y = 0.04
			_hat_mount.add_child(band)
			for i in 3:
				var spike := _make_cone(0.055, 0.14, gold)
				spike.position = Vector3((i - 1) * 0.10, 0.13, 0.10 if i == 1 else 0.04)
				_hat_mount.add_child(spike)
			var jewel := _make_sphere(0.045, gem)
			jewel.position = Vector3(0.0, 0.10, 0.17)
			_hat_mount.add_child(jewel)
		"floral_hat":
			var straw := _toon_mat(Color(0.95, 0.85, 0.52), true)
			var pink := _toon_mat(Color(0.98, 0.48, 0.68), false)
			var brim := _make_cylinder(0.34, 0.04, straw)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var crown := _make_cylinder(0.19, 0.14, straw)
			crown.position.y = 0.09
			_hat_mount.add_child(crown)
			var flower := _make_sphere(0.065, pink)
			flower.position = Vector3(0.16, 0.09, 0.12)
			_hat_mount.add_child(flower)
		"wizard_cone":
			var purple := _toon_mat(Color(0.45, 0.27, 0.78), true)
			var star_mat := _toon_mat(Color(1.0, 0.88, 0.25), false)
			var brim := _make_cylinder(0.32, 0.035, purple)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var cone := _make_cone(0.20, 0.42, purple)
			cone.position.y = 0.22
			_hat_mount.add_child(cone)
			var star := _make_sphere(0.05, star_mat)
			star.position = Vector3(0.0, 0.23, 0.12)
			_hat_mount.add_child(star)
		"camo_hat":
			var olive := _toon_mat(Color(0.36, 0.49, 0.27), true)
			var brown := _toon_mat(Color(0.45, 0.33, 0.20), false)
			var brim := _make_cylinder(0.28, 0.04, olive)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var cap := _make_cylinder(0.18, 0.15, olive)
			cap.position.y = 0.09
			_hat_mount.add_child(cap)
			var patch := _make_box(Vector3(0.15, 0.07, 0.12), brown)
			patch.position = Vector3(0.06, 0.10, 0.12)
			_hat_mount.add_child(patch)
		"bonnet":
			var cream := _toon_mat(Color(0.98, 0.94, 0.84), true)
			var ribbon := _toon_mat(Color(0.46, 0.76, 0.94), false)
			var dome := _make_sphere(0.24, cream)
			dome.scale = Vector3(1.05, 0.85, 1.0)
			dome.position = Vector3(0.0, 0.08, -0.02)
			_hat_mount.add_child(dome)
			var bow := _make_box(Vector3(0.18, 0.07, 0.07), ribbon)
			bow.position = Vector3(0.0, 0.12, 0.20)
			_hat_mount.add_child(bow)
		_:
			pass


func _make_leg(pos: Vector3, mat_limb: Material, mat_paw: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var limb := _make_capsule(0.08, 0.26, mat_limb)
	limb.position = Vector3(0.0, -0.15, 0.0)
	pivot.add_child(limb)
	var paw := _make_sphere(0.085, mat_paw)
	paw.scale = Vector3(1.0, 0.7, 1.25)
	paw.position = Vector3(0.0, -0.29, 0.03)
	pivot.add_child(paw)
	return pivot


func _make_prism_ear(mat_outer: Material, mat_inner: Material) -> Node3D:
	var pivot := Node3D.new()
	var outer := _make_cone(0.11, 0.26, mat_outer)
	outer.scale = Vector3(1.0, 1.0, 0.55)
	outer.position.y = 0.08
	pivot.add_child(outer)
	var inner := _make_cone(0.065, 0.16, mat_inner)
	inner.scale = Vector3(1.0, 1.0, 0.45)
	inner.position = Vector3(0.0, 0.05, 0.03)
	pivot.add_child(inner)
	return pivot


func _make_ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.58
	mi.mesh = torus
	mi.position = Vector3(0.0, 0.03, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.87, 0.22, 0.95)
	mi.material_override = mat
	return mi


func _toon_mat(color: Color, with_outline: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.9
	if with_outline and _outline_mat != null:
		mat.next_pass = _outline_mat
	return mat


func _make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	return mi


func _make_sphere(radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mi.mesh = mesh
	mi.material_override = mat
	return mi


func _make_capsule(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.material_override = mat
	return mi


func _make_cylinder(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	return mi


func _make_cone(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.01
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	return mi
