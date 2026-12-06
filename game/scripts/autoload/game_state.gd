extends Node

signal state_changed()
signal language_changed(lang: String)
signal active_character_changed(char_id: String)
signal objective_updated(objective: Dictionary)
signal subtitle_requested(speaker: String, text_pt: String, text_en: String, duration: float)
signal episode_completed(episode_id: String, unlocked_minigame: String)
signal stars_changed(total: int)

const CHARACTER_ORDER: Array[String] = ["bluey", "bingo", "bandit", "chilli"]

const CHARACTER_PROFILES: Dictionary = {
	"bluey": {
		"name_pt": "Bluey",
		"name_en": "Bluey",
		"walk": 6.3,
		"sprint": 8.5,
		"jump": 9.6,
		"twirl_boost": 0.0,
		"twirl_gravity": 1.0,
		"solo_heavy_push": false,
		"trait_pt": "Curiosa e Brincalhona",
		"trait_en": "Curious & Playful",
		"speed_stars": 4,
		"jump_stars": 4,
		"power_stars": 3,
		"color": Color(0.28, 0.56, 0.88),
	},
	"bingo": {
		"name_pt": "Bingo",
		"name_en": "Bingo",
		"walk": 6.2,
		"sprint": 8.2,
		"jump": 9.8,
		"twirl_boost": 0.0,
		"twirl_gravity": 1.0,
		"solo_heavy_push": false,
		"trait_pt": "Saltos Leves e Alegres",
		"trait_en": "Light & Cheerful Hops",
		"speed_stars": 3,
		"jump_stars": 5,
		"power_stars": 3,
		"color": Color(0.94, 0.56, 0.24),
	},
	"bandit": {
		"name_pt": "Bandit",
		"name_en": "Bandit",
		"walk": 6.2,
		"sprint": 8.3,
		"jump": 9.4,
		"twirl_boost": 0.0,
		"twirl_gravity": 1.0,
		"solo_heavy_push": true,
		"trait_pt": "Força de Papai",
		"trait_en": "Dad Strength",
		"speed_stars": 3,
		"jump_stars": 3,
		"power_stars": 5,
		"color": Color(0.24, 0.44, 0.72),
	},
	"chilli": {
		"name_pt": "Chilli",
		"name_en": "Chilli",
		"walk": 6.8,
		"sprint": 9.2,
		"jump": 9.7,
		"twirl_boost": 0.0,
		"twirl_gravity": 1.0,
		"solo_heavy_push": false,
		"trait_pt": "Passos Ágeis",
		"trait_en": "Nimble Stride",
		"speed_stars": 5,
		"jump_stars": 4,
		"power_stars": 4,
		"color": Color(0.84, 0.44, 0.22),
	},
}

var stars: int = 0

var language: String = "pt-BR"
var active_character: String = "bluey"
var equipped_hats: Dictionary = {
	"bluey": "none",
	"bingo": "none",
	"bandit": "none",
	"chilli": "none",
}
var unlocked_locations: Array[String] = ["heeler_house", "backyard"]
var map_pieces: Array[String] = []
var completed_episodes: Array[String] = []
var unlocked_minigames: Array[String] = []
var collectibles: Dictionary = {}
var unlocked_stickers: Array[String] = []
var minigame_high_scores: Dictionary = {
	"keepy_uppy": 0,
	"ground_is_lava": 0,
	"chattermax_chase": 0,
	"magic_xylophone": 0,
}
var current_objective: Dictionary = {
	"title_pt": "",
	"title_en": "",
	"items": [],
}


func tr_text(pt: String, en: String) -> String:
	return pt if language == "pt-BR" else en


func set_language(lang: String) -> void:
	var normalized := "pt-BR" if lang != "en-US" and lang != "en" else "en-US"
	if language == normalized:
		return
	language = normalized
	language_changed.emit(language)
	state_changed.emit()


func cycle_character() -> String:
	var idx := CHARACTER_ORDER.find(active_character)
	var next_idx := (idx + 1) % CHARACTER_ORDER.size()
	active_character = CHARACTER_ORDER[next_idx]
	active_character_changed.emit(active_character)
	state_changed.emit()
	return active_character


func set_active_character(char_id: String) -> void:
	if not CHARACTER_ORDER.has(char_id) or active_character == char_id:
		return
	active_character = char_id
	active_character_changed.emit(active_character)
	state_changed.emit()


func set_equipped_hat(char_id: String, hat_id: String) -> void:
	if not CHARACTER_ORDER.has(char_id):
		return
	equipped_hats[char_id] = hat_id
	state_changed.emit()


func set_objective(title_pt: String, title_en: String, items: Array) -> void:
	var normalized_items: Array = []
	for item in items:
		if item is Dictionary:
			normalized_items.append({
				"id": str(item.get("id", "")),
				"icon": str(item.get("icon", "star")),
				"done": bool(item.get("done", false)),
			})
	current_objective = {
		"title_pt": title_pt,
		"title_en": title_en,
		"items": normalized_items,
	}
	objective_updated.emit(current_objective)
	state_changed.emit()


func mark_objective_item(item_id: String) -> void:
	var items: Array = current_objective.get("items", [])
	var changed := false
	for item in items:
		if item is Dictionary and str(item.get("id", "")) == item_id and not bool(item.get("done", false)):
			item["done"] = true
			changed = true
	if changed:
		objective_updated.emit(current_objective)
		state_changed.emit()


func emit_subtitle(speaker: String, pt: String, en: String, duration: float = 3.5) -> void:
	subtitle_requested.emit(speaker, pt, en, duration)


func add_collectible(location: String, ctype: String) -> void:
	var key := "%s_%s" % [location, ctype]
	var cur := int(collectibles.get(key, 0))
	collectibles[key] = clampi(cur + 1, 0, 3)
	state_changed.emit()


func unlock_sticker(sticker_id: String) -> void:
	if sticker_id.is_empty():
		return
	if not unlocked_stickers.has(sticker_id):
		unlocked_stickers.append(sticker_id)
		state_changed.emit()


func unlock_map_piece(piece_id: String) -> void:
	if piece_id.is_empty():
		return
	if not map_pieces.has(piece_id):
		map_pieces.append(piece_id)
		state_changed.emit()


func unlock_location(location_id: String) -> void:
	if location_id.is_empty():
		return
	if not unlocked_locations.has(location_id):
		unlocked_locations.append(location_id)
		state_changed.emit()


func complete_episode(ep_id: String, minigame_id: String) -> void:
	var changed := false
	if not ep_id.is_empty() and not completed_episodes.has(ep_id):
		completed_episodes.append(ep_id)
		changed = true
	if not minigame_id.is_empty() and not unlocked_minigames.has(minigame_id):
		unlocked_minigames.append(minigame_id)
		changed = true
	episode_completed.emit(ep_id, minigame_id)
	if changed:
		state_changed.emit()


func record_minigame_score(minigame_id: String, score: int) -> void:
	var prev := int(minigame_high_scores.get(minigame_id, 0))
	if score > prev:
		minigame_high_scores[minigame_id] = score
		state_changed.emit()


func add_star(amount: int = 1) -> void:
	if amount <= 0:
		return
	stars += amount
	stars_changed.emit(stars)
	state_changed.emit()


func to_save_dict() -> Dictionary:
	return {
		"language": language,
		"active_character": active_character,
		"stars": stars,
		"equipped_hats": equipped_hats.duplicate(true),
		"unlocked_locations": unlocked_locations.duplicate(),
		"map_pieces": map_pieces.duplicate(),
		"completed_episodes": completed_episodes.duplicate(),
		"unlocked_minigames": unlocked_minigames.duplicate(),
		"collectibles": collectibles.duplicate(true),
		"unlocked_stickers": unlocked_stickers.duplicate(),
		"minigame_high_scores": minigame_high_scores.duplicate(true),
	}


func load_from_save_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var prev_lang := language
	var prev_char := active_character

	if data.has("language"):
		var lang_val := str(data["language"])
		language = "en-US" if (lang_val == "en-US" or lang_val == "en") else "pt-BR"

	if data.has("stars"):
		stars = maxi(stars, int(data["stars"]))

	if data.has("active_character"):
		var ch := str(data["active_character"])
		if CHARACTER_ORDER.has(ch):
			active_character = ch

	if data.get("equipped_hats") is Dictionary:
		for k in CHARACTER_ORDER:
			if data["equipped_hats"].has(k):
				equipped_hats[k] = str(data["equipped_hats"][k])

	unlocked_locations = _merge_string_array(unlocked_locations, data.get("unlocked_locations", []))
	if not unlocked_locations.has("heeler_house"):
		unlocked_locations.append("heeler_house")
	if not unlocked_locations.has("backyard"):
		unlocked_locations.append("backyard")

	map_pieces = _merge_string_array([], data.get("map_pieces", []))
	completed_episodes = _merge_string_array([], data.get("completed_episodes", []))
	unlocked_minigames = _merge_string_array([], data.get("unlocked_minigames", []))
	unlocked_stickers = _merge_string_array([], data.get("unlocked_stickers", []))

	if data.get("collectibles") is Dictionary:
		var incoming_c: Dictionary = data["collectibles"]
		for key in incoming_c.keys():
			var val := clampi(int(incoming_c[key]), 0, 3)
			collectibles[str(key)] = maxi(int(collectibles.get(str(key), 0)), val)

	if data.get("minigame_high_scores") is Dictionary:
		var incoming_s: Dictionary = data["minigame_high_scores"]
		for key in incoming_s.keys():
			var k := str(key)
			minigame_high_scores[k] = maxi(int(minigame_high_scores.get(k, 0)), int(incoming_s[key]))

	if language != prev_lang:
		language_changed.emit(language)
	if active_character != prev_char:
		active_character_changed.emit(active_character)
	state_changed.emit()


func _merge_string_array(base: Array[String], extra: Variant) -> Array[String]:
	var out: Array[String] = base.duplicate()
	if extra is Array:
		for item in extra:
			var s := str(item)
			if not s.is_empty() and not out.has(s):
				out.append(s)
	return out
