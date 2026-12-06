extends Control

const NAVY := Color(0.11, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91)
const SKY_ACCENT := Color(0.28, 0.66, 0.90)

const BG_PATHS := {
	"title": "res://assets/art/bg_title_heeler_house.png",
	"ep1_holidays": "res://assets/art/bg_heeler_playroom.png",
	"ep2_rescue": "res://assets/art/bg_playground.png",
	"ep3_chattermax": "res://assets/art/bg_backyard.png",
	"ep4_treasure": "res://assets/art/bg_creek.png",
	"beach": "res://assets/art/bg_beach.png",
	"keepy_uppy": "res://assets/art/bg_heeler_playroom.png",
	"ground_is_lava": "res://assets/art/bg_playground.png",
	"chattermax_chase": "res://assets/art/bg_backyard.png",
	"magic_xylophone": "res://assets/art/bg_creek.png",
}

var _anim_time: float = 0.0
var _fx_overlay: Control
var _balloon_node: Control

var _char_nodes: Array[Dictionary] = []
var _banner_title: Label
var _banner_sub: Label

var _play_hero_btn: Button
var _characters_btn: Button
var _episodes_btn: Button
var _minigames_btn: Button
var _sticker_btn: Button
var _lang_btn: Button
var _gear_btn: Button
var _status_dot: ColorRect

var _episodes_modal: Control
var _minigames_modal: Control
var _settings_modal: Control

var _ep_modal_title: Label
var _ep_cards_box: GridContainer
var _beach_modal_btn: Button
var _ep_close_btn: Button

var _mg_modal_title: Label
var _mg_cards_box: GridContainer
var _mg_close_btn: Button

var _settings_title: Label
var _music_toggle_btn: Button
var _sfx_toggle_btn: Button
var _cloud_heading: Label
var _family_code_label: Label
var _sync_status_label: Label
var _settings_sync_dot: ColorRect
var _url_input: LineEdit
var _pair_input: LineEdit
var _pair_btn: Button
var _sync_btn: Button
var _settings_close_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_signals()
	_refresh_texts()
	_refresh_sync_status(SaveSync.sync_status)
	if not SaveSync.backend_base_url.is_empty():
		_url_input.text = SaveSync.backend_base_url
	if DisplayServer.get_name() != "headless":
		AudioManager.play_music("menu")


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)
	if GameState.active_character_changed.is_connected(_on_active_character_changed):
		GameState.active_character_changed.disconnect(_on_active_character_changed)
	if GameState.state_changed.is_connected(_refresh_texts):
		GameState.state_changed.disconnect(_refresh_texts)
	if SaveSync.sync_status_changed.is_connected(_refresh_sync_status):
		SaveSync.sync_status_changed.disconnect(_refresh_sync_status)


func _on_active_character_changed(_char_id: String) -> void:
	_refresh_texts()


func _process(delta: float) -> void:
	_anim_time += delta
	if is_instance_valid(_fx_overlay):
		_fx_overlay.queue_redraw()
	if is_instance_valid(_balloon_node):
		_balloon_node.queue_redraw()
	for entry in _char_nodes:
		var node: TextureRect = entry["node"]
		if is_instance_valid(node):
			var cid: String = str(entry["id"])
			var is_active := (cid == GameState.active_character)
			var base_y: float = float(entry["base_y"])
			var phase: float = float(entry["phase"])
			var hop := absf(sin(_anim_time * 4.2 + phase)) * 12.0 if is_active else 0.0
			node.position.y = base_y + sin(_anim_time * 3.0 + phase) * 8.0 - hop
			node.rotation = sin(_anim_time * 2.1 + phase) * 0.025
			node.scale = Vector2(1.08, 1.08) if is_active else Vector2(0.96, 0.96)
			node.modulate = Color.WHITE if is_active else Color(0.95, 0.96, 0.98, 0.90)


func _build_ui() -> void:
	# Full-bleed painted Heeler House backdrop
	var bg_tex := _load_tex(BG_PATHS["title"])
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(bg)
	else:
		var fallback_bg := ColorRect.new()
		fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_bg.color = Color(0.45, 0.78, 0.95)
		add_child(fallback_bg)

	# Soft sky vignette + drifting clouds + falling pink Poinciana petals
	_fx_overlay = Control.new()
	_fx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_on_draw_fx)
	add_child(_fx_overlay)

	# Centerpiece characters stage (absolute layout relative to 1400x876 canvas)
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	var char_specs := [
		{"id": "bandit", "x": 365.0, "y": 355.0, "w": 210.0, "h": 280.0, "phase": 0.0},
		{"id": "chilli", "x": 825.0, "y": 360.0, "w": 205.0, "h": 275.0, "phase": 1.6},
		{"id": "bluey", "x": 525.0, "y": 420.0, "w": 175.0, "h": 225.0, "phase": 0.8},
		{"id": "bingo", "x": 690.0, "y": 438.0, "w": 160.0, "h": 208.0, "phase": 2.4},
	]
	for spec in char_specs:
		var tr := TextureRect.new()
		tr.position = Vector2(float(spec["x"]), float(spec["y"]))
		tr.size = Vector2(float(spec["w"]), float(spec["h"]))
		tr.pivot_offset = tr.size * Vector2(0.5, 0.85)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ctex := _load_tex("res://assets/sprites/char_%s.png" % spec["id"])
		if ctex != null:
			tr.texture = ctex
		stage.add_child(tr)
		_char_nodes.append({"id": str(spec["id"]), "node": tr, "base_y": float(spec["y"]), "phase": float(spec["phase"])})

	# Bouncing glossy red balloon floating above Bluey & Bingo
	_balloon_node = Control.new()
	_balloon_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_balloon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon_node.draw.connect(_on_draw_balloon)
	stage.add_child(_balloon_node)

	# Top-Center Stylized Bluey Title Banner
	var banner_wrap := PanelContainer.new()
	banner_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner_wrap.offset_left = 340
	banner_wrap.offset_right = -340
	banner_wrap.offset_top = 24
	banner_wrap.offset_bottom = 166
	banner_wrap.add_theme_stylebox_override("panel", _make_card_style(Color(0.99, 0.97, 0.91, 0.96), Color(0.18, 0.48, 0.78), 32, 6))
	add_child(banner_wrap)

	var banner_vbox := VBoxContainer.new()
	banner_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_vbox.add_theme_constant_override("separation", 2)
	banner_wrap.add_child(banner_vbox)

	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 52)
	_banner_title.add_theme_color_override("font_color", Color(0.24, 0.62, 0.90))
	_banner_title.add_theme_color_override("font_outline_color", NAVY)
	_banner_title.add_theme_constant_override("outline_size", 8)
	banner_vbox.add_child(_banner_title)

	_banner_sub = Label.new()
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_size_override("font_size", 22)
	_banner_sub.add_theme_color_override("font_color", Color(0.89, 0.44, 0.22))
	_banner_sub.add_theme_color_override("font_outline_color", Color.WHITE)
	_banner_sub.add_theme_constant_override("outline_size", 4)
	banner_vbox.add_child(_banner_sub)

	# Top-Right Discreet Language Pill + Settings/Cloud Gear
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -280
	top_right.offset_top = 26
	top_right.offset_right = -28
	top_right.offset_bottom = 86
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 12)
	add_child(top_right)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(126, 54)
	_lang_btn.add_theme_font_size_override("font_size", 18)
	_style_cartoon_button(_lang_btn, Color(0.99, 0.84, 0.28), Color(0.76, 0.54, 0.08), NAVY, 24)
	top_right.add_child(_lang_btn)

	var gear_wrap := Control.new()
	gear_wrap.custom_minimum_size = Vector2(58, 54)
	top_right.add_child(gear_wrap)

	_gear_btn = Button.new()
	_gear_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gear_btn.text = "⚙"
	_gear_btn.add_theme_font_size_override("font_size", 26)
	_style_cartoon_button(_gear_btn, CREAM, Color(0.24, 0.50, 0.76), NAVY, 24)
	gear_wrap.add_child(_gear_btn)

	_status_dot = ColorRect.new()
	_status_dot.position = Vector2(42, 4)
	_status_dot.size = Vector2(13, 13)
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_wrap.add_child(_status_dot)

	# Bottom Console Action Bar (Hero JOGAR! + Personagens + Episódios + Minigames + Adesivos)
	var bottom_bar := PanelContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_left = 48
	bottom_bar.offset_right = -48
	bottom_bar.offset_top = -134
	bottom_bar.offset_bottom = -28
	bottom_bar.add_theme_stylebox_override("panel", _make_card_style(Color(0.99, 0.97, 0.91, 0.92), Color(0.22, 0.52, 0.80), 34, 5))
	add_child(bottom_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_hbox.add_theme_constant_override("separation", 12)
	bottom_bar.add_child(bar_hbox)

	_play_hero_btn = Button.new()
	_play_hero_btn.custom_minimum_size = Vector2(230, 74)
	_play_hero_btn.add_theme_font_size_override("font_size", 28)
	_style_cartoon_button(_play_hero_btn, Color(0.95, 0.36, 0.26), Color(0.68, 0.16, 0.12), Color.WHITE, 28)
	bar_hbox.add_child(_play_hero_btn)

	_characters_btn = Button.new()
	_characters_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_characters_btn.custom_minimum_size = Vector2(0, 68)
	_characters_btn.add_theme_font_size_override("font_size", 19)
	_style_cartoon_button(_characters_btn, Color(0.62, 0.44, 0.88), Color(0.40, 0.24, 0.66), Color.WHITE, 24)
	bar_hbox.add_child(_characters_btn)

	_episodes_btn = Button.new()
	_episodes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_episodes_btn.custom_minimum_size = Vector2(0, 68)
	_episodes_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_episodes_btn, Color(0.26, 0.66, 0.90), Color(0.14, 0.42, 0.68), Color.WHITE, 24)
	bar_hbox.add_child(_episodes_btn)

	_minigames_btn = Button.new()
	_minigames_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minigames_btn.custom_minimum_size = Vector2(0, 68)
	_minigames_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_minigames_btn, Color(0.96, 0.62, 0.22), Color(0.74, 0.40, 0.08), Color.WHITE, 24)
	bar_hbox.add_child(_minigames_btn)

	_sticker_btn = Button.new()
	_sticker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sticker_btn.custom_minimum_size = Vector2(0, 68)
	_sticker_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_sticker_btn, Color(0.42, 0.77, 0.36), Color(0.22, 0.52, 0.18), Color.WHITE, 24)
	bar_hbox.add_child(_sticker_btn)

	# Build Drawers / Modals (hidden initially)
	_build_episodes_modal()
	_build_minigames_modal()
	_build_settings_modal()


func _build_episodes_modal() -> void:
	_episodes_modal = _make_modal_backdrop()
	add_child(_episodes_modal)

	var card := _make_modal_card(980, 660)
	_episodes_modal.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	_ep_modal_title = Label.new()
	_ep_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ep_modal_title.add_theme_font_size_override("font_size", 30)
	_ep_modal_title.add_theme_color_override("font_color", NAVY)
	head.add_child(_ep_modal_title)

	_ep_close_btn = Button.new()
	_ep_close_btn.custom_minimum_size = Vector2(120, 48)
	_ep_close_btn.add_theme_font_size_override("font_size", 18)
	_style_cartoon_button(_ep_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE, 16)
	_ep_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_episodes_modal.visible = false
	)
	head.add_child(_ep_close_btn)

	_ep_cards_box = GridContainer.new()
	_ep_cards_box.columns = 2
	_ep_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ep_cards_box.add_theme_constant_override("h_separation", 16)
	_ep_cards_box.add_theme_constant_override("v_separation", 14)
	vbox.add_child(_ep_cards_box)

	_beach_modal_btn = Button.new()
	_beach_modal_btn.custom_minimum_size = Vector2(0, 62)
	_beach_modal_btn.add_theme_font_size_override("font_size", 21)
	_style_cartoon_button(_beach_modal_btn, Color(0.95, 0.58, 0.28), Color(0.74, 0.36, 0.12), Color.WHITE, 18)
	_beach_modal_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.goto_location("beach")
	)
	vbox.add_child(_beach_modal_btn)


func _build_minigames_modal() -> void:
	_minigames_modal = _make_modal_backdrop()
	add_child(_minigames_modal)

	var card := _make_modal_card(940, 580)
	_minigames_modal.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	_mg_modal_title = Label.new()
	_mg_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mg_modal_title.add_theme_font_size_override("font_size", 30)
	_mg_modal_title.add_theme_color_override("font_color", NAVY)
	head.add_child(_mg_modal_title)

	_mg_close_btn = Button.new()
	_mg_close_btn.custom_minimum_size = Vector2(120, 48)
	_mg_close_btn.add_theme_font_size_override("font_size", 18)
	_style_cartoon_button(_mg_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE, 16)
	_mg_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_minigames_modal.visible = false
	)
	head.add_child(_mg_close_btn)

	_mg_cards_box = GridContainer.new()
	_mg_cards_box.columns = 2
	_mg_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mg_cards_box.add_theme_constant_override("h_separation", 16)
	_mg_cards_box.add_theme_constant_override("v_separation", 14)
	vbox.add_child(_mg_cards_box)


func _build_settings_modal() -> void:
	_settings_modal = _make_modal_backdrop()
	add_child(_settings_modal)

	var card := _make_modal_card(640, 520)
	_settings_modal.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	_settings_title = Label.new()
	_settings_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_title.add_theme_font_size_override("font_size", 28)
	_settings_title.add_theme_color_override("font_color", NAVY)
	head.add_child(_settings_title)

	_settings_close_btn = Button.new()
	_settings_close_btn.custom_minimum_size = Vector2(110, 44)
	_settings_close_btn.add_theme_font_size_override("font_size", 17)
	_style_cartoon_button(_settings_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE, 14)
	_settings_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_settings_modal.visible = false
	)
	head.add_child(_settings_close_btn)

	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 12)
	vbox.add_child(audio_row)

	_music_toggle_btn = Button.new()
	_music_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_toggle_btn.custom_minimum_size = Vector2(0, 50)
	_music_toggle_btn.add_theme_font_size_override("font_size", 18)
	_music_toggle_btn.pressed.connect(func() -> void:
		AudioManager.set_music_muted(not AudioManager.music_muted)
		AudioManager.play_sfx("ui_click")
		_refresh_texts()
	)
	audio_row.add_child(_music_toggle_btn)

	_sfx_toggle_btn = Button.new()
	_sfx_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_toggle_btn.custom_minimum_size = Vector2(0, 50)
	_sfx_toggle_btn.add_theme_font_size_override("font_size", 18)
	_sfx_toggle_btn.pressed.connect(func() -> void:
		AudioManager.set_sfx_muted(not AudioManager.sfx_muted)
		if not AudioManager.sfx_muted:
			AudioManager.play_sfx("ui_click")
		_refresh_texts()
	)
	audio_row.add_child(_sfx_toggle_btn)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var sync_head := HBoxContainer.new()
	sync_head.add_theme_constant_override("separation", 10)
	vbox.add_child(sync_head)

	_cloud_heading = Label.new()
	_cloud_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_heading.add_theme_font_size_override("font_size", 22)
	_cloud_heading.add_theme_color_override("font_color", NAVY)
	sync_head.add_child(_cloud_heading)

	_settings_sync_dot = ColorRect.new()
	_settings_sync_dot.custom_minimum_size = Vector2(14, 14)
	_settings_sync_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync_head.add_child(_settings_sync_dot)

	_sync_status_label = Label.new()
	_sync_status_label.add_theme_font_size_override("font_size", 16)
	_sync_status_label.add_theme_color_override("font_color", NAVY)
	sync_head.add_child(_sync_status_label)

	_family_code_label = Label.new()
	_family_code_label.add_theme_font_size_override("font_size", 18)
	_family_code_label.add_theme_color_override("font_color", Color(0.18, 0.44, 0.70))
	vbox.add_child(_family_code_label)

	_url_input = LineEdit.new()
	_url_input.custom_minimum_size = Vector2(0, 44)
	_url_input.placeholder_text = "https://143.47.116.241.nip.io"
	_url_input.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_url_input)

	var pair_row := HBoxContainer.new()
	pair_row.add_theme_constant_override("separation", 10)
	vbox.add_child(pair_row)

	_pair_input = LineEdit.new()
	_pair_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_input.custom_minimum_size = Vector2(0, 44)
	_pair_input.placeholder_text = "BLUEY-XXXX"
	_pair_input.add_theme_font_size_override("font_size", 16)
	pair_row.add_child(_pair_input)

	_pair_btn = Button.new()
	_pair_btn.custom_minimum_size = Vector2(124, 44)
	_pair_btn.add_theme_font_size_override("font_size", 17)
	_style_cartoon_button(_pair_btn, Color(0.95, 0.62, 0.24), Color(0.75, 0.44, 0.12), Color.WHITE, 14)
	pair_row.add_child(_pair_btn)

	_sync_btn = Button.new()
	_sync_btn.custom_minimum_size = Vector2(0, 52)
	_sync_btn.add_theme_font_size_override("font_size", 20)
	_style_cartoon_button(_sync_btn, Color(0.24, 0.56, 0.85), Color(0.14, 0.37, 0.61), Color.WHITE, 16)
	vbox.add_child(_sync_btn)


func _on_draw_fx() -> void:
	if not is_instance_valid(_fx_overlay):
		return
	var sz := _fx_overlay.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# Soft drifting clouds
	for i in 4:
		var cx := fmod(160.0 + float(i) * 380.0 + _anim_time * (12.0 + float(i) * 2.0), sz.x + 280.0) - 140.0
		var cy := 74.0 + float(i % 2) * 58.0
		var c := Color(1.0, 1.0, 1.0, 0.58)
		_fx_overlay.draw_circle(Vector2(cx, cy), 34.0, c)
		_fx_overlay.draw_circle(Vector2(cx - 28.0, cy + 8.0), 24.0, c)
		_fx_overlay.draw_circle(Vector2(cx + 30.0, cy + 8.0), 26.0, c)

	# Golden active-character halo beneath chosen character on stage
	for entry in _char_nodes:
		if str(entry["id"]) == GameState.active_character:
			var n: TextureRect = entry["node"]
			if is_instance_valid(n):
				var foot := Vector2(n.position.x + n.size.x * 0.5, float(entry["base_y"]) + n.size.y * 0.88)
				_fx_overlay.draw_circle(foot, 70.0, Color(0.99, 0.84, 0.24, 0.42))
				_fx_overlay.draw_arc(foot, 70.0, 0.0, TAU, 36, Color(0.99, 0.88, 0.32, 0.92), 4.0)
	# Falling pink Poinciana petals
	var petal_cols := [Color(0.96, 0.56, 0.66, 0.72), Color(0.98, 0.74, 0.80, 0.68), Color(0.93, 0.42, 0.52, 0.65)]
	for j in 14:
		var px := fmod(float(j * 117) + sin(_anim_time * 1.1 + float(j)) * 42.0 + _anim_time * 18.0, sz.x)
		var py := fmod(float(j * 79) + _anim_time * (38.0 + float(j % 3) * 12.0), sz.y)
		var col: Color = petal_cols[j % petal_cols.size()]
		_fx_overlay.draw_circle(Vector2(px, py), 5.5, col)


func _on_draw_balloon() -> void:
	if not is_instance_valid(_balloon_node):
		return
	var pos := Vector2(695.0 + sin(_anim_time * 1.8) * 14.0, 295.0 + sin(_anim_time * 2.7) * 16.0)
	var pts := PackedVector2Array()
	for i in 10:
		var t := float(i) / 9.0
		pts.append(pos + Vector2(sin(_anim_time * 3.0 + t * 4.0) * 6.0, 38.0 + t * 58.0))
	_balloon_node.draw_polyline(pts, Color(0.98, 0.98, 1.0, 0.92), 3.0)
	_balloon_node.draw_colored_polygon(PackedVector2Array([
		pos + Vector2(-7, 42),
		pos + Vector2(7, 42),
		pos + Vector2(0, 32),
	]), Color(0.84, 0.16, 0.16))
	_balloon_node.draw_circle(pos, 40.0, Color(0.55, 0.10, 0.10))
	_balloon_node.draw_circle(pos, 36.0, Color(0.94, 0.23, 0.22))
	_balloon_node.draw_circle(pos + Vector2(-12.0, -13.0), 9.0, Color(1.0, 0.72, 0.70, 0.78))
	_balloon_node.draw_circle(pos + Vector2(-17.0, -20.0), 3.5, Color(1.0, 1.0, 1.0, 0.85))


func _connect_signals() -> void:
	_play_hero_btn.pressed.connect(_on_hero_play_pressed)
	_characters_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.open_character_select()
	)
	_episodes_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_rebuild_episode_cards()
		_episodes_modal.visible = true
	)
	_minigames_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_rebuild_minigame_cards()
		_minigames_modal.visible = true
	)
	_sticker_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.open_sticker_book()
	)
	_lang_btn.pressed.connect(_on_lang_pressed)
	_gear_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_settings_modal.visible = true
	)
	_pair_btn.pressed.connect(_on_pair_pressed)
	_sync_btn.pressed.connect(_on_sync_pressed)

	GameState.language_changed.connect(_on_language_changed)
	GameState.active_character_changed.connect(_on_active_character_changed)
	GameState.state_changed.connect(_refresh_texts)
	SaveSync.sync_status_changed.connect(_refresh_sync_status)


func _on_language_changed(_lang: String) -> void:
	_refresh_texts()


func _refresh_texts() -> void:
	_banner_title.text = "BLUEY"
	_banner_sub.text = GameState.tr_text("Aventura de Férias!", "Holiday Adventure!")

	var active_name := GameState.active_character.capitalize()
	_play_hero_btn.text = GameState.tr_text("▶  JOGAR!", "▶  PLAY!")
	_characters_btn.text = GameState.tr_text("Personagens (%s)" % active_name, "Characters (%s)" % active_name)
	_episodes_btn.text = GameState.tr_text("Episódios", "Episodes")
	_minigames_btn.text = GameState.tr_text("Minigames", "Minigames")
	_sticker_btn.text = GameState.tr_text("Adesivos", "Stickers")
	_lang_btn.text = "PT-BR" if GameState.language == "pt-BR" else "EN-US"

	_ep_modal_title.text = GameState.tr_text("Escolha um Episódio", "Choose an Episode")
	_ep_close_btn.text = GameState.tr_text("Fechar", "Close")
	_beach_modal_btn.text = GameState.tr_text("Praia ao Pôr do Sol (Modo Livre)", "Sunset Beach (Free-Roam)")

	_mg_modal_title.text = GameState.tr_text("Escolha um Minigame", "Choose a Minigame")
	_mg_close_btn.text = GameState.tr_text("Fechar", "Close")

	_settings_title.text = GameState.tr_text("Opções & Cloud Sync", "Settings & Cloud Sync")
	_settings_close_btn.text = GameState.tr_text("Fechar", "Close")
	_cloud_heading.text = "Cloud Sync (OCI)"
	_pair_btn.text = GameState.tr_text("Parear", "Pair")
	_sync_btn.text = GameState.tr_text("Sincronizar Agora", "Sync Now")

	var music_on := not AudioManager.music_muted
	var sfx_on := not AudioManager.sfx_muted
	_music_toggle_btn.text = GameState.tr_text(
		"Música: Ligada" if music_on else "Música: Desligada",
		"Music: On" if music_on else "Music: Off"
	)
	_sfx_toggle_btn.text = GameState.tr_text(
		"Efeitos: Ligados" if sfx_on else "Efeitos: Desligados",
		"SFX: On" if sfx_on else "SFX: Off"
	)
	_style_cartoon_button(
		_music_toggle_btn,
		Color(0.32, 0.72, 0.90) if music_on else Color(0.76, 0.78, 0.82),
		Color(0.16, 0.44, 0.68) if music_on else Color(0.56, 0.58, 0.62),
		Color.WHITE if music_on else NAVY,
		14
	)
	_style_cartoon_button(
		_sfx_toggle_btn,
		Color(0.42, 0.77, 0.36) if sfx_on else Color(0.76, 0.78, 0.82),
		Color(0.22, 0.52, 0.18) if sfx_on else Color(0.56, 0.58, 0.62),
		Color.WHITE if sfx_on else NAVY,
		14
	)

	if _episodes_modal.visible:
		_rebuild_episode_cards()
	if _minigames_modal.visible:
		_rebuild_minigame_cards()
	_refresh_sync_status(SaveSync.sync_status)


func _rebuild_episode_cards() -> void:
	for ch in _ep_cards_box.get_children():
		ch.queue_free()

	var eps := [
		{"id": "ep1_holidays", "pt": "Ep. 1: Férias!", "en": "Ep. 1: Holidays!", "col": Color(0.33, 0.71, 0.91)},
		{"id": "ep2_rescue", "pt": "Ep. 2: Resgate!", "en": "Ep. 2: Rescue!", "col": Color(0.95, 0.72, 0.24)},
		{"id": "ep3_chattermax", "pt": "Ep. 3: Chattermax!", "en": "Ep. 3: Chattermax!", "col": Color(0.83, 0.36, 0.76)},
		{"id": "ep4_treasure", "pt": "Ep. 4: Tesouro!", "en": "Ep. 4: Treasure!", "col": Color(0.32, 0.72, 0.65)},
	]
	for ep in eps:
		var ep_id: String = ep["id"]
		var done := GameState.completed_episodes.has(ep_id)
		var col: Color = ep["col"]
		var card := _make_illustrated_card(
			BG_PATHS[ep_id],
			GameState.tr_text(ep["pt"], ep["en"]),
			GameState.tr_text("Completo" if done else "Jogar Episódio", "Completed" if done else "Play Episode"),
			col,
			done,
			func() -> void:
				AudioManager.play_sfx("ui_click")
				_episodes_modal.visible = false
				SceneRouter.goto_episode(ep_id)
		)
		_ep_cards_box.add_child(card)


func _rebuild_minigame_cards() -> void:
	for ch in _mg_cards_box.get_children():
		ch.queue_free()

	var mgs := [
		{"id": "keepy_uppy", "pt": "Keepy Uppy", "en": "Keepy Uppy", "col": Color(0.93, 0.36, 0.32)},
		{"id": "ground_is_lava", "pt": "O Chão é Lava", "en": "The Ground is Lava", "col": Color(0.94, 0.56, 0.24)},
		{"id": "chattermax_chase", "pt": "Caça ao Chattermax", "en": "Chattermax Chase", "col": Color(0.60, 0.42, 0.88)},
		{"id": "magic_xylophone", "pt": "Xilofone Mágico", "en": "Magic Xylophone", "col": Color(0.28, 0.69, 0.84)},
	]
	for mg in mgs:
		var mg_id: String = mg["id"]
		var best := int(GameState.minigame_high_scores.get(mg_id, 0))
		var col: Color = mg["col"]
		var card := _make_illustrated_card(
			BG_PATHS[mg_id],
			GameState.tr_text(mg["pt"], mg["en"]),
			GameState.tr_text("Recorde: %d" % best, "Best: %d" % best),
			col,
			best > 0,
			func() -> void:
				AudioManager.play_sfx("ui_click")
				_minigames_modal.visible = false
				SceneRouter.goto_minigame(mg_id, "menu")
		)
		_mg_cards_box.add_child(card)


func _make_illustrated_card(bg_path: String, title_txt: String, sub_txt: String, accent: Color, badged: bool, on_press: Callable) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_card_style(Color.WHITE, accent, 18, 4))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var thumb_wrap := PanelContainer.new()
	thumb_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb_wrap.add_theme_stylebox_override("panel", _make_card_style(Color(0.88, 0.94, 0.98), accent.lightened(0.2), 12, 2))
	vbox.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var t := _load_tex(bg_path)
	if t != null:
		thumb.texture = t
	thumb_wrap.add_child(thumb)

	if badged:
		var star := Label.new()
		star.text = "★"
		star.position = Vector2(10, 4)
		star.add_theme_font_size_override("font_size", 26)
		star.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
		star.add_theme_color_override("font_outline_color", NAVY)
		star.add_theme_constant_override("outline_size", 4)
		thumb_wrap.add_child(star)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 52)
	btn.add_theme_font_size_override("font_size", 18)
	btn.text = "%s  •  %s" % [title_txt, sub_txt]
	_style_cartoon_button(btn, accent, accent.darkened(0.25), Color.WHITE, 14)
	btn.pressed.connect(on_press)
	vbox.add_child(btn)
	return panel


func _on_hero_play_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	for ep_id in ["ep1_holidays", "ep2_rescue", "ep3_chattermax", "ep4_treasure"]:
		if not GameState.completed_episodes.has(ep_id):
			SceneRouter.goto_episode(ep_id)
			return
	SceneRouter.goto_episode("ep1_holidays")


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


func _refresh_sync_status(status: String) -> void:
	var dot_col := Color(0.58, 0.65, 0.73)
	var status_txt := "Offline"
	match status:
		"synced":
			dot_col = Color(0.22, 0.78, 0.36)
			status_txt = GameState.tr_text("Sincronizado", "Synced")
		"syncing":
			dot_col = Color(0.95, 0.72, 0.18)
			status_txt = GameState.tr_text("Sincronizando...", "Syncing...")
		"error":
			dot_col = Color(0.90, 0.28, 0.25)
			status_txt = GameState.tr_text("Erro", "Error")

	_status_dot.color = dot_col
	_settings_sync_dot.color = dot_col
	_sync_status_label.text = status_txt
	var fc := SaveSync.family_code if not SaveSync.family_code.is_empty() else GameState.tr_text("Offline / Sem código", "Offline / Not paired")
	_family_code_label.text = GameState.tr_text("Código da Família: %s" % fc, "Family Code: %s" % fc)


func _make_modal_backdrop() -> Control:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.15, 0.27, 0.66)
	backdrop.visible = false
	return backdrop


func _make_modal_card(w: float, h: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
	card.add_theme_stylebox_override("panel", _make_card_style(CREAM, Color(0.22, 0.50, 0.78), 26, 5))
	return card


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_card_style(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.08, 0.20, 0.34, 0.20)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _style_cartoon_button(btn: Button, bg: Color, border: Color, text_col: Color, radius: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.border_width_bottom = 6
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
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
