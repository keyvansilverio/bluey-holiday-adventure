extends Control

const NAVY := Color(0.11, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91)
const GOLD := Color(0.99, 0.80, 0.20)

const HAT_DEFS := [
	{"id": "none", "pt": "Sem Chapéu", "en": "No Hat", "col": Color(0.78, 0.83, 0.89)},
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
var _subtitle_label: Label
var _close_btn: Button
var _confirm_btn: Button
var _hat_heading: Label

var _cards: Dictionary = {} # char_id -> {panel, accent, portrait, portrait_bg, badge_lbl, trait_lbl, hat_pill, hat_icon, hat_lbl, select_btn, phase, bounce}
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
		var portrait: TextureRect = info.get("portrait")
		var phase: float = float(info.get("phase", 0.0))
		var bounce_t: float = maxf(0.0, float(info.get("bounce", 0.0)) - delta)
		info["bounce"] = bounce_t

		if is_instance_valid(portrait):
			var is_sel: bool = (ch_id == _selected_id)
			var idle_bob := sin(_anim_time * 2.6 + phase) * 5.0
			var happy_hop := absf(sin(bounce_t * 14.0)) * 18.0 * (bounce_t / 0.45) if bounce_t > 0.0 else 0.0
			var breathe := 1.0 + sin(_anim_time * 2.2 + phase) * 0.018 + (0.04 if is_sel else 0.0)
			portrait.position.y = 8.0 + idle_bob - happy_hop
			portrait.scale = Vector2(breathe, breathe)
			portrait.rotation = sin(_anim_time * 1.8 + phase) * (0.03 if is_sel else 0.015)


func _input(event: InputEvent) -> void:
	if _open_cooldown > 0.0:
		return
	if event.is_action_pressed("open_sticker_book") or event.is_action_pressed("switch_char"):
		get_viewport().set_input_as_handled()
		if DisplayServer.get_name() != "headless":
			AudioManager.play_sfx("ui_click")
		SceneRouter.close_character_select()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.18, 0.34, 0.78)
	add_child(backdrop)

	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 40)
	outer.add_theme_constant_override("margin_right", 40)
	outer.add_theme_constant_override("margin_top", 26)
	outer.add_theme_constant_override("margin_bottom", 26)
	add_child(outer)

	var main_panel := PanelContainer.new()
	main_panel.add_theme_stylebox_override("panel", _make_panel_style(CREAM, Color(0.24, 0.56, 0.86), 30, 5))
	outer.add_child(main_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	main_panel.add_child(root_vbox)

	# Top Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header.add_child(title_col)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 32)
	_title_label.add_theme_color_override("font_color", NAVY)
	title_col.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 17)
	_subtitle_label.add_theme_color_override("font_color", Color(0.26, 0.45, 0.65))
	title_col.add_child(_subtitle_label)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(128, 48)
	_close_btn.add_theme_font_size_override("font_size", 18)
	_style_btn(_close_btn, Color(0.92, 0.36, 0.32), Color(0.68, 0.18, 0.16), Color.WHITE, 16)
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SceneRouter.close_character_select()
	)
	header.add_child(_close_btn)

	# 4 Cozy Illustrated Character Portrait Cards
	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 18)
	root_vbox.add_child(cards_row)

	var phases := {"bluey": 0.0, "bingo": 1.1, "bandit": 2.2, "chilli": 3.3}
	for ch_id in ["bluey", "bingo", "bandit", "chilli"]:
		var card_info := _create_character_card(ch_id, float(phases.get(ch_id, 0.0)))
		cards_row.add_child(card_info["panel"])
		_cards[ch_id] = card_info

	# Quick Hat Picker Row
	var hat_bar := PanelContainer.new()
	hat_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.94, 0.96, 0.99), Color(0.72, 0.84, 0.94), 20, 3))
	root_vbox.add_child(hat_bar)

	var hat_hbox := HBoxContainer.new()
	hat_hbox.add_theme_constant_override("separation", 10)
	hat_bar.add_child(hat_hbox)

	_hat_heading = Label.new()
	_hat_heading.custom_minimum_size = Vector2(150, 0)
	_hat_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hat_heading.add_theme_font_size_override("font_size", 18)
	_hat_heading.add_theme_color_override("font_color", NAVY)
	hat_hbox.add_child(_hat_heading)

	for hdef in HAT_DEFS:
		var hid: String = hdef["id"]
		var hbtn := Button.new()
		hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbtn.custom_minimum_size = Vector2(0, 48)
		hbtn.add_theme_font_size_override("font_size", 16)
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


func _create_character_card(char_id: String, phase: float) -> Dictionary:
	var prof: Dictionary = GameState.CHARACTER_PROFILES.get(char_id, {})
	var accent: Color = prof.get("color", Color(0.28, 0.56, 0.88))

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color.WHITE, accent, 24, 4))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# Name + Active Star Badge
	var top := HBoxContainer.new()
	vbox.add_child(top)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text = str(prof.get("name_pt", char_id.capitalize()))
	name_lbl.add_theme_font_size_override("font_size", 26)
	name_lbl.add_theme_color_override("font_color", NAVY)
	top.add_child(name_lbl)

	var badge_lbl := Label.new()
	badge_lbl.text = "★"
	badge_lbl.add_theme_font_size_override("font_size", 26)
	badge_lbl.add_theme_color_override("font_color", GOLD)
	badge_lbl.add_theme_color_override("font_outline_color", Color(0.65, 0.42, 0.04))
	badge_lbl.add_theme_constant_override("outline_size", 3)
	top.add_child(badge_lbl)

	# Soft Pastel Watercolor Card Window with 2.5D Illustrated Portrait
	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_frame.add_theme_stylebox_override("panel", _make_panel_style(accent.lightened(0.66), accent.lightened(0.28), 20, 2))
	vbox.add_child(portrait_frame)

	var portrait_stage := Control.new()
	portrait_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_stage.clip_contents = true
	portrait_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_stage.draw.connect(func() -> void:
		var sz := portrait_stage.size
		if sz.x < 10.0 or sz.y < 10.0:
			return
		# Soft sunlit cream halo + grounded shadow
		portrait_stage.draw_circle(Vector2(sz.x * 0.5, sz.y * 0.45), minf(sz.x, sz.y) * 0.40, Color(1.0, 0.99, 0.93, 0.72))
		portrait_stage.draw_circle(Vector2(sz.x * 0.5, sz.y * 0.88), sz.x * 0.24, Color(0.14, 0.28, 0.46, 0.14))
	)
	portrait_frame.add_child(portrait_stage)

	var portrait := TextureRect.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 10
	portrait.offset_right = -10
	portrait.offset_top = 8
	portrait.offset_bottom = -8
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.resized.connect(func() -> void:
		portrait.pivot_offset = portrait.size * Vector2(0.5, 0.78)
	)
	var sprite_path := "res://assets/sprites/char_%s.png" % char_id
	if ResourceLoader.exists(sprite_path):
		portrait.texture = load(sprite_path) as Texture2D
	portrait_stage.add_child(portrait)

	# Hat Preview Pill tucked neatly in top-left of portrait frame
	var hat_pill := PanelContainer.new()
	hat_pill.position = Vector2(8, 8)
	hat_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hat_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.99, 0.95, 0.94), accent.lightened(0.15), 14, 2))
	portrait_stage.add_child(hat_pill)

	var hat_row := HBoxContainer.new()
	hat_row.add_theme_constant_override("separation", 6)
	hat_pill.add_child(hat_row)

	var hat_icon := Control.new()
	hat_icon.custom_minimum_size = Vector2(26, 24)
	hat_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hat_row.add_child(hat_icon)

	var hat_lbl := Label.new()
	hat_lbl.add_theme_font_size_override("font_size", 13)
	hat_lbl.add_theme_color_override("font_color", NAVY)
	hat_row.add_child(hat_lbl)

	# Warm Cozy Personality Trait Pill (no stat bars!)
	var trait_pill := PanelContainer.new()
	trait_pill.add_theme_stylebox_override("panel", _make_panel_style(accent.lightened(0.75), accent.lightened(0.35), 14, 2))
	vbox.add_child(trait_pill)

	var trait_lbl := Label.new()
	trait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trait_lbl.add_theme_font_size_override("font_size", 17)
	trait_lbl.add_theme_color_override("font_color", accent.darkened(0.28))
	trait_pill.add_child(trait_lbl)

	var select_btn := Button.new()
	select_btn.custom_minimum_size = Vector2(0, 48)
	select_btn.add_theme_font_size_override("font_size", 18)
	select_btn.pressed.connect(_on_card_selected.bind(char_id))
	vbox.add_child(select_btn)

	# Allow tapping anywhere on the card portrait to select too
	portrait_frame.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			_on_card_selected(char_id)
	)

	var info := {
		"panel": panel,
		"accent": accent,
		"portrait": portrait,
		"badge_lbl": badge_lbl,
		"trait_lbl": trait_lbl,
		"hat_pill": hat_pill,
		"hat_icon": hat_icon,
		"hat_lbl": hat_lbl,
		"select_btn": select_btn,
		"phase": phase,
		"bounce": 0.0,
	}
	hat_icon.draw.connect(func() -> void:
		var hid := str(GameState.equipped_hats.get(char_id, "none"))
		_draw_hat_badge_icon(hat_icon, hid)
	)
	return info


func _on_card_selected(char_id: String) -> void:
	_selected_id = char_id
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("sparkle")
	if _cards.has(char_id):
		_cards[char_id]["bounce"] = 0.45
	_refresh_selection_ui()


func _on_hat_pressed(hat_id: String) -> void:
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("sparkle")
	GameState.set_equipped_hat(_selected_id, hat_id)
	if _cards.has(_selected_id):
		_cards[_selected_id]["bounce"] = 0.35
	_refresh_selection_ui()


func _on_confirm_pressed() -> void:
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("fanfare")
	GameState.set_active_character(_selected_id)
	SaveSync.save_local()
	SceneRouter.close_character_select()


func _refresh_selection_ui() -> void:
	_title_label.text = GameState.tr_text("Escolha com quem brincar!", "Choose who to play as!")
	_subtitle_label.text = GameState.tr_text(
		"Toque em um membro da família Heeler e escolha seu chapéu favorito.",
		"Tap a Heeler family member and pick their favorite hat."
	)
	_close_btn.text = GameState.tr_text("Fechar", "Close")
	_hat_heading.text = GameState.tr_text("Chapéu:", "Hat:")

	var sel_prof: Dictionary = GameState.CHARACTER_PROFILES.get(_selected_id, {})
	var sel_name := str(sel_prof.get("name_pt", _selected_id.capitalize()))
	var sel_col: Color = sel_prof.get("color", Color(0.28, 0.56, 0.88))

	_confirm_btn.text = GameState.tr_text("JOGAR COM %s!" % sel_name.to_upper(), "PLAY AS %s!" % sel_name.to_upper())
	_style_btn(_confirm_btn, sel_col, sel_col.darkened(0.30), Color.WHITE, 28)

	for ch_id in _cards.keys():
		var info: Dictionary = _cards[ch_id]
		var prof: Dictionary = GameState.CHARACTER_PROFILES.get(ch_id, {})
		var accent: Color = info["accent"]
		var is_sel: bool = (ch_id == _selected_id)

		var panel: PanelContainer = info["panel"]
		panel.add_theme_stylebox_override("panel", _make_panel_style(
			Color(1.0, 0.99, 0.90) if is_sel else Color.WHITE,
			GOLD if is_sel else accent.lightened(0.22),
			24,
			6 if is_sel else 3
		))

		var badge: Label = info["badge_lbl"]
		badge.visible = is_sel

		var trait_lbl: Label = info["trait_lbl"]
		trait_lbl.text = GameState.tr_text(str(prof.get("trait_pt", "")), str(prof.get("trait_en", "")))

		var hid := str(GameState.equipped_hats.get(ch_id, "none"))
		var hat_pill: PanelContainer = info["hat_pill"]
		var hat_icon: Control = info["hat_icon"]
		var hat_lbl: Label = info["hat_lbl"]
		hat_pill.visible = (hid != "none")
		if hat_pill.visible:
			hat_lbl.text = _get_hat_label(hid)
			hat_icon.queue_redraw()

		var sel_btn: Button = info["select_btn"]
		sel_btn.text = GameState.tr_text("Selecionado!" if is_sel else "Escolher", "Selected!" if is_sel else "Select")
		_style_btn(
			sel_btn,
			accent if is_sel else Color(0.92, 0.94, 0.97),
			accent.darkened(0.28) if is_sel else Color(0.76, 0.80, 0.86),
			Color.WHITE if is_sel else NAVY,
			16
		)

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


func _get_hat_label(hat_id: String) -> String:
	for h in HAT_DEFS:
		if h["id"] == hat_id:
			return GameState.tr_text(h["pt"], h["en"])
	return ""


func _draw_hat_badge_icon(c: Control, hat_id: String) -> void:
	var center := Vector2(13, 13)
	match hat_id:
		"princess_tiara":
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-9, 6),
				center + Vector2(-10, -4),
				center + Vector2(-4, 0),
				center + Vector2(0, -8),
				center + Vector2(4, 0),
				center + Vector2(10, -4),
				center + Vector2(9, 6),
			]), Color(0.97, 0.82, 0.27))
			c.draw_circle(center + Vector2(0, -6), 2.0, Color(0.95, 0.36, 0.62))
		"floral_hat":
			c.draw_circle(center + Vector2(0, 3), 10.0, Color(0.95, 0.55, 0.70))
			c.draw_circle(center + Vector2(0, -2), 6.0, Color(0.88, 0.42, 0.60))
			c.draw_circle(center + Vector2(5, -1), 3.0, Color(1.0, 0.90, 0.35))
		"wizard_cone":
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-9, 7),
				center + Vector2(0, -10),
				center + Vector2(9, 7),
			]), Color(0.48, 0.39, 0.85))
			c.draw_circle(center + Vector2(0, 1), 2.5, Color(0.98, 0.85, 0.34))
		"camo_hat":
			c.draw_rect(Rect2(center.x - 8, center.y - 5, 16, 10), Color(0.36, 0.62, 0.38))
			c.draw_rect(Rect2(center.x - 11, center.y + 3, 22, 4), Color(0.24, 0.46, 0.26))
		"bonnet":
			c.draw_circle(center, 8.5, Color(0.62, 0.85, 0.96))
			c.draw_arc(center, 8.5, PI, TAU, 14, Color.WHITE, 2.0)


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
