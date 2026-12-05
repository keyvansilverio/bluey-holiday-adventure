extends Control

const SKY_BLUE := Color(0.35, 0.74, 0.94)
const SKY_LIGHT := Color(0.55, 0.84, 0.98)
const NAVY := Color(0.11, 0.24, 0.42)

const EP_BG := {
	"ep1_holidays": "res://assets/art/bg_heeler_playroom.png",
	"ep2_rescue": "res://assets/art/bg_playground.png",
	"ep3_chattermax": "res://assets/art/bg_backyard.png",
	"ep4_treasure": "res://assets/art/bg_creek.png",
}

var _ep_id: String = "ep1_holidays"
var _title_pt: String = "FÉRIAS!"
var _title_en: String = "HOLIDAYS!"
var _icon_type: String = "balloon"
var _next_scene_path: String = "res://scenes/episodes/heeler_house.tscn"

var _elapsed: float = 0.0
var _auto_advance_sec: float = 3.2
var _transitioning: bool = false

var _intro_label: Label
var _title_label: Label
var _hint_label: Label
var _chattermax_sprite: TextureRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var data: Dictionary = SceneRouter.pending_title_card
	if not data.is_empty():
		_ep_id = str(data.get("ep_id", _ep_id))
		_title_pt = str(data.get("title_pt", _title_pt))
		_title_en = str(data.get("title_en", _title_en))
		_icon_type = str(data.get("icon_type", _icon_type))
		var nxt := str(data.get("next_scene_path", ""))
		if not nxt.is_empty():
			_next_scene_path = nxt

	_build_ui()
	_refresh_texts()
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("sparkle")


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if is_instance_valid(_chattermax_sprite) and _chattermax_sprite.visible:
		_chattermax_sprite.position.y = (size.y * 0.47 - 95.0) + sin(_elapsed * 3.0) * 14.0
		_chattermax_sprite.rotation = sin(_elapsed * 4.5) * 0.06
	if not _transitioning and _elapsed >= _auto_advance_sec:
		_advance()


func _input(event: InputEvent) -> void:
	if _transitioning or _elapsed < 0.35:
		return
	if event is InputEventMouseButton and event.pressed:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()
	elif event is InputEventKey and event.pressed and not event.echo:
		_advance()
	elif event is InputEventJoypadButton and event.pressed:
		_advance()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(SKY_BLUE.r, SKY_BLUE.g, SKY_BLUE.b, 0.84))
	draw_circle(Vector2(sz.x * 0.5, sz.y * 0.52), sz.y * 0.46, Color(SKY_LIGHT.r, SKY_LIGHT.g, SKY_LIGHT.b, 0.72))

	for i in 4:
		var cx := fmod(180.0 + i * 360.0 + _elapsed * 16.0, sz.x + 260.0) - 130.0
		var cy := 95.0 + float(i % 2) * 85.0
		var col := Color(1.0, 1.0, 1.0, 0.72)
		draw_circle(Vector2(cx, cy), 34.0, col)
		draw_circle(Vector2(cx - 28.0, cy + 8.0), 25.0, col)
		draw_circle(Vector2(cx + 30.0, cy + 8.0), 27.0, col)

	var center := Vector2(sz.x * 0.5, sz.y * 0.47 + sin(_elapsed * 3.0) * 14.0)
	_draw_episode_icon(center)


func _draw_episode_icon(center: Vector2) -> void:
	match _icon_type:
		"balloon":
			var pts := PackedVector2Array()
			for i in 12:
				var t := float(i) / 11.0
				pts.append(center + Vector2(sin(_elapsed * 3.5 + t * 5.0) * 10.0, 82.0 + t * 115.0))
			draw_polyline(pts, Color(0.95, 0.95, 0.98), 4.0)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-10, 86),
				center + Vector2(10, 86),
				center + Vector2(0, 72),
			]), Color(0.84, 0.16, 0.16))
			draw_circle(center, 82.0, Color(0.55, 0.10, 0.10))
			draw_circle(center, 76.0, Color(0.94, 0.24, 0.22))
			draw_circle(center + Vector2(-24.0, -26.0), 18.0, Color(1.0, 0.68, 0.65, 0.78))
			draw_circle(center + Vector2(-34.0, -40.0), 7.0, Color(1.0, 1.0, 1.0, 0.85))
		"crown":
			draw_circle(center, 94.0, Color(1.0, 0.95, 0.70, 0.42))
			var crown_border := PackedVector2Array([
				center + Vector2(-78, 42),
				center + Vector2(-88, -36),
				center + Vector2(-42, 4),
				center + Vector2(0, -68),
				center + Vector2(42, 4),
				center + Vector2(88, -36),
				center + Vector2(78, 42),
			])
			draw_colored_polygon(crown_border, Color(0.75, 0.48, 0.05))
			var crown_fill := PackedVector2Array([
				center + Vector2(-70, 34),
				center + Vector2(-78, -26),
				center + Vector2(-40, 12),
				center + Vector2(0, -56),
				center + Vector2(40, 12),
				center + Vector2(78, -26),
				center + Vector2(70, 34),
			])
			draw_colored_polygon(crown_fill, Color(0.99, 0.82, 0.24))
			draw_circle(center + Vector2(0, -58), 10.0, Color(0.95, 0.36, 0.62))
			draw_circle(center + Vector2(-80, -32), 8.0, Color(0.32, 0.74, 0.94))
			draw_circle(center + Vector2(80, -32), 8.0, Color(0.32, 0.74, 0.94))
			draw_circle(center + Vector2(0, 12), 11.0, Color(0.94, 0.30, 0.56))
		"chattermax":
			draw_circle(center, 96.0, Color(1.0, 0.96, 0.98, 0.75))
			draw_arc(center, 96.0, 0.0, TAU, 48, Color(0.88, 0.32, 0.66), 5.0)
		"xylophone", "treasure":
			draw_circle(center, 96.0, Color(1.0, 0.96, 0.82, 0.45))
			var frame_col := Color(0.58, 0.34, 0.18)
			draw_rect(Rect2(center.x - 102, center.y - 30, 204, 68), frame_col)
			draw_rect(Rect2(center.x - 96, center.y - 24, 192, 56), Color(0.86, 0.64, 0.38))
			var keys := [
				Color(0.94, 0.30, 0.28),
				Color(0.96, 0.58, 0.20),
				Color(0.98, 0.84, 0.24),
				Color(0.42, 0.80, 0.38),
				Color(0.30, 0.70, 0.94),
				Color(0.62, 0.44, 0.88),
			]
			for k in keys.size():
				var kx := center.x - 84.0 + float(k) * 29.0
				var kh := 72.0 - float(k) * 5.0
				draw_rect(Rect2(kx, center.y - kh * 0.5, 22.0, kh), keys[k])
				draw_circle(Vector2(kx + 11.0, center.y - kh * 0.5 + 10.0), 3.0, Color.WHITE)
				draw_circle(Vector2(kx + 11.0, center.y + kh * 0.5 - 10.0), 3.0, Color.WHITE)
			draw_line(center + Vector2(-38, -68), center + Vector2(36, -12), Color(0.92, 0.80, 0.58), 6.0)
			draw_circle(center + Vector2(40, -10), 12.0, Color(0.94, 0.24, 0.24))
		_:
			draw_circle(center, 78.0, Color(0.98, 0.82, 0.28))
			draw_circle(center, 66.0, Color(1.0, 0.93, 0.56))


func _build_ui() -> void:
	# Subtle tinted background art behind the sky-blue title card
	var bg_path := str(EP_BG.get(_ep_id, EP_BG["ep1_holidays"]))
	if ResourceLoader.exists(bg_path):
		var bg := TextureRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.show_behind_parent = true
		bg.texture = load(bg_path) as Texture2D
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(1.0, 1.0, 1.0, 0.26)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)

	if _icon_type == "chattermax" and ResourceLoader.exists("res://assets/sprites/char_chattermax.png"):
		_chattermax_sprite = TextureRect.new()
		_chattermax_sprite.size = Vector2(180, 180)
		_chattermax_sprite.position = Vector2(700.0 - 90.0, 412.0 - 95.0)
		_chattermax_sprite.pivot_offset = Vector2(90, 90)
		_chattermax_sprite.texture = load("res://assets/sprites/char_chattermax.png") as Texture2D
		_chattermax_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_chattermax_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_chattermax_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_chattermax_sprite)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	add_child(vbox)

	_intro_label = Label.new()
	_intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_label.add_theme_font_size_override("font_size", 32)
	_intro_label.add_theme_color_override("font_color", Color.WHITE)
	_intro_label.add_theme_color_override("font_outline_color", NAVY)
	_intro_label.add_theme_constant_override("outline_size", 6)
	vbox.add_child(_intro_label)

	var icon_spacer := Control.new()
	icon_spacer.custom_minimum_size = Vector2(0, 260)
	vbox.add_child(icon_spacer)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 74)
	_title_label.add_theme_color_override("font_color", Color.WHITE)
	_title_label.add_theme_color_override("font_outline_color", NAVY)
	_title_label.add_theme_constant_override("outline_size", 10)
	vbox.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 21)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.92))
	vbox.add_child(_hint_label)


func _refresh_texts() -> void:
	_intro_label.text = GameState.tr_text(
		"Este episódio de Bluey se chama...",
		"This episode of Bluey is called..."
	)
	_title_label.text = GameState.tr_text(_title_pt, _title_en)
	_hint_label.text = GameState.tr_text(
		"Toque para começar",
		"Tap anywhere to continue"
	)


func _advance() -> void:
	if _transitioning:
		return
	_transitioning = true
	if DisplayServer.get_name() != "headless":
		AudioManager.play_sfx("ui_click")
	var target := _next_scene_path
	if target.is_empty() or not ResourceLoader.exists(target):
		target = SceneRouter.SCENE_HEELER_HOUSE
	get_tree().change_scene_to_file(target)
