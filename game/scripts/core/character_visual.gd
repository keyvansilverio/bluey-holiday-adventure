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
		"primary": Color(0.28, 0.56, 0.88),
		"secondary": Color(0.62, 0.83, 0.98),
		"belly": Color(0.82, 0.92, 0.99),
		"muzzle": Color(0.92, 0.82, 0.65),
		"dark": Color(0.14, 0.24, 0.44),
		"scale": 1.0,
	},
	"bingo": {
		"primary": Color(0.94, 0.56, 0.24),
		"secondary": Color(0.98, 0.78, 0.48),
		"belly": Color(0.98, 0.90, 0.74),
		"muzzle": Color(0.98, 0.89, 0.72),
		"dark": Color(0.72, 0.30, 0.12),
		"scale": 0.84,
	},
	"bandit": {
		"primary": Color(0.32, 0.52, 0.80),
		"secondary": Color(0.66, 0.82, 0.95),
		"belly": Color(0.92, 0.93, 0.96),
		"muzzle": Color(0.89, 0.73, 0.51),
		"dark": Color(0.13, 0.20, 0.36),
		"scale": 1.24,
	},
	"chilli": {
		"primary": Color(0.85, 0.46, 0.22),
		"secondary": Color(0.97, 0.73, 0.50),
		"belly": Color(0.96, 0.89, 0.76),
		"muzzle": Color(0.96, 0.89, 0.76),
		"dark": Color(0.55, 0.24, 0.12),
		"scale": 1.15,
	},
	"muffin": {
		"primary": Color(0.94, 0.95, 0.97),
		"secondary": Color(0.82, 0.84, 0.88),
		"belly": Color(0.98, 0.98, 0.99),
		"muzzle": Color(0.96, 0.96, 0.98),
		"dark": Color(0.28, 0.30, 0.36),
		"scale": 0.82,
	},
	"uncle_rad": {
		"primary": Color(0.36, 0.72, 0.94),
		"secondary": Color(0.96, 0.64, 0.34),
		"belly": Color(0.98, 0.91, 0.81),
		"muzzle": Color(0.96, 0.74, 0.46),
		"dark": Color(0.18, 0.42, 0.74),
		"scale": 1.22,
	},
	"granddad": {
		"primary": Color(0.76, 0.44, 0.24),
		"secondary": Color(0.86, 0.86, 0.88),
		"belly": Color(0.95, 0.88, 0.76),
		"muzzle": Color(0.93, 0.91, 0.87),
		"dark": Color(0.48, 0.25, 0.14),
		"scale": 1.20,
	},
	"chattermax": {
		"primary": Color(0.93, 0.20, 0.38),
		"secondary": Color(0.16, 0.74, 0.58),
		"belly": Color(0.99, 0.84, 0.18),
		"muzzle": Color(0.99, 0.72, 0.14),
		"dark": Color(0.56, 0.10, 0.24),
		"scale": 0.80,
	},
}

const SPEAKER_MAP := {
	"bluey": "bluey",
	"bingo": "bingo",
	"bandit": "bandit",
	"papai": "bandit",
	"dad": "bandit",
	"chilli": "chilli",
	"mamãe": "chilli",
	"mamae": "chilli",
	"mum": "chilli",
	"mom": "chilli",
	"granddad": "granddad",
	"vovô": "granddad",
	"vovo": "granddad",
	"mort": "granddad",
	"vovô mort": "granddad",
	"uncle rad": "uncle_rad",
	"uncle_rad": "uncle_rad",
	"tio rad": "uncle_rad",
	"rad": "uncle_rad",
	"muffin": "muffin",
	"chattermax": "chattermax",
}

# Compatibility stub for any legacy script checking `"_sprite" in vis`
var _sprite: Node = null

var _emote_tex_cache: Dictionary = {}

var _rig_root: Node3D
var _hips_pivot: Node3D
var _head_pivot: Node3D
var _tail_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _ear_l: Node3D
var _ear_r: Node3D
var _eyelid_l: MeshInstance3D
var _eyelid_r: MeshInstance3D
var _hat_mount: Node3D

var _shadow_mesh: MeshInstance3D
var _active_ring: MeshInstance3D
var _dust_particles: CPUParticles3D
var _emote_sprite: Sprite3D
var _emote_timer: float = 0.0

var _outline_mat: ShaderMaterial
var _rig_materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []

var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _moving_right: bool = true
var _has_moved: bool = false
var _last_speed_ratio: float = 0.0
var _last_on_floor: bool = true
var _talk_timer: float = 0.0
var _hop_height: float = 0.0
var _hop_vel: float = 0.0
var _twirl_timer: float = 0.0
var _skidding: bool = false
var _blink_timer: float = 2.6


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.12, 0.14, 0.24, 1.0))
	_outline_mat.set_shader_parameter("outline_width", 0.022)

	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("state_changed") and not gs.state_changed.is_connected(_on_game_state_changed):
			gs.state_changed.connect(_on_game_state_changed)
		if gs.has_signal("subtitle_requested") and not gs.subtitle_requested.is_connected(_on_subtitle_requested):
			gs.subtitle_requested.connect(_on_subtitle_requested)

	_rebuild_character()
	sync_hat_from_state()


func _process(delta: float) -> void:
	_idle_phase += delta * 3.2
	if _emote_timer > 0.0:
		_emote_timer -= delta
		if _emote_sprite != null:
			_emote_sprite.position.y += delta * 0.16
			if _emote_timer <= 0.0:
				_emote_sprite.visible = false

	if _talk_timer > 0.0:
		_talk_timer = maxf(0.0, _talk_timer - delta)

	if _hop_height > 0.0 or _hop_vel > 0.0:
		_hop_vel -= 24.0 * delta
		_hop_height = maxf(0.0, _hop_height + _hop_vel * delta)
		if _hop_height <= 0.0:
			_hop_vel = 0.0

	if _twirl_timer > 0.0:
		_twirl_timer = maxf(0.0, _twirl_timer - delta)

	_update_blink(delta)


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


func set_tint(color: Color) -> void:
	for i in _rig_materials.size():
		if is_instance_valid(_rig_materials[i]):
			_rig_materials[i].albedo_color = _base_colors[i] * color


func set_skidding(active: bool) -> void:
	_skidding = active
	if active and _dust_particles != null:
		_dust_particles.emitting = true


func set_facing_dir(dir: Vector3) -> void:
	if absf(dir.x) > 0.05:
		_moving_right = dir.x >= 0.0
		_has_moved = true


func update_walk_anim(delta: float, horizontal_speed: float, is_airborne: bool) -> void:
	update_motion(clampf(horizontal_speed / 7.6, 0.0, 1.4), _moving_right, not is_airborne, delta)


func update_motion(speed_ratio: float, moving_right: bool, is_on_floor: bool, delta: float) -> void:
	_moving_right = moving_right
	_last_speed_ratio = clampf(speed_ratio, 0.0, 1.45)
	_last_on_floor = is_on_floor
	if _last_speed_ratio > 0.08:
		_has_moved = true

	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))

	if _rig_root == null or _hips_pivot == null:
		return

	# Super Mario Bros. Wonder 3/4 view turning
	var target_yaw := 0.0
	if _twirl_timer > 0.0:
		var twirl_p := 1.0 - (_twirl_timer / 0.38)
		target_yaw = twirl_p * TAU
		_rig_root.rotation.y = target_yaw
	else:
		if _last_speed_ratio > 0.08 or not is_on_floor:
			target_yaw = deg_to_rad(62.0) if _moving_right else deg_to_rad(-62.0)
		elif _has_moved:
			target_yaw = deg_to_rad(14.0) if _moving_right else deg_to_rad(-14.0)
		_rig_root.rotation.y = lerp_angle(_rig_root.rotation.y, target_yaw, clampf(delta * 13.0, 0.0, 1.0))

	# Tail wag
	if _tail_pivot != null:
		var wag_speed := 9.0 if _last_speed_ratio > 0.1 else 4.2
		_tail_pivot.rotation.y = sin(_idle_phase * wag_speed * 0.4) * 0.42

	var bob_y := 0.0
	var lean_x := 0.0
	var breath := 1.0 + sin(_idle_phase) * 0.02

	if not is_on_floor:
		bob_y = 0.05
		lean_x = 0.14
		if _leg_l and _leg_r:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.55, clampf(delta * 14.0, 0.0, 1.0))
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.45, clampf(delta * 14.0, 0.0, 1.0))
		if _arm_l and _arm_r:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.85, clampf(delta * 14.0, 0.0, 1.0))
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.55, clampf(delta * 14.0, 0.0, 1.0))
			_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.45, clampf(delta * 12.0, 0.0, 1.0))
			_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.45, clampf(delta * 12.0, 0.0, 1.0))
		if _ear_l and _ear_r:
			_ear_l.rotation.x = lerpf(_ear_l.rotation.x, -0.22, clampf(delta * 12.0, 0.0, 1.0))
			_ear_r.rotation.x = lerpf(_ear_r.rotation.x, -0.22, clampf(delta * 12.0, 0.0, 1.0))
		if _dust_particles != null:
			_dust_particles.emitting = false
	elif _skidding:
		lean_x = -0.28
		if _leg_l and _leg_r:
			_leg_l.rotation.x = -0.42
			_leg_r.rotation.x = 0.35
		if _arm_l and _arm_r:
			_arm_l.rotation.x = 0.35
			_arm_r.rotation.x = -0.45
	elif _last_speed_ratio > 0.06:
		var is_sprint := _last_speed_ratio > 1.02
		var freq := lerpf(9.0, 16.5, clampf(_last_speed_ratio, 0.0, 1.35) / 1.35)
		_walk_phase += delta * freq
		var stride_deg := deg_to_rad(48.0 if is_sprint else 36.0) * clampf(_last_speed_ratio, 0.35, 1.15)
		var swing := sin(_walk_phase) * stride_deg
		bob_y = absf(sin(_walk_phase * 2.0)) * (0.11 if is_sprint else 0.075)
		lean_x = 0.22 if is_sprint else 0.12
		breath = 1.0

		if _leg_l and _leg_r:
			_leg_l.rotation.x = swing
			_leg_r.rotation.x = -swing
		if _arm_l and _arm_r:
			if character_id == "chattermax":
				_arm_l.rotation.z = 0.35 + sin(_walk_phase * 2.0) * 0.45
				_arm_r.rotation.z = -0.35 - sin(_walk_phase * 2.0) * 0.45
			else:
				_arm_l.rotation.x = -swing * 0.9
				_arm_r.rotation.x = swing * 0.9
				_arm_l.rotation.z = 0.12
				_arm_r.rotation.z = -0.12
		if _ear_l and _ear_r:
			var ear_bounce := sin(_walk_phase * 2.0 - 0.6) * 0.14
			_ear_l.rotation.x = ear_bounce
			_ear_r.rotation.x = ear_bounce
		if _dust_particles != null:
			_dust_particles.emitting = _last_speed_ratio > 0.55
	else:
		_walk_phase = 0.0
		for part in [_leg_l, _leg_r, _arm_l, _arm_r, _ear_l, _ear_r]:
			if part != null:
				part.rotation.x = lerpf(part.rotation.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		if _arm_l and _arm_r:
			if _talk_timer > 0.0:
				_arm_l.rotation.z = 0.22 + absf(sin(_idle_phase * 3.8)) * 0.35
				_arm_r.rotation.z = -0.22 - absf(cos(_idle_phase * 3.8)) * 0.35
			else:
				_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.08, clampf(delta * 10.0, 0.0, 1.0))
				_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.08, clampf(delta * 10.0, 0.0, 1.0))
		if _dust_particles != null:
			_dust_particles.emitting = false

	var talk_hop := 0.0
	if _talk_timer > 0.0 and is_on_floor:
		talk_hop = absf(sin(_idle_phase * 4.5)) * 0.07
		if _head_pivot != null:
			_head_pivot.rotation.z = sin(_idle_phase * 3.0) * 0.07
	elif _head_pivot != null:
		_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	_hips_pivot.position.y = bob_y + _hop_height + talk_hop
	_hips_pivot.rotation.x = lerpf(_hips_pivot.rotation.x, lean_x, clampf(delta * 12.0, 0.0, 1.0))
	_hips_pivot.scale = Vector3(
		_squash_scale.x,
		_squash_scale.y * breath,
		_squash_scale.x
	)


func trigger_jump_squash() -> void:
	_squash_scale = Vector2(0.80, 1.26)
	_emit_dust_burst()


func trigger_land_squash() -> void:
	_squash_scale = Vector2(1.26, 0.76)
	_emit_dust_burst()


func trigger_twirl() -> void:
	_twirl_timer = 0.38
	_squash_scale = Vector2(0.86, 1.18)
	_emit_dust_burst()


func trigger_happy_hop(emote_name: String = "heart") -> void:
	_hop_vel = 4.6
	_hop_height = maxf(_hop_height, 0.01)
	_squash_scale = Vector2(0.84, 1.22)
	_emit_dust_burst()
	show_emote(emote_name, 1.5)


func show_emote(emote_name: String, duration: float = 1.6) -> void:
	if _emote_sprite == null:
		return
	var pal: Dictionary = PALETTES.get(character_id, PALETTES["bluey"])
	var sc := float(pal["scale"])
	_emote_sprite.texture = _get_emote_texture(emote_name)
	_emote_sprite.position = Vector3(0.45, 1.55 * sc, 0.14)
	_emote_sprite.visible = true
	_emote_timer = duration


func _emit_dust_burst() -> void:
	if _dust_particles != null:
		_dust_particles.restart()
		_dust_particles.emitting = true


func _update_blink(delta: float) -> void:
	if _eyelid_l == null or _eyelid_r == null:
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.8, 4.6)
	var closed := _blink_timer < 0.14
	_eyelid_l.visible = closed
	_eyelid_r.visible = closed


func _on_subtitle_requested(speaker: String, _text_pt: String, _text_en: String, duration: float) -> void:
	var key := speaker.strip_edges().to_lower()
	var mapped := str(SPEAKER_MAP.get(key, ""))
	if mapped == character_id:
		_talk_timer = maxf(duration, 1.2)
		if _hop_height <= 0.01:
			_hop_vel = 2.6
			_hop_height = 0.01


func _on_game_state_changed() -> void:
	sync_hat_from_state()


func _rebuild_character() -> void:
	for child in get_children():
		child.queue_free()
	_rig_materials.clear()
	_base_colors.clear()
	_eyelid_l = null
	_eyelid_r = null
	_ear_l = null
	_ear_r = null

	var pal: Dictionary = PALETTES.get(character_id, PALETTES["bluey"])
	var sc := float(pal["scale"])

	var mat_primary := _toon_mat(pal["primary"], true)
	var mat_secondary := _toon_mat(pal["secondary"], false)
	var mat_belly := _toon_mat(pal["belly"], false)
	var mat_muzzle := _toon_mat(pal["muzzle"], false)
	var mat_dark := _toon_mat(pal["dark"], true)
	var mat_nose := _toon_mat(Color(0.10, 0.12, 0.20), false)
	var mat_white := _toon_mat(Color(0.99, 0.99, 1.0), false)

	# Ground shadow
	_shadow_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.44 * clampf(sc, 0.78, 1.26)
	disc.bottom_radius = disc.top_radius
	disc.height = 0.015
	disc.radial_segments = 20
	_shadow_mesh.mesh = disc
	_shadow_mesh.scale = Vector3(1.0, 1.0, 0.65)
	_shadow_mesh.position = Vector3(0.0, 0.014, 0.0)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.08, 0.12, 0.22, 0.34)
	_shadow_mesh.material_override = shadow_mat
	add_child(_shadow_mesh)

	# Golden active character ring
	_active_ring = _make_ring(clampf(sc, 0.85, 1.25))
	_active_ring.visible = show_active_ring
	add_child(_active_ring)

	# Dust particles
	_dust_particles = _make_dust_particles()
	add_child(_dust_particles)

	_rig_root = Node3D.new()
	_rig_root.scale = Vector3.ONE * sc
	add_child(_rig_root)

	_hips_pivot = Node3D.new()
	_rig_root.add_child(_hips_pivot)

	if character_id == "chattermax":
		_build_chattermax_3d(mat_primary, mat_secondary, mat_belly, mat_muzzle, mat_dark, mat_nose, mat_white)
	else:
		_build_dog_3d(mat_primary, mat_secondary, mat_belly, mat_muzzle, mat_dark, mat_nose, mat_white)

	# Emote popup
	_emote_sprite = Sprite3D.new()
	_emote_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote_sprite.shaded = false
	_emote_sprite.transparent = true
	_emote_sprite.pixel_size = 0.0055
	_emote_sprite.visible = false
	add_child(_emote_sprite)

	_rebuild_hat()


func _build_dog_3d(
	mat_primary: StandardMaterial3D,
	mat_secondary: StandardMaterial3D,
	mat_belly: StandardMaterial3D,
	mat_muzzle: StandardMaterial3D,
	mat_dark: StandardMaterial3D,
	mat_nose: StandardMaterial3D,
	mat_white: StandardMaterial3D
) -> void:
	# Rounded Bluey-style cylindrical/capsule torso
	var torso := _make_capsule(0.30, 0.78, mat_primary)
	torso.scale = Vector3(1.02, 1.0, 0.78)
	torso.position = Vector3(0.0, 0.68, 0.0)
	_hips_pivot.add_child(torso)

	# Curved 3D oval belly patch
	var belly := _make_sphere(0.24, mat_belly)
	belly.scale = Vector3(0.86, 1.15, 0.36)
	belly.position = Vector3(0.0, 0.58, 0.17)
	_hips_pivot.add_child(belly)

	# Back/shoulder spots
	var spot_a := _make_sphere(0.11, mat_dark)
	spot_a.scale = Vector3(1.1, 0.9, 0.4)
	spot_a.position = Vector3(0.0, 0.74, -0.20)
	_hips_pivot.add_child(spot_a)
	var spot_b := _make_sphere(0.08, mat_dark)
	spot_b.scale = Vector3(0.9, 0.85, 0.4)
	spot_b.position = Vector3(0.16, 0.56, -0.17)
	_hips_pivot.add_child(spot_b)

	# Tail pivot
	_tail_pivot = Node3D.new()
	_tail_pivot.position = Vector3(0.0, 0.44, -0.20)
	_hips_pivot.add_child(_tail_pivot)
	var tail := _make_capsule(0.072, 0.36, mat_primary)
	tail.rotation.x = -0.92
	tail.position = Vector3(0.0, 0.10, -0.15)
	_tail_pivot.add_child(tail)
	var tail_tip := _make_sphere(0.082, mat_secondary)
	tail_tip.position = Vector3(0.0, 0.21, -0.28)
	_tail_pivot.add_child(tail_tip)

	# Articulated Legs + rounded paws
	_leg_l = _make_limb(Vector3(-0.15, 0.36, 0.02), 0.082, 0.28, mat_primary, mat_muzzle)
	_leg_r = _make_limb(Vector3(0.15, 0.36, 0.02), 0.082, 0.28, mat_primary, mat_muzzle)
	_hips_pivot.add_child(_leg_l)
	_hips_pivot.add_child(_leg_r)

	# Articulated Arms + rounded hands
	_arm_l = _make_limb(Vector3(-0.33, 0.78, 0.02), 0.068, 0.32, mat_primary, mat_muzzle)
	_arm_r = _make_limb(Vector3(0.33, 0.78, 0.02), 0.068, 0.32, mat_primary, mat_muzzle)
	_hips_pivot.add_child(_arm_l)
	_hips_pivot.add_child(_arm_r)

	# Head pivot
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.98, 0.01)
	_hips_pivot.add_child(_head_pivot)

	var head := _make_capsule(0.295, 0.64, mat_primary)
	head.scale = Vector3(1.04, 1.0, 0.82)
	head.position = Vector3(0.0, 0.24, 0.0)
	_head_pivot.add_child(head)

	# Forehead mask/patches for Bluey/Bandit/Chilli/Muffin
	for side in [-1.0, 1.0]:
		var mask_patch := _make_sphere(0.13, mat_dark)
		mask_patch.scale = Vector3(0.95, 1.15, 0.65)
		mask_patch.position = Vector3(side * 0.16, 0.31, 0.12)
		_head_pivot.add_child(mask_patch)

	# Rounded 3D Snout / Muzzle
	var snout := _make_capsule(0.125, 0.34, mat_muzzle)
	snout.rotation.z = PI * 0.5
	snout.scale = Vector3(1.0, 1.0, 1.15)
	snout.position = Vector3(0.0, 0.15, 0.23)
	_head_pivot.add_child(snout)

	var nose := _make_sphere(0.072, mat_nose)
	nose.scale = Vector3(1.22, 0.85, 0.95)
	nose.position = Vector3(0.0, 0.22, 0.36)
	_head_pivot.add_child(nose)

	var nose_shine := _make_sphere(0.022, mat_white)
	nose_shine.position = Vector3(-0.025, 0.25, 0.415)
	_head_pivot.add_child(nose_shine)

	# Smiling 3D mouth arc
	var smile := MeshInstance3D.new()
	var smile_mesh := TorusMesh.new()
	smile_mesh.inner_radius = 0.07
	smile_mesh.outer_radius = 0.088
	smile.mesh = smile_mesh
	smile.rotation.x = deg_to_rad(72.0)
	smile.scale = Vector3(1.1, 1.0, 0.6)
	smile.position = Vector3(0.0, 0.10, 0.32)
	smile.material_override = mat_nose
	_head_pivot.add_child(smile)

	# Big expressive 3D Eyes + Specular dots + Blinking eyelids + Eyebrows
	for side in [-1.0, 1.0]:
		var eye_bg := _make_sphere(0.088, mat_white)
		eye_bg.scale = Vector3(0.92, 1.25, 0.55)
		eye_bg.position = Vector3(side * 0.115, 0.32, 0.21)
		_head_pivot.add_child(eye_bg)

		var pupil := _make_sphere(0.048, mat_nose)
		pupil.scale = Vector3(0.85, 1.20, 0.45)
		pupil.position = Vector3(side * 0.115, 0.32, 0.248)
		_head_pivot.add_child(pupil)

		var spec := _make_sphere(0.018, mat_white)
		spec.position = Vector3(side * 0.115 - 0.015, 0.35, 0.268)
		_head_pivot.add_child(spec)

		var lid := _make_sphere(0.091, mat_primary)
		lid.scale = Vector3(0.95, 1.26, 0.58)
		lid.position = Vector3(side * 0.115, 0.32, 0.212)
		lid.visible = false
		_head_pivot.add_child(lid)
		if side < 0.0:
			_eyelid_l = lid
		else:
			_eyelid_r = lid

		var brow := _make_capsule(0.036, 0.13, mat_secondary)
		brow.rotation.z = PI * 0.5 - side * 0.14
		brow.position = Vector3(side * 0.12, 0.45, 0.22)
		_head_pivot.add_child(brow)

	# Articulated floppy 3D Ears
	_ear_l = _make_ear(Vector3(-0.18, 0.50, 0.0), -0.10, mat_dark, mat_muzzle)
	_ear_r = _make_ear(Vector3(0.18, 0.50, 0.0), 0.10, mat_dark, mat_muzzle)
	_head_pivot.add_child(_ear_l)
	_head_pivot.add_child(_ear_r)

	# Signature character accents
	if character_id == "uncle_rad":
		var tuft_peach := _toon_mat(Color(0.97, 0.72, 0.40), true)
		var tuft_sky := _toon_mat(Color(0.45, 0.78, 0.97), true)
		var t1 := _make_sphere(0.12, tuft_peach)
		t1.position = Vector3(0.0, 0.58, 0.04)
		_head_pivot.add_child(t1)
		var t2 := _make_sphere(0.095, tuft_sky)
		t2.position = Vector3(-0.10, 0.54, 0.04)
		_head_pivot.add_child(t2)
		var t3 := _make_sphere(0.095, tuft_sky)
		t3.position = Vector3(0.10, 0.54, 0.04)
		_head_pivot.add_child(t3)

	_hat_mount = Node3D.new()
	_hat_mount.position = Vector3(0.0, 0.53, 0.01)
	_head_pivot.add_child(_hat_mount)

	# Built-in defaults for Muffin (crown) and Granddad (bush hat) if no override hat
	if character_id == "muffin" and hat_id == "none":
		_build_hat_mesh("princess_tiara")
	elif character_id == "granddad" and hat_id == "none":
		_build_hat_mesh("camo_hat")


func _build_chattermax_3d(
	mat_primary: StandardMaterial3D,
	mat_secondary: StandardMaterial3D,
	mat_belly: StandardMaterial3D,
	mat_muzzle: StandardMaterial3D,
	_mat_dark: StandardMaterial3D,
	mat_nose: StandardMaterial3D,
	mat_white: StandardMaterial3D
) -> void:
	# Sculpted plump magenta owl body
	var body := _make_sphere(0.40, mat_primary)
	body.scale = Vector3(1.0, 1.18, 0.85)
	body.position = Vector3(0.0, 0.55, 0.0)
	_hips_pivot.add_child(body)

	var belly := _make_sphere(0.28, mat_belly)
	belly.scale = Vector3(0.95, 1.0, 0.45)
	belly.position = Vector3(0.0, 0.44, 0.24)
	_hips_pivot.add_child(belly)

	_leg_l = _make_limb(Vector3(-0.14, 0.22, 0.02), 0.06, 0.16, mat_muzzle, mat_muzzle)
	_leg_r = _make_limb(Vector3(0.14, 0.22, 0.02), 0.06, 0.16, mat_muzzle, mat_muzzle)
	_hips_pivot.add_child(_leg_l)
	_hips_pivot.add_child(_leg_r)

	# Flapping wings
	_arm_l = _make_limb(Vector3(-0.39, 0.62, 0.0), 0.08, 0.28, mat_primary, mat_secondary)
	_arm_r = _make_limb(Vector3(0.39, 0.62, 0.0), 0.08, 0.28, mat_primary, mat_secondary)
	_hips_pivot.add_child(_arm_l)
	_hips_pivot.add_child(_arm_r)

	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.82, 0.0)
	_hips_pivot.add_child(_head_pivot)

	# Googly 3D eyes + teal rings + yellow beak
	for side in [-1.0, 1.0]:
		var ring := _make_sphere(0.135, mat_secondary)
		ring.scale = Vector3(1.0, 1.0, 0.4)
		ring.position = Vector3(side * 0.14, 0.05, 0.26)
		_head_pivot.add_child(ring)

		var eye := _make_sphere(0.11, mat_white)
		eye.scale = Vector3(1.0, 1.0, 0.45)
		eye.position = Vector3(side * 0.14, 0.05, 0.285)
		_head_pivot.add_child(eye)

		var pupil := _make_sphere(0.055, mat_nose)
		pupil.scale = Vector3(1.0, 1.0, 0.45)
		pupil.position = Vector3(side * 0.14, 0.05, 0.315)
		_head_pivot.add_child(pupil)

		var lid := _make_sphere(0.112, mat_primary)
		lid.scale = Vector3(1.02, 1.02, 0.5)
		lid.position = Vector3(side * 0.14, 0.05, 0.288)
		lid.visible = false
		_head_pivot.add_child(lid)
		if side < 0.0:
			_eyelid_l = lid
		else:
			_eyelid_r = lid

	var beak := _make_cone(0.09, 0.18, mat_muzzle)
	beak.rotation.x = PI * 0.5
	beak.position = Vector3(0.0, -0.04, 0.38)
	_head_pivot.add_child(beak)

	# Teal head feathers
	_ear_l = Node3D.new()
	_ear_l.position = Vector3(-0.22, 0.22, 0.0)
	_ear_l.add_child(_make_cone(0.08, 0.22, mat_secondary))
	_head_pivot.add_child(_ear_l)

	_ear_r = Node3D.new()
	_ear_r.position = Vector3(0.22, 0.22, 0.0)
	_ear_r.add_child(_make_cone(0.08, 0.22, mat_secondary))
	_head_pivot.add_child(_ear_r)

	var crest := _make_cone(0.10, 0.26, mat_secondary)
	crest.position = Vector3(0.0, 0.28, 0.0)
	_head_pivot.add_child(crest)

	_hat_mount = Node3D.new()
	_hat_mount.position = Vector3(0.0, 0.30, 0.0)
	_head_pivot.add_child(_hat_mount)


func _rebuild_hat() -> void:
	if _hat_mount == null:
		return
	for child in _hat_mount.get_children():
		child.queue_free()
	var effective_hat := hat_id
	if (effective_hat == "none" or effective_hat.is_empty()):
		if character_id == "muffin":
			effective_hat = "princess_tiara"
		elif character_id == "granddad":
			effective_hat = "camo_hat"
	_build_hat_mesh(effective_hat)


func _build_hat_mesh(hid: String) -> void:
	match hid:
		"princess_tiara":
			var gold := _toon_mat(Color(1.0, 0.84, 0.20), true)
			var gem := _toon_mat(Color(0.95, 0.25, 0.58), false)
			var band := _make_cylinder(0.18, 0.075, gold)
			band.position.y = 0.04
			_hat_mount.add_child(band)
			for i in 3:
				var spike := _make_cone(0.055, 0.14, gold)
				spike.position = Vector3((i - 1) * 0.10, 0.13, 0.11 if i == 1 else 0.04)
				_hat_mount.add_child(spike)
			var jewel := _make_sphere(0.044, gem)
			jewel.position = Vector3(0.0, 0.11, 0.17)
			_hat_mount.add_child(jewel)
		"floral_hat":
			var straw := _toon_mat(Color(0.96, 0.86, 0.50), true)
			var pink := _toon_mat(Color(0.98, 0.45, 0.68), false)
			var brim := _make_cylinder(0.35, 0.04, straw)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var crown := _make_cylinder(0.19, 0.14, straw)
			crown.position.y = 0.09
			_hat_mount.add_child(crown)
			var flower := _make_sphere(0.068, pink)
			flower.position = Vector3(0.17, 0.09, 0.12)
			_hat_mount.add_child(flower)
		"wizard_cone":
			var purple := _toon_mat(Color(0.45, 0.27, 0.80), true)
			var star_mat := _toon_mat(Color(1.0, 0.88, 0.24), false)
			var brim := _make_cylinder(0.33, 0.035, purple)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var cone := _make_cone(0.20, 0.44, purple)
			cone.position.y = 0.23
			_hat_mount.add_child(cone)
			var star := _make_sphere(0.05, star_mat)
			star.position = Vector3(0.0, 0.24, 0.12)
			_hat_mount.add_child(star)
		"camo_hat":
			var olive := _toon_mat(Color(0.38, 0.52, 0.28), true)
			var brown := _toon_mat(Color(0.46, 0.33, 0.19), false)
			var brim := _make_cylinder(0.32, 0.04, olive)
			brim.position.y = 0.02
			_hat_mount.add_child(brim)
			var cap := _make_cylinder(0.19, 0.16, olive)
			cap.position.y = 0.10
			_hat_mount.add_child(cap)
			var band := _make_cylinder(0.196, 0.045, brown)
			band.position.y = 0.06
			_hat_mount.add_child(band)
		"bonnet":
			var cream := _toon_mat(Color(0.98, 0.94, 0.84), true)
			var ribbon := _toon_mat(Color(0.44, 0.75, 0.95), false)
			var dome := _make_sphere(0.24, cream)
			dome.scale = Vector3(1.05, 0.85, 1.0)
			dome.position = Vector3(0.0, 0.08, -0.02)
			_hat_mount.add_child(dome)
			var bow := _make_box(Vector3(0.18, 0.07, 0.07), ribbon)
			bow.position = Vector3(0.0, 0.12, 0.20)
			_hat_mount.add_child(bow)
		_:
			pass


func _make_limb(pos: Vector3, radius: float, length: float, mat_limb: Material, mat_paw: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var limb := _make_capsule(radius, length, mat_limb)
	limb.position = Vector3(0.0, -length * 0.5, 0.0)
	pivot.add_child(limb)
	var paw := _make_sphere(radius * 1.15, mat_paw)
	paw.scale = Vector3(1.0, 0.72, 1.25)
	paw.position = Vector3(0.0, -length, 0.03)
	pivot.add_child(paw)
	return pivot


func _make_ear(pos: Vector3, tilt_z: float, mat_outer: Material, mat_inner: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation.z = tilt_z
	var outer := _make_cone(0.115, 0.28, mat_outer)
	outer.scale = Vector3(1.0, 1.0, 0.55)
	outer.position.y = 0.11
	pivot.add_child(outer)
	var inner := _make_cone(0.068, 0.18, mat_inner)
	inner.scale = Vector3(1.0, 1.0, 0.45)
	inner.position = Vector3(0.0, 0.08, 0.032)
	pivot.add_child(inner)
	return pivot


func _make_ring(scale_factor: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48 * scale_factor
	torus.outer_radius = 0.60 * scale_factor
	mi.mesh = torus
	mi.position = Vector3(0.0, 0.024, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.87, 0.22, 0.96)
	mi.material_override = mat
	return mi


func _make_dust_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 12
	p.lifetime = 0.45
	p.one_shot = false
	p.explosiveness = 0.35
	p.position = Vector3(0.0, 0.06, 0.0)
	var quad := SphereMesh.new()
	quad.radius = 0.085
	quad.height = 0.17
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.98, 0.94, 0.86, 0.68)
	quad.material = mat
	p.mesh = quad
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 70.0
	p.gravity = Vector3(0.0, -1.2, 0.0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.2
	return p


func _toon_mat(color: Color, with_outline: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.85
	if with_outline and _outline_mat != null:
		mat.next_pass = _outline_mat
	_rig_materials.append(mat)
	_base_colors.append(color)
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


func _get_emote_texture(emote_name: String) -> Texture2D:
	if _emote_tex_cache.has(emote_name):
		return _emote_tex_cache[emote_name]
	var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	var navy := Color(0.11, 0.24, 0.42, 1.0)
	_paint_circle(im, Vector2(48, 46), 36.0, Color(1.0, 0.99, 0.95, 1.0), navy)
	match emote_name:
		"heart":
			var pink := Color(0.95, 0.30, 0.48, 1.0)
			_paint_circle(im, Vector2(39, 41), 11.0, pink, pink)
			_paint_circle(im, Vector2(57, 41), 11.0, pink, pink)
			_paint_poly(im, [Vector2(28, 45), Vector2(68, 45), Vector2(48, 66)], pink, pink)
		"star":
			_paint_circle(im, Vector2(48, 46), 18.0, Color(1.0, 0.84, 0.16), navy)
		"music":
			_paint_circle(im, Vector2(40, 56), 8.0, navy, navy)
			_paint_circle(im, Vector2(58, 52), 8.0, navy, navy)
			_paint_poly(im, [Vector2(44, 56), Vector2(48, 56), Vector2(48, 28), Vector2(64, 24), Vector2(64, 52), Vector2(60, 52), Vector2(60, 31), Vector2(44, 34)], navy, navy)
		_:
			_paint_poly(im, [Vector2(44, 26), Vector2(52, 26), Vector2(50, 52), Vector2(46, 52)], Color(0.94, 0.38, 0.20), navy)
			_paint_circle(im, Vector2(48, 62), 5.0, Color(0.94, 0.38, 0.20), navy)
	var tex := ImageTexture.create_from_image(im)
	_emote_tex_cache[emote_name] = tex
	return tex


func _paint_circle(im: Image, c: Vector2, r: float, fill: Color, stroke: Color) -> void:
	var x0 := maxi(0, int(floor(c.x - r - 3.0)))
	var x1 := mini(im.get_width() - 1, int(ceil(c.x + r + 3.0)))
	var y0 := maxi(0, int(floor(c.y - r - 3.0)))
	var y1 := mini(im.get_height() - 1, int(ceil(c.y + r + 3.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := ((float(x) - c.x) / r) ** 2 + ((float(y) - c.y) / r) ** 2
			if d <= 1.0:
				im.set_pixel(x, y, fill)
			elif d <= 1.24:
				im.set_pixel(x, y, stroke)


func _paint_poly(im: Image, pts: Array, fill: Color, stroke: Color) -> void:
	var poly := PackedVector2Array(pts)
	var w := im.get_width()
	var h := im.get_height()
	for y in h:
		for x in w:
			var p := Vector2(float(x), float(y))
			if Geometry2D.is_point_in_polygon(p, poly):
				im.set_pixel(x, y, fill)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var steps := maxi(1, int(a.distance_to(b)))
		for s in range(steps + 1):
			var pt := a.lerp(b, float(s) / float(steps))
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var px := int(round(pt.x)) + dx
					var py := int(round(pt.y)) + dy
					if px >= 0 and px < w and py >= 0 and py < h and (dx * dx + dy * dy) <= 5:
						im.set_pixel(px, py, stroke)
