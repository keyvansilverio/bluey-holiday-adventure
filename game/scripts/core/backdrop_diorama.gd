class_name BackdropDiorama
extends Node3D

var _bg_sprite: Sprite3D
var _base_x: float = 0.0
var _parallax_factor: float = 0.62
var _z_depth: float = -8.5


static func attach(parent: Node3D, bg_path: String, theme: String = "house", z_depth: float = -8.5) -> BackdropDiorama:
	var diorama := BackdropDiorama.new()
	diorama.name = "BackdropDiorama"
	diorama._z_depth = z_depth
	parent.add_child(diorama)
	diorama._setup(parent, bg_path, theme)
	return diorama


static func make_textured_floor_material(kind: String) -> StandardMaterial3D:
	var im := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()

	match kind:
		"wood":
			im.fill(Color(0.84, 0.67, 0.45))
			for y in 256:
				var plank := y / 32
				var seam := (y % 32) < 2
				var tone := (float(plank % 3) - 1.0) * 0.035
				for x in 256:
					var grain := sin(float(x) * 0.08 + float(plank) * 2.1) * 0.02
					var joint := ((x + plank * 73) % 128) < 2
					var col := Color(0.84 + tone + grain, 0.67 + tone + grain, 0.45 + tone * 0.7)
					if seam or joint:
						col = col.darkened(0.24)
					im.set_pixel(x, y, col)
		"grass":
			im.fill(Color(0.46, 0.77, 0.34))
			for _i in 320:
				var cx := rng.randi_range(0, 255)
				var cy := rng.randi_range(0, 255)
				var r := rng.randi_range(5, 14)
				var patch_c := Color(0.54, 0.84, 0.39) if rng.randf() > 0.45 else Color(0.38, 0.69, 0.28)
				_stamp_disc(im, cx, cy, r, patch_c)
			for _i in 90:
				var bx := rng.randi_range(2, 253)
				var by := rng.randi_range(4, 253)
				im.set_pixel(bx, by, Color(0.28, 0.56, 0.22))
				im.set_pixel(bx, by - 1, Color(0.32, 0.62, 0.24))
		"sand":
			im.fill(Color(0.95, 0.84, 0.60))
			for y in 256:
				var ripple := sin(float(y) * 0.14) * 0.025
				for x in 256:
					var speck := rng.randf_range(-0.025, 0.025)
					im.set_pixel(x, y, Color(0.95 + ripple + speck, 0.84 + ripple + speck, 0.60 + ripple * 0.6))
		"stone":
			im.fill(Color(0.73, 0.75, 0.78))
			for _i in 95:
				var cx := rng.randi_range(0, 255)
				var cy := rng.randi_range(0, 255)
				var r := rng.randi_range(8, 22)
				var shade := rng.randf_range(-0.10, 0.08)
				_stamp_disc(im, cx, cy, r, Color(0.73 + shade, 0.75 + shade, 0.78 + shade))
		"water":
			im.fill(Color(0.24, 0.70, 0.90))
			for y in 256:
				for x in 256:
					var wave := sin(float(x) * 0.10 + float(y) * 0.06) * 0.06
					im.set_pixel(x, y, Color(0.22 + wave * 0.5, 0.72 + wave, 0.92 + wave * 0.4))
			for _i in 40:
				var wx := rng.randi_range(8, 240)
				var wy := rng.randi_range(8, 240)
				for dx in range(-8, 9):
					im.set_pixel((wx + dx) % 256, wy, Color(0.84, 0.96, 1.0))
		"lava":
			im.fill(Color(0.94, 0.30, 0.12))
			for _i in 65:
				var cx := rng.randi_range(0, 255)
				var cy := rng.randi_range(0, 255)
				var r := rng.randi_range(8, 20)
				_stamp_disc(im, cx, cy, r, Color(1.0, 0.62, 0.14) if rng.randf() > 0.35 else Color(0.74, 0.16, 0.08))
		_:
			im.fill(Color(0.86, 0.84, 0.80))

	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.88
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
	if kind == "lava":
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.32, 0.08)
		mat.emission_energy_multiplier = 0.45
	elif kind == "water":
		mat.roughness = 0.35
	return mat


static func _stamp_disc(im: Image, cx: int, cy: int, r: int, col: Color) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				var px := (cx + dx + 256) % 256
				var py := (cy + dy + 256) % 256
				im.set_pixel(px, py, col)


func _process(_delta: float) -> void:
	if _bg_sprite == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_bg_sprite.global_position.x = _base_x + cam.global_position.x * _parallax_factor


func _setup(parent: Node3D, bg_path: String, theme: String) -> void:
	var tex: Texture2D = null
	if not bg_path.is_empty():
		if ResourceLoader.exists(bg_path):
			tex = load(bg_path)
		if tex == null:
			var abs_path := ProjectSettings.globalize_path(bg_path)
			if FileAccess.file_exists(abs_path):
				var im := Image.load_from_file(abs_path)
				if im != null and not im.is_empty():
					tex = ImageTexture.create_from_image(im)

	if tex != null:
		_bg_sprite = Sprite3D.new()
		_bg_sprite.name = "PaintedBackdrop"
		_bg_sprite.texture = tex
		_bg_sprite.shaded = false
		_bg_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_bg_sprite.pixel_size = 0.024
		_bg_sprite.position = Vector3(0.0, 5.4, _z_depth)
		add_child(_bg_sprite)

	# Add warm sky-ambient WorldEnvironment if the scene doesn't already have one
	if not _has_node_of_type(parent, WorldEnvironment):
		var env_node := WorldEnvironment.new()
		env_node.name = "DioramaWorldEnvironment"
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = _theme_sky_color(theme)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = _theme_ambient_color(theme)
		env.ambient_light_energy = 0.85
		env_node.environment = env
		add_child(env_node)

	# Add soft warm DirectionalLight3D if missing
	if not _has_node_of_type(parent, DirectionalLight3D):
		var sun := DirectionalLight3D.new()
		sun.name = "DioramaSunLight"
		sun.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
		sun.light_color = Color(1.0, 0.96, 0.88) if theme != "beach" else Color(1.0, 0.86, 0.66)
		sun.light_energy = 0.95
		add_child(sun)

	# Theme ambient particles
	var particles := _make_theme_particles(theme)
	if particles != null:
		add_child(particles)


func _has_node_of_type(root: Node, cls: Variant) -> bool:
	for c in root.get_children():
		if is_instance_of(c, cls):
			return true
	return false


func _theme_sky_color(theme: String) -> Color:
	match theme:
		"beach":
			return Color(0.98, 0.74, 0.48)
		"creek":
			return Color(0.62, 0.88, 0.92)
		"playground":
			return Color(0.54, 0.83, 0.98)
		_:
			return Color(0.60, 0.85, 0.98)


func _theme_ambient_color(theme: String) -> Color:
	match theme:
		"beach":
			return Color(1.0, 0.84, 0.68)
		"creek":
			return Color(0.84, 0.96, 0.94)
		_:
			return Color(0.98, 0.95, 0.88)


func _make_theme_particles(theme: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "AmbientParticles"
	p.amount = 18
	p.lifetime = 5.0
	p.preprocess = 2.0
	p.position = Vector3(0.0, 6.2, -1.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14.0, 2.5, 4.0)

	var quad := SphereMesh.new()
	quad.radius = 0.075
	quad.height = 0.11
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	match theme:
		"house", "backyard":
			mat.albedo_color = Color(0.98, 0.48, 0.62, 0.82)
			p.direction = Vector3(0.35, -1.0, 0.0)
			p.gravity = Vector3(0.15, -0.45, 0.0)
		"creek":
			mat.albedo_color = Color(0.44, 0.94, 0.96, 0.82)
			p.direction = Vector3(0.0, 0.4, 0.0)
			p.gravity = Vector3(0.0, 0.05, 0.0)
		"beach":
			mat.albedo_color = Color(1.0, 0.85, 0.42, 0.82)
			p.direction = Vector3(-0.2, 0.3, 0.0)
			p.gravity = Vector3(-0.08, 0.05, 0.0)
		_:
			mat.albedo_color = Color(1.0, 0.93, 0.56, 0.78)
			p.direction = Vector3(0.1, 0.3, 0.0)
			p.gravity = Vector3(0.0, 0.04, 0.0)
	quad.material = mat
	p.mesh = quad
	p.spread = 45.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.65
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.25
	return p
