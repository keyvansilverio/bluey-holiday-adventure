extends CanvasLayer

const NAVY := Color(0.12, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91, 0.95)

var _objective_pill: PanelContainer
var _objective_title: Label
var _objective_items_box: HBoxContainer
var _prev_done_items: Dictionary = {}

var _char_badge_btn: Button
var _char_portrait_tex: TextureRect
var _sync_dot: ColorRect
var _sync_lbl: Label
var _menu_btn: Button

var _sticker_hex_btn: Control
var _subtitle_panel: PanelContainer
var _subtitle_portrait: TextureRect
var _subtitle_label: Label
var _subtitle_timer: float = 0.0
var _subtitle_tween: Tween
var _last_sub_speaker: String = ""
var _last_sub_pt: String = ""
var _last_sub_en: String = ""

var _hex_hover: bool = false


func _ready() -> void:
	layer = 20
	_build_ui()
	_connect_signals()
	_refresh_objective(GameState.current_objective)
	_refresh_character_badge(GameState.active_character)
	_refresh_sync_badge(SaveSync.sync_status)


func _exit_tree() -> void:
	if is_instance_valid(_subtitle_tween):
		_subtitle_tween.kill()
		_subtitle_tween = null
	if GameState.objective_updated.is_connected(_refresh_objective):
		GameState.objective_updated.disconnect(_refresh_objective)
	if GameState.active_character_changed.is_connected(_refresh_character_badge):
		GameState.active_character_changed.disconnect(_refresh_character_badge)
	if GameState.subtitle_requested.is_connected(_on_subtitle_requested):
		GameState.subtitle_requested.disconnect(_on_subtitle_requested)
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	if SaveSync.sync_status_changed.is_connected(_refresh_sync_badge):
		SaveSync.sync_status_changed.disconnect(_refresh_sync_badge)


func _process(delta: float) -> void:
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_subtitle_panel.visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Touch controls inside hud_overlay (fades automatically when gamepad used)
	var touch_ctrl := Control.new()
	touch_ctrl.name = "TouchControls"
	touch_ctrl.set_script(preload("res://scripts/ui/touch_controls.gd"))
	root.add_child(touch_ctrl)

	# 1. Top-Left Rounded Objective Pill
	_objective_pill = PanelContainer.new()
	_objective_pill.position = Vector2(26, 22)
	_objective_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.32, 0.58, 0.88, 0.94), Color(0.98, 0.87, 0.42), 26, 4))
	root.add_child(_objective_pill)

	var obj_hbox := HBoxContainer.new()
	obj_hbox.add_theme_constant_override("separation", 12)
	obj_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_pill.add_child(obj_hbox)

	var star_icon := Control.new()
	star_icon.custom_minimum_size = Vector2(36, 36)
	star_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_icon.draw.connect(func() -> void:
		_draw_star(star_icon, Vector2(18, 18), 16.0, Color(0.99, 0.83, 0.24), Color(0.75, 0.50, 0.06))
	)
	obj_hbox.add_child(star_icon)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 4)
	obj_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_hbox.add_child(obj_vbox)

	_objective_title = Label.new()
	_objective_title.add_theme_font_size_override("font_size", 18)
	_objective_title.add_theme_color_override("font_color", Color.WHITE)
	_objective_title.add_theme_color_override("font_outline_color", NAVY)
	_objective_title.add_theme_constant_override("outline_size", 4)
	obj_vbox.add_child(_objective_title)

	_objective_items_box = HBoxContainer.new()
	_objective_items_box.add_theme_constant_override("separation", 8)
	_objective_items_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_vbox.add_child(_objective_items_box)

	# 2. Top-Right Active Character Portrait Badge + Switch Button + OCI Sync Dot + Menu
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -560
	top_right.offset_top = 22
	top_right.offset_right = -26
	top_right.offset_bottom = 88
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 10)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_right)

	var sync_pill := PanelContainer.new()
	sync_pill.add_theme_stylebox_override("panel", _make_pill_style(CREAM, Color(0.55, 0.72, 0.88), 18, 3))
	top_right.add_child(sync_pill)

	var sync_row := HBoxContainer.new()
	sync_row.add_theme_constant_override("separation", 7)
	sync_pill.add_child(sync_row)

	_sync_dot = ColorRect.new()
	_sync_dot.custom_minimum_size = Vector2(12, 12)
	_sync_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync_row.add_child(_sync_dot)

	_sync_lbl = Label.new()
	_sync_lbl.add_theme_font_size_override("font_size", 15)
	_sync_lbl.add_theme_color_override("font_color", NAVY)
	sync_row.add_child(_sync_lbl)

	var char_pill := PanelContainer.new()
	char_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.99, 0.97, 0.91, 0.96), Color(0.24, 0.54, 0.82), 24, 3))
	top_right.add_child(char_pill)

	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 8)
	char_pill.add_child(char_row)

	_char_portrait_tex = TextureRect.new()
	_char_portrait_tex.custom_minimum_size = Vector2(40, 40)
	_char_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	char_row.add_child(_char_portrait_tex)

	_char_badge_btn = Button.new()
	_char_badge_btn.custom_minimum_size = Vector2(150, 42)
	_char_badge_btn.add_theme_font_size_override("font_size", 18)
	_style_top_btn(_char_badge_btn, Color(0.42, 0.74, 0.92), Color(0.18, 0.42, 0.68), Color.WHITE)
	_char_badge_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.cycle_character()
	)
	char_row.add_child(_char_badge_btn)

	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(98, 56)
	_menu_btn.add_theme_font_size_override("font_size", 18)
	_style_top_btn(_menu_btn, Color(0.98, 0.84, 0.34), Color(0.76, 0.56, 0.10), NAVY)
	_menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.goto_main_menu()
	)
	top_right.add_child(_menu_btn)

	# 3. Bottom-Left Dark-Blue Hexagonal Sticker Book Button
	_sticker_hex_btn = Control.new()
	_sticker_hex_btn.name = "StickerBookHexButton"
	_sticker_hex_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sticker_hex_btn.offset_left = 24
	_sticker_hex_btn.offset_top = -152
	_sticker_hex_btn.offset_right = 152
	_sticker_hex_btn.offset_bottom = -24
	_sticker_hex_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_sticker_hex_btn.draw.connect(_on_draw_sticker_hex)
	_sticker_hex_btn.gui_input.connect(_on_sticker_hex_input)
	_sticker_hex_btn.mouse_entered.connect(func() -> void:
		_hex_hover = true
		_sticker_hex_btn.queue_redraw()
	)
	_sticker_hex_btn.mouse_exited.connect(func() -> void:
		_hex_hover = false
		_sticker_hex_btn.queue_redraw()
	)
	root.add_child(_sticker_hex_btn)

	# 4. Bottom Dark Translucent Subtitle Bar with Illustrated Character Portrait Badge
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.visible = false
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 250
	_subtitle_panel.offset_right = -250
	_subtitle_panel.offset_top = -112
	_subtitle_panel.offset_bottom = -22
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = Color(0.08, 0.12, 0.18, 0.86)
	sub_sb.border_color = Color(0.98, 0.87, 0.42, 0.72)
	sub_sb.set_border_width_all(3)
	sub_sb.set_corner_radius_all(22)
	sub_sb.content_margin_left = 16
	sub_sb.content_margin_right = 22
	sub_sb.content_margin_top = 8
	sub_sb.content_margin_bottom = 8
	_subtitle_panel.add_theme_stylebox_override("panel", sub_sb)
	root.add_child(_subtitle_panel)

	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 16)
	sub_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_child(sub_hbox)

	var portrait_badge := PanelContainer.new()
	portrait_badge.custom_minimum_size = Vector2(68, 68)
	portrait_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb_sb := StyleBoxFlat.new()
	pb_sb.bg_color = CREAM
	pb_sb.border_color = Color(0.32, 0.72, 0.94)
	pb_sb.set_border_width_all(3)
	pb_sb.set_corner_radius_all(34)
	pb_sb.content_margin_left = 6
	pb_sb.content_margin_right = 6
	pb_sb.content_margin_top = 6
	pb_sb.content_margin_bottom = 6
	portrait_badge.add_theme_stylebox_override("panel", pb_sb)
	sub_hbox.add_child(portrait_badge)

	_subtitle_portrait = TextureRect.new()
	_subtitle_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_subtitle_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_subtitle_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_subtitle_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_badge.add_child(_subtitle_portrait)

	_subtitle_label = Label.new()
	_subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", Color.WHITE)
	sub_hbox.add_child(_subtitle_label)


func _on_draw_sticker_hex() -> void:
	if not is_instance_valid(_sticker_hex_btn):
		return
	var c := _sticker_hex_btn
	var center := c.size * 0.5
	var r := minf(c.size.x, c.size.y) * 0.45

	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	for i in 6:
		var ang := deg_to_rad(60.0 * float(i) - 30.0)
		outer_pts.append(center + Vector2(cos(ang), sin(ang)) * (r + 5.0))
		inner_pts.append(center + Vector2(cos(ang), sin(ang)) * r)

	var sh_pts := PackedVector2Array()
	for p in outer_pts:
		sh_pts.append(p + Vector2(0, 4))
	c.draw_colored_polygon(sh_pts, Color(0.05, 0.10, 0.20, 0.35))

	var border_col := Color(0.50, 0.72, 0.96) if _hex_hover else Color(0.32, 0.54, 0.85)
	var fill_col := Color(0.20, 0.34, 0.64) if _hex_hover else Color(0.14, 0.26, 0.52)
	c.draw_colored_polygon(outer_pts, border_col)
	c.draw_colored_polygon(inner_pts, fill_col)

	c.draw_rect(Rect2(center.x - 22, center.y - 16, 20, 30), Color(0.99, 0.97, 0.90))
	c.draw_rect(Rect2(center.x + 2, center.y - 16, 20, 30), Color(0.95, 0.92, 0.83))
	c.draw_line(center + Vector2(0, -16), center + Vector2(0, 14), Color(0.45, 0.58, 0.78), 2.5)
	c.draw_circle(center + Vector2(-11, -3), 5.0, Color(0.94, 0.34, 0.32))
	c.draw_circle(center + Vector2(12, 2), 4.5, Color(0.97, 0.80, 0.25))


func _on_sticker_hex_input(event: InputEvent) -> void:
	var clicked := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked = true
	elif event is InputEventScreenTouch and event.pressed:
		clicked = true
	if clicked:
		AudioManager.play_sfx("ui_click")
		SceneRouter.open_sticker_book()
		get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	GameState.objective_updated.connect(_refresh_objective)
	GameState.active_character_changed.connect(_refresh_character_badge)
	GameState.subtitle_requested.connect(_on_subtitle_requested)
	GameState.language_changed.connect(_on_language_changed)
	SaveSync.sync_status_changed.connect(_refresh_sync_badge)


func _on_language_changed(_lang: String) -> void:
	_refresh_objective(GameState.current_objective)
	_refresh_character_badge(GameState.active_character)
	_refresh_sync_badge(SaveSync.sync_status)
	if _subtitle_panel.visible:
		_subtitle_label.text = "%s: %s" % [_last_sub_speaker, GameState.tr_text(_last_sub_pt, _last_sub_en)]


func _refresh_objective(obj: Dictionary) -> void:
	for ch in _objective_items_box.get_children():
		ch.queue_free()

	var t_pt := str(obj.get("title_pt", ""))
	var t_en := str(obj.get("title_en", ""))
	var items: Array = obj.get("items", [])

	if t_pt.is_empty() and t_en.is_empty() and items.is_empty():
		_objective_title.text = GameState.tr_text("Explore a Casa dos Heeler!", "Explore Heeler House!")
		_objective_items_box.visible = false
		_prev_done_items.clear()
		return

	_objective_title.text = GameState.tr_text(t_pt, t_en)
	_objective_items_box.visible = not items.is_empty()

	for item in items:
		if not (item is Dictionary):
			continue
		var item_id := str(item.get("id", ""))
		var icon_name := str(item.get("icon", "star"))
		var done := bool(item.get("done", false))
		var just_completed := done and not bool(_prev_done_items.get(item_id, false))
		_prev_done_items[item_id] = done

		var badge := Control.new()
		badge.custom_minimum_size = Vector2(36, 36)
		badge.pivot_offset = Vector2(18, 18)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.draw.connect(func() -> void:
			_draw_objective_item_badge(badge, icon_name, done)
		)
		_objective_items_box.add_child(badge)

		if just_completed:
			badge.scale = Vector2(1.42, 1.42)
			var pop_tw := badge.create_tween()
			pop_tw.tween_property(badge, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_objective_item_badge(c: Control, icon_name: String, done: bool) -> void:
	var center := Vector2(18, 18)
	var bg := Color(0.95, 0.98, 1.0) if not done else Color(0.80, 0.96, 0.82)
	var border := Color(0.22, 0.45, 0.72) if not done else Color(0.20, 0.65, 0.28)
	c.draw_circle(center, 16.0, border)
	c.draw_circle(center, 13.5, bg)

	var col := Color(0.90, 0.52, 0.18)
	match icon_name:
		"lion": col = Color(0.88, 0.54, 0.18)
		"penguin": col = Color(0.18, 0.34, 0.52)
		"monkey": col = Color(0.62, 0.38, 0.20)
		"spider": col = Color(0.36, 0.28, 0.48)
		"duck": col = Color(0.96, 0.80, 0.18)
		"balloon": col = Color(0.93, 0.24, 0.22)
		"box": col = Color(0.88, 0.38, 0.48)
		"pram": col = Color(0.38, 0.52, 0.66)
		"photo": col = Color(0.36, 0.68, 0.88)
		_: col = Color(0.95, 0.72, 0.20)

	c.draw_circle(center, 7.5, col)

	if done:
		c.draw_circle(center + Vector2(10, 10), 8.0, Color(0.18, 0.72, 0.30))
		c.draw_polyline(PackedVector2Array([
			center + Vector2(6, 10),
			center + Vector2(9, 13),
			center + Vector2(14, 7),
		]), Color.WHITE, 2.5)


func _draw_star(c: Control, center: Vector2, radius: float, fill: Color, border: Color) -> void:
	var pts := PackedVector2Array()
	var inner := radius * 0.46
	for i in 10:
		var ang := deg_to_rad(36.0 * float(i) - 90.0)
		var rad := radius if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	c.draw_colored_polygon(pts, border)
	var pts_in := PackedVector2Array()
	for i in 10:
		var ang := deg_to_rad(36.0 * float(i) - 90.0)
		var rad := (radius - 2.5) if i % 2 == 0 else (inner - 1.5)
		pts_in.append(center + Vector2(cos(ang), sin(ang)) * rad)
	c.draw_colored_polygon(pts_in, fill)


func _refresh_character_badge(char_id: String) -> void:
	var display_name := char_id.capitalize()
	var col := Color(0.42, 0.73, 0.91)
	var border := Color(0.20, 0.44, 0.68)
	match char_id:
		"bingo":
			col = Color(0.90, 0.58, 0.27)
			border = Color(0.61, 0.31, 0.12)
		"bandit":
			col = Color(0.38, 0.63, 0.82)
			border = Color(0.16, 0.26, 0.42)
		"chilli":
			col = Color(0.83, 0.52, 0.29)
			border = Color(0.49, 0.25, 0.11)

	var tex_path := _resolve_speaker_sprite_path(char_id)
	if ResourceLoader.exists(tex_path):
		_char_portrait_tex.texture = load(tex_path) as Texture2D

	_char_badge_btn.text = GameState.tr_text("%s • Trocar" % display_name, "%s • Switch" % display_name)
	_style_top_btn(_char_badge_btn, col, border, Color.WHITE)
	_menu_btn.text = "Menu"


func _refresh_sync_badge(status: String) -> void:
	match status:
		"synced":
			_sync_dot.color = Color(0.22, 0.78, 0.36)
			_sync_lbl.text = "OCI Synced"
		"syncing":
			_sync_dot.color = Color(0.95, 0.72, 0.18)
			_sync_lbl.text = "Syncing..."
		"error":
			_sync_dot.color = Color(0.90, 0.26, 0.24)
			_sync_lbl.text = "Sync Err"
		_:
			_sync_dot.color = Color(0.56, 0.64, 0.72)
			_sync_lbl.text = "Offline"


func _on_subtitle_requested(speaker: String, text_pt: String, text_en: String, duration: float) -> void:
	_last_sub_speaker = speaker
	_last_sub_pt = text_pt
	_last_sub_en = text_en
	_subtitle_label.text = "%s: %s" % [speaker, GameState.tr_text(text_pt, text_en)]

	var sprite_path := _resolve_speaker_sprite_path(speaker)
	if ResourceLoader.exists(sprite_path):
		_subtitle_portrait.texture = load(sprite_path) as Texture2D

	_subtitle_panel.visible = true
	_subtitle_panel.modulate.a = 0.0
	_subtitle_panel.offset_top = -94
	_subtitle_panel.offset_bottom = -4
	if is_instance_valid(_subtitle_tween):
		_subtitle_tween.kill()
	_subtitle_tween = _subtitle_panel.create_tween().set_parallel(true)
	_subtitle_tween.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.20)
	_subtitle_tween.tween_property(_subtitle_panel, "offset_top", -112.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_subtitle_tween.tween_property(_subtitle_panel, "offset_bottom", -22.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_subtitle_timer = maxf(duration, 1.8)


func _resolve_speaker_sprite_path(speaker: String) -> String:
	var key := speaker.strip_edges().to_lower()
	if key.contains("bingo"):
		return "res://assets/sprites/char_bingo.png"
	if key.contains("chilli") or key.contains("mãe") or key.contains("mae") or key.contains("mum") or key.contains("mom"):
		return "res://assets/sprites/char_chilli.png"
	if key.contains("muffin"):
		return "res://assets/sprites/char_muffin.png"
	if key.contains("rad"):
		return "res://assets/sprites/char_uncle_rad.png"
	if key.contains("mort") or key.contains("granddad") or key.contains("vovô") or key.contains("vovo"):
		return "res://assets/sprites/char_granddad.png"
	if key.contains("chattermax"):
		return "res://assets/sprites/char_chattermax.png"
	if key.contains("bandit") or key.contains("pai") or key.contains("dad") or key.contains("stripe"):
		return "res://assets/sprites/char_bandit.png"
	return "res://assets/sprites/char_bluey.png"


func _make_pill_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0.06, 0.16, 0.28, 0.22)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _style_top_btn(btn: Button, bg: Color, border: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.border_width_bottom = 5
	normal.set_corner_radius_all(18)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", text_col)
