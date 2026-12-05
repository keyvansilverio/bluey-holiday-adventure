extends Control

const SKY_TOP := Color(0.32, 0.72, 0.94)
const SKY_BOTTOM := Color(0.62, 0.88, 0.99)
const GRASS_LIGHT := Color(0.51, 0.80, 0.36)
const GRASS_DARK := Color(0.38, 0.69, 0.28)
const CREAM := Color(0.99, 0.97, 0.91)
const NAVY := Color(0.14, 0.24, 0.40)

var _ep_buttons: Dictionary = {}
var _mg_buttons: Dictionary = {}
var _beach_btn: Button
var _sticker_btn: Button
var _lang_btn: Button
var _title_label: Label
var _subtitle_label: Label
var _episodes_heading: Label
var _minigames_heading: Label
var _progress_label: Label

var _cloud_title_label: Label
var _url_input: LineEdit
var _family_code_label: Label
var _pair_input: LineEdit
var _pair_btn: Button
var _sync_btn: Button
var _sync_status_label: Label
var _sync_dot: ColorRect

var _anim_time: float = 0.0
var _family_preview: Control


func _ready() -> void:
	_build_ui()
	_connect_signals()
	_refresh_texts()
	_refresh_sync_status(SaveSync.sync_status)
	if not SaveSync.backend_base_url.is_empty():
		_url_input.text = SaveSync.backend_base_url


func _process(delta: float) -> void:
	_anim_time += delta
	queue_redraw()
	if is_instance_valid(_family_preview):
		_family_preview.queue_redraw()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), SKY_TOP)
	draw_rect(Rect2(0.0, sz.y * 0.45, sz.x, sz.y * 0.55), SKY_BOTTOM)

	for i in 5:
		var cx := fmod(160.0 + i * 310.0 + _anim_time * (10.0 + i * 2.5), sz.x + 260.0) - 130.0
		var cy := 75.0 + float(i % 3) * 58.0
		_draw_cloud(Vector2(cx, cy), 1.0 + float(i % 2) * 0.25)

	var hill_y := sz.y * 0.78
	draw_circle(Vector2(sz.x * 0.18, hill_y + 220.0), 340.0, GRASS_DARK)
	draw_circle(Vector2(sz.x * 0.82, hill_y + 230.0), 360.0, GRASS_DARK)
	draw_rect(Rect2(0.0, sz.y * 0.82, sz.x, sz.y * 0.18), GRASS_LIGHT)
	draw_circle(Vector2(sz.x * 0.50, sz.y * 0.84 + 260.0), 420.0, GRASS_LIGHT)


func _draw_cloud(pos: Vector2, sc: float) -> void:
	var c := Color(1.0, 1.0, 1.0, 0.85)
	draw_circle(pos, 32.0 * sc, c)
	draw_circle(pos + Vector2(-28.0 * sc, 10.0 * sc), 24.0 * sc, c)
	draw_circle(pos + Vector2(30.0 * sc, 8.0 * sc), 26.0 * sc, c)
	draw_rect(Rect2(pos.x - 28.0 * sc, pos.y + 6.0 * sc, 58.0 * sc, 28.0 * sc), c)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 38)
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	margin.add_child(root_vbox)

	# Top Header Banner
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_card_style(CREAM, Color(0.22, 0.49, 0.78), 22, 5))
	root_vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 16)
	header_panel.add_child(header_hbox)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header_hbox.add_child(title_box)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 36)
	_title_label.add_theme_color_override("font_color", NAVY)
	title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 17)
	_subtitle_label.add_theme_color_override("font_color", Color(0.27, 0.44, 0.62))
	title_box.add_child(_subtitle_label)

	_sticker_btn = Button.new()
	_sticker_btn.custom_minimum_size = Vector2(230, 56)
	_sticker_btn.add_theme_font_size_override("font_size", 19)
	_style_cartoon_button(_sticker_btn, Color(0.45, 0.78, 0.37), Color(0.25, 0.56, 0.20), Color.WHITE)
	header_hbox.add_child(_sticker_btn)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(240, 56)
	_lang_btn.add_theme_font_size_override("font_size", 18)
	_style_cartoon_button(_lang_btn, Color(0.98, 0.83, 0.28), Color(0.78, 0.56, 0.08), NAVY)
	header_hbox.add_child(_lang_btn)

	# Main 2-column content
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	root_vbox.add_child(columns)

	# Left Column: All 4 Episodes + Beach + All 4 Minigames
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.45
	left_col.add_theme_constant_override("separation", 10)
	columns.add_child(left_col)

	var ep_card := PanelContainer.new()
	ep_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.98, 0.96, 0.90, 0.95), Color(0.32, 0.64, 0.88), 20, 4))
	left_col.add_child(ep_card)

	var ep_vbox := VBoxContainer.new()
	ep_vbox.add_theme_constant_override("separation", 10)
	ep_card.add_child(ep_vbox)

	_episodes_heading = Label.new()
	_episodes_heading.add_theme_font_size_override("font_size", 21)
	_episodes_heading.add_theme_color_override("font_color", NAVY)
	ep_vbox.add_child(_episodes_heading)

	var ep_grid := GridContainer.new()
	ep_grid.columns = 2
	ep_grid.add_theme_constant_override("h_separation", 12)
	ep_grid.add_theme_constant_override("v_separation", 10)
	ep_vbox.add_child(ep_grid)

	var ep_specs := [
		{"id": "ep1_holidays", "bg": Color(0.94, 0.38, 0.28), "border": Color(0.70, 0.20, 0.14)},
		{"id": "ep2_rescue", "bg": Color(0.95, 0.67, 0.22), "border": Color(0.73, 0.46, 0.08)},
		{"id": "ep3_chattermax", "bg": Color(0.77, 0.36, 0.74), "border": Color(0.55, 0.20, 0.54)},
		{"id": "ep4_treasure", "bg": Color(0.28, 0.68, 0.62), "border": Color(0.14, 0.45, 0.41)},
	]
	for spec in ep_specs:
		var ep_id: String = spec["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62)
		btn.add_theme_font_size_override("font_size", 19)
		_style_cartoon_button(btn, spec["bg"], spec["border"], Color.WHITE)
		btn.pressed.connect(_on_episode_pressed.bind(ep_id))
		ep_grid.add_child(btn)
		_ep_buttons[ep_id] = btn

	_beach_btn = Button.new()
	_beach_btn.custom_minimum_size = Vector2(0, 54)
	_beach_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_beach_btn, Color(0.95, 0.56, 0.28), Color(0.74, 0.36, 0.12), Color.WHITE)
	_beach_btn.pressed.connect(_on_beach_pressed)
	ep_vbox.add_child(_beach_btn)

	# Minigames Panel
	var mg_card := PanelContainer.new()
	mg_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.98, 0.96, 0.90, 0.95), Color(0.45, 0.74, 0.42), 20, 4))
	left_col.add_child(mg_card)

	var mg_vbox := VBoxContainer.new()
	mg_vbox.add_theme_constant_override("separation", 10)
	mg_card.add_child(mg_vbox)

	_minigames_heading = Label.new()
	_minigames_heading.add_theme_font_size_override("font_size", 21)
	_minigames_heading.add_theme_color_override("font_color", NAVY)
	mg_vbox.add_child(_minigames_heading)

	var mg_grid := GridContainer.new()
	mg_grid.columns = 2
	mg_grid.add_theme_constant_override("h_separation", 12)
	mg_grid.add_theme_constant_override("v_separation", 10)
	mg_vbox.add_child(mg_grid)

	var mg_specs := [
		{"id": "keepy_uppy", "bg": Color(0.32, 0.72, 0.93), "border": Color(0.16, 0.48, 0.71)},
		{"id": "ground_is_lava", "bg": Color(0.93, 0.52, 0.24), "border": Color(0.70, 0.32, 0.10)},
		{"id": "chattermax_chase", "bg": Color(0.58, 0.44, 0.88), "border": Color(0.38, 0.24, 0.66)},
		{"id": "magic_xylophone", "bg": Color(0.28, 0.69, 0.82), "border": Color(0.14, 0.46, 0.59)},
	]
	for spec in mg_specs:
		var mg_id: String = spec["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 56)
		btn.add_theme_font_size_override("font_size", 17)
		_style_cartoon_button(btn, spec["bg"], spec["border"], Color.WHITE)
		btn.pressed.connect(_on_minigame_pressed.bind(mg_id))
		mg_grid.add_child(btn)
		_mg_buttons[mg_id] = btn

	_progress_label = Label.new()
	_progress_label.add_theme_font_size_override("font_size", 18)
	_progress_label.add_theme_color_override("font_color", Color.WHITE)
	_progress_label.add_theme_color_override("font_outline_color", NAVY)
	_progress_label.add_theme_constant_override("outline_size", 5)
	left_col.add_child(_progress_label)

	# Right Column: Family Artwork + Cloud Sync (OCI) Panel
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.95
	right_col.add_theme_constant_override("separation", 12)
	columns.add_child(right_col)

	var preview_card := PanelContainer.new()
	preview_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_card.size_flags_stretch_ratio = 0.72
	preview_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.98, 0.96, 0.90, 0.92), Color(0.36, 0.67, 0.89), 20, 4))
	right_col.add_child(preview_card)

	_family_preview = Control.new()
	_family_preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	_family_preview.draw.connect(_on_draw_family_preview)
	preview_card.add_child(_family_preview)

	var sync_panel := PanelContainer.new()
	sync_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sync_panel.size_flags_stretch_ratio = 1.1
	sync_panel.add_theme_stylebox_override("panel", _make_card_style(CREAM, Color(0.24, 0.50, 0.76), 20, 4))
	right_col.add_child(sync_panel)

	var sync_vbox := VBoxContainer.new()
	sync_vbox.add_theme_constant_override("separation", 10)
	sync_panel.add_child(sync_vbox)

	var sync_header := HBoxContainer.new()
	sync_header.add_theme_constant_override("separation", 10)
	sync_vbox.add_child(sync_header)

	_cloud_title_label = Label.new()
	_cloud_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_title_label.add_theme_font_size_override("font_size", 23)
	_cloud_title_label.add_theme_color_override("font_color", NAVY)
	sync_header.add_child(_cloud_title_label)

	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", _make_card_style(Color(0.92, 0.95, 0.99), Color(0.68, 0.78, 0.88), 14, 2))
	sync_header.add_child(status_pill)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	status_pill.add_child(status_row)

	_sync_dot = ColorRect.new()
	_sync_dot.custom_minimum_size = Vector2(14, 14)
	_sync_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.add_child(_sync_dot)

	_sync_status_label = Label.new()
	_sync_status_label.add_theme_font_size_override("font_size", 15)
	_sync_status_label.add_theme_color_override("font_color", NAVY)
	status_row.add_child(_sync_status_label)

	_family_code_label = Label.new()
	_family_code_label.add_theme_font_size_override("font_size", 18)
	_family_code_label.add_theme_color_override("font_color", Color(0.18, 0.42, 0.68))
	_family_code_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sync_vbox.add_child(_family_code_label)

	_url_input = LineEdit.new()
	_url_input.custom_minimum_size = Vector2(0, 44)
	_url_input.placeholder_text = "https://bluey-api.example.com"
	_url_input.add_theme_font_size_override("font_size", 16)
	sync_vbox.add_child(_url_input)

	var pair_row := HBoxContainer.new()
	pair_row.add_theme_constant_override("separation", 10)
	sync_vbox.add_child(pair_row)

	_pair_input = LineEdit.new()
	_pair_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_input.custom_minimum_size = Vector2(0, 44)
	_pair_input.placeholder_text = "BLUEY-XXXX"
	_pair_input.add_theme_font_size_override("font_size", 16)
	pair_row.add_child(_pair_input)

	_pair_btn = Button.new()
	_pair_btn.custom_minimum_size = Vector2(118, 44)
	_pair_btn.add_theme_font_size_override("font_size", 17)
	_style_cartoon_button(_pair_btn, Color(0.95, 0.62, 0.24), Color(0.75, 0.44, 0.12), Color.WHITE)
	pair_row.add_child(_pair_btn)

	_sync_btn = Button.new()
	_sync_btn.custom_minimum_size = Vector2(0, 52)
	_sync_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_sync_btn, Color(0.24, 0.56, 0.85), Color(0.14, 0.37, 0.61), Color.WHITE)
	sync_vbox.add_child(_sync_btn)


func _on_draw_family_preview() -> void:
	if not is_instance_valid(_family_preview):
		return
	var c := _family_preview
	var sz := c.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	var bx := sz.x * 0.5
	var by := sz.y * 0.24 + sin(_anim_time * 2.4) * 8.0
	c.draw_line(Vector2(bx, by + 26.0), Vector2(bx + sin(_anim_time * 3.0) * 5.0, by + 56.0), Color(0.9, 0.9, 0.95), 2.5)
	c.draw_circle(Vector2(bx, by), 26.0, Color(0.93, 0.25, 0.23))
	c.draw_circle(Vector2(bx - 8.0, by - 9.0), 6.0, Color(1.0, 0.72, 0.70, 0.7))

	var chars := [
		{"x": 0.18, "scale": 0.95, "body": Color(0.42, 0.68, 0.84), "dark": Color(0.15, 0.22, 0.32), "muzzle": Color(0.91, 0.75, 0.47), "phase": 0.0},
		{"x": 0.39, "scale": 0.74, "body": Color(0.45, 0.75, 0.92), "dark": Color(0.22, 0.33, 0.48), "muzzle": Color(0.94, 0.77, 0.49), "phase": 0.9},
		{"x": 0.61, "scale": 0.68, "body": Color(0.90, 0.58, 0.27), "dark": Color(0.61, 0.31, 0.12), "muzzle": Color(0.96, 0.85, 0.65), "phase": 1.8},
		{"x": 0.82, "scale": 0.92, "body": Color(0.83, 0.52, 0.29), "dark": Color(0.49, 0.25, 0.11), "muzzle": Color(0.94, 0.81, 0.63), "phase": 2.6},
	]
	for ch in chars:
		var hop := absf(sin(_anim_time * 3.1 + float(ch["phase"]))) * 7.0
		var pos := Vector2(sz.x * float(ch["x"]), sz.y * 0.74 - hop)
		var sc: float = float(ch["scale"])
		var b_col: Color = ch["body"]
		var d_col: Color = ch["dark"]
		var m_col: Color = ch["muzzle"]

		c.draw_circle(Vector2(pos.x, sz.y * 0.88), 22.0 * sc, Color(0.15, 0.3, 0.45, 0.16))
		c.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-22 * sc, -26 * sc),
			pos + Vector2(-12 * sc, -58 * sc),
			pos + Vector2(-2 * sc, -30 * sc),
		]), d_col)
		c.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(2 * sc, -30 * sc),
			pos + Vector2(12 * sc, -58 * sc),
			pos + Vector2(22 * sc, -26 * sc),
		]), d_col)
		c.draw_rect(Rect2(pos.x - 24 * sc, pos.y - 34 * sc, 48 * sc, 64 * sc), b_col)
		c.draw_rect(Rect2(pos.x - 24 * sc, pos.y - 34 * sc, 48 * sc, 20 * sc), d_col)
		c.draw_rect(Rect2(pos.x - 16 * sc, pos.y - 8 * sc, 32 * sc, 18 * sc), m_col)
		c.draw_circle(pos + Vector2(0, -6 * sc), 5.0 * sc, Color(0.15, 0.15, 0.2))
		c.draw_circle(pos + Vector2(-9 * sc, -18 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(9 * sc, -18 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(-8 * sc, -18 * sc), 3.0 * sc, Color.BLACK)
		c.draw_circle(pos + Vector2(8 * sc, -18 * sc), 3.0 * sc, Color.BLACK)


func _connect_signals() -> void:
	_sticker_btn.pressed.connect(_on_sticker_pressed)
	_lang_btn.pressed.connect(_on_lang_pressed)
	_pair_btn.pressed.connect(_on_pair_pressed)
	_sync_btn.pressed.connect(_on_sync_pressed)

	GameState.language_changed.connect(_on_language_changed)
	GameState.state_changed.connect(_refresh_texts)
	SaveSync.sync_status_changed.connect(_refresh_sync_status)


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	if GameState.state_changed.is_connected(_refresh_texts):
		GameState.state_changed.disconnect(_refresh_texts)
	if SaveSync.sync_status_changed.is_connected(_refresh_sync_status):
		SaveSync.sync_status_changed.disconnect(_refresh_sync_status)


func _on_language_changed(_lang: String) -> void:
	_refresh_texts()


func _refresh_texts() -> void:
	_title_label.text = GameState.tr_text("Bluey: Aventura de Férias!", "Bluey: Holiday Adventure!")
	_subtitle_label.text = GameState.tr_text(
		"4 Episódios + Praia & 4 Minigames • Galaxy Tab S8+ & OCI Sync",
		"4 Episodes + Beach & 4 Minigames • Galaxy Tab S8+ & OCI Sync"
	)
	_sticker_btn.text = GameState.tr_text("📒 Livro de Adesivos", "📒 Sticker Book")
	_lang_btn.text = GameState.tr_text("🌐 PT-BR", "🌐 EN-US")

	_episodes_heading.text = GameState.tr_text("🎬 Episódios & Exploração", "🎬 Episodes & Exploration")
	_minigames_heading.text = GameState.tr_text("🎮 Minigames", "🎮 Minigames")

	var ep_labels := {
		"ep1_holidays": ["🎈 Ep. 1: Férias!", "🎈 Ep. 1: Holidays!"],
		"ep2_rescue": ["👑 Ep. 2: Resgate!", "👑 Ep. 2: Rescue!"],
		"ep3_chattermax": ["🦜 Ep. 3: Chattermax!", "🦜 Ep. 3: Chattermax!"],
		"ep4_treasure": ["🎶 Ep. 4: Tesouro!", "🎶 Ep. 4: Treasure!"],
	}
	for ep_id in _ep_buttons.keys():
		var btn: Button = _ep_buttons[ep_id]
		var pair: Array = ep_labels[ep_id]
		var done_mark := "✅ " if GameState.completed_episodes.has(ep_id) else ""
		btn.text = done_mark + GameState.tr_text(pair[0], pair[1])

	_beach_btn.text = GameState.tr_text("🏖️ Praia (Modo Livre / Sunset Beach)", "🏖️ The Beach (Sunset Free-Roam)")

	var mg_labels := {
		"keepy_uppy": ["🎈 Keepy Uppy", "🎈 Keepy Uppy"],
		"ground_is_lava": ["🌋 O Chão é Lava", "🌋 Ground is Lava"],
		"chattermax_chase": ["🦜 Caça ao Chattermax", "🦜 Chattermax Chase"],
		"magic_xylophone": ["🎶 Xilofone Mágico", "🎶 Magic Xylophone"],
	}
	for mg_id in _mg_buttons.keys():
		var btn: Button = _mg_buttons[mg_id]
		var pair: Array = mg_labels[mg_id]
		var best := int(GameState.minigame_high_scores.get(mg_id, 0))
		btn.text = "%s (%d)" % [GameState.tr_text(pair[0], pair[1]), best]

	var stickers_count := GameState.unlocked_stickers.size()
	var ep_done := GameState.completed_episodes.size()
	_progress_label.text = GameState.tr_text(
		"Episódios: %d/4   •   Mapa: %d/3   •   Adesivos: %d" % [ep_done, GameState.map_pieces.size(), stickers_count],
		"Episodes: %d/4   •   Map: %d/3   •   Stickers: %d" % [ep_done, GameState.map_pieces.size(), stickers_count]
	)

	_cloud_title_label.text = "Cloud Sync (OCI)"
	_pair_btn.text = GameState.tr_text("Parear", "Pair")
	_sync_btn.text = GameState.tr_text("Sincronizar Agora", "Sync Now")
	_refresh_sync_status(SaveSync.sync_status)


func _refresh_sync_status(status: String) -> void:
	match status:
		"synced":
			_sync_dot.color = Color(0.22, 0.78, 0.36)
			_sync_status_label.text = GameState.tr_text("Sincronizado", "Synced")
		"syncing":
			_sync_dot.color = Color(0.95, 0.72, 0.18)
			_sync_status_label.text = GameState.tr_text("Sincronizando...", "Syncing...")
		"error":
			_sync_dot.color = Color(0.90, 0.28, 0.25)
			_sync_status_label.text = GameState.tr_text("Erro", "Error")
		_:
			_sync_dot.color = Color(0.58, 0.65, 0.73)
			_sync_status_label.text = "Offline"

	var fc := SaveSync.family_code if not SaveSync.family_code.is_empty() else GameState.tr_text("Offline / Sem código", "Offline / Not paired")
	_family_code_label.text = GameState.tr_text("Código da Família: %s" % fc, "Family Code: %s" % fc)


func _on_episode_pressed(ep_id: String) -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_episode(ep_id)


func _on_beach_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_location("beach")


func _on_minigame_pressed(minigame_id: String) -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_minigame(minigame_id, "menu")


func _on_sticker_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.open_sticker_book()


func _on_lang_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var next_lang := "en-US" if GameState.language == "pt-BR" else "pt-BR"
	GameState.set_language(next_lang)
	SaveSync.save_local()


func _on_pair_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var url := _url_input.text.strip_edges()
	if not url.is_empty():
		SaveSync.configure_backend(url)
	SaveSync.pair_family_code(_pair_input.text)


func _on_sync_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var url := _url_input.text.strip_edges()
	if not url.is_empty():
		SaveSync.configure_backend(url)
	SaveSync.sync_with_cloud()


func _make_card_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.08, 0.22, 0.38, 0.16)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _style_cartoon_button(btn: Button, bg: Color, border: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.border_width_bottom = 6
	normal.set_corner_radius_all(16)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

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
