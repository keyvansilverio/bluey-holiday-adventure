extends Control

const NAVY := Color(0.11, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91)
const GOLD := Color(0.99, 0.82, 0.22)

const HAT_DEFS := [
	{"id": "none", "pt": "Sem Chapéu", "en": "No Hat", "col": Color(0.75, 0.80, 0.86)},
	{"id": "princess_tiara", "pt": "Coroa", "en": "Tiara", "col": Color(0.97, 0.82, 0.27)},
	{"id": "floral_hat", "pt": "Floral", "en": "Floral", "col": Color(0.95, 0.55, 0.70)},
	{"id": "wizard_cone", "pt": "Mago", "en": "Wizard", "col": Color(0.48, 0.39, 0.85)},
	{"id": "camo_hat", "pt": "Camuflado", "en": "Camo", "col": Color(0.36, 0.62, 0.38)},
	{"id": "bonnet", "pt": "Touca", "en": "Bonnet", "col": Color(0.62, 0.85, 0.96)},
]

var _selected_id: String = "bluey"
var _anim_time: float = 0.0
var _open_cooldown: float = 0.15

var _title_label: Label
var _close_btn: Button
var _confirm_btn: Button
var _hat_heading: Label

var _cards: Dictionary = {} # char_id -> {panel, visual, pedestal, viewport, select_btn, badge_lbl, trait_lbl, stats_box}
var _hat_buttons: Dictionary = {} # hat_id -> Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_selected_id = GameState.active_character
	if not GameState.CHARACTER_PROFILES.has(_selected_id):
		_selected_id = "bluey"

	_build_ui()
	_refresh_selection_ui()
	GameState.language_changed.connect(_on_language_changed)


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	for ch_id in _cards.keys():
		var info: Dictionary = _cards[ch_id]
		var sv: SubViewport = info.get("viewport")
		if is_instance_valid(sv):
			sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for child in sv.get_children():
				child.queue_free()
	_cards.clear()
	_hat_buttons.clear()


func _on_language_changed(_lang: String) -> void:
	_refresh_selection_ui()


func _process(delta: float) -> void:
	_anim_time += delta
	if _open_cooldown > 0.0:
		_open_cooldown -= delta

	for ch_id in _cards.keys():
		var info: Dictionary = _cards[ch_id]
		var vis: CharacterVisual = info.get("visual")
		var ped: Node3D = info.get("pedestal")
		var is_sel: bool = (ch_id == _selected_id)
		if is_instance_valid(vis):
			vis.update_motion(0.0, true, true, delta)
		if is_instance_valid(ped):
			if is_sel:
				ped.rotation.y += delta * 0.95
			else:
				ped.rotation.y = lerp_angle(ped.rotation.y, sin(_anim_time * 1.1) * 0.20, clampf(delta * 5.0, 0.0, 1.0))


func _input(event: InputEvent) -> void:
	if _open_cooldown > 0.0:
		return
	if event.is_action_pressed("open_sticker_book") or event.is_action_pressed("switch_char"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_click")
		SceneRouter.close_character_select()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.18, 0.34, 0.80)
	add_child(backdrop)

	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 36)
	outer.add_theme_constant_override("margin_right", 36)
	outer.add_theme_constant_override("margin_top", 24)
	outer.add_theme_constant_override("margin_bottom", 24)
	add_child(outer)

	var main_panel := PanelContainer.new()
	main_panel.add_theme_stylebox_override("panel", _make_panel_style(CREAM, Color(0.24, 0.56, 0.86), 28, 5))
	outer.add_child(main_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	main_panel.add_child(root_vbox)

	# Top Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 32)
	_title_label.add_theme_color_override("font_color", NAVY)
	header.add_child(_title_label)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(120, 48)
	_close_btn.add_theme_font_size_override("font_size", 18)
	_style_btn(_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE, 16)
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.close_character_select()
	)
	header.add_child(_close_btn)

	# 4 Character Cards with live 3D SubViewport pedestals
	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 16)
	root_vbox.add_child(cards_row)

	for ch_id in ["bluey", "bingo", "bandit", "chilli"]:
		var card_info := _create_character_card(ch_id)
		cards_row.add_child(card_info["panel"])
		_cards[ch_id] = card_info

	# Quick 3D Hat Selector Row
	var hat_bar := PanelContainer.new()
	hat_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.94, 0.96, 0.99), Color(0.74, 0.84, 0.94), 18, 2))
	root_vbox.add_child(hat_bar)

	var hat_hbox := HBoxContainer.new()
	hat_hbox.add_theme_constant_override("separation", 10)
	hat_bar.add_child(hat_hbox)

	_hat_heading = Label.new()
	_hat_heading.custom_minimum_size = Vector2(160, 0)
	_hat_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hat_heading.add_theme_font_size_override("font_size", 18)
	_hat_heading.add_theme_color_override("font_color", NAVY)
	hat_hbox.add_child(_hat_heading)

	for hdef in HAT_DEFS:
		var hid: String = hdef["id"]
		var hbtn := Button.new()
		hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbtn.custom_minimum_size = Vector2(0, 44)
		hbtn.add_theme_font_size_override("font_size", 15)
		hbtn.pressed.connect(_on_hat_pressed.bind(hid))
		hat_hbox.add_child(hbtn)
		_hat_buttons[hid] = hbtn

	# Sunny Confirm Button
	var confirm_row := HBoxContainer.new()
	confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(confirm_row)

	_confirm_btn = Button.new()
	_confirm_btn.custom_minimum_size = Vector2(460, 68)
	_confirm_btn.add_theme_font_size_override("font_size", 26)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	confirm_row.add_child(_confirm_btn)


func _create_character_card(char_id: String) -> Dictionary:
	var prof: Dictionary = GameState.CHARACTER_PROFILES.get(char_id, {})
	var accent: Color = prof.get("color", Color(0.28, 0.56, 0.88))

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color.WHITE, accent, 22, 4))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# Name + Active Star row
	var top := HBoxContainer.new()
	vbox.add_child(top)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text = str(prof.get("name_pt", char_id.capitalize()))
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", NAVY)
	top.add_child(name_lbl)

	var badge_lbl := Label.new()
	badge_lbl.text = "★"
	badge_lbl.add_theme_font_size_override("font_size", 24)
	badge_lbl.add_theme_color_override("font_color", GOLD)
	top.add_child(badge_lbl)

	# Live 3D SubViewportContainer -> SubViewport -> Pedestal + CharacterVisual
	var sv_frame := PanelContainer.new()
	sv_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv_frame.add_theme_stylebox_override("panel", _make_panel_style(accent.lightened(0.68), accent.lightened(0.25), 16, 2))
	vbox.add_child(sv_frame)

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv_frame.add_child(svc)

	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.size = Vector2i(260, 260)
	svc.add_child(sv)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 1.0)
	env.ambient_light_energy = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30.0, 26.0, 0.0)
	light.light_energy = 1.25
	sv.add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.22, 3.85)
	cam.fov = 33.0
	cam.look_at_from_position(cam.position, Vector3(0.0, 0.92, 0.0), Vector3.UP)
	sv.add_child(cam)

	var pedestal := Node3D.new()
	sv.add_child(pedestal)

	var base_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.82
	cyl.bottom_radius = 0.92
	cyl.height = 0.22
	base_mesh.mesh = cyl
	base_mesh.position = Vector3(0.0, -0.11, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = accent
	ped_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ped_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	base_mesh.material_override = ped_mat
	pedestal.add_child(base_mesh)

	var rim_mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.85
	rim_mesh.mesh = torus
	rim_mesh.position = Vector3(0.0, 0.01, 0.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = GOLD
	rim_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	rim_mesh.material_override = rim_mat
	pedestal.add_child(rim_mesh)

	var vis := CharacterVisual.new()
	vis.character_id = char_id
	vis.hat_id = str(GameState.equipped_hats.get(char_id, "none"))
	pedestal.add_child(vis)

	# Trait label
	var trait_lbl := Label.new()
	trait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trait_lbl.add_theme_font_size_override("font_size", 16)
	trait_lbl.add_theme_color_override("font_color", accent.darkened(0.25))
	vbox.add_child(trait_lbl)

	# Stat stars box
	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 2)
	vbox.add_child(stats_box)

	var select_btn := Button.new()
	select_btn.custom_minimum_size = Vector2(0, 44)
	select_btn.add_theme_font_size_override("font_size", 17)
	select_btn.pressed.connect(_on_card_selected.bind(char_id))
	vbox.add_child(select_btn)

	return {
		"panel": panel,
		"accent": accent,
		"viewport": sv,
		"pedestal": pedestal,
		"visual": vis,
		"badge_lbl": badge_lbl,
		"trait_lbl": trait_lbl,
		"stats_box": stats_box,
		"select_btn": select_btn,
	}


func _on_card_selected(char_id: String) -> void:
	_selected_id = char_id
	AudioManager.play_sfx("sparkle")
	var info: Dictionary = _cards.get(char_id, {})
	var vis: CharacterVisual = info.get("visual")
	if is_instance_valid(vis):
		vis.trigger_twirl()
		vis.trigger_happy_hop("star")
	_refresh_selection_ui()


func _on_hat_pressed(hat_id: String) -> void:
	AudioManager.play_sfx("sparkle")
	GameState.set_equipped_hat(_selected_id, hat_id)
	var info: Dictionary = _cards.get(_selected_id, {})
	var vis: CharacterVisual = info.get("visual")
	if is_instance_valid(vis):
		vis.set_hat(hat_id)
		vis.trigger_happy_hop("heart")
	_refresh_selection_ui()


func _on_confirm_pressed() -> void:
	AudioManager.play_sfx("fanfare")
	GameState.set_active_character(_selected_id)
	SaveSync.save_local()
	SceneRouter.close_character_select()


func _refresh_selection_ui() -> void:
	_title_label.text = GameState.tr_text("Escolha seu Personagem!", "Choose Your Character!")
	_close_btn.text = GameState.tr_text("Fechar", "Close")
	_hat_heading.text = GameState.tr_text("Chapéu 3D:", "3D Hat:")

	var sel_prof: Dictionary = GameState.CHARACTER_PROFILES.get(_selected_id, {})
	var sel_name := str(sel_prof.get("name_pt", _selected_id.capitalize()))
	var sel_col: Color = sel_prof.get("color", Color(0.28, 0.56, 0.88))

	_confirm_btn.text = GameState.tr_text("JOGAR COM %s!" % sel_name.to_upper(), "PLAY AS %s!" % sel_name.to_upper())
	_style_btn(_confirm_btn, sel_col, sel_col.darkened(0.30), Color.WHITE, 26)

	for ch_id in _cards.keys():
		var info: Dictionary = _cards[ch_id]
		var prof: Dictionary = GameState.CHARACTER_PROFILES.get(ch_id, {})
		var accent: Color = info["accent"]
		var is_sel: bool = (ch_id == _selected_id)

		var panel: PanelContainer = info["panel"]
		panel.add_theme_stylebox_override("panel", _make_panel_style(
			Color(1.0, 0.99, 0.90) if is_sel else Color.WHITE,
			GOLD if is_sel else accent.lightened(0.20),
			22,
			6 if is_sel else 3
		))

		var badge: Label = info["badge_lbl"]
		badge.visible = is_sel

		var trait_lbl: Label = info["trait_lbl"]
		trait_lbl.text = GameState.tr_text(str(prof.get("trait_pt", "")), str(prof.get("trait_en", "")))

		var stats_box: VBoxContainer = info["stats_box"]
		for c in stats_box.get_children():
			c.queue_free()
		_add_stat_row(stats_box, GameState.tr_text("Velocidade", "Speed"), int(prof.get("speed_stars", 3)))
		_add_stat_row(stats_box, GameState.tr_text("Pulo", "Jump"), int(prof.get("jump_stars", 3)))
		_add_stat_row(stats_box, GameState.tr_text("Força", "Power"), int(prof.get("power_stars", 3)))

		var sel_btn: Button = info["select_btn"]
		sel_btn.text = GameState.tr_text("Selecionado!" if is_sel else "Escolher", "Selected!" if is_sel else "Select")
		_style_btn(
			sel_btn,
			accent if is_sel else Color(0.92, 0.94, 0.97),
			accent.darkened(0.28) if is_sel else Color(0.76, 0.80, 0.86),
			Color.WHITE if is_sel else NAVY,
			14
		)

		var vis: CharacterVisual = info["visual"]
		if is_instance_valid(vis):
			vis.set_hat(str(GameState.equipped_hats.get(ch_id, "none")))

	var cur_hat := str(GameState.equipped_hats.get(_selected_id, "none"))
	for hdef in HAT_DEFS:
		var hid: String = hdef["id"]
		var btn: Button = _hat_buttons[hid]
		var active := (hid == cur_hat)
		var hcol: Color = hdef["col"]
		btn.text = ("✓ " if active else "") + GameState.tr_text(hdef["pt"], hdef["en"])
		_style_btn(
			btn,
			hcol if active else Color(0.98, 0.97, 0.94),
			hcol.darkened(0.30) if active else Color(0.80, 0.78, 0.72),
			NAVY,
			14
		)


func _add_stat_row(parent: VBoxContainer, label_txt: String, stars_val: int) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", NAVY)
	row.add_child(lbl)

	var stars_lbl := Label.new()
	var filled := ""
	for i in 5:
		filled += "★" if i < stars_val else "☆"
	stars_lbl.text = filled
	stars_lbl.add_theme_font_size_override("font_size", 15)
	stars_lbl.add_theme_color_override("font_color", Color(0.92, 0.64, 0.08))
	row.add_child(stars_lbl)


func _make_panel_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _style_btn(btn: Button, bg: Color, border: Color, text_col: Color, radius: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.border_width_bottom = 6
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.border_width_bottom = 3
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
