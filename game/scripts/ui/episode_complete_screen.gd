extends Control

const SKY_BLUE := Color(0.35, 0.77, 0.95)
const SKY_GLOW := Color(0.56, 0.87, 0.99)
const NAVY := Color(0.11, 0.24, 0.42)

var _ep_id: String = "ep1_holidays"
var _minigame_id: String = "keepy_uppy"
var _anim_time: float = 0.0

var _headline_label: Label
var _reward_label: Label
var _subtitle_label: Label
var _next_btn: Button
var _play_minigame_btn: Button
var _sticker_btn: Button
var _menu_btn: Button
var _dance_stage: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var data: Dictionary = SceneRouter.pending_episode_complete
	if not data.is_empty():
		_ep_id = str(data.get("ep_id", _ep_id))
		_minigame_id = str(data.get("minigame_id", _minigame_id))

	_build_ui()
	_refresh_texts()
	GameState.language_changed.connect(_on_language_changed)
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("fanfare")


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_lang: String) -> void:
	_refresh_texts()


func _process(delta: float) -> void:
	_anim_time += delta
	queue_redraw()
	if is_instance_valid(_dance_stage):
		_dance_stage.queue_redraw()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), SKY_BLUE)
	draw_circle(Vector2(sz.x * 0.5, sz.y * 0.36), sz.y * 0.46, SKY_GLOW)

	var confetti_colors := [
		Color(0.95, 0.32, 0.32),
		Color(0.98, 0.84, 0.26),
		Color(0.42, 0.82, 0.44),
		Color(0.96, 0.56, 0.76),
		Color(1.0, 1.0, 1.0),
	]
	for i in 24:
		var x := fmod(float(i * 173 + 60) + sin(_anim_time * 1.4 + float(i)) * 32.0, sz.x)
		var y := fmod(float(i * 97) + _anim_time * (55.0 + float(i % 4) * 18.0), sz.y)
		var col: Color = confetti_colors[i % confetti_colors.size()]
		draw_rect(Rect2(x, y, 12.0, 7.0), col)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	_dance_stage = Control.new()
	_dance_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dance_stage.custom_minimum_size = Vector2(0, 270)
	_dance_stage.draw.connect(_on_draw_dancing_family)
	vbox.add_child(_dance_stage)

	_headline_label = Label.new()
	_headline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_headline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_headline_label.add_theme_font_size_override("font_size", 44)
	_headline_label.add_theme_color_override("font_color", Color.WHITE)
	_headline_label.add_theme_color_override("font_outline_color", NAVY)
	_headline_label.add_theme_constant_override("outline_size", 8)
	vbox.add_child(_headline_label)

	_reward_label = Label.new()
	_reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_label.add_theme_font_size_override("font_size", 23)
	_reward_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	_reward_label.add_theme_color_override("font_outline_color", NAVY)
	_reward_label.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_reward_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(270, 72)
	_next_btn.add_theme_font_size_override("font_size", 21)
	_style_btn(_next_btn, Color(0.95, 0.62, 0.20), Color(0.74, 0.42, 0.08))
	btn_row.add_child(_next_btn)

	_play_minigame_btn = Button.new()
	_play_minigame_btn.custom_minimum_size = Vector2(280, 72)
	_play_minigame_btn.add_theme_font_size_override("font_size", 21)
	_style_btn(_play_minigame_btn, Color(0.95, 0.36, 0.28), Color(0.72, 0.18, 0.12))
	btn_row.add_child(_play_minigame_btn)

	_sticker_btn = Button.new()
	_sticker_btn.custom_minimum_size = Vector2(270, 72)
	_sticker_btn.add_theme_font_size_override("font_size", 21)
	_style_btn(_sticker_btn, Color(0.42, 0.77, 0.36), Color(0.24, 0.54, 0.20))
	btn_row.add_child(_sticker_btn)

	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(220, 72)
	_menu_btn.add_theme_font_size_override("font_size", 21)
	_style_btn(_menu_btn, Color(0.22, 0.52, 0.82), Color(0.13, 0.34, 0.58))
	btn_row.add_child(_menu_btn)

	var sub_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.18, 0.72)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sub_panel.add_theme_stylebox_override("panel", sb)
	vbox.add_child(sub_panel)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 23)
	_subtitle_label.add_theme_color_override("font_color", Color.WHITE)
	sub_panel.add_child(_subtitle_label)

	_next_btn.pressed.connect(_on_next_pressed)
	_play_minigame_btn.pressed.connect(_on_play_minigame_pressed)
	_sticker_btn.pressed.connect(_on_sticker_pressed)
	_menu_btn.pressed.connect(_on_menu_pressed)


func _on_next_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	match _ep_id:
		"ep1_holidays":
			SceneRouter.goto_episode("ep2_rescue")
		"ep2_rescue":
			SceneRouter.goto_episode("ep3_chattermax")
		"ep3_chattermax":
			SceneRouter.goto_episode("ep4_treasure")
		_:
			SceneRouter.goto_location("beach")


func _on_play_minigame_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_minigame(_minigame_id, "menu")


func _on_sticker_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.open_sticker_book()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	SceneRouter.goto_main_menu()


func _on_draw_dancing_family() -> void:
	if not is_instance_valid(_dance_stage):
		return
	var c := _dance_stage
	var sz := c.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	var dancers := [
		{"x": 0.22, "sc": 1.32, "body": Color(0.42, 0.68, 0.84), "dark": Color(0.15, 0.22, 0.32), "muzzle": Color(0.91, 0.75, 0.47), "phase": 0.0},
		{"x": 0.42, "sc": 0.96, "body": Color(0.45, 0.75, 0.92), "dark": Color(0.22, 0.33, 0.48), "muzzle": Color(0.94, 0.77, 0.49), "phase": 1.2},
		{"x": 0.56, "sc": 0.88, "body": Color(0.90, 0.58, 0.27), "dark": Color(0.61, 0.31, 0.12), "muzzle": Color(0.96, 0.85, 0.65), "phase": 2.4},
		{"x": 0.76, "sc": 1.28, "body": Color(0.83, 0.52, 0.29), "dark": Color(0.49, 0.25, 0.11), "muzzle": Color(0.94, 0.81, 0.63), "phase": 3.5},
	]
	for d in dancers:
		var phase := float(d["phase"])
		var bounce := absf(sin(_anim_time * 5.2 + phase)) * 24.0
		var tilt := sin(_anim_time * 4.0 + phase) * 10.0
		var pos := Vector2(sz.x * float(d["x"]) + tilt, sz.y * 0.64 - bounce)
		var sc := float(d["sc"])
		var b_col: Color = d["body"]
		var d_col: Color = d["dark"]
		var m_col: Color = d["muzzle"]

		c.draw_circle(Vector2(pos.x, sz.y * 0.88), 28.0 * sc, Color(0.08, 0.28, 0.45, 0.18))
		c.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-24 * sc, -30 * sc),
			pos + Vector2(-13 * sc, -66 * sc),
			pos + Vector2(-2 * sc, -34 * sc),
		]), d_col)
		c.draw_colored_polygon(PackedVector2Array([
			pos + Vector2(2 * sc, -34 * sc),
			pos + Vector2(13 * sc, -66 * sc),
			pos + Vector2(24 * sc, -30 * sc),
		]), d_col)
		var wave := sin(_anim_time * 7.0 + phase) * 14.0
		c.draw_line(pos + Vector2(-24 * sc, 2 * sc), pos + Vector2(-42 * sc, -16 * sc + wave), b_col, 9.0 * sc)
		c.draw_line(pos + Vector2(24 * sc, 2 * sc), pos + Vector2(42 * sc, -16 * sc - wave), b_col, 9.0 * sc)
		c.draw_rect(Rect2(pos.x - 26 * sc, pos.y - 38 * sc, 52 * sc, 72 * sc), b_col)
		c.draw_rect(Rect2(pos.x - 26 * sc, pos.y - 38 * sc, 52 * sc, 22 * sc), d_col)
		c.draw_rect(Rect2(pos.x - 17 * sc, pos.y - 10 * sc, 34 * sc, 20 * sc), m_col)
		c.draw_circle(pos + Vector2(0, -8 * sc), 5.0 * sc, Color(0.15, 0.15, 0.2))
		c.draw_circle(pos + Vector2(-10 * sc, -21 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(10 * sc, -21 * sc), 6.0 * sc, Color.WHITE)
		c.draw_circle(pos + Vector2(-9 * sc, -21 * sc), 3.0 * sc, Color.BLACK)
		c.draw_circle(pos + Vector2(9 * sc, -21 * sc), 3.0 * sc, Color.BLACK)


func _refresh_texts() -> void:
	_headline_label.text = GameState.tr_text(
		"EPISÓDIO TERMINADO E JOGO DESBLOQUEADO!",
		"EPISODE COMPLETE AND GAME UNLOCKED!"
	)

	var mg_name_pt := "Keepy Uppy"
	var mg_name_en := "Keepy Uppy"
	match _ep_id:
		"ep2_rescue":
			mg_name_pt = "O Chão é Lava"
			mg_name_en = "The Ground is Lava"
			_reward_label.text = GameState.tr_text(
				"🌋 Minigame O Chão é Lava + 🗺️ Pedaço do Mapa do Tio Stripe desbloqueados!",
				"🌋 The Ground is Lava + 🗺️ Uncle Stripe's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Tio Stripe: Vocês salvaram a Princesa Muffin! Aqui está a segunda parte do mapa!",
				"Uncle Stripe: You saved Princess Muffin! Here's the second map piece!"
			)
			_next_btn.text = GameState.tr_text("▶ Próximo Episódio!", "▶ Next Episode!")
		"ep3_chattermax":
			mg_name_pt = "Caça ao Chattermax"
			mg_name_en = "Chattermax Chase"
			_reward_label.text = GameState.tr_text(
				"🦜 Minigame Caça ao Chattermax + 🗺️ Pedaço do Mapa do Tio Rad desbloqueados!",
				"🦜 Chattermax Chase + 🗺️ Uncle Rad's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Tio Rad: Meu cabelo está salvo! O mapa completo leva até o Riacho!",
				"Uncle Rad: My blowout is saved! The full map leads to The Creek!"
			)
			_next_btn.text = GameState.tr_text("▶ Próximo Episódio!", "▶ Next Episode!")
		"ep4_treasure":
			mg_name_pt = "Xilofone Mágico"
			mg_name_en = "Magic Xylophone"
			_reward_label.text = GameState.tr_text(
				"🎶 Xilofone Mágico + 🏆 Power Bloke + 🏖️ Praia ao Pôr do Sol desbloqueados!",
				"🎶 Magic Xylophone + 🏆 Power Bloke + 🏖️ Sunset Beach unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Chilli: O verdadeiro tesouro são as memórias que fazemos em família!",
				"Chilli: The real treasure is the memories we make as a family!"
			)
			_next_btn.text = GameState.tr_text("🏖️ Ir para a Praia!", "🏖️ Go to the Beach!")
		_:
			mg_name_pt = "Keepy Uppy"
			mg_name_en = "Keepy Uppy"
			_reward_label.text = GameState.tr_text(
				"🎈 Minigame Keepy Uppy + 🗺️ Pedaço do Mapa do Bandit desbloqueados!",
				"🎈 Keepy Uppy Minigame + 🗺️ Bandit's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Chilli: Muito bem, você terminou o episódio!",
				"Chilli: Well done, you finished the episode!"
			)
			_next_btn.text = GameState.tr_text("▶ Próximo Episódio!", "▶ Next Episode!")

	_play_minigame_btn.text = GameState.tr_text("🎮 Jogar %s" % mg_name_pt, "🎮 Play %s" % mg_name_en)
	_sticker_btn.text = GameState.tr_text("📒 Livro de Adesivos", "📒 Sticker Book")
	_menu_btn.text = GameState.tr_text("🏠 Menu", "🏠 Menu")


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(4)
	normal.border_width_bottom = 7
	normal.set_corner_radius_all(20)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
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
	btn.add_theme_color_override("font_color", Color.WHITE)
