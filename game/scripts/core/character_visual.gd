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

const CARTOON_CHAR_SHADER := preload("res://shaders/cartoon_character.gdshader")

const CHAR_CONFIG := {
	"bluey": {"height": 1.48, "faces_right": false, "hat_y": 1.38, "hat_x": -0.04, "color": Color(0.30, 0.56, 0.86)},
	"bingo": {"height": 1.24, "faces_right": true, "hat_y": 1.15, "hat_x": 0.04, "color": Color(0.92, 0.56, 0.24)},
	"bandit": {"height": 1.88, "faces_right": false, "hat_y": 1.76, "hat_x": -0.05, "color": Color(0.35, 0.52, 0.78)},
	"chilli": {"height": 1.76, "faces_right": true, "hat_y": 1.65, "hat_x": 0.04, "color": Color(0.85, 0.46, 0.22)},
	"muffin": {"height": 1.22, "faces_right": true, "hat_y": 1.13, "hat_x": 0.05, "color": Color(0.92, 0.93, 0.96)},
	"uncle_rad": {"height": 1.85, "faces_right": false, "hat_y": 1.74, "hat_x": -0.05, "color": Color(0.36, 0.72, 0.94)},
	"granddad": {"height": 1.82, "faces_right": true, "hat_y": 1.70, "hat_x": 0.04, "color": Color(0.76, 0.44, 0.24)},
	"chattermax": {"height": 1.06, "faces_right": true, "hat_y": 0.98, "hat_x": 0.0, "color": Color(0.94, 0.22, 0.36)},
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

var _hat_tex_cache: Dictionary = {}
var _emote_tex_cache: Dictionary = {}

var _sprite_pivot: Node3D
var _sprite: MeshInstance3D
var _shader_mat: ShaderMaterial
var _tint_color: Color = Color.WHITE
var _hat_sprite: Sprite3D
var _carried_mount: Node3D
var _carried_kind: String = ""
var _shadow_mesh: MeshInstance3D
var _active_ring: MeshInstance3D
var _dust_particles: CPUParticles3D
var _emote_sprite: Sprite3D
var _emote_timer: float = 0.0

var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _moving_right: bool = true
var _facing_scale_x: float = 1.0
var _last_speed_ratio: float = 0.0
var _last_on_floor: bool = true
var _talk_timer: float = 0.0
var _hop_height: float = 0.0
var _hop_vel: float = 0.0
var _twirl_timer: float = 0.0
var _skidding: bool = false
var _pushing: bool = false


func _ready() -> void:
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("state_changed") and not gs.state_changed.is_connected(_on_game_state_changed):
			gs.state_changed.connect(_on_game_state_changed)
		if gs.has_signal("subtitle_requested") and not gs.subtitle_requested.is_connected(_on_subtitle_requested):
			gs.subtitle_requested.connect(_on_subtitle_requested)
	_rebuild_character()
	sync_hat_from_state()


func _process(delta: float) -> void:
	_idle_phase += delta * 3.0
	if _emote_timer > 0.0:
		_emote_timer -= delta
		if _emote_sprite != null:
			_emote_sprite.position.y += delta * 0.18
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
		if _sprite_pivot != null:
			var p := 1.0 - (_twirl_timer / 0.38)
			_sprite_pivot.rotation.y = p * TAU
	elif _sprite_pivot != null:
		_sprite_pivot.rotation.y = lerp_angle(_sprite_pivot.rotation.y, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	if _carried_mount != null and not _carried_kind.is_empty():
		_carried_mount.position.y = 0.68 + sin(_idle_phase * 1.4 + _walk_phase) * 0.035
		_carried_mount.rotation.z = sin(_walk_phase) * 0.08 if _last_speed_ratio > 0.08 else sin(_idle_phase) * 0.03

	_update_shader_params()


func set_character(new_id: String) -> void:
	if not CHAR_CONFIG.has(new_id):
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
	_tint_color = color
	_update_shader_params()


func set_skidding(active: bool) -> void:
	_skidding = active
	if active and _dust_particles != null:
		_dust_particles.emitting = true


func set_pushing(active: bool) -> void:
	_pushing = active


func set_talking(active: bool, duration: float = 2.0) -> void:
	_talk_timer = duration if active else 0.0


func set_carried_item(item_kind: String) -> void:
	_carried_kind = item_kind
	if is_inside_tree():
		_rebuild_carried_item()


func set_facing_dir(dir: Vector3) -> void:
	if absf(dir.x) > 0.05:
		_moving_right = dir.x >= 0.0


func update_walk_anim(delta: float, horizontal_speed: float, is_airborne: bool) -> void:
	update_motion(clampf(horizontal_speed / 6.2, 0.0, 1.35), _moving_right, not is_airborne, delta)


func update_motion(speed_ratio: float, moving_right: bool, is_on_floor: bool, delta: float) -> void:
	_moving_right = moving_right
	_last_speed_ratio = clampf(speed_ratio, 0.0, 1.35)
	_last_on_floor = is_on_floor

	var target_face := 1.0 if _moving_right else -1.0
	_facing_scale_x = lerpf(_facing_scale_x, target_face, clampf(delta * 18.0, 0.0, 1.0))
	if absf(_facing_scale_x) < 0.04:
		_facing_scale_x = 0.04 if target_face >= 0.0 else -0.04

	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))

	if _shadow_mesh != null:
		var shadow_s := 0.78 if not is_on_floor else 1.0
		_shadow_mesh.scale = _shadow_mesh.scale.lerp(Vector3(shadow_s, 1.0, 0.65 * shadow_s), clampf(delta * 10.0, 0.0, 1.0))

	if _sprite_pivot == null:
		return

	var bob_y := 0.0
	var tilt_z := 0.0
	var breath := 1.0 + sin(_idle_phase) * 0.016
	var step_sq := 0.0

	if not is_on_floor:
		bob_y = 0.04
		tilt_z = (-0.09 if _moving_right else 0.09)
		if _dust_particles != null:
			_dust_particles.emitting = false
	elif _pushing:
		_walk_phase += delta * 9.5
		bob_y = absf(sin(_walk_phase * 2.0)) * 0.055
		var lean_push := -1.0 if _moving_right else 1.0
		tilt_z = deg_to_rad(9.0) * lean_push
		step_sq = sin(_walk_phase * 2.0) * 0.03
		if _dust_particles != null:
			_dust_particles.emitting = true
	elif _skidding:
		tilt_z = deg_to_rad(10.0) * (1.0 if _moving_right else -1.0)
	elif _last_speed_ratio > 0.06:
		_walk_phase += delta * lerpf(8.5, 15.0, clampf(_last_speed_ratio, 0.0, 1.0))
		bob_y = absf(sin(_walk_phase * 2.0)) * 0.14 * clampf(_last_speed_ratio, 0.25, 1.0)
		var lean_dir := -1.0 if _moving_right else 1.0
		tilt_z = lean_dir * 0.12 * clampf(_last_speed_ratio, 0.25, 1.0) + sin(_walk_phase) * 0.04
		step_sq = sin(_walk_phase * 2.0) * 0.04 * clampf(_last_speed_ratio, 0.0, 1.0)
		breath = 1.0
		if _dust_particles != null:
			_dust_particles.emitting = _last_speed_ratio > 0.25 and is_on_floor
	else:
		_walk_phase = 0.0
		if _dust_particles != null:
			_dust_particles.emitting = false

	var talk_hop := 0.0
	if _talk_timer > 0.0 and is_on_floor:
		talk_hop = absf(sin(_idle_phase * 4.5)) * 0.08

	_sprite_pivot.position.y = bob_y + _hop_height + talk_hop
	_sprite_pivot.rotation.z = lerpf(_sprite_pivot.rotation.z, tilt_z, clampf(delta * 15.0, 0.0, 1.0))

	var cfg: Dictionary = CHAR_CONFIG.get(character_id, CHAR_CONFIG["bluey"])
	var base_sign := 1.0 if bool(cfg["faces_right"]) else -1.0
	_sprite_pivot.scale = Vector3(
		(_squash_scale.x - step_sq * 0.5) * _facing_scale_x * base_sign,
		(_squash_scale.y + step_sq) * breath,
		1.0
	)
	_update_shader_params()


func trigger_jump_squash() -> void:
	_squash_scale = Vector2(0.82, 1.24)
	_emit_dust_burst()


func trigger_land_squash() -> void:
	_squash_scale = Vector2(1.24, 0.78)
	_emit_dust_burst()


func trigger_twirl() -> void:
	_twirl_timer = 0.38
	_squash_scale = Vector2(0.88, 1.16)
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
	var cfg: Dictionary = CHAR_CONFIG.get(character_id, CHAR_CONFIG["bluey"])
	var h: float = float(cfg["height"])
	_emote_sprite.texture = _get_emote_texture(emote_name)
	_emote_sprite.position = Vector3(0.45, h + 0.15, 0.12)
	_emote_sprite.visible = true
	_emote_timer = duration


func _emit_dust_burst() -> void:
	if _dust_particles != null:
		_dust_particles.restart()
		_dust_particles.emitting = true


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


func _update_shader_params() -> void:
	if _shader_mat == null:
		return
	var cfg: Dictionary = CHAR_CONFIG.get(character_id, CHAR_CONFIG["bluey"])
	var tail_side := -1.0 if bool(cfg["faces_right"]) else 1.0
	_shader_mat.set_shader_parameter("u_walk_phase", _walk_phase)
	_shader_mat.set_shader_parameter("u_speed", _last_speed_ratio)
	_shader_mat.set_shader_parameter("u_airborne", 0.0 if _last_on_floor else 1.0)
	_shader_mat.set_shader_parameter("u_talk_amount", 1.0 if _talk_timer > 0.0 else 0.0)
	_shader_mat.set_shader_parameter("u_idle_phase", _idle_phase)
	_shader_mat.set_shader_parameter("u_facing", 1.0 if _moving_right else -1.0)
	_shader_mat.set_shader_parameter("u_tail_side", tail_side)
	_shader_mat.set_shader_parameter("u_pushing", 1.0 if _pushing else 0.0)
	_shader_mat.set_shader_parameter("tint_color", _tint_color)


func _rebuild_character() -> void:
	for child in get_children():
		child.queue_free()

	var cfg: Dictionary = CHAR_CONFIG.get(character_id, CHAR_CONFIG["bluey"])
	var target_h: float = float(cfg["height"])
	var base_sign := 1.0 if bool(cfg["faces_right"]) else -1.0

	# Soft elliptical ground shadow
	_shadow_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.46 * clampf(target_h / 1.48, 0.78, 1.28)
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
	_active_ring = _make_ring(clampf(target_h / 1.48, 0.85, 1.25))
	_active_ring.visible = show_active_ring
	add_child(_active_ring)

	# Dust puffs
	_dust_particles = _make_dust_particles()
	add_child(_dust_particles)

	# Sprite pivot anchored at ground level
	_sprite_pivot = Node3D.new()
	add_child(_sprite_pivot)

	var sprite_path := "res://assets/sprites/char_%s.png" % character_id
	var tex: Texture2D = null
	if ResourceLoader.exists(sprite_path):
		tex = load(sprite_path)
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(sprite_path)
		if FileAccess.file_exists(abs_path):
			var im := Image.load_from_file(abs_path)
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
	if tex == null:
		tex = _make_fallback_sprite_texture(cfg["color"])

	# Subdivided QuadMesh so vertex shader deforms legs, tail, arms & head smoothly
	var pixel_size := target_h / 440.0
	var quad_w := float(tex.get_width()) * pixel_size
	var quad_h := float(tex.get_height()) * pixel_size
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_w, quad_h)
	quad.subdivide_width = 18
	quad.subdivide_depth = 22

	_sprite = MeshInstance3D.new()
	_sprite.mesh = quad
	_sprite.position = Vector3(0.0, 224.0 * pixel_size, 0.0)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = CARTOON_CHAR_SHADER
	_shader_mat.set_shader_parameter("albedo_tex", tex)
	_shader_mat.set_shader_parameter("tint_color", _tint_color)
	_sprite.material_override = _shader_mat
	_sprite_pivot.add_child(_sprite)

	# Hat sprite mount inside pivot so it inherits smooth flip & squash
	_hat_sprite = Sprite3D.new()
	_hat_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_hat_sprite.shaded = false
	_hat_sprite.transparent = true
	_hat_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_hat_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_hat_sprite.pixel_size = 0.0052
	_hat_sprite.position = Vector3(float(cfg["hat_x"]), float(cfg["hat_y"]), 0.05)
	_sprite_pivot.add_child(_hat_sprite)

	# Cozy carried prop mount at paw height (flips with _sprite_pivot)
	_carried_mount = Node3D.new()
	_carried_mount.name = "CarriedItemMount"
	_carried_mount.position = Vector3(0.42 * base_sign, 0.68, 0.22)
	_sprite_pivot.add_child(_carried_mount)

	# Emote popup
	_emote_sprite = Sprite3D.new()
	_emote_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote_sprite.shaded = false
	_emote_sprite.transparent = true
	_emote_sprite.pixel_size = 0.006
	_emote_sprite.visible = false
	add_child(_emote_sprite)

	_sprite_pivot.scale.x = base_sign * _facing_scale_x
	_rebuild_hat()
	_rebuild_carried_item()
	_update_shader_params()


func _rebuild_hat() -> void:
	if _hat_sprite == null:
		return
	if hat_id == "none" or hat_id.is_empty():
		_hat_sprite.visible = false
		_hat_sprite.texture = null
		return
	_hat_sprite.texture = _get_hat_texture(hat_id)
	_hat_sprite.visible = _hat_sprite.texture != null


func _rebuild_carried_item() -> void:
	if _carried_mount == null:
		return
	for c in _carried_mount.get_children():
		c.queue_free()
	if _carried_kind.is_empty():
		return

	match _carried_kind:
		"plush_monkey":
			_add_mini_sphere(_carried_mount, Vector3(0, 0, 0), 0.14, Color(0.55, 0.34, 0.18))
			_add_mini_sphere(_carried_mount, Vector3(0, 0.16, 0), 0.11, Color(0.55, 0.34, 0.18))
			_add_mini_sphere(_carried_mount, Vector3(-0.11, 0.17, 0), 0.05, Color(0.88, 0.72, 0.54))
			_add_mini_sphere(_carried_mount, Vector3(0.11, 0.17, 0), 0.05, Color(0.88, 0.72, 0.54))
		"plush_turtle":
			_add_mini_sphere(_carried_mount, Vector3(0, 0.02, 0), 0.16, Color(0.28, 0.68, 0.34))
			_add_mini_sphere(_carried_mount, Vector3(0.14, 0.06, 0), 0.075, Color(0.54, 0.82, 0.42))
		"plush_penguin":
			_add_mini_sphere(_carried_mount, Vector3(0, 0.04, 0), 0.15, Color(0.18, 0.24, 0.38))
			_add_mini_sphere(_carried_mount, Vector3(0, 0.02, 0.06), 0.11, Color(0.97, 0.97, 0.99))
			_add_mini_box(_carried_mount, Vector3(0, 0.12, 0.12), Vector3(0.08, 0.05, 0.08), Color(0.98, 0.64, 0.16))
		"plush_elephant":
			_add_mini_sphere(_carried_mount, Vector3(0, 0.05, 0), 0.16, Color(0.62, 0.74, 0.88))
			_add_mini_sphere(_carried_mount, Vector3(-0.14, 0.10, 0), 0.08, Color(0.76, 0.84, 0.94))
			_add_mini_sphere(_carried_mount, Vector3(0.14, 0.10, 0), 0.08, Color(0.76, 0.84, 0.94))
			_add_mini_box(_carried_mount, Vector3(0, 0.04, 0.16), Vector3(0.06, 0.06, 0.16), Color(0.62, 0.74, 0.88))
		"strawberry":
			_add_mini_sphere(_carried_mount, Vector3(0, 0.0, 0), 0.14, Color(0.94, 0.20, 0.26))
			_add_mini_box(_carried_mount, Vector3(0, 0.13, 0), Vector3(0.14, 0.05, 0.14), Color(0.26, 0.74, 0.30))
		"ducky":
			_add_mini_sphere(_carried_mount, Vector3(0, 0.0, 0), 0.13, Color(1.0, 0.86, 0.18))
			_add_mini_sphere(_carried_mount, Vector3(0.06, 0.14, 0), 0.09, Color(1.0, 0.86, 0.18))
			_add_mini_box(_carried_mount, Vector3(0.14, 0.13, 0), Vector3(0.09, 0.04, 0.07), Color(0.96, 0.50, 0.14))
		"flower":
			_add_mini_box(_carried_mount, Vector3(0, -0.04, 0), Vector3(0.05, 0.24, 0.05), Color(0.28, 0.72, 0.30))
			_add_mini_sphere(_carried_mount, Vector3(0, 0.12, 0), 0.08, Color(1.0, 0.84, 0.18))
			for ang_i in 5:
				var a := float(ang_i) * TAU / 5.0
				_add_mini_sphere(_carried_mount, Vector3(cos(a) * 0.10, 0.12 + sin(a) * 0.10, 0.02), 0.06, Color(0.98, 0.44, 0.68))
		"xylophone":
			_add_mini_box(_carried_mount, Vector3(0, 0.02, 0), Vector3(0.32, 0.07, 0.18), Color(0.56, 0.38, 0.22))
			var cols := [Color(0.95, 0.28, 0.28), Color(0.98, 0.78, 0.20), Color(0.32, 0.78, 0.42), Color(0.30, 0.64, 0.96)]
			for i in 4:
				_add_mini_box(_carried_mount, Vector3(-0.10 + float(i) * 0.068, 0.065, 0), Vector3(0.05, 0.03, 0.15), cols[i])
		"rubbish":
			_add_mini_box(_carried_mount, Vector3(0, 0.02, 0), Vector3(0.22, 0.24, 0.18), Color(0.46, 0.50, 0.56))
			_add_mini_box(_carried_mount, Vector3(0, 0.15, 0), Vector3(0.10, 0.06, 0.10), Color(0.32, 0.36, 0.40))
		_:
			_add_mini_box(_carried_mount, Vector3(0, 0.02, 0), Vector3(0.22, 0.22, 0.22), Color(0.98, 0.76, 0.24))


func _add_mini_sphere(parent: Node3D, pos: Vector3, r: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mi.material_override = mat
	parent.add_child(mi)


func _add_mini_box(parent: Node3D, pos: Vector3, sz: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mi.material_override = mat
	parent.add_child(mi)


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
	p.amount = 14
	p.lifetime = 0.48
	p.one_shot = false
	p.explosiveness = 0.30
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


func _make_fallback_sprite_texture(color: Color) -> Texture2D:
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	for y in range(18, 118):
		for x in range(34, 94):
			im.set_pixel(x, y, color)
	return ImageTexture.create_from_image(im)


func _get_hat_texture(hid: String) -> Texture2D:
	if _hat_tex_cache.has(hid):
		return _hat_tex_cache[hid]
	var im := Image.create(128, 96, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	var outline := Color(0.12, 0.16, 0.25, 1.0)

	match hid:
		"princess_tiara":
			var gold := Color(1.0, 0.84, 0.20, 1.0)
			var gem := Color(0.95, 0.25, 0.62, 1.0)
			_paint_poly(im, [Vector2(22, 82), Vector2(106, 82), Vector2(102, 46), Vector2(82, 62), Vector2(64, 24), Vector2(46, 62), Vector2(26, 46)], gold, outline)
			_paint_circle(im, Vector2(64, 58), 8.0, gem, outline)
			_paint_circle(im, Vector2(64, 22), 6.0, gold, outline)
		"floral_hat":
			var straw := Color(0.96, 0.85, 0.48, 1.0)
			var pink := Color(0.98, 0.45, 0.68, 1.0)
			_paint_ellipse(im, Vector2(64, 72), 56.0, 13.0, straw, outline)
			_paint_ellipse(im, Vector2(64, 52), 34.0, 22.0, straw, outline)
			_paint_circle(im, Vector2(88, 56), 11.0, pink, outline)
			_paint_circle(im, Vector2(88, 56), 4.0, Color(1.0, 0.90, 0.30), outline)
		"wizard_cone":
			var purple := Color(0.45, 0.27, 0.82, 1.0)
			var star_c := Color(1.0, 0.88, 0.24, 1.0)
			_paint_ellipse(im, Vector2(64, 76), 54.0, 12.0, purple, outline)
			_paint_poly(im, [Vector2(30, 74), Vector2(98, 74), Vector2(64, 10)], purple, outline)
			_paint_circle(im, Vector2(64, 48), 9.0, star_c, outline)
		"camo_hat":
			var olive := Color(0.38, 0.52, 0.28, 1.0)
			var brown := Color(0.46, 0.33, 0.19, 1.0)
			_paint_ellipse(im, Vector2(64, 74), 52.0, 11.0, olive, outline)
			_paint_ellipse(im, Vector2(64, 52), 34.0, 22.0, olive, outline)
			_paint_ellipse(im, Vector2(54, 50), 12.0, 8.0, brown, brown)
			_paint_ellipse(im, Vector2(78, 56), 10.0, 7.0, brown, brown)
		"bonnet":
			var cream := Color(0.98, 0.94, 0.84, 1.0)
			var ribbon := Color(0.42, 0.74, 0.95, 1.0)
			_paint_ellipse(im, Vector2(64, 58), 42.0, 28.0, cream, outline)
			_paint_ellipse(im, Vector2(64, 74), 46.0, 10.0, ribbon, outline)
			_paint_circle(im, Vector2(90, 72), 9.0, ribbon, outline)
		_:
			return null

	var tex := ImageTexture.create_from_image(im)
	_hat_tex_cache[hid] = tex
	return tex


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
	_paint_ellipse(im, c, r, r, fill, stroke)


func _paint_ellipse(im: Image, c: Vector2, rx: float, ry: float, fill: Color, stroke: Color) -> void:
	var x0 := maxi(0, int(floor(c.x - rx - 3.0)))
	var x1 := mini(im.get_width() - 1, int(ceil(c.x + rx + 3.0)))
	var y0 := maxi(0, int(floor(c.y - ry - 3.0)))
	var y1 := mini(im.get_height() - 1, int(ceil(c.y + ry + 3.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := ((float(x) - c.x) / rx) ** 2 + ((float(y) - c.y) / ry) ** 2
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
