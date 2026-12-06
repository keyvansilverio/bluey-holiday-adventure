extends CanvasLayer

const NAVY := Color(0.12, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91, 0.95)
const SKY_BORDER := Color(0.32, 0.68, 0.92)

var _objective_pill: PanelContainer
var _objective_title: Label
var _objective_progress_pill: PanelContainer
var _objective_progress_lbl: Label
var _objective_items_box: HBoxContainer
var _prev_done_items: Dictionary = {}

var _carrying_pill: PanelContainer
var _carrying_label: Label
var _last_carried_item: String = ""

var _char_badge_btn: Button
var _char_portrait_tex: TextureRect
var _sync_dot_ctrl: Control
var _sync_dot_color: Color = Color(0.56, 0.64, 0.72)
var _menu_btn: Button

var _sticker_hex_btn: Control
var _prompt_pill: PanelContainer
var _prompt_label: Label

var _subtitle_panel: PanelContainer
var _subtitle_portrait: TextureRect
var _speaker_pill: PanelContainer
var _speaker_name_label: Label
var _subtitle_label: Label
var _subtitle_hint_label: Label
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


func set_wonder_stars(_val: int) -> void:
	pass


func _process(delta: float) -> void:
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_subtitle_panel.visible = false
	_update_context_prompt_and_carrying()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Touch controls inside hud_overlay (fades automatically when gamepad/keyboard used)
	var touch_ctrl := Control.new()
	touch_ctrl.name = "TouchControls"
	touch_ctrl.set_script(preload("res://scripts/ui/touch_controls.gd"))
	root.add_child(touch_ctrl)

	# 1. Top-Left Soft Cream Cozy Objective Pill + Progress Pill + Subtle Carrying Badge
	var top_left_vbox := VBoxContainer.new()
	top_left_vbox.position = Vector2(26, 20)
	top_left_vbox.add_theme_constant_override("separation", 8)
	top_left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left_vbox)

	_objective_pill = PanelContainer.new()
	_objective_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_pill.add_theme_stylebox_override("panel", _make_pill_style(CREAM, SKY_BORDER, 24, 3))
	top_left_vbox.add_child(_objective_pill)

	var obj_hbox := HBoxContainer.new()
	obj_hbox.add_theme_constant_override("separation", 10)
	obj_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_pill.add_child(obj_hbox)

	var star_icon := Control.new()
	star_icon.custom_minimum_size = Vector2(32, 32)
	star_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_icon.draw.connect(func() -> void:
		_draw_star(star_icon, Vector2(16, 16), 14.0, Color(0.99, 0.83, 0.24), Color(0.75, 0.50, 0.06))
	)
	obj_hbox.add_child(star_icon)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 4)
	obj_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_hbox.add_child(obj_vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_vbox.add_child(title_row)

	_objective_title = Label.new()
	_objective_title.add_theme_font_size_override("font_size", 18)
	_objective_title.add_theme_color_override("font_color", NAVY)
	title_row.add_child(_objective_title)

	_objective_progress_pill = PanelContainer.new()
	_objective_progress_pill.visible = false
	_objective_progress_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_progress_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.32, 0.68, 0.92), Color(0.18, 0.48, 0.72), 12, 2))
	title_row.add_child(_objective_progress_pill)

	_objective_progress_lbl = Label.new()
	_objective_progress_lbl.add_theme_font_size_override("font_size", 14)
	_objective_progress_lbl.add_theme_color_override("font_color", Color.WHITE)
	_objective_progress_pill.add_child(_objective_progress_lbl)

	_objective_items_box = HBoxContainer.new()
	_objective_items_box.add_theme_constant_override("separation", 7)
	_objective_items_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_vbox.add_child(_objective_items_box)

	_carrying_pill = PanelContainer.new()
	_carrying_pill.visible = false
	_carrying_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_carrying_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carrying_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.99, 0.92, 0.68, 0.95), Color(0.84, 0.56, 0.14), 16, 2))
	top_left_vbox.add_child(_carrying_pill)

	_carrying_label = Label.new()
	_carrying_label.add_theme_font_size_override("font_size", 15)
	_carrying_label.add_theme_color_override("font_color", NAVY)
	_carrying_pill.add_child(_carrying_label)

	# 2. Top-Right Compact Character Portrait Pill + Menu/Pause Button
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -450
	top_right.offset_top = 20
	top_right.offset_right = -26
	top_right.offset_bottom = 86
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 10)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_right)

	var char_pill := PanelContainer.new()
	char_pill.add_theme_stylebox_override("panel", _make_pill_style(CREAM, Color(0.24, 0.54, 0.82), 24, 3))
	top_right.add_child(char_pill)

	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 8)
	char_pill.add_child(char_row)

	_sync_dot_ctrl = Control.new()
	_sync_dot_ctrl.custom_minimum_size = Vector2(12, 12)
	_sync_dot_ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sync_dot_ctrl.draw.connect(func() -> void:
		_sync_dot_ctrl.draw_circle(Vector2(6, 6), 4.0, _sync_dot_color)
	)
	char_row.add_child(_sync_dot_ctrl)

	_char_portrait_tex = TextureRect.new()
	_char_portrait_tex.custom_minimum_size = Vector2(40, 40)
	_char_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	char_row.add_child(_char_portrait_tex)

	_char_badge_btn = Button.new()
	_char_badge_btn.custom_minimum_size = Vector2(150, 40)
	_char_badge_btn.add_theme_font_size_override("font_size", 17)
	_style_top_btn(_char_badge_btn, Color(0.42, 0.74, 0.92), Color(0.18, 0.42, 0.68), Color.WHITE)
	_char_badge_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.open_character_select()
	)
	char_row.add_child(_char_badge_btn)

	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(96, 54)
	_menu_btn.add_theme_font_size_override("font_size", 18)
	_style_top_btn(_menu_btn, Color(0.98, 0.84, 0.34), Color(0.76, 0.56, 0.10), NAVY)
	_menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.goto_main_menu()
	)
	top_right.add_child(_menu_btn)

	# 3. Bottom-Left Dark-Navy Hexagonal Sticker Book Button
	_sticker_hex_btn = Control.new()
	_sticker_hex_btn.name = "StickerBookHexButton"
	_sticker_hex_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sticker_hex_btn.offset_left = 24
	_sticker_hex_btn.offset_top = -150
	_sticker_hex_btn.offset_right = 148
	_sticker_hex_btn.offset_bottom = -26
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

	# 4. Sleek Bottom-Center Context Interact Prompt Pill (above dialogue banner)
	_prompt_pill = PanelContainer.new()
	_prompt_pill.visible = false
	_prompt_pill.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_pill.offset_left = 470
	_prompt_pill.offset_right = -470
	_prompt_pill.offset_top = -194
	_prompt_pill.offset_bottom = -148
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.99, 0.88, 0.32, 0.96), Color(0.76, 0.50, 0.08), 22, 3))
	root.add_child(_prompt_pill)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", NAVY)
	_prompt_pill.add_child(_prompt_label)

	# 5. Warm Cream Dialogue Speech Bubble (upper-bottom-center, unobstructed)
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.visible = false
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 260
	_subtitle_panel.offset_right = -260
	_subtitle_panel.offset_top = -134
	_subtitle_panel.offset_bottom = -22
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_subtitle_panel.gui_input.connect(_on_subtitle_banner_input)
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = CREAM
	sub_sb.border_color = Color(0.28, 0.68, 0.92)
	sub_sb.set_border_width_all(4)
	sub_sb.set_corner_radius_all(26)
	sub_sb.content_margin_left = 16
	sub_sb.content_margin_right = 22
	sub_sb.content_margin_top = 10
	sub_sb.content_margin_bottom = 8
	sub_sb.shadow_color = Color(0.08, 0.20, 0.36, 0.22)
	sub_sb.shadow_size = 7
	sub_sb.shadow_offset = Vector2(0, 4)
	_subtitle_panel.add_theme_stylebox_override("panel", sub_sb)
	root.add_child(_subtitle_panel)

	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 16)
	sub_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_child(sub_hbox)

	var portrait_badge := PanelContainer.new()
	portrait_badge.custom_minimum_size = Vector2(80, 80)
	portrait_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb_sb := StyleBoxFlat.new()
	pb_sb.bg_color = Color(0.89, 0.96, 1.0)
	pb_sb.border_color = Color(0.28, 0.68, 0.92)
	pb_sb.set_border_width_all(3)
	pb_sb.set_corner_radius_all(40)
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

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 3)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_hbox.add_child(text_col)

	var top_sub_row := HBoxContainer.new()
	top_sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(top_sub_row)

	_speaker_pill = PanelContainer.new()
	_speaker_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_speaker_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.28, 0.66, 0.90), Color(0.16, 0.44, 0.70), 14, 2))
	top_sub_row.add_child(_speaker_pill)

	_speaker_name_label = Label.new()
	_speaker_name_label.add_theme_font_size_override("font_size", 15)
	_speaker_name_label.add_theme_color_override("font_color", Color.WHITE)
	_speaker_pill.add_child(_speaker_name_label)

	var hint_spacer := Control.new()
	hint_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_sub_row.add_child(hint_spacer)

	_subtitle_hint_label = Label.new()
	_subtitle_hint_label.add_theme_font_size_override("font_size", 13)
	_subtitle_hint_label.add_theme_color_override("font_color", Color(0.36, 0.50, 0.66, 0.85))
	top_sub_row.add_child(_subtitle_hint_label)

	_subtitle_label = Label.new()
	_subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	_subtitle_label.add_theme_color_override("font_color", NAVY)
	text_col.add_child(_subtitle_label)


func _on_subtitle_banner_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		_subtitle_timer = 0.0
		_subtitle_panel.visible = false
		get_viewport().set_input_as_handled()


func _update_context_prompt_and_carrying() -> void:
	var target: Node = null
	var carried := ""
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p):
			if "carried_item" in p:
				carried = str(p.carried_item)
			if p.has_method("get_nearest_interactable"):
				target = p.get_nearest_interactable()
			break

	if carried != _last_carried_item or (not carried.is_empty() and not _carrying_pill.visible):
		_last_carried_item = carried
		if carried.is_empty():
			_carrying_pill.visible = false
		else:
			_carrying_label.text = GameState.tr_text(
				"Carregando: %s" % _carried_item_name(carried, true),
				"Carrying: %s" % _carried_item_name(carried, false)
			)
			_carrying_pill.visible = true

	if not is_instance_valid(target):
		_prompt_pill.visible = false
		return

	var p_pt := str(target.prompt_pt) if "prompt_pt" in target else ""
	var p_en := str(target.prompt_en) if "prompt_en" in target else ""
	var txt := GameState.tr_text(p_pt, p_en).strip_edges()
	if txt.is_empty():
		var kind := str(target.action_kind) if "action_kind" in target else "use"
		match kind:
			"talk": txt = GameState.tr_text("Falar", "Talk")
			"pickup": txt = GameState.tr_text("Pegar", "Pick up")
			"push": txt = GameState.tr_text("Empurrar", "Push")
			"play": txt = GameState.tr_text("Brincar", "Play")
			_: txt = GameState.tr_text("Usar", "Use")

	_prompt_label.text = txt
	_prompt_pill.visible = true


func _carried_item_name(kind: String, pt: bool) -> String:
	match kind:
		"plush_monkey": return "Macaquinho" if pt else "Monkey Plush"
		"plush_turtle": return "Tartaruguinha" if pt else "Turtle Plush"
		"plush_penguin": return "Pinguim" if pt else "Penguin Plush"
		"plush_elephant": return "Elefantinho" if pt else "Elephant Plush"
		"strawberry": return "Morango" if pt else "Strawberry"
		"ducky": return "Patinho" if pt else "Rubber Ducky"
		"flower": return "Flor" if pt else "Flower"
		"xylophone": return "Xilofone Mágico" if pt else "Magic Xylophone"
		"rubbish": return "Lixo" if pt else "Rubbish"
		_: return "Item" if pt else "Item"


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
	if not _last_carried_item.is_empty():
		_carrying_label.text = GameState.tr_text(
			"Carregando: %s" % _carried_item_name(_last_carried_item, true),
			"Carrying: %s" % _carried_item_name(_last_carried_item, false)
		)
	if _subtitle_panel.visible:
		_speaker_name_label.text = _last_sub_speaker
		_subtitle_label.text = GameState.tr_text(_last_sub_pt, _last_sub_en)
		_subtitle_hint_label.text = GameState.tr_text("Toque para fechar", "Tap to close")


func _refresh_objective(obj: Dictionary) -> void:
	for ch in _objective_items_box.get_children():
		ch.queue_free()

	var t_pt := str(obj.get("title_pt", ""))
	var t_en := str(obj.get("title_en", ""))
	var items: Array = obj.get("items", [])

	if t_pt.is_empty() and t_en.is_empty() and items.is_empty():
		_objective_title.text = GameState.tr_text("Explore a Casa dos Heeler!", "Explore Heeler House!")
		_objective_progress_pill.visible = false
		_objective_items_box.visible = false
		_prev_done_items.clear()
		return

	_objective_title.text = GameState.tr_text(t_pt, t_en)
	_objective_items_box.visible = not items.is_empty()
	_objective_progress_pill.visible = not items.is_empty()

	var done_count := 0
	for item in items:
		if not (item is Dictionary):
			continue
		var item_id := str(item.get("id", ""))
		var icon_name := str(item.get("icon", "star"))
		var done := bool(item.get("done", false))
		if done:
			done_count += 1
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
			badge.scale = Vector2(1.45, 1.45)
			var pop_tw := badge.create_tween()
			pop_tw.tween_property(badge, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if not items.is_empty():
		_objective_progress_lbl.text = "%d/%d" % [done_count, items.size()]


func _draw_objective_item_badge(c: Control, icon_name: String, done: bool) -> void:
	var center := Vector2(18, 18)
	var bg := Color(0.97, 0.98, 1.0) if not done else Color(0.84, 0.97, 0.86)
	var border := Color(0.22, 0.45, 0.72) if not done else Color(0.20, 0.65, 0.28)
	c.draw_circle(center, 16.0, border)
	c.draw_circle(center, 13.5, bg)

	match icon_name:
		"lion":
			c.draw_circle(center, 10.0, Color(0.76, 0.40, 0.12))
			c.draw_circle(center, 6.8, Color(0.95, 0.68, 0.24))
			c.draw_circle(center + Vector2(-2.2, -1.5), 1.3, NAVY)
			c.draw_circle(center + Vector2(2.2, -1.5), 1.3, NAVY)
		"penguin":
			c.draw_circle(center, 9.0, Color(0.18, 0.32, 0.50))
			c.draw_circle(center + Vector2(0, 2.2), 5.8, Color.WHITE)
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-2.8, 0),
				center + Vector2(2.8, 0),
				center + Vector2(0, 4.2),
			]), Color(0.96, 0.56, 0.16))
		"monkey":
			c.draw_circle(center + Vector2(-8.0, -1), 3.2, Color(0.58, 0.34, 0.18))
			c.draw_circle(center + Vector2(8.0, -1), 3.2, Color(0.58, 0.34, 0.18))
			c.draw_circle(center, 8.0, Color(0.58, 0.34, 0.18))
			c.draw_circle(center + Vector2(0, 2.2), 5.2, Color(0.92, 0.76, 0.54))
		"spider":
			var leg_col := Color(0.32, 0.22, 0.44)
			for side in [-1.0, 1.0]:
				for row in [-3.0, 0.0, 3.0]:
					c.draw_line(center + Vector2(side * 4.0, row), center + Vector2(side * 10.0, row + 2.0), leg_col, 1.8)
			c.draw_circle(center, 6.0, Color(0.42, 0.30, 0.56))
		"duck":
			c.draw_circle(center + Vector2(-1, 3), 7.0, Color(0.98, 0.82, 0.18))
			c.draw_circle(center + Vector2(2, -4), 4.8, Color(0.98, 0.82, 0.18))
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(5.5, -5),
				center + Vector2(11, -3.5),
				center + Vector2(5.5, -1.5),
			]), Color(0.95, 0.52, 0.14))
		"balloon":
			c.draw_line(center + Vector2(0, 6), center + Vector2(2, 11), Color(0.65, 0.65, 0.70), 1.8)
			c.draw_circle(center + Vector2(0, -1), 8.0, Color(0.93, 0.24, 0.22))
		"box":
			c.draw_rect(Rect2(center.x - 7.5, center.y - 6.5, 15, 13), Color(0.92, 0.36, 0.44))
			c.draw_rect(Rect2(center.x - 7.5, center.y - 2, 15, 3.5), Color(0.99, 0.96, 0.90))
		"pram":
			c.draw_arc(center + Vector2(0, 1), 7.5, PI, TAU, 12, Color(0.28, 0.48, 0.68), 3.0)
			c.draw_rect(Rect2(center.x - 7.5, center.y + 1, 15, 4.5), Color(0.36, 0.58, 0.78))
			c.draw_circle(center + Vector2(-4.5, 7.5), 2.2, NAVY)
			c.draw_circle(center + Vector2(4.5, 7.5), 2.2, NAVY)
		"hat":
			c.draw_rect(Rect2(center.x - 9.5, center.y + 2, 19, 3.5), Color(0.94, 0.54, 0.70))
			c.draw_circle(center + Vector2(0, -1), 6.0, Color(0.94, 0.54, 0.70))
		"flower":
			for a in 5:
				var ang := deg_to_rad(72.0 * float(a))
				c.draw_circle(center + Vector2(cos(ang), sin(ang)) * 4.8, 3.8, Color(0.96, 0.44, 0.66))
			c.draw_circle(center, 3.5, Color(0.99, 0.85, 0.22))
		"trash":
			c.draw_rect(Rect2(center.x - 5.5, center.y - 4.5, 11, 12), Color(0.38, 0.70, 0.44))
			c.draw_rect(Rect2(center.x - 7.5, center.y - 7.5, 15, 2.8), Color(0.24, 0.52, 0.30))
		"xylophone":
			var bars := [Color(0.94, 0.30, 0.28), Color(0.98, 0.80, 0.22), Color(0.40, 0.78, 0.38), Color(0.30, 0.68, 0.92)]
			for b in bars.size():
				c.draw_rect(Rect2(center.x - 7.5 + float(b) * 4.0, center.y - 6.5 + float(b) * 0.8, 3.0, 13 - float(b) * 1.5), bars[b])
		"photo":
			c.draw_rect(Rect2(center.x - 6.5, center.y - 7.5, 13, 15), Color.WHITE)
			c.draw_rect(Rect2(center.x - 4.5, center.y - 5.5, 9, 8.5), Color(0.36, 0.70, 0.92))
		_:
			_draw_star(c, center, 9.0, Color(0.99, 0.82, 0.24), Color(0.75, 0.50, 0.08))

	if done:
		c.draw_circle(center + Vector2(9.5, 9.5), 8.0, Color(0.18, 0.72, 0.30))
		c.draw_polyline(PackedVector2Array([
			center + Vector2(5.5, 9.5),
			center + Vector2(8.5, 13.0),
			center + Vector2(14.0, 6.0),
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
		var rad := (radius - 2.0) if i % 2 == 0 else (inner - 1.2)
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
			_sync_dot_color = Color(0.22, 0.78, 0.36)
		"syncing":
			_sync_dot_color = Color(0.95, 0.72, 0.18)
		"error":
			_sync_dot_color = Color(0.90, 0.26, 0.24)
		_:
			_sync_dot_color = Color(0.56, 0.64, 0.72)
	if is_instance_valid(_sync_dot_ctrl):
		_sync_dot_ctrl.queue_redraw()


func _on_subtitle_requested(speaker: String, text_pt: String, text_en: String, duration: float) -> void:
	_last_sub_speaker = speaker
	_last_sub_pt = text_pt
	_last_sub_en = text_en

	_speaker_name_label.text = speaker
	_subtitle_label.text = GameState.tr_text(text_pt, text_en)
	_subtitle_hint_label.text = GameState.tr_text("Toque para fechar", "Tap to close")

	var pill_col := _speaker_accent_color(speaker)
	_speaker_pill.add_theme_stylebox_override("panel", _make_pill_style(pill_col, pill_col.darkened(0.28), 14, 2))

	var sprite_path := _resolve_speaker_sprite_path(speaker)
	if ResourceLoader.exists(sprite_path):
		_subtitle_portrait.texture = load(sprite_path) as Texture2D

	_subtitle_panel.visible = true
	_subtitle_panel.modulate.a = 0.0
	_subtitle_panel.offset_top = -110
	_subtitle_panel.offset_bottom = 2
	if is_instance_valid(_subtitle_tween):
		_subtitle_tween.kill()
	_subtitle_tween = _subtitle_panel.create_tween().set_parallel(true)
	_subtitle_tween.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.18)
	_subtitle_tween.tween_property(_subtitle_panel, "offset_top", -134.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_subtitle_tween.tween_property(_subtitle_panel, "offset_bottom", -22.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_subtitle_timer = maxf(duration, 2.0)


func _speaker_accent_color(speaker: String) -> Color:
	var key := speaker.strip_edges().to_lower()
	if key.contains("bingo"):
		return Color(0.90, 0.56, 0.24)
	if key.contains("chilli") or key.contains("mãe") or key.contains("mae") or key.contains("mum") or key.contains("mom"):
		return Color(0.82, 0.48, 0.26)
	if key.contains("muffin"):
		return Color(0.86, 0.40, 0.64)
	if key.contains("rad"):
		return Color(0.32, 0.68, 0.88)
	if key.contains("mort") or key.contains("granddad") or key.contains("vovô") or key.contains("vovo"):
		return Color(0.46, 0.68, 0.40)
	if key.contains("chattermax"):
		return Color(0.76, 0.30, 0.68)
	if key.contains("bandit") or key.contains("pai") or key.contains("dad") or key.contains("stripe"):
		return Color(0.24, 0.50, 0.78)
	return Color(0.28, 0.66, 0.90)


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
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0.06, 0.16, 0.28, 0.20)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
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
