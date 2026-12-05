extends Node

const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_TITLE_CARD := "res://scenes/ui/episode_title_card.tscn"
const SCENE_EPISODE_COMPLETE := "res://scenes/ui/episode_complete.tscn"
const SCENE_STICKER_BOOK := "res://scenes/ui/sticker_book.tscn"
const SCENE_HUD_OVERLAY := "res://scenes/ui/hud_overlay.tscn"
const SCENE_HEELER_HOUSE := "res://scenes/episodes/heeler_house.tscn"
const SCENE_KEEPY_UPPY := "res://scenes/minigames/keepy_uppy.tscn"

var pending_title_card: Dictionary = {}
var pending_episode_complete: Dictionary = {}
var pending_location_params: Dictionary = {}
var pending_minigame_return_to: String = "menu"

var _sticker_book_instance: Node = null


func goto_main_menu() -> void:
	close_sticker_book()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)


func goto_episode_title(
	ep_id: String,
	title_pt: String,
	title_en: String,
	icon_type: String,
	next_scene_path: String
) -> void:
	close_sticker_book()
	pending_title_card = {
		"ep_id": ep_id,
		"title_pt": title_pt,
		"title_en": title_en,
		"icon_type": icon_type,
		"next_scene_path": next_scene_path,
	}
	get_tree().change_scene_to_file(SCENE_TITLE_CARD)


func goto_location(location_id: String, start_episode: String = "") -> void:
	close_sticker_book()
	pending_location_params = {
		"location_id": location_id,
		"start_episode": start_episode,
	}
	match location_id:
		"heeler_house", "backyard":
			get_tree().change_scene_to_file(SCENE_HEELER_HOUSE)
		_:
			get_tree().change_scene_to_file(SCENE_HEELER_HOUSE)


func goto_minigame(minigame_id: String, return_to: String = "menu") -> void:
	close_sticker_book()
	pending_minigame_return_to = return_to
	match minigame_id:
		"keepy_uppy":
			get_tree().change_scene_to_file(SCENE_KEEPY_UPPY)
		_:
			get_tree().change_scene_to_file(SCENE_KEEPY_UPPY)


func goto_episode_complete(ep_id: String, minigame_id: String) -> void:
	close_sticker_book()
	pending_episode_complete = {
		"ep_id": ep_id,
		"minigame_id": minigame_id,
	}
	get_tree().change_scene_to_file(SCENE_EPISODE_COMPLETE)


func open_sticker_book() -> void:
	if is_instance_valid(_sticker_book_instance):
		return
	if not ResourceLoader.exists(SCENE_STICKER_BOOK):
		return
	var packed: PackedScene = load(SCENE_STICKER_BOOK)
	if packed == null:
		return
	_sticker_book_instance = packed.instantiate()
	var layer := CanvasLayer.new()
	layer.name = "StickerBookOverlay"
	layer.layer = 50
	layer.add_child(_sticker_book_instance)
	get_tree().root.add_child(layer)


func close_sticker_book() -> void:
	if is_instance_valid(_sticker_book_instance):
		var parent := _sticker_book_instance.get_parent()
		if is_instance_valid(parent) and parent.name == "StickerBookOverlay":
			parent.queue_free()
		else:
			_sticker_book_instance.queue_free()
	_sticker_book_instance = null
