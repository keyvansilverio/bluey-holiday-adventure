extends SceneTree

const RAW_DIR := "/Users/keyvan-mac-mini-m4/.gemini/antigravity/brain/4325386f-cd3e-46e6-8c74-e95e692eae87/scratch/raw_art"
const OUT_ART_DIR := "/Volumes/Keyvan_500GB_m2/bluey-holiday-adventure/game/assets/art"
const OUT_SPRITES_DIR := "/Volumes/Keyvan_500GB_m2/bluey-holiday-adventure/game/assets/sprites"

const BG_FILES := [
	"bg_title_heeler_house",
	"bg_heeler_playroom",
	"bg_backyard",
	"bg_playground",
	"bg_creek",
	"bg_beach",
]

const CHAR_FILES := [
	"char_bluey",
	"char_bingo",
	"char_bandit",
	"char_chilli",
	"char_muffin",
	"char_granddad",
	"char_chattermax",
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_ART_DIR)
	DirAccess.make_dir_recursive_absolute(OUT_SPRITES_DIR)

	var ok := true
	for bg_name in BG_FILES:
		if not _process_background(bg_name):
			ok = false

	for char_name in CHAR_FILES:
		if not _process_character(char_name):
			ok = false

	if not _synthesize_uncle_rad():
		ok = false

	if not _verify_outputs():
		ok = false

	quit(0 if ok else 1)


func _process_background(base_name: String) -> bool:
	var src_path := "%s/%s.jpg" % [RAW_DIR, base_name]
	var dst_path := "%s/%s.png" % [OUT_ART_DIR, base_name]
	var img := Image.load_from_file(src_path)
	if img == null or img.is_empty():
		push_error("Failed to load background: " + src_path)
		return false

	var target_w := 1400
	var target_h := 876
	var src_w := img.get_width()
	var src_h := img.get_height()
	var scale_factor := maxf(float(target_w) / float(src_w), float(target_h) / float(src_h))
	var scaled_w := int(round(float(src_w) * scale_factor))
	var scaled_h := int(round(float(src_h) * scale_factor))

	img.resize(scaled_w, scaled_h, Image.INTERPOLATE_LANCZOS)
	var crop_x := maxi(0, (scaled_w - target_w) / 2)
	var crop_y := maxi(0, (scaled_h - target_h) / 2)
	var cropped := img.get_region(Rect2i(crop_x, crop_y, target_w, target_h))
	cropped.convert(Image.FORMAT_RGBA8)

	var err := cropped.save_png(dst_path)
	if err != OK:
		push_error("Failed to save background PNG: " + dst_path)
		return false
	print("BG OK: %s (%dx%d)" % [dst_path, cropped.get_width(), cropped.get_height()])
	return true


func _process_character(base_name: String) -> bool:
	var src_path := "%s/%s.jpg" % [RAW_DIR, base_name]
	var dst_path := "%s/%s.png" % [OUT_SPRITES_DIR, base_name]
	var img := Image.load_from_file(src_path)
	if img == null or img.is_empty():
		push_error("Failed to load character: " + src_path)
		return false

	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var total := w * h
	var data := img.get_data()

	var visited := PackedByteArray()
	visited.resize(total)
	var bg_mask := PackedByteArray()
	bg_mask.resize(total)
	var queue := PackedInt32Array()
	queue.resize(total)
	var q_head := 0
	var q_tail := 0

	# Seed 4 outer edges for BFS flood-fill
	for x in w:
		var top_idx := x
		if _is_bg_white(data, top_idx):
			visited[top_idx] = 1
			bg_mask[top_idx] = 1
			queue[q_tail] = top_idx
			q_tail += 1
		var bot_idx := (h - 1) * w + x
		if visited[bot_idx] == 0 and _is_bg_white(data, bot_idx):
			visited[bot_idx] = 1
			bg_mask[bot_idx] = 1
			queue[q_tail] = bot_idx
			q_tail += 1

	for y in range(1, h - 1):
		var left_idx := y * w
		if visited[left_idx] == 0 and _is_bg_white(data, left_idx):
			visited[left_idx] = 1
			bg_mask[left_idx] = 1
			queue[q_tail] = left_idx
			q_tail += 1
		var right_idx := y * w + (w - 1)
		if visited[right_idx] == 0 and _is_bg_white(data, right_idx):
			visited[right_idx] = 1
			bg_mask[right_idx] = 1
			queue[q_tail] = right_idx
			q_tail += 1

	# 4-way BFS through connected exterior white pixels
	while q_head < q_tail:
		var idx := queue[q_head]
		q_head += 1
		var px := idx % w
		var py := idx / w

		if px > 0:
			var n := idx - 1
			if visited[n] == 0 and _is_bg_white(data, n):
				visited[n] = 1
				bg_mask[n] = 1
				queue[q_tail] = n
				q_tail += 1
		if px < w - 1:
			var n := idx + 1
			if visited[n] == 0 and _is_bg_white(data, n):
				visited[n] = 1
				bg_mask[n] = 1
				queue[q_tail] = n
				q_tail += 1
		if py > 0:
			var n := idx - w
			if visited[n] == 0 and _is_bg_white(data, n):
				visited[n] = 1
				bg_mask[n] = 1
				queue[q_tail] = n
				q_tail += 1
		if py < h - 1:
			var n := idx + w
			if visited[n] == 0 and _is_bg_white(data, n):
				visited[n] = 1
				bg_mask[n] = 1
				queue[q_tail] = n
				q_tail += 1

	# Zero alpha on flood-filled exterior background
	for i in total:
		if bg_mask[i] == 1:
			data[i * 4 + 3] = 0

	# 1px anti-aliased edge smoothing / defringe along alpha=0 boundary
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var idx := y * w + x
			if bg_mask[idx] == 1:
				continue
			var touches_bg := (
				bg_mask[idx - 1] == 1
				or bg_mask[idx + 1] == 1
				or bg_mask[idx - w] == 1
				or bg_mask[idx + w] == 1
			)
			if not touches_bg:
				continue
			var b := idx * 4
			var r := float(data[b]) / 255.0
			var g := float(data[b + 1]) / 255.0
			var bl := float(data[b + 2]) / 255.0
			var max_c := maxf(r, maxf(g, bl))
			var min_c := minf(r, minf(g, bl))
			var lum := 0.299 * r + 0.587 * g + 0.114 * bl
			if lum > 0.72 and (max_c - min_c) < 0.14:
				# Soften white fringe pixel and pull color slightly toward interior neighbor
				var new_alpha := clampf((0.93 - lum) / 0.22, 0.12, 0.92)
				data[b + 3] = int(round(new_alpha * 255.0))
				var sum_r := 0
				var sum_g := 0
				var sum_b := 0
				var cnt := 0
				for nb: int in [idx - 1, idx + 1, idx - w, idx + w]:
					if bg_mask[nb] == 0:
						var nb_b: int = nb * 4
						var n_lum := (float(data[nb_b]) + float(data[nb_b + 1]) + float(data[nb_b + 2])) / (3.0 * 255.0)
						if n_lum < lum:
							sum_r += data[nb_b]
							sum_g += data[nb_b + 1]
							sum_b += data[nb_b + 2]
							cnt += 1
				if cnt > 0:
					data[b] = int(lerpf(float(data[b]), float(sum_r) / float(cnt), 0.65))
					data[b + 1] = int(lerpf(float(data[b + 1]), float(sum_g) / float(cnt), 0.65))
					data[b + 2] = int(lerpf(float(data[b + 2]), float(sum_b) / float(cnt), 0.65))

	# Find tight bounding box of opaque content
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in h:
		for x in w:
			var a := data[(y * w + x) * 4 + 3]
			if a > 16:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y

	if max_x < min_x or max_y < min_y:
		push_error("Empty cutout for: " + base_name)
		return false

	var rgba_img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	var content_w := max_x - min_x + 1
	var content_h := max_y - min_y + 1
	var pad := int(round(float(maxi(content_w, content_h)) * 0.10))
	var crop_x0 := maxi(0, min_x - pad)
	var crop_y0 := maxi(0, min_y - pad)
	var crop_x1 := mini(w - 1, max_x + pad)
	var crop_y1 := mini(h - 1, max_y + pad)

	var cropped := rgba_img.get_region(Rect2i(crop_x0, crop_y0, crop_x1 - crop_x0 + 1, crop_y1 - crop_y0 + 1))
	var cw := cropped.get_width()
	var ch := cropped.get_height()
	var fit_scale := minf(512.0 / float(cw), 512.0 / float(ch))
	var dst_w := maxi(1, int(round(float(cw) * fit_scale)))
	var dst_h := maxi(1, int(round(float(ch) * fit_scale)))
	cropped.resize(dst_w, dst_h, Image.INTERPOLATE_LANCZOS)

	var canvas := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var ox := (512 - dst_w) / 2
	var oy := (512 - dst_h) / 2
	canvas.blit_rect(cropped, Rect2i(0, 0, dst_w, dst_h), Vector2i(ox, oy))

	var err := canvas.save_png(dst_path)
	if err != OK:
		push_error("Failed to save sprite PNG: " + dst_path)
		return false
	print("SPRITE OK: %s (bbox=%dx%d -> %dx%d)" % [dst_path, content_w, content_h, dst_w, dst_h])
	return true


func _is_bg_white(data: PackedByteArray, idx: int) -> bool:
	var b := idx * 4
	var r := float(data[b]) / 255.0
	var g := float(data[b + 1]) / 255.0
	var bl := float(data[b + 2]) / 255.0
	var max_c := maxf(r, maxf(g, bl))
	var min_c := minf(r, minf(g, bl))
	return r > 0.90 and g > 0.90 and bl > 0.90 and (max_c - min_c) < 0.09


func _synthesize_uncle_rad() -> bool:
	var src_path := "%s/char_bandit.png" % OUT_SPRITES_DIR
	var dst_path := "%s/char_uncle_rad.png" % OUT_SPRITES_DIR
	var img := Image.load_from_file(src_path)
	if img == null or img.is_empty():
		push_error("Failed to load Bandit sprite for Uncle Rad synthesis")
		return false

	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()

	# Shift Bandit's palette to Uncle Rad's vibrant sky-blue, warm peach-orange & cream-peach
	for y in h:
		for x in w:
			var idx := (y * w + x) * 4
			var a := data[idx + 3]
			if a < 10:
				continue
			var r := float(data[idx]) / 255.0
			var g := float(data[idx + 1]) / 255.0
			var bl := float(data[idx + 2]) / 255.0
			var max_c := maxf(r, maxf(g, bl))
			var min_c := minf(r, minf(g, bl))
			var sat := max_c - min_c

			# Keep crisp dark outlines and pupils untouched
			if max_c < 0.25:
				continue
			# Keep bright white eyes untouched (upper head region x: 160..320, y: 120..220)
			if r > 0.90 and g > 0.90 and bl > 0.90 and y < 235:
				continue

			# Belly cream patch -> soft cream-peach
			if r > 0.85 and g > 0.82 and bl > 0.72 and y >= 245 and y <= 400:
				r = clampf(r * 1.02, 0.0, 1.0)
				g = clampf(g * 0.95, 0.0, 1.0)
				bl = clampf(bl * 0.86, 0.0, 1.0)
			# Tan snout, brows, hands, feet -> warm peach-orange
			elif r > g and g > bl and sat > 0.14 and r > 0.65:
				r = clampf(r * 1.08, 0.0, 1.0)
				g = clampf(g * 0.86, 0.0, 1.0)
				bl = clampf(bl * 0.68, 0.0, 1.0)
			# Dark blue-slate cap/ears/spots -> vibrant cobalt-sky / sunset-peach accent
			elif bl >= r and max_c >= 0.25 and max_c < 0.45:
				r = 0.22
				g = 0.49
				bl = 0.80
			# Dusty medium blue fur -> vibrant Uncle Rad sky-blue (upper) / peach-stripe tail tip
			elif bl > r and max_c >= 0.45 and max_c < 0.88:
				if x > 320 and y > 350:
					# Fluffy tail tip warm peach-cream
					r = 0.96
					g = 0.75
					bl = 0.48
				else:
					r = clampf(r * 0.66, 0.0, 1.0)
					g = clampf(g * 1.08, 0.0, 1.0)
					bl = clampf(bl * 1.24, 0.0, 1.0)

			data[idx] = int(round(r * 255.0))
			data[idx + 1] = int(round(g * 255.0))
			data[idx + 2] = int(round(bl * 255.0))

	var rad_img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)

	# Draw Uncle Rad's signature wavy fluffy hair tuft on top of his head between the ears
	var outline := Color(0.11, 0.15, 0.24, 1.0)
	var tuft_sky := Color(0.45, 0.78, 0.97, 1.0)
	var tuft_peach := Color(0.97, 0.73, 0.42, 1.0)
	var lobes := [
		{"c": Vector2(214, 58), "rx": 14.0, "ry": 11.0, "col": tuft_sky},
		{"c": Vector2(231, 47), "rx": 18.0, "ry": 13.0, "col": tuft_peach},
		{"c": Vector2(249, 56), "rx": 15.0, "ry": 11.5, "col": tuft_sky},
		{"c": Vector2(230, 59), "rx": 20.0, "ry": 10.0, "col": tuft_peach},
	]
	for lobe in lobes:
		_draw_ellipse(rad_img, lobe["c"], float(lobe["rx"]) + 2.8, float(lobe["ry"]) + 2.8, outline)
	for lobe in lobes:
		_draw_ellipse(rad_img, lobe["c"], float(lobe["rx"]), float(lobe["ry"]), lobe["col"])

	var err := rad_img.save_png(dst_path)
	if err != OK:
		push_error("Failed to save Uncle Rad sprite PNG: " + dst_path)
		return false
	print("SPRITE OK (synth): %s" % dst_path)
	return true


func _draw_ellipse(img: Image, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var x0 := maxi(0, int(floor(center.x - rx)))
	var x1 := mini(img.get_width() - 1, int(ceil(center.x + rx)))
	var y0 := maxi(0, int(floor(center.y - ry)))
	var y1 := mini(img.get_height() - 1, int(ceil(center.y + ry)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) - center.x) / rx
			var dy := (float(y) - center.y) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, color)


func _verify_outputs() -> bool:
	for bg_name in BG_FILES:
		var p := "%s/%s.png" % [OUT_ART_DIR, bg_name]
		var im := Image.load_from_file(p)
		if im == null or im.get_width() != 1400 or im.get_height() != 876:
			push_error("Verify failed for background: " + p)
			return false
	var all_chars := CHAR_FILES.duplicate()
	all_chars.append("char_uncle_rad")
	for c_name in all_chars:
		var p := "%s/%s.png" % [OUT_SPRITES_DIR, c_name]
		var im := Image.load_from_file(p)
		if im == null or im.get_width() != 512 or im.get_height() != 512:
			push_error("Verify failed for sprite: " + p)
			return false
		var corner := im.get_pixel(0, 0)
		var mid := im.get_pixel(256, 256)
		if corner.a > 0.05:
			push_error("Corner not transparent for: " + p)
			return false
		if mid.a < 0.5:
			push_error("Center unexpectedly transparent for: " + p)
			return false
	print("ALL 6 BACKGROUNDS + 8 SPRITES VERIFIED!")
	return true
