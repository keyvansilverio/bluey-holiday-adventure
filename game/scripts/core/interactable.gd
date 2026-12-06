class_name Interactable
extends Area3D

signal interacted(by_player: Node)
signal player_entered(player: Node)
signal player_exited(player: Node)

@export var interact_id: String = ""
@export var prompt_pt: String = ""
@export var prompt_en: String = ""
@export var action_kind: String = "use" # "talk", "pickup", "push", "use", "play"
@export var show_objective_arrow: bool = false:
	set(value):
		show_objective_arrow = value
		if _arrow_root != null:
			_arrow_root.visible = value
@export var show_prompt_badge: bool = false
@export var auto_pickup: bool = false
@export var one_shot: bool = false
@export var indicator_height: float = 1.45
@export var trigger_radius: float = 1.35

var enabled: bool = true
var _player_in_range: bool = false
var _bob_time: float = 0.0
var _arrow_root: Node3D
var _badge_root: Node3D
var _badge_label: Label3D
var _badge_bg: MeshInstance3D


func _ready() -> void:
	monitoring = true
	monitorable = true
	if get_child_count() == 0 or not _has_collision_shape():
		var col := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = trigger_radius
		col.shape = sphere
		add_child(col)

	_build_indicators()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if gs.has_signal("language_changed") and not gs.language_changed.is_connected(_refresh_prompt_text):
			gs.language_changed.connect(_refresh_prompt_text)


func _process(delta: float) -> void:
	_bob_time += delta * 3.8
	if _arrow_root != null and _arrow_root.visible:
		_arrow_root.position.y = indicator_height + sin(_bob_time) * 0.14
		_arrow_root.rotation.y += delta * 1.6
	if _badge_root != null:
		_badge_root.visible = enabled and show_prompt_badge and _player_in_range and not auto_pickup
		if _badge_root.visible:
			_badge_root.position.y = indicator_height + 0.36 + sin(_bob_time * 1.2) * 0.06


func interact(by_player: Node) -> void:
	if not enabled:
		return
	if one_shot:
		enabled = false
		show_objective_arrow = false
		if _badge_root != null:
			_badge_root.visible = false
	interacted.emit(by_player)
	_on_interacted(by_player)


func set_objective_arrow(active: bool) -> void:
	show_objective_arrow = active


func set_enabled(value: bool) -> void:
	enabled = value
	monitoring = value
	if not value:
		_player_in_range = false
		if _arrow_root != null:
			_arrow_root.visible = false
		if _badge_root != null:
			_badge_root.visible = false


func _on_interacted(_by_player: Node) -> void:
	pass


func _on_body_entered(body: Node) -> void:
	if not enabled:
		return
	if body.is_in_group("player"):
		_player_in_range = true
		player_entered.emit(body)
		_refresh_prompt_text("")
		if auto_pickup:
			interact(body)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		player_exited.emit(body)


func _has_collision_shape() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false


func _build_indicators() -> void:
	# Floating yellow downward objective arrow
	_arrow_root = Node3D.new()
	_arrow_root.position = Vector3(0.0, indicator_height, 0.0)
	_arrow_root.scale = Vector3.ONE * 0.72
	_arrow_root.visible = show_objective_arrow
	add_child(_arrow_root)

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_mat.albedo_color = Color(1.0, 0.86, 0.16)

	var shaft := MeshInstance3D.new()
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(0.14, 0.24, 0.14)
	shaft.mesh = shaft_mesh
	shaft.position.y = 0.20
	shaft.material_override = arrow_mat
	_arrow_root.add_child(shaft)

	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.22
	tip_mesh.bottom_radius = 0.01
	tip_mesh.height = 0.24
	tip_mesh.radial_segments = 4
	tip.mesh = tip_mesh
	tip.position.y = 0.0
	tip.material_override = arrow_mat
	_arrow_root.add_child(tip)

	# Compact floating hexagon prompt badge (no wide floating 3D text; HUD shows full prompt)
	_badge_root = Node3D.new()
	_badge_root.position = Vector3(0.0, indicator_height + 0.32, 0.18)
	_badge_root.visible = false
	add_child(_badge_root)

	_badge_bg = MeshInstance3D.new()
	var hex_mesh := CylinderMesh.new()
	hex_mesh.top_radius = 0.21
	hex_mesh.bottom_radius = 0.21
	hex_mesh.height = 0.07
	hex_mesh.radial_segments = 6
	_badge_bg.mesh = hex_mesh
	_badge_bg.rotation.x = PI * 0.5
	var hex_mat := StandardMaterial3D.new()
	hex_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hex_mat.albedo_color = _color_for_action(action_kind)
	_badge_bg.material_override = hex_mat
	_badge_root.add_child(_badge_bg)

	_badge_label = Label3D.new()
	_badge_label.text = ""
	_badge_label.visible = false
	_badge_root.add_child(_badge_label)

	_refresh_prompt_text("")


func _color_for_action(kind: String) -> Color:
	match kind:
		"talk":
			return Color(0.24, 0.58, 0.92)
		"pickup":
			return Color(0.96, 0.62, 0.18)
		"push":
			return Color(0.86, 0.42, 0.24)
		"play":
			return Color(0.92, 0.36, 0.58)
		_:
			return Color(0.18, 0.40, 0.76)


func _refresh_prompt_text(_lang: String) -> void:
	if _badge_label == null:
		return
	var fallback_pt := "Interagir"
	var fallback_en := "Interact"
	match action_kind:
		"talk":
			fallback_pt = "Conversar"
			fallback_en = "Talk"
		"pickup":
			fallback_pt = "Pegar"
			fallback_en = "Pick Up"
		"push":
			fallback_pt = "Empurrar"
			fallback_en = "Push"
		"play":
			fallback_pt = "Brincar"
			fallback_en = "Play"
	var pt := prompt_pt if not prompt_pt.is_empty() else fallback_pt
	var en := prompt_en if not prompt_en.is_empty() else fallback_en
	var text := pt
	if has_node("/root/GameState"):
		text = get_node("/root/GameState").tr_text(pt, en)
	_badge_label.text = text
	if _badge_bg != null and _badge_bg.material_override is StandardMaterial3D:
		(_badge_bg.material_override as StandardMaterial3D).albedo_color = _color_for_action(action_kind)
