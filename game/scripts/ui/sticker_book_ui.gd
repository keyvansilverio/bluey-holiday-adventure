extends Control

const CATALOG_PATH := "res://data/game_catalog.json"
const PAPER_BG := Color(0.985, 0.968, 0.915)
const PAPER_EDGE := Color(0.86, 0.80, 0.68)
const SEPIA_LOCK := Color(0.76, 0.69, 0.60)
const NAVY := Color(0.14, 0.25, 0.42)

var _catalog: Dictionary = {}
var _active_tab: String = "album" # "album" or "hats"
var _selected_char: String = "bluey"
var _open_cooldown: float = 0.20

var _album_tab_btn: Button
var _hats_tab_btn: Button
var _close_btn: Button
var _status_banner: Label

var _album_page: Control
var _hats_page: Control

var _map_canvas: Control
var _polaroid_grid: GridContainer
var _loc_tabs_hbox: HBoxContainer
var _collectible_grid: GridContainer
var _top_border_hbox: HBoxContainer
var _bottom_border_hbox: HBoxContainer

var _char_buttons: Dictionary = {}
var _hat_grid: GridContainer
var _sticker_grid: GridContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_selected_char = GameState.active_character
	_load_catalog()
	_build_ui()
	_refresh_all()

	GameState.state_changed.connect(_refresh_all)
	GameState.language_changed.connect(_on_language_changed)


func _exit_tree() -> void:
	if GameState.state_changed.is_connected(_refresh_all):
		GameState.state_changed.disconnect(_refresh_all)
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_lang: String) -> void:
	_refresh_all()


func _process(delta: float) -> void:
	if _open_cooldown > 0.0:
		_open_cooldown -= delta


func _input(event: InputEvent) -> void:
	if _open_cooldown > 0.0:
		return
	if event.is_action_pressed("open_sticker_book"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_click")
		SceneRouter.close_sticker_book()


func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		return
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		_catalog = parsed


func _build_ui() -> void:
	# Soft dimmed backdrop
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.08, 0.20, 0.34, 0.56)
	add_child(backdrop)

	var outer_margin := MarginContainer.new()
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 32)
	outer_margin.add_theme_constant_override("margin_right", 32)
	outer_margin.add_theme_constant_override("margin_top", 22)
	outer_margin.add_theme_constant_override("margin_bottom", 22)
	add_child(outer_margin)

	# Scrapbook Double-Page Paper Panel
	var book_panel := PanelContainer.new()
	book_panel.add_theme_stylebox_override("panel", _make_panel_style(PAPER_BG, PAPER_EDGE, 24, 5))
	outer_margin.add_child(book_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	book_panel.add_child(main_vbox)

	# Top Bar: Tabs + Sticker Border Strip + Close Button
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(top_bar)

	_album_tab_btn = Button.new()
	_album_tab_btn.custom_minimum_size = Vector2(230, 48)
	_album_tab_btn.add_theme_font_size_override("font_size", 18)
	_album_tab_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_active_tab = "album"
		_refresh_all()
	)
	top_bar.add_child(_album_tab_btn)

	_hats_tab_btn = Button.new()
	_hats_tab_btn.custom_minimum_size = Vector2(240, 48)
	_hats_tab_btn.add_theme_font_size_override("font_size", 18)
	_hats_tab_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_active_tab = "hats"
		_refresh_all()
	)
	top_bar.add_child(_hats_tab_btn)

	_top_border_hbox = HBoxContainer.new()
	_top_border_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_border_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_border_hbox.add_theme_constant_override("separation", 10)
	top_bar.add_child(_top_border_hbox)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(150, 48)
	_close_btn.add_theme_font_size_override("font_size", 18)
	_style_btn(_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE)
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.close_sticker_book()
	)
	top_bar.add_child(_close_btn)

	# Page Content Stack
	var pages_holder := Control.new()
	pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(pages_holder)

	_build_album_page(pages_holder)
	_build_hats_page(pages_holder)

	# Bottom Sticker Border + Status Hint
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bottom_row)

	_bottom_border_hbox = HBoxContainer.new()
	_bottom_border_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_border_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_border_hbox.add_theme_constant_override("separation", 12)
	bottom_row.add_child(_bottom_border_hbox)

	_status_banner = Label.new()
	_status_banner.add_theme_font_size_override("font_size", 16)
	_status_banner.add_theme_color_override("font_color", Color(0.32, 0.42, 0.56))
	bottom_row.add_child(_status_banner)


func _build_album_page(parent: Control) -> void:
	_album_page = HBoxContainer.new()
	_album_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_album_page.add_theme_constant_override("separation", 26)
	parent.add_child(_album_page)

	# LEFT PAGE: 3-Piece Treasure Map + 4 Memory Polaroids
	var left_page := VBoxContainer.new()
	left_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_page.add_theme_constant_override("separation", 12)
	_album_page.add_child(left_page)

	var map_card := PanelContainer.new()
	map_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_card.size_flags_stretch_ratio = 1.05
	map_card.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.99, 0.95), Color(0.84, 0.78, 0.66), 18, 3))
	left_page.add_child(map_card)

	_map_canvas = Control.new()
	_map_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_canvas.draw.connect(_on_draw_treasure_map)
	map_card.add_child(_map_canvas)

	_polaroid_grid = GridContainer.new()
	_polaroid_grid.columns = 2
	_polaroid_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_polaroid_grid.size_flags_stretch_ratio = 1.05
	_polaroid_grid.add_theme_constant_override("h_separation", 12)
	_polaroid_grid.add_theme_constant_override("v_separation", 10)
	left_page.add_child(_polaroid_grid)

	# Center Book Spine Divider
	var spine := ColorRect.new()
	spine.custom_minimum_size = Vector2(4, 0)
	spine.color = Color(0.84, 0.77, 0.65, 0.85)
	_album_page.add_child(spine)

	# RIGHT PAGE: 5 Location Fast-Travel Tabs + 4x5 Collectible Grid
	var right_page := VBoxContainer.new()
	right_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_page.add_theme_constant_override("separation", 14)
	_album_page.add_child(right_page)

	_loc_tabs_hbox = HBoxContainer.new()
	_loc_tabs_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_loc_tabs_hbox.add_theme_constant_override("separation", 12)
	right_page.add_child(_loc_tabs_hbox)

	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.99, 0.98, 0.95), Color(0.75, 0.84, 0.92), 18, 3))
	right_page.add_child(grid_panel)

	_collectible_grid = GridContainer.new()
	_collectible_grid.columns = 5
	_collectible_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collectible_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collectible_grid.add_theme_constant_override("h_separation", 10)
	_collectible_grid.add_theme_constant_override("v_separation", 10)
	grid_panel.add_child(_collectible_grid)


func _build_hats_page(parent: Control) -> void:
	_hats_page = HBoxContainer.new()
	_hats_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hats_page.visible = false
	_hats_page.add_theme_constant_override("separation", 24)
	parent.add_child(_hats_page)

	# Left side: Dress-up Hat Selector
	var hats_panel := PanelContainer.new()
	hats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.99, 0.98, 0.94), Color(0.68, 0.82, 0.95), 20, 3))
	_hats_page.add_child(hats_panel)

	var hats_vbox := VBoxContainer.new()
	hats_vbox.add_theme_constant_override("separation", 14)
	hats_panel.add_child(hats_vbox)

	var hat_title := Label.new()
	hat_title.name = "HatTitle"
	hat_title.add_theme_font_size_override("font_size", 24)
	hat_title.add_theme_color_override("font_color", NAVY)
	hats_vbox.add_child(hat_title)

	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 10)
	hats_vbox.add_child(char_row)

	for ch_id in ["bluey", "bingo", "bandit", "chilli"]:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 18)
		btn.text = ch_id.capitalize()
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_selected_char = ch_id
			_refresh_all()
		)
		char_row.add_child(btn)
		_char_buttons[ch_id] = btn

	_hat_grid = GridContainer.new()
	_hat_grid.columns = 2
	_hat_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hat_grid.add_theme_constant_override("h_separation", 12)
	_hat_grid.add_theme_constant_override("v_separation", 12)
	hats_vbox.add_child(_hat_grid)

	# Right side: Full Sticker Collection (Silhouette vs Color)
	var stickers_panel := PanelContainer.new()
	stickers_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stickers_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.99, 0.98, 0.94), Color(0.84, 0.78, 0.66), 20, 3))
	_hats_page.add_child(stickers_panel)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 12)
	stickers_panel.add_child(st_vbox)

	var st_title := Label.new()
	st_title.name = "StickerTitle"
	st_title.add_theme_font_size_override("font_size", 24)
	st_title.add_theme_color_override("font_color", NAVY)
	st_vbox.add_child(st_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	st_vbox.add_child(scroll)

	_sticker_grid = GridContainer.new()
	_sticker_grid.columns = 4
	_sticker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sticker_grid.add_theme_constant_override("h_separation", 10)
	_sticker_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_sticker_grid)


func _refresh_all() -> void:
	_album_tab_btn.text = GameState.tr_text("🗺️ Mapa & Coleção", "🗺️ Map & Collectibles")
	_hats_tab_btn.text = GameState.tr_text("🎩 Adesivos & Chapéus", "🎩 Stickers & Hats")
	_close_btn.text = GameState.tr_text("✕ Ocultar", "✕ Close")

	if _active_tab == "album":
		_style_btn(_album_tab_btn, Color(0.28, 0.64, 0.90), Color(0.16, 0.42, 0.68), Color.WHITE)
		_style_btn(_hats_tab_btn, Color(0.92, 0.89, 0.80), Color(0.76, 0.70, 0.58), NAVY)
		_album_page.visible = true
		_hats_page.visible = false
	else:
		_style_btn(_album_tab_btn, Color(0.92, 0.89, 0.80), Color(0.76, 0.70, 0.58), NAVY)
		_style_btn(_hats_tab_btn, Color(0.93, 0.54, 0.30), Color(0.72, 0.34, 0.14), Color.WHITE)
		_album_page.visible = false
		_hats_page.visible = true

	var st_count := GameState.unlocked_stickers.size()
	var map_count := GameState.map_pieces.size()
	_status_banner.text = GameState.tr_text(
		"Mapa: %d/3  •  Adesivos: %d/%d" % [map_count, st_count, _get_stickers().size()],
		"Map: %d/3  •  Stickers: %d/%d" % [map_count, st_count, _get_stickers().size()]
	)

	_rebuild_sticker_borders()
	_map_canvas.queue_redraw()
	_rebuild_polaroids()
	_rebuild_location_tabs()
	_rebuild_collectible_grid()
	_rebuild_hats_and_stickers_tab()


func _on_draw_treasure_map() -> void:
	var c := _map_canvas
	var sz := c.size
	if sz.x < 20.0 or sz.y < 20.0:
		return

	var w := sz.x
	var h := sz.y
	var third := w / 3.0
	var font := ThemeDB.fallback_font

	var pieces := [
		{"id": "bandit", "label_pt": "1. Pedaço Bandit", "label_en": "1. Bandit Piece", "bg": Color(0.84, 0.94, 0.78), "hill": Color(0.60, 0.82, 0.48)},
		{"id": "stripe", "label_pt": "2. Tio Stripe", "label_en": "2. Uncle Stripe", "bg": Color(0.82, 0.93, 0.96), "hill": Color(0.54, 0.78, 0.85)},
		{"id": "rad", "label_pt": "3. Tio Rad", "label_en": "3. Uncle Rad", "bg": Color(0.98, 0.90, 0.74), "hill": Color(0.94, 0.76, 0.46)},
	]

	for i in 3:
		var p: Dictionary = pieces[i]
		var pid: String = p["id"]
		var unlocked := GameState.map_pieces.has(pid)
		var rx := float(i) * third + 4.0
		var rect := Rect2(rx, 4.0, third - 8.0, h - 8.0)

		if unlocked:
			c.draw_rect(rect, p["bg"])
			c.draw_circle(Vector2(rx + (third - 8.0) * 0.5, h * 0.52), 36.0, p["hill"])
			c.draw_rect(rect, Color(0.45, 0.65, 0.38), false, 2.5)
		else:
			c.draw_rect(rect, Color(0.95, 0.93, 0.88))
			c.draw_rect(rect, Color(0.80, 0.75, 0.66), false, 2.0)

		if i > 0:
			c.draw_line(Vector2(rx - 4.0, 12.0), Vector2(rx - 4.0, h - 12.0), Color(0.75, 0.68, 0.56), 2.0)

	# Dashed treasure trail across the 3 pieces
	var trail := [
		Vector2(w * 0.12, h * 0.30),
		Vector2(w * 0.25, h * 0.65),
		Vector2(w * 0.45, h * 0.48),
		Vector2(w * 0.62, h * 0.62),
		Vector2(w * 0.86, h * 0.35),
	]
	for j in trail.size() - 1:
		_draw_dashed_line(c, trail[j], trail[j + 1], Color(0.55, 0.36, 0.22, 0.65), 3.0)

	# Red X on piece 3
	var x_pos := Vector2(w * 0.86, h * 0.35)
	var x_col := Color(0.90, 0.24, 0.20) if GameState.map_pieces.has("rad") else SEPIA_LOCK
	c.draw_line(x_pos + Vector2(-10, -10), x_pos + Vector2(10, 10), x_col, 4.0)
	c.draw_line(x_pos + Vector2(10, -10), x_pos + Vector2(-10, 10), x_col, 4.0)

	if font != null:
		for i in 3:
			var p: Dictionary = pieces[i]
			var unlocked := GameState.map_pieces.has(p["id"])
			var txt := GameState.tr_text(p["label_pt"], p["label_en"])
			var col := NAVY if unlocked else Color(0.56, 0.50, 0.42)
			c.draw_string(font, Vector2(float(i) * third + 14.0, h - 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, int(third - 24.0), 14, col)


func _draw_dashed_line(c: Control, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var dist := a.distance_to(b)
	var steps := int(dist / 14.0)
	if steps < 1:
		return
	var dir := (b - a).normalized()
	for i in range(0, steps, 2):
		var p1 := a + dir * (float(i) * 14.0)
		var p2 := a + dir * minf(float(i + 1) * 14.0, dist)
		c.draw_line(p1, p2, col, width)


func _rebuild_polaroids() -> void:
	for ch in _polaroid_grid.get_children():
		ch.queue_free()

	var episodes: Array = _catalog.get("episodes", [])
	for ep in episodes:
		if not (ep is Dictionary):
			continue
		var ep_id := str(ep.get("id", ""))
		var playable := bool(ep.get("playable", false))
		var completed := GameState.completed_episodes.has(ep_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var border_col := Color(0.32, 0.66, 0.90) if playable else Color(0.82, 0.77, 0.68)
		card.add_theme_stylebox_override("panel", _make_panel_style(Color.WHITE, border_col, 14, 3))
		_polaroid_grid.add_child(card)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var photo_box := ColorRect.new()
		photo_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		photo_box.color = Color(0.58, 0.85, 0.98) if playable else Color(0.88, 0.85, 0.79)
		vbox.add_child(photo_box)

		var photo_lbl := Label.new()
		photo_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		photo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		photo_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		photo_lbl.add_theme_font_size_override("font_size", 18)
		photo_lbl.add_theme_color_override("font_color", NAVY if playable else Color(0.45, 0.41, 0.36))
		if playable:
			photo_lbl.text = ("✅ " if completed else "🎈 ") + GameState.tr_text(ep.get("title_pt", ""), ep.get("title_en", ""))
		else:
			photo_lbl.text = "🔒 " + GameState.tr_text(ep.get("title_pt", ""), ep.get("title_en", ""))
		photo_box.add_child(photo_lbl)

		if playable:
			var play_btn := Button.new()
			play_btn.custom_minimum_size = Vector2(0, 32)
			play_btn.add_theme_font_size_override("font_size", 15)
			play_btn.text = GameState.tr_text("Jogar Episódio 1", "Play Episode 1")
			_style_btn(play_btn, Color(0.36, 0.72, 0.94), Color(0.18, 0.46, 0.70), Color.WHITE)
			play_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_click")
				SceneRouter.goto_episode_title(
					ep_id,
					str(ep.get("card_title_pt", "FÉRIAS!")),
					str(ep.get("card_title_en", "HOLIDAYS!")),
					str(ep.get("icon_type", "balloon")),
					str(ep.get("next_scene", "res://scenes/episodes/heeler_house.tscn"))
				)
			)
			vbox.add_child(play_btn)
		else:
			var soon_lbl := Label.new()
			soon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			soon_lbl.add_theme_font_size_override("font_size", 13)
			soon_lbl.add_theme_color_override("font_color", Color(0.55, 0.49, 0.42))
			soon_lbl.text = GameState.tr_text("Em breve — Marcos 2–4", "Coming soon — Milestones 2–4")
			vbox.add_child(soon_lbl)


func _rebuild_location_tabs() -> void:
	for ch in _loc_tabs_hbox.get_children():
		ch.queue_free()

	var locations: Array = _catalog.get("locations", [])
	for loc in locations:
		if not (loc is Dictionary):
			continue
		var loc_id := str(loc.get("id", ""))
		var playable := bool(loc.get("playable", false))
		var tab_bg := Color.html(str(loc.get("tab_bg", "#AEE3FA"))) if playable else Color(0.86, 0.84, 0.80)
		var border := Color.html(str(loc.get("color", "#55B7E8"))) if playable else Color(0.66, 0.63, 0.58)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(106, 92)
		btn.add_theme_font_size_override("font_size", 13)
		btn.text = ("%s\n%s" % [
			_location_emoji(loc_id, playable),
			GameState.tr_text(str(loc.get("name_pt", "")), str(loc.get("name_en", "")))
		])
		_style_btn(btn, tab_bg, border, NAVY if playable else Color(0.45, 0.43, 0.40))
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			if playable:
				SceneRouter.goto_location(loc_id)
			else:
				_status_banner.text = GameState.tr_text(
					str(loc.get("milestone_pt", "Em breve — Marcos 2–4")),
					str(loc.get("milestone_en", "Coming soon — Milestones 2–4"))
				)
		)
		_loc_tabs_hbox.add_child(btn)


func _rebuild_collectible_grid() -> void:
	for ch in _collectible_grid.get_children():
		ch.queue_free()

	var ctypes: Array = _catalog.get("collectible_types", [])
	var locations: Array = _catalog.get("locations", [])

	for ct in ctypes:
		if not (ct is Dictionary):
			continue
		var ctype_id := str(ct.get("id", ""))
		var ct_color := Color.html(str(ct.get("color", "#589BE5")))

		for loc in locations:
			if not (loc is Dictionary):
				continue
			var loc_id := str(loc.get("id", ""))
			var key := "%s_%s" % [loc_id, ctype_id]
			var count := int(GameState.collectibles.get(key, 0))
			var unlocked_loc := bool(loc.get("playable", false))

			var cell := PanelContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var bg := Color(1.0, 0.99, 0.96) if count > 0 else Color(0.95, 0.93, 0.89)
			var border := ct_color if count > 0 else Color(0.84, 0.80, 0.72)
			cell.add_theme_stylebox_override("panel", _make_panel_style(bg, border, 12, 2))
			_collectible_grid.add_child(cell)

			var vbox := VBoxContainer.new()
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_theme_constant_override("separation", 4)
			cell.add_child(vbox)

			var icon := Control.new()
			icon.custom_minimum_size = Vector2(44, 42)
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var draw_col := ct_color if count > 0 else (Color(0.68, 0.65, 0.60) if unlocked_loc else SEPIA_LOCK)
			icon.draw.connect(func() -> void:
				_draw_collectible_icon(icon, ctype_id, draw_col, count > 0)
			)
			vbox.add_child(icon)

			var cnt_lbl := Label.new()
			cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cnt_lbl.add_theme_font_size_override("font_size", 14)
			cnt_lbl.add_theme_color_override("font_color", NAVY if count > 0 else Color(0.55, 0.50, 0.44))
			cnt_lbl.text = "%d/3" % count
			vbox.add_child(cnt_lbl)


func _rebuild_sticker_borders() -> void:
	for ch in _top_border_hbox.get_children():
		ch.queue_free()
	for ch in _bottom_border_hbox.get_children():
		ch.queue_free()

	var stickers := _get_stickers()
	for i in mini(stickers.size(), 14):
		var st: Dictionary = stickers[i]
		var st_id := str(st.get("id", ""))
		var unlocked := GameState.unlocked_stickers.has(st_id)
		var col := Color.html(str(st.get("color", "#EE4C45"))) if unlocked else SEPIA_LOCK

		var pill := Control.new()
		pill.custom_minimum_size = Vector2(36, 36)
		pill.tooltip_text = GameState.tr_text(str(st.get("name_pt", "")), str(st.get("name_en", "")))
		pill.draw.connect(func() -> void:
			pill.draw_circle(Vector2(18, 18), 16.0, Color.WHITE if unlocked else Color(0.92, 0.88, 0.80))
			pill.draw_circle(Vector2(18, 18), 12.0, col)
		)
		if i < 7:
			_top_border_hbox.add_child(pill)
		else:
			_bottom_border_hbox.add_child(pill)


func _rebuild_hats_and_stickers_tab() -> void:
	var hat_title := _hats_page.find_child("HatTitle", true, false) as Label
	if hat_title:
		hat_title.text = GameState.tr_text("🎩 Chapéus da Família", "🎩 Family Dress-Up Hats")
	var st_title := _hats_page.find_child("StickerTitle", true, false) as Label
	if st_title:
		st_title.text = GameState.tr_text("⭐ Coleção de Adesivos", "⭐ Sticker Collection")

	for ch_id in _char_buttons.keys():
		var btn: Button = _char_buttons[ch_id]
		if ch_id == _selected_char:
			_style_btn(btn, Color(0.32, 0.68, 0.92), Color(0.14, 0.42, 0.68), Color.WHITE)
		else:
			_style_btn(btn, Color(0.92, 0.90, 0.84), Color(0.75, 0.71, 0.62), NAVY)

	for ch in _hat_grid.get_children():
		ch.queue_free()

	var current_hat := str(GameState.equipped_hats.get(_selected_char, "none"))
	var hats: Array = _catalog.get("hats", [])
	for h in hats:
		if not (h is Dictionary):
			continue
		var hid := str(h.get("id", "none"))
		var selected := (hid == current_hat)
		var h_col := Color.html(str(h.get("color", "#CCCCCC")))

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 86)
		btn.add_theme_font_size_override("font_size", 18)
		var label_txt := GameState.tr_text(str(h.get("name_pt", hid)), str(h.get("name_en", hid)))
		btn.text = ("✓ " if selected else "") + label_txt
		_style_btn(
			btn,
			h_col.lightened(0.28) if selected else Color(0.97, 0.96, 0.92),
			Color(0.18, 0.56, 0.85) if selected else Color(0.80, 0.76, 0.68),
			NAVY
		)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sparkle")
			if GameState.has_method("set_equipped_hat"):
				GameState.set_equipped_hat(_selected_char, hid)
			else:
				GameState.equipped_hats[_selected_char] = hid
				GameState.state_changed.emit()
			SaveSync.save_local()
			_refresh_all()
		)
		_hat_grid.add_child(btn)

	for ch in _sticker_grid.get_children():
		ch.queue_free()

	for st in _get_stickers():
		var st_id := str(st.get("id", ""))
		var unlocked := GameState.unlocked_stickers.has(st_id)
		var st_col := Color.html(str(st.get("color", "#EE4C45")))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(120, 108)
		card.add_theme_stylebox_override("panel", _make_panel_style(
			Color.WHITE if unlocked else Color(0.94, 0.91, 0.85),
			st_col if unlocked else Color(0.82, 0.77, 0.68),
			14, 3
		))
		_sticker_grid.add_child(card)

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)

		var art := Control.new()
		art.custom_minimum_size = Vector2(46, 46)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art.draw.connect(func() -> void:
			art.draw_circle(Vector2(23, 23), 20.0, st_col if unlocked else SEPIA_LOCK)
			if unlocked:
				art.draw_circle(Vector2(17, 17), 5.0, Color(1, 1, 1, 0.55))
		)
		vbox.add_child(art)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", NAVY if unlocked else Color(0.55, 0.49, 0.42))
		lbl.text = GameState.tr_text(str(st.get("name_pt", "")), str(st.get("name_en", "")))
		vbox.add_child(lbl)


func _draw_collectible_icon(c: Control, ctype_id: String, col: Color, filled: bool) -> void:
	var center := Vector2(22, 21)
	match ctype_id:
		"books":
			c.draw_rect(Rect2(center.x - 14, center.y - 11, 13, 22), col)
			c.draw_rect(Rect2(center.x + 1, center.y - 11, 13, 22), col.lightened(0.15))
		"toys":
			c.draw_circle(center, 13.0, col)
			if filled:
				c.draw_circle(center + Vector2(-4, -4), 4.0, Color(1, 1, 1, 0.6))
		"nature":
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -14),
				center + Vector2(12, 2),
				center + Vector2(0, 14),
				center + Vector2(-12, 2),
			]), col)
		"popsicles":
			c.draw_rect(Rect2(center.x - 9, center.y - 14, 18, 22), col)
			c.draw_rect(Rect2(center.x - 3, center.y + 8, 6, 9), Color(0.84, 0.68, 0.44))


func _location_emoji(loc_id: String, playable: bool) -> String:
	if not playable:
		return "🔒"
	match loc_id:
		"heeler_house": return "🏡"
		"backyard": return "🌳"
		"playground": return "🛝"
		"creek": return "💧"
		"beach": return "🏖️"
		_: return "📍"


func _get_stickers() -> Array:
	var arr: Variant = _catalog.get("stickers", [])
	return arr if arr is Array else []


func _make_panel_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _style_btn(btn: Button, bg: Color, border: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.border_width_bottom = 5
	normal.set_corner_radius_all(14)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.06)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.06)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
