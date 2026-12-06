extends Node

const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_TITLE_CARD := "res://scenes/ui/episode_title_card.tscn"
const SCENE_EPISODE_COMPLETE := "res://scenes/ui/episode_complete.tscn"
const SCENE_STICKER_BOOK := "res://scenes/ui/sticker_book.tscn"
const SCENE_CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const SCENE_HUD_OVERLAY := "res://scenes/ui/hud_overlay.tscn"

const SCENE_HEELER_HOUSE := "res://scenes/episodes/heeler_house.tscn"
const SCENE_PLAYGROUND := "res://scenes/episodes/playground.tscn"
const SCENE_CHATTERMAX_EP := "res://scenes/episodes/chattermax_episode.tscn"
const SCENE_CREEK_TREASURE := "res://scenes/episodes/creek_treasure.tscn"
const SCENE_BEACH := "res://scenes/episodes/beach_freeroam.tscn"

const SCENE_KEEPY_UPPY := "res://scenes/minigames/keepy_uppy.tscn"
const SCENE_GROUND_IS_LAVA := "res://scenes/minigames/ground_is_lava.tscn"
const SCENE_CHATTERMAX_CHASE := "res://scenes/minigames/chattermax_chase.tscn"
const SCENE_MAGIC_XYLOPHONE := "res://scenes/minigames/magic_xylophone.tscn"

var pending_title_card: Dictionary = {}
var pending_episode_complete: Dictionary = {}
var pending_location_params: Dictionary = {}
var pending_minigame_return_to: String = "menu"

var _sticker_book_instance: Node = null
var _character_select_instance: Node = null


func goto_main_menu() -> void:
	close_sticker_book()
	close_character_select()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)


func goto_episode_title(
	ep_id: String,
	title_pt: String,
	title_en: String,
	icon_type: String,
	next_scene_path: String
) -> void:
	close_sticker_book()
	close_character_select()
	pending_title_card = {
		"ep_id": ep_id,
		"title_pt": title_pt,
		"title_en": title_en,
		"icon_type": icon_type,
		"next_scene_path": next_scene_path,
	}
	get_tree().change_scene_to_file(SCENE_TITLE_CARD)


func goto_episode(ep_id: String) -> void:
	match ep_id:
		"ep2_rescue":
			pending_location_params = {"location_id": "playground", "start_episode": "ep2_rescue"}
			var target_ep2 := SCENE_PLAYGROUND if ResourceLoader.exists(SCENE_PLAYGROUND) else SCENE_HEELER_HOUSE
			goto_episode_title("ep2_rescue", "RESGATE!", "RESCUE!", "crown", target_ep2)
		"ep3_chattermax":
			pending_location_params = {"location_id": "heeler_house", "start_episode": "ep3_chattermax"}
			var target_ep3 := SCENE_CHATTERMAX_EP if ResourceLoader.exists(SCENE_CHATTERMAX_EP) else SCENE_HEELER_HOUSE
			goto_episode_title("ep3_chattermax", "CHATTERMAX!", "CHATTERMAX!", "chattermax", target_ep3)
		"ep4_treasure":
			pending_location_params = {"location_id": "creek", "start_episode": "ep4_treasure"}
			var target_ep4 := SCENE_CREEK_TREASURE if ResourceLoader.exists(SCENE_CREEK_TREASURE) else SCENE_HEELER_HOUSE
			goto_episode_title("ep4_treasure", "TESOURO!", "TREASURE!", "xylophone", target_ep4)
		_:
			pending_location_params = {"location_id": "heeler_house", "start_episode": "ep1_holidays"}
			goto_episode_title("ep1_holidays", "FÉRIAS!", "HOLIDAYS!", "balloon", SCENE_HEELER_HOUSE)


func goto_location(location_id: String, start_episode: String = "") -> void:
	close_sticker_book()
	close_character_select()
	pending_location_params = {
		"location_id": location_id,
		"start_episode": start_episode,
	}
	var target := SCENE_HEELER_HOUSE
	match location_id:
		"heeler_house", "backyard":
			target = SCENE_CHATTERMAX_EP if start_episode == "ep3_chattermax" else SCENE_HEELER_HOUSE
		"playground":
			target = SCENE_PLAYGROUND
		"creek":
			target = SCENE_CREEK_TREASURE
		"beach":
			target = SCENE_BEACH
		_:
			target = SCENE_HEELER_HOUSE

	if not ResourceLoader.exists(target):
		target = SCENE_HEELER_HOUSE
	get_tree().change_scene_to_file(target)


func goto_minigame(minigame_id: String, return_to: String = "menu") -> void:
	close_sticker_book()
	close_character_select()
	pending_minigame_return_to = return_to
	var target := SCENE_KEEPY_UPPY
	match minigame_id:
		"keepy_uppy":
			target = SCENE_KEEPY_UPPY
		"ground_is_lava":
			target = SCENE_GROUND_IS_LAVA
		"chattermax_chase":
			target = SCENE_CHATTERMAX_CHASE
		"magic_xylophone":
			target = SCENE_MAGIC_XYLOPHONE
		_:
			target = SCENE_KEEPY_UPPY

	if not ResourceLoader.exists(target):
		target = SCENE_KEEPY_UPPY
	get_tree().change_scene_to_file(target)


func goto_episode_complete(ep_id: String, minigame_id: String) -> void:
	close_sticker_book()
	close_character_select()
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


func open_character_select() -> void:
	if is_instance_valid(_character_select_instance):
		return
	if not ResourceLoader.exists(SCENE_CHARACTER_SELECT):
		GameState.cycle_character()
		return
	var packed: PackedScene = load(SCENE_CHARACTER_SELECT)
	if packed == null:
		GameState.cycle_character()
		return
	_character_select_instance = packed.instantiate()
	var layer := CanvasLayer.new()
	layer.name = "CharacterSelectOverlay"
	layer.layer = 55
	layer.add_child(_character_select_instance)
	get_tree().root.add_child(layer)


func close_character_select() -> void:
	if is_instance_valid(_character_select_instance):
		var parent := _character_select_instance.get_parent()
		if is_instance_valid(parent) and parent.name == "CharacterSelectOverlay":
			parent.queue_free()
		else:
			_character_select_instance.queue_free()
	_character_select_instance = null
