extends Control

const TRACK_HALF_W := 105.0
const TRACK_HALF_H := 32.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.10

var _stick_touch_idx: int = -1
var _rest_stick_center: Vector2 = Vector2(240.0, 706.0)
var _stick_center: Vector2 = Vector2(240.0, 706.0)
var _stick_vector: Vector2 = Vector2.ZERO
var _mouse_stick_active: bool = false
var _last_touch_time_msec: int = -10000

var _button_defs: Array[Dictionary] = []
var _button_scales: Dictionary = {}
var _active_button_touches: Dictionary = {}
var _mouse_button_action: String = ""
var _pressed_actions: Dictionary = {}
var _fallback_move_pressed: Dictionary = {
	"move_left": false,
	"move_right": false,
}

var _target_alpha: float = 1.0
var _gamepad_active: bool = false
var _pulse_time: float = 0.0
var _interact_context_kind: String = ""
var _has_interact_target: bool = false
var _player_airborne: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_controls()
	_stick_center = _rest_stick_center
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

	_rest_stick_center = Vector2(240.0, sz.y - 170.0)
	if _stick_touch_idx == -1 and not _mouse_stick_active:
		_stick_center = _rest_stick_center

	# 2 clean Nintendo Switch style action buttons (Jump/Twirl + Context Action/Run)
	_button_defs = [
		{
			"action": "jump",
			"pos": Vector2(sz.x - 142.0, sz.y - 148.0),
			"radius": 64.0,
			"color": Color(0.28, 0.72, 0.94),
			"border": Color(0.14, 0.44, 0.68),
			"label_pt": "Pular",
			"label_en": "Jump",
		},
		{
			"action": "interact",
			"pos": Vector2(sz.x - 294.0, sz.y - 192.0),
			"radius": 56.0,
			"color": Color(0.95, 0.56, 0.24),
			"border": Color(0.72, 0.34, 0.10),
			"label_pt": "Correr",
			"label_en": "Run",
		},
	]
	for b in _button_defs:
		var act: String = b["action"]
		if not _button_scales.has(act):
			_button_scales[act] = 1.0


func _process(delta: float) -> void:
	_pulse_time += delta
	modulate.a = move_toward(modulate.a, _target_alpha, delta * 3.5)

	var needs_redraw := false

	if _stick_touch_idx == -1 and not _mouse_stick_active:
		if _stick_center.distance_squared_to(_rest_stick_center) > 0.5:
			_stick_center = _stick_center.lerp(_rest_stick_center, minf(1.0, delta * 14.0))
			needs_redraw = true
		elif _stick_center != _rest_stick_center:
			_stick_center = _rest_stick_center

	var prev_has := _has_interact_target
	var prev_kind := _interact_context_kind
	var prev_air := _player_airborne
	_update_player_context()
	if _has_interact_target or prev_has != _has_interact_target or prev_kind != _interact_context_kind or prev_air != _player_airborne:
		needs_redraw = true

	for b in _button_defs:
		var act: String = b["action"]
		var is_down := bool(_pressed_actions.get(act, false))
		var target_sc := 0.88 if is_down else 1.0
		var cur := float(_button_scales.get(act, 1.0))
		var nxt := lerpf(cur, target_sc, minf(1.0, delta * 18.0))
		if absf(nxt - cur) > 0.002:
			_button_scales[act] = nxt
			needs_redraw = true

	if needs_redraw:
		queue_redraw()
	_apply_movement_vector()


func _update_player_context() -> void:
	_has_interact_target = false
	_interact_context_kind = ""
	_player_airborne = false
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p):
			if p.has_method("is_on_floor"):
				_player_airborne = not p.is_on_floor()
			if p.has_method("get_nearest_interactable"):
				var target: Node = p.get_nearest_interactable()
				if is_instance_valid(target):
					_has_interact_target = true
					_interact_context_kind = str(target.action_kind) if "action_kind" in target else "use"
			return


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_on_gamepad_used()
		return
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		_on_gamepad_used()
		return

	if event is InputEventScreenTouch:
		_last_touch_time_msec = Time.get_ticks_msec()
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_touch_used()
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
		return
	elif event is InputEventScreenDrag:
		_last_touch_time_msec = Time.get_ticks_msec()
		var drag := event as InputEventScreenDrag
		_handle_touch_drag(drag.index, drag.position)
		return

	if Time.get_ticks_msec() - _last_touch_time_msec < 350:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_mouse_down(mb.position)
			else:
				_handle_mouse_up()
	elif event is InputEventMouseMotion and _mouse_stick_active:
		_update_stick_from_pos((event as InputEventMouseMotion).position)
		queue_redraw()


func _on_gamepad_used() -> void:
	if not _gamepad_active:
		_gamepad_active = true
		_target_alpha = 0.0
		_release_all_virtual_inputs()


func _on_touch_used() -> void:
	if _gamepad_active or _target_alpha < 1.0:
		_gamepad_active = false
		_target_alpha = 1.0


func _is_valid_left_stick_zone(pos: Vector2) -> bool:
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1400.0, 876.0)
	if pos.x >= sz.x * 0.48 or pos.y <= 110.0:
		return false
	if pos.x < 175.0 and pos.y > sz.y - 165.0:
		return false
	return true


func _anchor_floating_stick(pos: Vector2) -> void:
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1400.0, 876.0)
	_stick_center = Vector2(
		clampf(pos.x, TRACK_HALF_W + 16.0, sz.x * 0.44),
		clampf(pos.y, 160.0, sz.y - 84.0)
	)
	_stick_vector = Vector2.ZERO


func _handle_touch_down(idx: int, pos: Vector2) -> void:
	for b in _button_defs:
		var bpos: Vector2 = b["pos"]
		var brad: float = float(b["radius"])
		if pos.distance_to(bpos) <= brad + 18.0:
			var act: String = b["action"]
			_active_button_touches[idx] = act
			_set_action_pressed(act, true)
			queue_redraw()
			return

	if _stick_touch_idx == -1 and _is_valid_left_stick_zone(pos):
		_stick_touch_idx = idx
		_anchor_floating_stick(pos)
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
		if pos.distance_to(bpos) <= brad + 8.0:
			_on_touch_used()
			var act: String = b["action"]
			_mouse_button_action = act
			_set_action_pressed(act, true)
			queue_redraw()
			return

	if _is_valid_left_stick_zone(pos):
		_on_touch_used()
		_mouse_stick_active = true
		_anchor_floating_stick(pos)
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
	# Silky horizontal Mario slider: maps purely to X (-1..1), Y = 0 (zero Z drift!)
	var dx := pos.x - _stick_center.x
	var raw_x := clampf(dx / TRACK_HALF_W, -1.0, 1.0)
	var mag := absf(raw_x)
	if mag < DEADZONE:
		_stick_vector = Vector2.ZERO
	else:
		var curved := pow((mag - DEADZONE) / (1.0 - DEADZONE), 1.12)
		_stick_vector = Vector2(signf(raw_x) * clampf(curved, 0.0, 1.0), 0.0)


func _set_action_pressed(action_name: String, pressed: bool) -> void:
	var prev := bool(_pressed_actions.get(action_name, false))
	if prev == pressed:
		return
	_pressed_actions[action_name] = pressed
	if pressed:
		_button_scales[action_name] = 0.86
		Input.action_press(action_name)
	else:
		_button_scales[action_name] = 1.09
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
		_sync_fallback_move("move_left", _stick_vector.x < -0.25)
		_sync_fallback_move("move_right", _stick_vector.x > 0.25)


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


func _interact_context_label() -> String:
	if not _has_interact_target:
		return GameState.tr_text("Correr", "Run")
	match _interact_context_kind:
		"talk":
			return GameState.tr_text("Falar", "Talk")
		"pickup":
			return GameState.tr_text("Pegar", "Pick up")
		"push":
			return GameState.tr_text("Empurrar", "Push")
		"play":
			return GameState.tr_text("Brincar", "Play")
		_:
			return GameState.tr_text("Usar", "Use")


func _draw() -> void:
	if modulate.a <= 0.02:
		return

	var active_stick := (_stick_touch_idx != -1 or _mouse_stick_active)
	var track_alpha := 0.34 if active_stick else 0.22
	var border_alpha := 0.85 if active_stick else 0.56

	# Sleek Horizontal Mario Slider Pill Track (← ○ →)
	var left_cap := _stick_center + Vector2(-TRACK_HALF_W + TRACK_HALF_H, 0.0)
	var right_cap := _stick_center + Vector2(TRACK_HALF_W - TRACK_HALF_H, 0.0)
	var track_fill := Color(1.0, 1.0, 1.0, track_alpha)
	var track_shadow := Color(0.08, 0.20, 0.36, track_alpha)

	draw_circle(left_cap + Vector2(0, 3), TRACK_HALF_H + 3.0, track_shadow)
	draw_circle(right_cap + Vector2(0, 3), TRACK_HALF_H + 3.0, track_shadow)
	draw_rect(Rect2(left_cap.x, left_cap.y - TRACK_HALF_H, right_cap.x - left_cap.x, TRACK_HALF_H * 2.0 + 3.0), track_shadow)

	draw_circle(left_cap, TRACK_HALF_H, track_fill)
	draw_circle(right_cap, TRACK_HALF_H, track_fill)
	draw_rect(Rect2(left_cap.x, left_cap.y - TRACK_HALF_H, right_cap.x - left_cap.x, TRACK_HALF_H * 2.0), track_fill)

	# White pill border
	var bcol := Color(1.0, 1.0, 1.0, border_alpha)
	draw_arc(left_cap, TRACK_HALF_H, PI * 0.5, PI * 1.5, 20, bcol, 3.0)
	draw_arc(right_cap, TRACK_HALF_H, -PI * 0.5, PI * 0.5, 20, bcol, 3.0)
	draw_line(Vector2(left_cap.x, left_cap.y - TRACK_HALF_H), Vector2(right_cap.x, right_cap.y - TRACK_HALF_H), bcol, 3.0)
	draw_line(Vector2(left_cap.x, left_cap.y + TRACK_HALF_H), Vector2(right_cap.x, right_cap.y + TRACK_HALF_H), bcol, 3.0)

	# Left & Right directional chevrons
	var l_col := Color(0.99, 0.86, 0.28, 0.96) if _stick_vector.x < -0.2 else Color(1.0, 1.0, 1.0, 0.68)
	var r_col := Color(0.99, 0.86, 0.28, 0.96) if _stick_vector.x > 0.2 else Color(1.0, 1.0, 1.0, 0.68)
	draw_polyline(PackedVector2Array([
		left_cap + Vector2(-4, -9),
		left_cap + Vector2(-14, 0),
		left_cap + Vector2(-4, 9),
	]), l_col, 3.5)
	draw_polyline(PackedVector2Array([
		right_cap + Vector2(4, -9),
		right_cap + Vector2(14, 0),
		right_cap + Vector2(4, 9),
	]), r_col, 3.5)

	# Slider glossy thumb knob
	var knob_x := _stick_center.x + _stick_vector.x * (TRACK_HALF_W - KNOB_RADIUS * 0.72)
	var knob_pos := Vector2(knob_x, _stick_center.y)
	draw_circle(knob_pos + Vector2(0, 4), KNOB_RADIUS + 2.0, Color(0.06, 0.16, 0.28, 0.30))
	draw_circle(knob_pos, KNOB_RADIUS, Color(0.99, 0.97, 0.91, 0.95))
	draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 36, Color(0.24, 0.58, 0.88, 0.96), 4.0)
	draw_circle(knob_pos + Vector2(-9, -10), KNOB_RADIUS * 0.26, Color(1.0, 1.0, 1.0, 0.70))

	# 2 Springy Nintendo Switch Action Buttons
	var font := ThemeDB.fallback_font
	for b in _button_defs:
		var pos: Vector2 = b["pos"]
		var act: String = b["action"]
		var sc: float = float(_button_scales.get(act, 1.0))
		var r: float = float(b["radius"]) * sc
		var is_down := bool(_pressed_actions.get(act, false))
		var fill: Color = b["color"]
		var border: Color = b["border"]
		if act == "interact" and _has_interact_target:
			fill = Color(0.98, 0.76, 0.22)
			border = Color(0.74, 0.48, 0.08)
		if is_down:
			fill = fill.darkened(0.12)
			pos += Vector2(0, 3)

		if act == "interact" and _has_interact_target:
			var halo_pulse := 1.0 + sin(_pulse_time * 6.5) * 0.08
			var halo_r := (r + 12.0) * halo_pulse
			draw_arc(pos, halo_r, 0.0, TAU, 40, Color(1.0, 0.88, 0.24, 0.90), 5.0)
		elif act == "jump" and _player_airborne:
			draw_arc(pos, r + 9.0, 0.0, TAU, 36, Color(0.60, 0.92, 1.0, 0.82), 4.0)

		draw_circle(pos + Vector2(0, 5), r + 3.0, Color(0.08, 0.18, 0.30, 0.28))
		draw_circle(pos, r + 4.5, border)
		draw_circle(pos, r, fill)
		draw_circle(pos + Vector2(-r * 0.24, -r * 0.28), r * 0.24, Color(1.0, 1.0, 1.0, 0.36))
		draw_arc(pos, r - 3.0, -2.6, -0.5, 18, Color(1.0, 1.0, 1.0, 0.50), 2.5)

		var txt := ""
		if act == "interact":
			txt = _interact_context_label()
		elif act == "jump":
			txt = GameState.tr_text("Giro!" if _player_airborne else "Pular", "Twirl!" if _player_airborne else "Jump")
		else:
			txt = GameState.tr_text(b["label_pt"], b["label_en"])

		if font != null:
			var fsize := int(19.0 * sc)
			var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			draw_string(font, pos + Vector2(-tsize.x * 0.5, fsize * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
