extends Control

const SKY_BLUE := Color(0.35, 0.77, 0.95)
const SKY_GLOW := Color(0.56, 0.87, 0.99)
const NAVY := Color(0.11, 0.24, 0.42)
const CREAM := Color(0.99, 0.97, 0.91)

const EP_BG := {
	"ep1_holidays": "res://assets/art/bg_heeler_playroom.png",
	"ep2_rescue": "res://assets/art/bg_playground.png",
	"ep3_chattermax": "res://assets/art/bg_backyard.png",
	"ep4_treasure": "res://assets/art/bg_creek.png",
}

var _ep_id: String = "ep1_holidays"
var _minigame_id: String = "keepy_uppy"
var _anim_time: float = 0.0

var _headline_label: Label
var _reward_label: Label
var _subtitle_portrait: TextureRect
var _subtitle_label: Label
var _next_btn: Button
var _play_minigame_btn: Button
var _sticker_btn: Button
var _menu_btn: Button
var _dancers: Array[Dictionary] = []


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
	for d in _dancers:
		var node: TextureRect = d["node"]
		if is_instance_valid(node):
			var phase: float = float(d["phase"])
			var base_y: float = float(d["base_y"])
			var bounce := absf(sin(_anim_time * 5.2 + phase)) * 22.0
			node.position.y = base_y - bounce
			node.rotation = sin(_anim_time * 4.2 + phase) * 0.07


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(SKY_BLUE.r, SKY_BLUE.g, SKY_BLUE.b, 0.84))
	draw_circle(Vector2(sz.x * 0.5, sz.y * 0.36), sz.y * 0.45, Color(SKY_GLOW.r, SKY_GLOW.g, SKY_GLOW.b, 0.72))

	var confetti_colors := [
		Color(0.95, 0.32, 0.32),
		Color(0.98, 0.84, 0.26),
		Color(0.42, 0.82, 0.44),
		Color(0.96, 0.56, 0.76),
		Color(1.0, 1.0, 1.0),
	]
	for i in 28:
		var x := fmod(float(i * 173 + 60) + sin(_anim_time * 1.4 + float(i)) * 32.0, sz.x)
		var y := fmod(float(i * 97) + _anim_time * (55.0 + float(i % 4) * 18.0), sz.y)
		var col: Color = confetti_colors[i % confetti_colors.size()]
		draw_rect(Rect2(x, y, 13.0, 8.0), col)


func _build_ui() -> void:
	var bg_path := str(EP_BG.get(_ep_id, EP_BG["ep1_holidays"]))
	if ResourceLoader.exists(bg_path):
		var bg := TextureRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.show_behind_parent = true
		bg.texture = load(bg_path) as Texture2D
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(1.0, 1.0, 1.0, 0.24)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Dancing real character sprite stage
	var dance_stage := Control.new()
	dance_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dance_stage.custom_minimum_size = Vector2(0, 290)
	vbox.add_child(dance_stage)

	var specs := [
		{"id": "bandit", "x": 220.0, "y": 24.0, "w": 210.0, "h": 260.0, "phase": 0.0},
		{"id": "bluey", "x": 455.0, "y": 64.0, "w": 180.0, "h": 220.0, "phase": 1.1},
		{"id": "bingo", "x": 655.0, "y": 78.0, "w": 165.0, "h": 205.0, "phase": 2.2},
		{"id": "chilli", "x": 850.0, "y": 28.0, "w": 205.0, "h": 255.0, "phase": 3.3},
	]
	for sp in specs:
		var tr := TextureRect.new()
		tr.position = Vector2(float(sp["x"]), float(sp["y"]))
		tr.size = Vector2(float(sp["w"]), float(sp["h"]))
		tr.pivot_offset = tr.size * Vector2(0.5, 0.85)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var p := "res://assets/sprites/char_%s.png" % sp["id"]
		if ResourceLoader.exists(p):
			tr.texture = load(p) as Texture2D
		dance_stage.add_child(tr)
		_dancers.append({"node": tr, "base_y": float(sp["y"]), "phase": float(sp["phase"])})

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
	_reward_label.add_theme_font_size_override("font_size", 22)
	_reward_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	_reward_label.add_theme_color_override("font_outline_color", NAVY)
	_reward_label.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_reward_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(270, 68)
	_next_btn.add_theme_font_size_override("font_size", 20)
	_style_btn(_next_btn, Color(0.95, 0.62, 0.20), Color(0.74, 0.42, 0.08))
	btn_row.add_child(_next_btn)

	_play_minigame_btn = Button.new()
	_play_minigame_btn.custom_minimum_size = Vector2(280, 68)
	_play_minigame_btn.add_theme_font_size_override("font_size", 20)
	_style_btn(_play_minigame_btn, Color(0.95, 0.36, 0.28), Color(0.72, 0.18, 0.12))
	btn_row.add_child(_play_minigame_btn)

	_sticker_btn = Button.new()
	_sticker_btn.custom_minimum_size = Vector2(260, 68)
	_sticker_btn.add_theme_font_size_override("font_size", 20)
	_style_btn(_sticker_btn, Color(0.42, 0.77, 0.36), Color(0.24, 0.54, 0.20))
	btn_row.add_child(_sticker_btn)

	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(200, 68)
	_menu_btn.add_theme_font_size_override("font_size", 20)
	_style_btn(_menu_btn, Color(0.22, 0.52, 0.82), Color(0.13, 0.34, 0.58))
	btn_row.add_child(_menu_btn)

	# Bottom subtitle bar with speaking character portrait
	var sub_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.18, 0.84)
	sb.border_color = Color(0.98, 0.87, 0.42, 0.72)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 16
	sb.content_margin_right = 22
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sub_panel.add_theme_stylebox_override("panel", sb)
	vbox.add_child(sub_panel)

	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 16)
	sub_panel.add_child(sub_hbox)

	var p_badge := PanelContainer.new()
	p_badge.custom_minimum_size = Vector2(62, 62)
	var pb_sb := StyleBoxFlat.new()
	pb_sb.bg_color = CREAM
	pb_sb.border_color = Color(0.32, 0.72, 0.94)
	pb_sb.set_border_width_all(3)
	pb_sb.set_corner_radius_all(31)
	pb_sb.content_margin_left = 6
	pb_sb.content_margin_right = 6
	pb_sb.content_margin_top = 6
	pb_sb.content_margin_bottom = 6
	p_badge.add_theme_stylebox_override("panel", pb_sb)
	sub_hbox.add_child(p_badge)

	_subtitle_portrait = TextureRect.new()
	_subtitle_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_subtitle_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_subtitle_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_badge.add_child(_subtitle_portrait)

	_subtitle_label = Label.new()
	_subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", Color.WHITE)
	sub_hbox.add_child(_subtitle_label)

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


func _refresh_texts() -> void:
	_headline_label.text = GameState.tr_text(
		"EPISÓDIO TERMINADO E JOGO DESBLOQUEADO!",
		"EPISODE COMPLETE AND GAME UNLOCKED!"
	)

	var mg_name_pt := "Keepy Uppy"
	var mg_name_en := "Keepy Uppy"
	var speaker_sprite := "res://assets/sprites/char_chilli.png"
	match _ep_id:
		"ep2_rescue":
			mg_name_pt = "O Chão é Lava"
			mg_name_en = "The Ground is Lava"
			speaker_sprite = "res://assets/sprites/char_muffin.png"
			_reward_label.text = GameState.tr_text(
				"Minigame O Chão é Lava + Pedaço do Mapa do Tio Stripe desbloqueados!",
				"The Ground is Lava + Uncle Stripe's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Tio Stripe: Vocês salvaram a Princesa Muffin! Aqui está a segunda parte do mapa!",
				"Uncle Stripe: You saved Princess Muffin! Here's the second map piece!"
			)
			_next_btn.text = GameState.tr_text("Próximo Episódio!", "Next Episode!")
		"ep3_chattermax":
			mg_name_pt = "Caça ao Chattermax"
			mg_name_en = "Chattermax Chase"
			speaker_sprite = "res://assets/sprites/char_uncle_rad.png"
			_reward_label.text = GameState.tr_text(
				"Minigame Caça ao Chattermax + Pedaço do Mapa do Tio Rad desbloqueados!",
				"Chattermax Chase + Uncle Rad's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Tio Rad: Meu cabelo está salvo! O mapa completo leva até o Riacho!",
				"Uncle Rad: My blowout is saved! The full map leads to The Creek!"
			)
			_next_btn.text = GameState.tr_text("Próximo Episódio!", "Next Episode!")
		"ep4_treasure":
			mg_name_pt = "Xilofone Mágico"
			mg_name_en = "Magic Xylophone"
			speaker_sprite = "res://assets/sprites/char_chilli.png"
			_reward_label.text = GameState.tr_text(
				"Xilofone Mágico + Power Bloke + Praia ao Pôr do Sol desbloqueados!",
				"Magic Xylophone + Power Bloke + Sunset Beach unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Chilli: O verdadeiro tesouro são as memórias que fazemos em família!",
				"Chilli: The real treasure is the memories we make as a family!"
			)
			_next_btn.text = GameState.tr_text("Ir para a Praia!", "Go to the Beach!")
		_:
			mg_name_pt = "Keepy Uppy"
			mg_name_en = "Keepy Uppy"
			speaker_sprite = "res://assets/sprites/char_chilli.png"
			_reward_label.text = GameState.tr_text(
				"Minigame Keepy Uppy + Pedaço do Mapa do Bandit desbloqueados!",
				"Keepy Uppy Minigame + Bandit's Map Piece unlocked!"
			)
			_subtitle_label.text = GameState.tr_text(
				"Chilli: Muito bem, você terminou o episódio!",
				"Chilli: Well done, you finished the episode!"
			)
			_next_btn.text = GameState.tr_text("Próximo Episódio!", "Next Episode!")

	if ResourceLoader.exists(speaker_sprite):
		_subtitle_portrait.texture = load(speaker_sprite) as Texture2D

	_play_minigame_btn.text = GameState.tr_text("Jogar %s" % mg_name_pt, "Play %s" % mg_name_en)
	_sticker_btn.text = GameState.tr_text("Livro de Adesivos", "Sticker Book")
	_menu_btn.text = "Menu"


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(4)
	normal.border_width_bottom = 7
	normal.set_corner_radius_all(20)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.border_width_bottom = 4
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color.WHITE)
