extends Control

const SKY_TOP := Color(0.32, 0.72, 0.94)
const SKY_BOTTOM := Color(0.62, 0.88, 0.99)
const GRASS_LIGHT := Color(0.51, 0.80, 0.36)
const GRASS_DARK := Color(0.38, 0.69, 0.28)
const CREAM := Color(0.99, 0.97, 0.91)
const NAVY := Color(0.14, 0.24, 0.40)

var _play_ep1_btn: Button
var _keepy_btn: Button
var _sticker_btn: Button
var _lang_btn: Button
var _title_label: Label
var _subtitle_label: Label
var _keepy_best_label: Label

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
	# Sky background gradient bands
	draw_rect(Rect2(Vector2.ZERO, sz), SKY_TOP)
	draw_rect(Rect2(0.0, sz.y * 0.45, sz.x, sz.y * 0.55), SKY_BOTTOM)

	# Drifting clouds
	for i in 5:
		var cx := fmod(160.0 + i * 310.0 + _anim_time * (10.0 + i * 2.5), sz.x + 260.0) - 130.0
		var cy := 75.0 + float(i % 3) * 58.0
		_draw_cloud(Vector2(cx, cy), 1.0 + float(i % 2) * 0.25)

	# Rolling green backyard hills at bottom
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
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 20)
	margin.add_child(root_vbox)

	# Top Title Header
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_card_style(CREAM, Color(0.22, 0.49, 0.78), 24, 5))
	root_vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 20)
	header_panel.add_child(header_hbox)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 4)
	header_hbox.add_child(title_box)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 42)
	_title_label.add_theme_color_override("font_color", NAVY)
	title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	_subtitle_label.add_theme_color_override("font_color", Color(0.27, 0.44, 0.62))
	title_box.add_child(_subtitle_label)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(260, 60)
	_lang_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_lang_btn, Color(0.98, 0.83, 0.28), Color(0.78, 0.56, 0.08), NAVY)
	header_hbox.add_child(_lang_btn)

	# Main 2-column content
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 32)
	root_vbox.add_child(columns)

	# Left Column: Play Actions + Family Artwork
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.25
	left_col.add_theme_constant_override("separation", 16)
	columns.add_child(left_col)

	_play_ep1_btn = Button.new()
	_play_ep1_btn.custom_minimum_size = Vector2(0, 88)
	_play_ep1_btn.add_theme_font_size_override("font_size", 28)
	_style_cartoon_button(_play_ep1_btn, Color(0.95, 0.40, 0.29), Color(0.72, 0.22, 0.14), Color.WHITE)
	left_col.add_child(_play_ep1_btn)

	var mid_btns := HBoxContainer.new()
	mid_btns.add_theme_constant_override("separation", 16)
	left_col.add_child(mid_btns)

	_keepy_btn = Button.new()
	_keepy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keepy_btn.custom_minimum_size = Vector2(0, 78)
	_keepy_btn.add_theme_font_size_override("font_size", 23)
	_style_cartoon_button(_keepy_btn, Color(0.32, 0.72, 0.93), Color(0.16, 0.48, 0.71), Color.WHITE)
	mid_btns.add_child(_keepy_btn)

	_sticker_btn = Button.new()
	_sticker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sticker_btn.custom_minimum_size = Vector2(0, 78)
	_sticker_btn.add_theme_font_size_override("font_size", 23)
	_style_cartoon_button(_sticker_btn, Color(0.45, 0.78, 0.37), Color(0.25, 0.56, 0.20), Color.WHITE)
	mid_btns.add_child(_sticker_btn)

	_keepy_best_label = Label.new()
	_keepy_best_label.add_theme_font_size_override("font_size", 19)
	_keepy_best_label.add_theme_color_override("font_color", Color.WHITE)
	_keepy_best_label.add_theme_color_override("font_outline_color", NAVY)
	_keepy_best_label.add_theme_constant_override("outline_size", 5)
	left_col.add_child(_keepy_best_label)

	# Playful Family Card Preview
	var preview_card := PanelContainer.new()
	preview_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.98, 0.96, 0.90, 0.92), Color(0.36, 0.67, 0.89), 22, 4))
	left_col.add_child(preview_card)

	_family_preview = Control.new()
	_family_preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	_family_preview.draw.connect(_on_draw_family_preview)
	preview_card.add_child(_family_preview)

	# Right Column: Cloud Sync (OCI) Panel
	var sync_panel := PanelContainer.new()
	sync_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sync_panel.size_flags_stretch_ratio = 0.85
	sync_panel.add_theme_stylebox_override("panel", _make_card_style(CREAM, Color(0.24, 0.50, 0.76), 22, 4))
	columns.add_child(sync_panel)

	var sync_vbox := VBoxContainer.new()
	sync_vbox.add_theme_constant_override("separation", 14)
	sync_panel.add_child(sync_vbox)

	var sync_header := HBoxContainer.new()
	sync_header.add_theme_constant_override("separation", 10)
	sync_vbox.add_child(sync_header)

	_cloud_title_label = Label.new()
	_cloud_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_title_label.add_theme_font_size_override("font_size", 26)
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
	_sync_status_label.add_theme_font_size_override("font_size", 16)
	_sync_status_label.add_theme_color_override("font_color", NAVY)
	status_row.add_child(_sync_status_label)

	_family_code_label = Label.new()
	_family_code_label.add_theme_font_size_override("font_size", 20)
	_family_code_label.add_theme_color_override("font_color", Color(0.18, 0.42, 0.68))
	_family_code_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sync_vbox.add_child(_family_code_label)

	var url_lbl := Label.new()
	url_lbl.text = "Backend URL (OCI):"
	url_lbl.add_theme_font_size_override("font_size", 16)
	url_lbl.add_theme_color_override("font_color", NAVY)
	sync_vbox.add_child(url_lbl)

	_url_input = LineEdit.new()
	_url_input.custom_minimum_size = Vector2(0, 48)
	_url_input.placeholder_text = "https://bluey-api.example.com"
	_url_input.add_theme_font_size_override("font_size", 17)
	sync_vbox.add_child(_url_input)

	var pair_lbl := Label.new()
	pair_lbl.text = "Family Code:"
	pair_lbl.add_theme_font_size_override("font_size", 16)
	pair_lbl.add_theme_color_override("font_color", NAVY)
	sync_vbox.add_child(pair_lbl)

	var pair_row := HBoxContainer.new()
	pair_row.add_theme_constant_override("separation", 10)
	sync_vbox.add_child(pair_row)

	_pair_input = LineEdit.new()
	_pair_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_input.custom_minimum_size = Vector2(0, 48)
	_pair_input.placeholder_text = "BLUEY-XXXX"
	_pair_input.add_theme_font_size_override("font_size", 18)
	pair_row.add_child(_pair_input)

	_pair_btn = Button.new()
	_pair_btn.custom_minimum_size = Vector2(130, 48)
	_pair_btn.add_theme_font_size_override("font_size", 18)
	_style_cartoon_button(_pair_btn, Color(0.95, 0.62, 0.24), Color(0.75, 0.44, 0.12), Color.WHITE)
	pair_row.add_child(_pair_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sync_vbox.add_child(spacer)

	_sync_btn = Button.new()
	_sync_btn.custom_minimum_size = Vector2(0, 62)
	_sync_btn.add_theme_font_size_override("font_size", 22)
	_style_cartoon_button(_sync_btn, Color(0.24, 0.56, 0.85), Color(0.14, 0.37, 0.61), Color.WHITE)
	sync_vbox.add_child(_sync_btn)


func _on_draw_family_preview() -> void:
	if not is_instance_valid(_family_preview):
		return
	var c := _family_preview
	var sz := c.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# Draw bouncing balloon + 4 Heeler dog portraits
	var bx := sz.x * 0.5
	var by := sz.y * 0.27 + sin(_anim_time * 2.4) * 10.0
	c.draw_line(Vector2(bx, by + 34.0), Vector2(bx + sin(_anim_time * 3.0) * 6.0, by + 74.0), Color(0.9, 0.9, 0.95), 2.5)
	c.draw_circle(Vector2(bx, by), 34.0, Color(0.93, 0.25, 0.23))
	c.draw_circle(Vector2(bx - 10.0, by - 11.0), 8.0, Color(1.0, 0.72, 0.70, 0.7))

	var chars := [
		{"x": 0.18, "scale": 1.12, "body": Color(0.42, 0.68, 0.84), "dark": Color(0.15, 0.22, 0.32), "muzzle": Color(0.91, 0.75, 0.47), "phase": 0.0},
		{"x": 0.39, "scale": 0.86, "body": Color(0.45, 0.75, 0.92), "dark": Color(0.22, 0.33, 0.48), "muzzle": Color(0.94, 0.77, 0.49), "phase": 0.9},
		{"x": 0.61, "scale": 0.78, "body": Color(0.90, 0.58, 0.27), "dark": Color(0.61, 0.31, 0.12), "muzzle": Color(0.96, 0.85, 0.65), "phase": 1.8},
		{"x": 0.82, "scale": 1.08, "body": Color(0.83, 0.52, 0.29), "dark": Color(0.49, 0.25, 0.11), "muzzle": Color(0.94, 0.81, 0.63), "phase": 2.6},
	]
	for ch in chars:
		var hop := absf(sin(_anim_time * 3.1 + float(ch["phase"]))) * 8.0
		var pos := Vector2(sz.x * float(ch["x"]), sz.y * 0.74 - hop)
		var sc: float = float(ch["scale"])
		var b_col: Color = ch["body"]
		var d_col: Color = ch["dark"]
		var m_col: Color = ch["muzzle"]

		# Shadow
		c.draw_circle(Vector2(pos.x, sz.y * 0.87), 26.0 * sc, Color(0.15, 0.3, 0.45, 0.16))
		# Ears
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
		# Body/Head
		c.draw_rect(Rect2(pos.x - 24 * sc, pos.y - 34 * sc, 48 * sc, 64 * sc), b_col)
		c.draw_rect(Rect2(pos.x - 24 * sc, pos.y - 34 * sc, 48 * sc, 20 * sc), d_col)
		# Muzzle
		c.draw_rect(Rect2(pos.x - 16 * sc, pos.y - 8 * sc, 32 * sc, 18 * sc), m_col)
		c.draw_circle(pos + Vector2(0, -6 * sc), 5.0 * sc, Color(0.15, 0.15, 0.2))
		# Eyes
		c.draw_circle(pos + Vector2(-9 * sc, -18 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(9 * sc, -18 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(-8 * sc, -18 * sc), 3.0 * sc, Color.BLACK)
		c.draw_circle(pos + Vector2(8 * sc, -18 * sc), 3.0 * sc, Color.BLACK)


func _connect_signals() -> void:
	_play_ep1_btn.pressed.connect(_on_play_ep1_pressed)
	_keepy_btn.pressed.connect(_on_keepy_pressed)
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
		"Casa dos Heeler • Galaxy Tab S8+ & Cloud Sync",
		"Heeler House • Galaxy Tab S8+ & Cloud Sync"
	)
	_play_ep1_btn.text = GameState.tr_text("▶  Jogar Episódio 1: Férias!", "▶  Play Episode 1: Holidays!")
	_keepy_btn.text = GameState.tr_text("🎈 Keepy Uppy (Minigame)", "🎈 Keepy Uppy (Minigame)")
	_sticker_btn.text = GameState.tr_text("📒 Livro de Adesivos", "📒 Sticker Book")
	_lang_btn.text = GameState.tr_text("🌐 Idioma: Português (PT-BR)", "🌐 Language: English (EN)")

	var best := int(GameState.minigame_high_scores.get("keepy_uppy", 0))
	var stickers_count := GameState.unlocked_stickers.size()
	_keepy_best_label.text = GameState.tr_text(
		"Recorde Keepy Uppy: %d   •   Adesivos: %d   •   Pedaços do Mapa: %d/3" % [best, stickers_count, GameState.map_pieces.size()],
		"Keepy Uppy Best: %d   •   Stickers: %d   •   Map Pieces: %d/3" % [best, stickers_count, GameState.map_pieces.size()]
	)

	_cloud_title_label.text = "Cloud Sync (OCI)"
	_pair_btn.text = GameState.tr_text("Parear", "Pair")
	_sync_btn.text = GameState.tr_text("Sincronizar Agora", "Sync Now")
	var fc := SaveSync.family_code if not SaveSync.family_code.is_empty() else GameState.tr_text("Offline / Sem código", "Offline / Not paired")
	_family_code_label.text = GameState.tr_text("Código da Família: %s" % fc, "Family Code: %s" % fc)
	_refresh_sync_status(SaveSync.sync_status)


func _refresh_sync_status(status: String) -> void:
	match status:
		"synced":
			_sync_dot.color = Color(0.24, 0.78, 0.38)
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


func _on_play_ep1_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_episode_title("ep1_holidays", "FÉRIAS!", "HOLIDAYS!", "balloon", "res://scenes/episodes/heeler_house.tscn")


func _on_keepy_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_minigame("keepy_uppy", "menu")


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
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.08, 0.22, 0.38, 0.18)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _style_cartoon_button(btn: Button, bg: Color, border: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(4)
	normal.border_width_bottom = 7
	normal.set_corner_radius_all(20)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.border_width_bottom = 4

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
