class_name BackdropDiorama
extends Node3D

var _bg_sprite: Sprite3D
var _bg_left: Sprite3D
var _bg_right: Sprite3D
var _last_bg_tex: Texture2D = null
var _base_x: float = 0.0
var _parallax_factor: float = 0.45
var _z_depth: float = -5.8


static func attach(parent: Node3D, bg_path: String, theme: String = "house", z_depth: float = -5.8) -> BackdropDiorama:
	var diorama := BackdropDiorama.new()
	diorama.name = "BackdropDiorama"
	diorama._z_depth = clampf(z_depth, -8.5, -4.5)
	parent.add_child(diorama)
	diorama._setup(parent, bg_path, theme)
	return diorama


static func make_painted_prop_material(base_color: Color, pattern: String = "soft") -> StandardMaterial3D:
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = (base_color.to_html() + pattern).hash()
	im.fill(base_color)

	for y in 128:
		for x in 128:
			var grain := rng.randf_range(-0.032, 0.032)
			var brush := sin(float(x) * 0.14 + float(y) * 0.06) * 0.024
			if pattern == "stripes" and ((x / 16) % 2 == 0):
				brush += 0.08
			elif pattern == "dots" and (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2 < 24):
				brush += 0.10
			var c := Color(
				clampf(base_color.r + grain + brush, 0.0, 1.0),
				clampf(base_color.g + grain + brush, 0.0, 1.0),
				clampf(base_color.b + grain + brush, 0.0, 1.0),
				base_color.a
			)
			im.set_pixel(x, y, c)

	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.86
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	return mat


static func make_cozy_wall_material(base_color: Color, style: String = "vj_panel") -> StandardMaterial3D:
	var im := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = (base_color.to_html() + style).hash()

	match style:
		"wallpaper_floral":
			im.fill(base_color)
			for y in 256:
				for x in 256:
					var wc := sin(float(x) * 0.05) * cos(float(y) * 0.05) * 0.022 + rng.randf_range(-0.014, 0.014)
					im.set_pixel(x, y, Color(
						clampf(base_color.r + wc, 0.0, 1.0),
						clampf(base_color.g + wc, 0.0, 1.0),
						clampf(base_color.b + wc, 0.0, 1.0)
					))
			for row in 4:
				for col_i in 4:
					var cx := col_i * 64 + (32 if row % 2 == 1 else 16)
					var cy := row * 64 + 32
					_stamp_disc(im, cx, cy, 7, base_color.lightened(0.24))
					_stamp_disc(im, cx, cy, 3, Color(1.0, 0.88, 0.46))
		"wallpaper_stars":
			im.fill(base_color)
			for y in 256:
				for x in 256:
					var wc := rng.randf_range(-0.015, 0.015)
					im.set_pixel(x, y, Color(
						clampf(base_color.r + wc, 0.0, 1.0),
						clampf(base_color.g + wc, 0.0, 1.0),
						clampf(base_color.b + wc, 0.0, 1.0)
					))
			for _i in 26:
				var sx := rng.randi_range(8, 248)
				var sy := rng.randi_range(8, 248)
				_stamp_disc(im, sx, sy, 4, Color(1.0, 0.94, 0.62))
		_:
			# Queenslander VJ vertical tongue-and-groove timber paneling
			for y in 256:
				for x in 256:
					var groove := (x % 24)
					var plank_tone := (float((x / 24) % 3) - 1.0) * 0.015
					var wc := sin(float(y) * 0.06 + float(x) * 0.02) * 0.015 + rng.randf_range(-0.012, 0.012)
					var c := Color(
						clampf(base_color.r + plank_tone + wc, 0.0, 1.0),
						clampf(base_color.g + plank_tone + wc, 0.0, 1.0),
						clampf(base_color.b + plank_tone + wc, 0.0, 1.0)
					)
					if groove < 2:
						c = c.darkened(0.14)
					elif groove == 2:
						c = c.lightened(0.08)
					im.set_pixel(x, y, c)

	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.90
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.38, 0.38, 0.38)
	return mat


static func make_cozy_rug_material(style: String) -> StandardMaterial3D:
	var im := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = style.hash()

	match style:
		"watermelon":
			for y in 256:
				for x in 256:
					var d := Vector2(float(x) - 128.0, float(y) - 128.0).length() / 128.0
					var c := Color(0.95, 0.42, 0.50)
					if d > 0.86:
						c = Color(0.32, 0.72, 0.34)
					elif d > 0.78:
						c = Color(0.97, 0.95, 0.86)
					im.set_pixel(x, y, c)
			for _i in 18:
				var a := rng.randf_range(0.0, TAU)
				var rr := rng.randf_range(26.0, 82.0)
				_stamp_disc(im, int(128.0 + cos(a) * rr), int(128.0 + sin(a) * rr), 4, Color(0.18, 0.16, 0.22))
		"chevron":
			for y in 256:
				for x in 256:
					var band := int(absf(float((x % 64) - 32)) + float(y)) / 22
					var col := Color(0.95, 0.86, 0.64) if band % 2 == 0 else Color(0.42, 0.74, 0.90)
					im.set_pixel(x, y, col)
		"polka":
			im.fill(Color(0.96, 0.84, 0.88))
			for row in 6:
				for col_i in 6:
					var cx := col_i * 44 + (22 if row % 2 == 1 else 10)
					var cy := row * 44 + 20
					_stamp_disc(im, cx, cy, 10, Color(0.98, 0.96, 0.90) if (row + col_i) % 2 == 0 else Color(0.56, 0.82, 0.96))
		"pastel_stripes":
			var cols := [Color(0.98, 0.80, 0.54), Color(0.66, 0.88, 0.96), Color(0.97, 0.70, 0.76), Color(0.76, 0.92, 0.70)]
			for y in 256:
				var c: Color = cols[(y / 32) % cols.size()]
				for x in 256:
					im.set_pixel(x, y, c)
		_:
			# "woven"
			for y in 256:
				for x in 256:
					var weave := 0.04 if ((x / 8 + y / 8) % 2 == 0) else -0.04
					im.set_pixel(x, y, Color(0.91 + weave, 0.82 + weave, 0.68 + weave))

	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.92
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	return mat


static func make_textured_floor_material(kind: String) -> StandardMaterial3D:
	var im := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()

	match kind:
		"wood":
			# Warm honey-oak Queenslander floorboards
			im.fill(Color(0.86, 0.66, 0.40))
			for y in 256:
				var plank := y / 32
				var seam := (y % 32) < 2
				var tone := (float(plank % 4) - 1.5) * 0.028
				for x in 256:
					var grain := sin(float(x) * 0.08 + float(plank) * 2.1) * 0.022
					var joint := ((x + plank * 73) % 128) < 2
					var col := Color(0.86 + tone + grain, 0.66 + tone + grain * 0.9, 0.40 + tone * 0.6)
					if seam or joint:
						col = col.darkened(0.24)
					im.set_pixel(x, y, col)
		"grass":
			im.fill(Color(0.45, 0.78, 0.34))
			for _i in 340:
				var cx := rng.randi_range(0, 255)
				var cy := rng.randi_range(0, 255)
				var r := rng.randi_range(5, 15)
				var patch_c := Color(0.55, 0.86, 0.40) if rng.randf() > 0.45 else Color(0.36, 0.70, 0.27)
				_stamp_disc(im, cx, cy, r, patch_c)
			for _i in 95:
				var bx := rng.randi_range(2, 253)
				var by := rng.randi_range(4, 253)
				im.set_pixel(bx, by, Color(0.26, 0.56, 0.21))
				im.set_pixel(bx, by - 1, Color(0.31, 0.64, 0.24))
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


static func build_queenslander_wall(
	parent: Node3D,
	wall_name: String,
	center_x: float,
	width: float,
	height: float,
	base_y: float,
	z_pos: float,
	wall_color: Color,
	window_xs: Array = [],
	wall_style: String = "vj_panel"
) -> Node3D:
	var wall_root := Node3D.new()
	wall_root.name = wall_name
	wall_root.position = Vector3(center_x, base_y, z_pos)
	parent.add_child(wall_root)

	var wall_mat := make_cozy_wall_material(wall_color, wall_style)
	var cream_mat := make_painted_prop_material(Color(0.98, 0.96, 0.90), "soft")
	var oak_mat := make_painted_prop_material(Color(0.62, 0.42, 0.24), "soft")
	var glass_mat := StandardMaterial3D.new()
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.84, 0.94, 1.0, 0.22)

	var left_edge := center_x - width * 0.5
	var right_edge := center_x + width * 0.5
	var win_half_w := 1.15
	var win_bottom := 0.95
	var win_top := minf(height - 0.55, 3.05)

	var sorted_wins: Array[float] = []
	for wx in window_xs:
		var fx := float(wx)
		if fx > left_edge + win_half_w + 0.3 and fx < right_edge - win_half_w - 0.3:
			sorted_wins.append(fx)
	sorted_wins.sort()

	# Build solid vertical wall spans between window cutouts
	var cur_x := left_edge
	for wx in sorted_wins:
		var seg_left := cur_x
		var seg_right := wx - win_half_w
		if seg_right > seg_left + 0.05:
			_add_wall_box(wall_root, Vector3((seg_left + seg_right) * 0.5 - center_x, height * 0.5, 0.0), Vector3(seg_right - seg_left, height, 0.22), wall_mat)

		# Below and above window opening
		var rel_wx := wx - center_x
		_add_wall_box(wall_root, Vector3(rel_wx, win_bottom * 0.5, 0.0), Vector3(win_half_w * 2.0, win_bottom, 0.22), wall_mat)
		if height > win_top:
			_add_wall_box(wall_root, Vector3(rel_wx, (win_top + height) * 0.5, 0.0), Vector3(win_half_w * 2.0, height - win_top, 0.22), wall_mat)

		# French window timber frame, mullions & translucent glass
		var win_h := win_top - win_bottom
		var win_cy := (win_bottom + win_top) * 0.5
		_add_wall_box(wall_root, Vector3(rel_wx, win_bottom, 0.08), Vector3(win_half_w * 2.0 + 0.16, 0.12, 0.26), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx, win_top, 0.08), Vector3(win_half_w * 2.0 + 0.16, 0.12, 0.26), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx - win_half_w, win_cy, 0.08), Vector3(0.12, win_h, 0.24), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx + win_half_w, win_cy, 0.08), Vector3(0.12, win_h, 0.24), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx, win_cy, 0.06), Vector3(0.08, win_h, 0.16), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx, win_cy, 0.06), Vector3(win_half_w * 2.0, 0.08, 0.16), cream_mat)
		_add_wall_box(wall_root, Vector3(rel_wx, win_cy, 0.02), Vector3(win_half_w * 2.0 - 0.12, win_h - 0.12, 0.04), glass_mat)

		cur_x = wx + win_half_w

	if right_edge > cur_x + 0.05:
		_add_wall_box(wall_root, Vector3((cur_x + right_edge) * 0.5 - center_x, height * 0.5, 0.0), Vector3(right_edge - cur_x, height, 0.22), wall_mat)

	# Honey-oak baseboard, cream dado rail & crown trim
	_add_wall_box(wall_root, Vector3(0.0, 0.16, 0.12), Vector3(width, 0.32, 0.08), oak_mat)
	_add_wall_box(wall_root, Vector3(0.0, 0.92, 0.12), Vector3(width, 0.09, 0.07), cream_mat)
	_add_wall_box(wall_root, Vector3(0.0, height - 0.08, 0.12), Vector3(width, 0.18, 0.10), cream_mat)

	# Small framed watercolor wall pictures between windows
	var pic_colors := [Color(0.56, 0.82, 0.96), Color(0.96, 0.72, 0.48), Color(0.68, 0.86, 0.56)]
	var pic_idx := 0
	var last_anchor := left_edge
	for wx in sorted_wins:
		var gap := (wx - win_half_w) - last_anchor
		if gap >= 2.2:
			_add_wall_picture(wall_root, (last_anchor + wx - win_half_w) * 0.5 - center_x, minf(2.1, height * 0.55), oak_mat, pic_colors[pic_idx % pic_colors.size()])
			pic_idx += 1
		last_anchor = wx + win_half_w
	if right_edge - last_anchor >= 2.2:
		_add_wall_picture(wall_root, (last_anchor + right_edge) * 0.5 - center_x, minf(2.1, height * 0.55), oak_mat, pic_colors[pic_idx % pic_colors.size()])

	return wall_root


static func build_cozy_foreground_prop(parent: Node3D, kind: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "CozyProp_" + kind
	root.position = pos
	parent.add_child(root)

	match kind:
		"potted_plant":
			var pot_mat := make_painted_prop_material(Color(0.84, 0.48, 0.30), "soft")
			var leaf_mat := make_painted_prop_material(Color(0.32, 0.68, 0.30), "soft")
			_add_cyl(root, Vector3(0, 0.22, 0), 0.22, 0.28, 0.44, pot_mat)
			_add_sphere(root, Vector3(0, 0.55, 0), 0.26, leaf_mat)
			_add_sphere(root, Vector3(-0.18, 0.48, 0.08), 0.18, leaf_mat)
			_add_sphere(root, Vector3(0.18, 0.50, -0.06), 0.19, leaf_mat)
		"floor_cushion":
			var c_mat := make_cozy_rug_material("pastel_stripes")
			_add_cyl(root, Vector3(0, 0.10, 0), 0.46, 0.48, 0.20, c_mat)
		"book_stack":
			var cols := [Color(0.34, 0.64, 0.92), Color(0.95, 0.68, 0.22), Color(0.92, 0.40, 0.48)]
			for i in 3:
				var m := make_painted_prop_material(cols[i], "soft")
				_add_wall_box(root, Vector3(float(i % 2) * 0.03, 0.06 + float(i) * 0.11, 0), Vector3(0.46 - float(i) * 0.04, 0.10, 0.34), m)
		"toy_blocks":
			var cols := [Color(0.96, 0.34, 0.32), Color(0.34, 0.68, 0.95), Color(0.98, 0.82, 0.22)]
			_add_wall_box(root, Vector3(-0.18, 0.16, 0), Vector3(0.30, 0.30, 0.30), make_painted_prop_material(cols[0], "soft"))
			_add_wall_box(root, Vector3(0.18, 0.16, 0.06), Vector3(0.30, 0.30, 0.30), make_painted_prop_material(cols[1], "soft"))
			_add_wall_box(root, Vector3(0.0, 0.46, 0.02), Vector3(0.28, 0.28, 0.28), make_painted_prop_material(cols[2], "soft"))
		"grass_tuft":
			var gm := make_painted_prop_material(Color(0.36, 0.72, 0.28), "soft")
			for i in 3:
				var mi := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.01
				cm.bottom_radius = 0.12
				cm.height = 0.44
				mi.mesh = cm
				mi.position = Vector3((float(i) - 1.0) * 0.16, 0.20, 0)
				mi.rotation_degrees.z = (float(i) - 1.0) * -18.0
				mi.material_override = gm
				root.add_child(mi)
		"wildflowers":
			var gm := make_painted_prop_material(Color(0.34, 0.70, 0.28), "soft")
			var fcols := [Color(0.98, 0.48, 0.68), Color(1.0, 0.84, 0.24), Color(0.64, 0.76, 0.98)]
			_add_sphere(root, Vector3(0, 0.14, 0), 0.24, gm)
			for i in 3:
				var fm := make_painted_prop_material(fcols[i], "soft")
				_add_sphere(root, Vector3((float(i) - 1.0) * 0.20, 0.34, (float(i % 2) - 0.5) * 0.10), 0.10, fm)
		"pebbles":
			var sm := make_painted_prop_material(Color(0.72, 0.74, 0.76), "soft")
			_add_sphere(root, Vector3(-0.14, 0.09, 0), 0.16, sm)
			_add_sphere(root, Vector3(0.14, 0.07, 0.08), 0.12, sm)
		"beach_shell":
			var shm := make_painted_prop_material(Color(0.98, 0.82, 0.76), "stripes")
			_add_sphere(root, Vector3(0, 0.10, 0), 0.18, shm)
		"picnic_basket":
			var bm := make_cozy_rug_material("woven")
			var rm := make_painted_prop_material(Color(0.88, 0.30, 0.32), "stripes")
			_add_wall_box(root, Vector3(0, 0.18, 0), Vector3(0.58, 0.36, 0.42), bm)
			_add_wall_box(root, Vector3(0, 0.38, 0), Vector3(0.62, 0.08, 0.46), rm)
		_:
			_add_sphere(root, Vector3(0, 0.15, 0), 0.18, make_painted_prop_material(Color(0.85, 0.75, 0.58), "soft"))

	return root


static func _add_wall_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


static func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


static func _add_sphere(parent: Node3D, pos: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


static func _add_wall_picture(parent: Node3D, rel_x: float, cy: float, frame_mat: Material, art_color: Color) -> void:
	_add_wall_box(parent, Vector3(rel_x, cy, 0.13), Vector3(0.76, 0.58, 0.06), frame_mat)
	_add_wall_box(parent, Vector3(rel_x, cy, 0.16), Vector3(0.62, 0.44, 0.03), make_painted_prop_material(art_color, "soft"))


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
	if _bg_sprite.texture != _last_bg_tex:
		_last_bg_tex = _bg_sprite.texture
		if _bg_left != null:
			_bg_left.texture = _last_bg_tex
		if _bg_right != null:
			_bg_right.texture = _last_bg_tex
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
		_bg_sprite.centered = true
		_bg_sprite.pixel_size = 0.024
		_bg_sprite.position = Vector3(0.0, 6.2, _z_depth)
		add_child(_bg_sprite)
		_last_bg_tex = tex

		var panel_w := float(tex.get_width()) * _bg_sprite.pixel_size - 0.04
		_bg_left = Sprite3D.new()
		_bg_left.name = "PaintedBackdropLeft"
		_bg_left.texture = tex
		_bg_left.shaded = false
		_bg_left.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_bg_left.centered = true
		_bg_left.pixel_size = _bg_sprite.pixel_size
		_bg_left.flip_h = true
		_bg_left.position = Vector3(-panel_w, 0.0, 0.0)
		_bg_sprite.add_child(_bg_left)

		_bg_right = Sprite3D.new()
		_bg_right.name = "PaintedBackdropRight"
		_bg_right.texture = tex
		_bg_right.shaded = false
		_bg_right.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_bg_right.centered = true
		_bg_right.pixel_size = _bg_sprite.pixel_size
		_bg_right.flip_h = true
		_bg_right.position = Vector3(panel_w, 0.0, 0.0)
		_bg_sprite.add_child(_bg_right)

	if not _has_node_of_type(parent, WorldEnvironment):
		var env_node := WorldEnvironment.new()
		env_node.name = "DioramaWorldEnvironment"
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = _theme_sky_color(theme)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = _theme_ambient_color(theme)
		env.ambient_light_energy = 0.90
		env_node.environment = env
		add_child(env_node)

	if not _has_node_of_type(parent, DirectionalLight3D):
		var sun := DirectionalLight3D.new()
		sun.name = "DioramaSunLight"
		sun.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
		sun.light_color = Color(1.0, 0.96, 0.88) if theme != "beach" else Color(1.0, 0.86, 0.66)
		sun.light_energy = 0.95
		add_child(sun)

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
