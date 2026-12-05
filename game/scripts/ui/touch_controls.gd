extends Control

const STICK_RADIUS := 82.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.12

var _stick_touch_idx: int = -1
var _stick_center: Vector2 = Vector2(270.0, 706.0)
var _stick_vector: Vector2 = Vector2.ZERO
var _mouse_stick_active: bool = false

var _button_defs: Array[Dictionary] = []
var _active_button_touches: Dictionary = {} # touch_idx -> action_name
var _mouse_button_action: String = ""
var _pressed_actions: Dictionary = {} # action_name -> bool
var _fallback_move_pressed: Dictionary = {
	"move_left": false,
	"move_right": false,
	"move_up": false,
	"move_down": false,
}

var _target_alpha: float = 1.0
var _gamepad_active: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_controls()
	resized.connect(_layout_controls)
	GameState.language_changed.connect(_on_language_changed)


func _exit_tree() -> void:
	if GameState.language_changed.is_connected(_on_language_changed):
		GameState.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_lang: String) -> void:
	_layout_controls()
	queue_redraw()


func _layout_controls() -> void:
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1400.0, 876.0)

	# Keep clear of the bottom-left hexagonal Sticker Book button (x: 24..152, y: sz.y-150..sz.y-24)
	_stick_center = Vector2(270.0, sz.y - 165.0)

	_button_defs = [
		{
			"action": "jump",
			"pos": Vector2(sz.x - 135.0, sz.y - 145.0),
			"radius": 58.0,
			"color": Color(0.32, 0.74, 0.94),
			"border": Color(0.14, 0.45, 0.68),
			"label_pt": "Pular",
			"label_en": "Jump",
		},
		{
			"action": "interact",
			"pos": Vector2(sz.x - 270.0, sz.y - 195.0),
			"radius": 52.0,
			"color": Color(0.96, 0.72, 0.22),
			"border": Color(0.74, 0.48, 0.08),
			"label_pt": "Interagir",
			"label_en": "Interact",
		},
		{
			"action": "switch_char",
			"pos": Vector2(sz.x - 155.0, sz.y - 292.0),
			"radius": 45.0,
			"color": Color(0.56, 0.47, 0.88),
			"border": Color(0.34, 0.26, 0.65),
			"label_pt": "Trocar",
			"label_en": "Switch",
		},
	]


func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, _target_alpha, delta * 3.5)
	_apply_movement_vector()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_on_gamepad_used()
		return
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		_on_gamepad_used()
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_touch_used()
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_touch_drag(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_mouse_down(mb.position)
			else:
				_handle_mouse_up()
	elif event is InputEventMouseMotion and _mouse_stick_active:
		_update_stick_from_pos((event as InputEventMouseMotion).position)


func _on_gamepad_used() -> void:
	if not _gamepad_active:
		_gamepad_active = true
		_target_alpha = 0.0
		_release_all_virtual_inputs()


func _on_touch_used() -> void:
	if _gamepad_active or _target_alpha < 1.0:
		_gamepad_active = false
		_target_alpha = 1.0


func _handle_touch_down(idx: int, pos: Vector2) -> void:
	# Check buttons first
	for b in _button_defs:
		var bpos: Vector2 = b["pos"]
		var brad: float = float(b["radius"])
		if pos.distance_to(bpos) <= brad + 14.0:
			var act: String = b["action"]
			_active_button_touches[idx] = act
			_set_action_pressed(act, true)
			queue_redraw()
			return

	# Check virtual stick area (left half, avoiding bottom-left sticker book corner)
	if _stick_touch_idx == -1 and pos.distance_to(_stick_center) <= STICK_RADIUS + 46.0:
		_stick_touch_idx = idx
		_update_stick_from_pos(pos)
		queue_redraw()


func _handle_touch_drag(idx: int, pos: Vector2) -> void:
	if idx == _stick_touch_idx:
		_update_stick_from_pos(pos)
		queue_redraw()


func _handle_touch_up(idx: int) -> void:
	if idx == _stick_touch_idx:
		_stick_touch_idx = -1
		_stick_vector = Vector2.ZERO
		queue_redraw()
	if _active_button_touches.has(idx):
		var act: String = _active_button_touches[idx]
		_active_button_touches.erase(idx)
		if not _is_action_held_by_other_touch(act):
			_set_action_pressed(act, false)
		queue_redraw()


func _handle_mouse_down(pos: Vector2) -> void:
	for b in _button_defs:
		var bpos: Vector2 = b["pos"]
		var brad: float = float(b["radius"])
		if pos.distance_to(bpos) <= brad + 6.0:
			_on_touch_used()
			var act: String = b["action"]
			_mouse_button_action = act
			_set_action_pressed(act, true)
			queue_redraw()
			return

	if pos.distance_to(_stick_center) <= STICK_RADIUS + 18.0:
		_on_touch_used()
		_mouse_stick_active = true
		_update_stick_from_pos(pos)
		queue_redraw()


func _handle_mouse_up() -> void:
	if _mouse_stick_active:
		_mouse_stick_active = false
		_stick_vector = Vector2.ZERO
		queue_redraw()
	if not _mouse_button_action.is_empty():
		var act := _mouse_button_action
		_mouse_button_action = ""
		_set_action_pressed(act, false)
		queue_redraw()


func _update_stick_from_pos(pos: Vector2) -> void:
	var delta := pos - _stick_center
	var dist := delta.length()
	if dist < DEADZONE * STICK_RADIUS:
		_stick_vector = Vector2.ZERO
	elif dist > STICK_RADIUS:
		_stick_vector = delta.normalized()
	else:
		_stick_vector = delta / STICK_RADIUS


func _set_action_pressed(action_name: String, pressed: bool) -> void:
	var prev := bool(_pressed_actions.get(action_name, false))
	if prev == pressed:
		return
	_pressed_actions[action_name] = pressed
	if pressed:
		Input.action_press(action_name)
	else:
		Input.action_release(action_name)


func _is_action_held_by_other_touch(action_name: String) -> bool:
	for k in _active_button_touches.keys():
		if _active_button_touches[k] == action_name:
			return true
	return false


func _apply_movement_vector() -> void:
	var players := get_tree().get_nodes_in_group("player")
	var used_virtual := false
	for p in players:
		if is_instance_valid(p) and "virtual_move_vector" in p:
			p.virtual_move_vector = _stick_vector
			used_virtual = true

	if not used_virtual:
		_sync_fallback_move("move_left", _stick_vector.x < -0.3)
		_sync_fallback_move("move_right", _stick_vector.x > 0.3)
		_sync_fallback_move("move_up", _stick_vector.y < -0.3)
		_sync_fallback_move("move_down", _stick_vector.y > 0.3)


func _sync_fallback_move(act: String, active: bool) -> void:
	var prev := bool(_fallback_move_pressed.get(act, false))
	if prev == active:
		return
	_fallback_move_pressed[act] = active
	if active:
		Input.action_press(act)
	else:
		Input.action_release(act)


func _release_all_virtual_inputs() -> void:
	_stick_touch_idx = -1
	_mouse_stick_active = false
	_stick_vector = Vector2.ZERO
	_active_button_touches.clear()
	_mouse_button_action = ""
	for act in _pressed_actions.keys():
		if bool(_pressed_actions[act]):
			Input.action_release(act)
	_pressed_actions.clear()
	for act in _fallback_move_pressed.keys():
		if bool(_fallback_move_pressed[act]):
			Input.action_release(act)
			_fallback_move_pressed[act] = false
	_apply_movement_vector()
	queue_redraw()


func _draw() -> void:
	if modulate.a <= 0.02:
		return

	# Virtual thumbstick base
	draw_circle(_stick_center, STICK_RADIUS + 4.0, Color(0.12, 0.25, 0.42, 0.28))
	draw_circle(_stick_center, STICK_RADIUS, Color(1.0, 1.0, 1.0, 0.24))
	draw_arc(_stick_center, STICK_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.65), 3.0)

	# Thumbstick knob
	var knob_pos := _stick_center + _stick_vector * (STICK_RADIUS - KNOB_RADIUS * 0.5)
	draw_circle(knob_pos + Vector2(0, 3), KNOB_RADIUS + 2.0, Color(0.08, 0.18, 0.30, 0.30))
	draw_circle(knob_pos, KNOB_RADIUS, Color(0.99, 0.97, 0.90, 0.88))
	draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 36, Color(0.24, 0.56, 0.85, 0.92), 4.0)

	# Action buttons
	var font := ThemeDB.fallback_font
	for b in _button_defs:
		var pos: Vector2 = b["pos"]
		var r: float = float(b["radius"])
		var act: String = b["action"]
		var is_down := bool(_pressed_actions.get(act, false))
		var fill: Color = b["color"]
		var border: Color = b["border"]
		if is_down:
			fill = fill.darkened(0.14)
			pos += Vector2(0, 3)

		# Soft drop shadow
		draw_circle(pos + Vector2(0, 5), r + 2.0, Color(0.08, 0.18, 0.30, 0.28))
		# Outer chunky border
		draw_circle(pos, r + 4.0, border)
		# Main circle
		draw_circle(pos, r, fill)
		# Gloss highlight
		draw_circle(pos + Vector2(-r * 0.25, -r * 0.28), r * 0.24, Color(1.0, 1.0, 1.0, 0.32))

		var txt := GameState.tr_text(b["label_pt"], b["label_en"])
		if font != null:
			var fsize := 19 if r >= 50.0 else 17
			var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			draw_string(font, pos + Vector2(-tsize.x * 0.5, fsize * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
