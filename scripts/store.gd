extends Node

signal audio_problem(message: String)

const Japanese = preload("res://scripts/japanese.gd")
const DailyLesson = preload("res://scripts/daily_lesson.gd")
const SAVE := "user://kotoba.json"
const AUDIO_PACK := "res://assets/audio/kotoba.pak"
const TABLES := ["words", "categories", "kana", "kanji", "grammar", "examples", "verb_forms", "verb_endings"]
const DAY := 86400

var catalog: Dictionary
var profile: Dictionary
var audio_data: Dictionary = {}
var response_questions: Array
var word_index: Dictionary = {}
var seed_index: Dictionary = {}
var daily_words: Array[Dictionary] = []
var _daily_audio: Dictionary = {}
var player: AudioStreamPlayer
var android_speech: Object
var _audio_pack := ZIPReader.new()
var _feedback_player: AudioStreamPlayer
var _feedback_streams: Dictionary = {}
var _speech_rows: Dictionary = {}
var _speech_text_cache: Dictionary = {}
var _japanese_text := RegEx.create_from_string("^[\\p{Han}\\p{Hiragana}\\p{Katakana}\\p{N}\\sー々、。！？!?.,「」・]+$")
var _japanese_character := RegEx.create_from_string("[\\p{Han}\\p{Hiragana}\\p{Katakana}]")
var _reading_notes := RegEx.create_from_string("\\([^)]*\\)")
var language: String:
	get: return profile.settings.language
var script_mode: String:
	get: return profile.settings.script
var dark: bool:
	get: return profile.settings.dark


func _ready() -> void:
	catalog = _read("res://data/catalog.json", {})
	catalog.get("words", []).append_array(_read("res://data/extra_words.json", []))
	catalog.categories.append({"id": "nt-practical", "sk": "Praktická japončina", "en": "Practical Japanese"})
	response_questions = _read("res://data/response_questions.json", [])
	for table: String in TABLES:
		for row: Dictionary in catalog.get(table, []):
			seed_index[row.id] = row
	profile = _defaults()
	var saved: Dictionary = _read(SAVE, _read(SAVE + ".bak", {}))
	for key in profile:
		if saved.has(key) and typeof(saved[key]) == typeof(profile[key]):
			if key == "settings":
				profile.settings.merge(saved.settings, true)
			else:
				profile[key] = saved[key]
	if not saved.has("pending_mistakes"):
		_restore_pending_mistakes(saved.get("mistakes", {}))
	if profile.settings.language not in ["sk", "en"]:
		profile.settings.language = _defaults().settings.language
	_remove_retired_models()
	for entry: Dictionary in _read("res://data/audio_ja.json", []):
		audio_data[entry.id] = entry
	reload_daily_words()
	player = AudioStreamPlayer.new()
	add_child(player)
	_feedback_player = AudioStreamPlayer.new()
	_feedback_player.volume_db = -5
	add_child(_feedback_player)
	if _audio_pack.open(AUDIO_PACK) == OK:
		for correct: bool in [true, false]:
			var file := "correct.wav" if correct else "incorrect.wav"
			_feedback_streams[correct] = AudioStreamWAV.load_from_buffer(_audio_pack.read_file(file))
	else:
		push_error("Kotoba could not open the audio pack.")
	if OS.has_feature("android"):
		if Engine.has_singleton("KotobaSpeech"):
			android_speech = Engine.get_singleton("KotobaSpeech")
			android_speech.speech_error.connect(_speech_error)


func _remove_retired_models() -> void:
	if not OS.has_feature("android"):
		return
	for size_label: String in ["1.5b", "3b"]:
		var model := "user://qwen2.5-%s-instruct-q4_k_m.gguf" % size_label
		for path: String in [model, model + ".part"]:
			if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
				push_warning("Kotoba could not remove an obsolete local model.")


func _defaults() -> Dictionary:
	return {
		"settings": {
			"language": "sk",
			"script": "romaji",
			"dark": DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode(),
		},
		"custom": {}, "hidden": {}, "reviews": {}, "pending_mistakes": {}, "sessions": [], "game_best": 0.0, "train_best": 0.0,
	}


func _read(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		return fallback
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if typeof(value) == typeof(fallback) else fallback


func save() -> void:
	var file := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("Kotoba could not save the local profile.")
		return
	file.store_string(JSON.stringify(profile))
	file.close()
	var directory := DirAccess.open("user://")
	if directory.file_exists("kotoba.json"):
		if directory.rename("kotoba.json", "kotoba.json.bak") != OK:
			push_error("Kotoba could not back up the local profile.")
			return
	if directory.rename("kotoba.json.tmp", "kotoba.json") != OK:
		push_error("Kotoba could not replace the local profile.")


func setting(key: String, value: Variant) -> void:
	profile.settings[key] = value
	save()


func t(sk: String, en: String) -> String:
	return en if language == "en" else sk


func localized(row: Dictionary, detail: bool = false) -> String:
	var field := "detail_" if detail else ""
	var base: Dictionary = seed_index.get(row.get("id", ""), {})
	var translated := str(row.get(field + language, base.get(field + language, "")))
	return translated if not translated.is_empty() else str(row.get(field + "sk", ""))


func topic_name(row: Dictionary) -> String:
	var title := localized(row)
	return title.left(1).to_upper() + title.substr(1)


func japanese(row: Dictionary, field: String = "romaji") -> String:
	var reading: String = row.get(field, "")
	if script_mode == "romaji":
		return reading
	if field == "romaji":
		var sample: Dictionary = audio_data.get(row.get("id", ""), {})
		if row.has("hiragana") and not str(row.hiragana).is_empty():
			return row.hiragana
		if sample.has("hiragana"):
			return sample.hiragana
	return Japanese.hiragana(reading, field == "romaji")


func grammar_detail(row: Dictionary) -> String:
	var detail := localized(row, true)
	if script_mode == "romaji":
		return detail
	var segments := detail.split('"')
	for i in range(1, segments.size() - 1, 2):
		segments[i] = Japanese.hiragana(segments[i])
	return '"'.join(segments)


func rows(table: String) -> Array:
	var output: Array = []
	var custom: Dictionary = profile.custom.get(table, {})
	var hidden: Array = profile.hidden.get(table, [])
	var source: Array = catalog.get(table, [])
	if table == "words":
		source = source + daily_words
	for row: Dictionary in source:
		if row.id not in hidden and not custom.has(row.id):
			output.append(row)
	for row: Dictionary in custom.values():
		if row.id not in hidden:
			var original: Dictionary = seed_index.get(row.id, {})
			if table == "words" and original.has("scheduled_on"):
				var edited := row.duplicate()
				edited.scheduled_on = original.scheduled_on
				output.append(edited)
			else:
				output.append(row)
	return output


func reload_daily_words() -> void:
	for row: Dictionary in daily_words:
		seed_index.erase(row.id)
		if _daily_audio.has(row.id):
			audio_data.erase(row.id)
	_daily_audio.clear()
	daily_words = DailyLesson.read_packs()
	for row: Dictionary in daily_words:
		seed_index[row.id] = row
		if row.has("recording"):
			_daily_audio[row.id] = row.recording
			audio_data[row.id] = {"voice": row.voice, "text": row.kanji, "hiragana": row.hiragana}
	_reindex()


func _reindex() -> void:
	word_index.clear()
	for word: Dictionary in rows("words"):
		word_index[word.id] = word
	_speech_rows.clear()
	_speech_text_cache.clear()
	for table: String in ["examples", "kanji", "kana"]:
		for row: Dictionary in rows(table):
			_speech_rows[row.id] = row


func write_row(table: String, row: Dictionary) -> void:
	if not profile.custom.has(table):
		profile.custom[table] = {}
	if row.get("id", "").is_empty():
		row.id = "local-" + Crypto.new().generate_random_bytes(12).hex_encode()
	profile.custom[table][row.id] = row
	_reindex()
	save()


func remove_row(table: String, id: String) -> void:
	if table == "grammar":
		for example: Dictionary in rows("examples"):
			if example.grammar_id == id:
				_hide("examples", example.id)
	_hide(table, id)
	_reindex()
	save()


func _hide(table: String, id: String) -> void:
	var custom: Dictionary = profile.custom.get(table, {})
	custom.erase(id)
	if not profile.hidden.has(table):
		profile.hidden[table] = []
	if id not in profile.hidden[table]:
		profile.hidden[table].append(id)


func words(category: String = "", type: String = "", query: String = "", only_audio: bool = false) -> Array:
	var result: Array = []
	var search := query.to_lower().strip_edges()
	for row: Dictionary in word_index.values():
		var categories: Array = row.get("categories", [])
		if (category == "none" and not categories.is_empty()) or (category not in ["", "none"] and category not in categories):
			continue
		if (not type.is_empty() and row.get("type") != type) or (only_audio and not has_audio(row.id)):
			continue
		if not search.is_empty() and not word_matches(row, search):
			continue
		result.append(row)
	return result


func word_matches(row: Dictionary, search: String) -> bool:
	return (search in str(row.get("romaji", "")).to_lower() or search in localized(row).to_lower()
		or search in str(row.get("kanji", "")) or search in str(row.get("sk", "")).to_lower()
		or search in str(row.get("en", seed_index.get(row.id, {}).get("en", ""))).to_lower()
		or search in hiragana_for(row))


func hiragana_for(row: Dictionary) -> String:
	var own: String = row.get("hiragana", "")
	if not own.is_empty():
		return own
	var sample: Dictionary = audio_data.get(row.get("id", ""), {})
	if sample.has("hiragana"):
		return sample.hiragana
	return Japanese.hiragana(row.get("romaji", ""))


func has_audio(id: String) -> bool:
	return _daily_audio.has(id) or (audio_data.has(id) and _audio_pack.file_exists(id + ".mp3"))


func play_audio(id: String) -> bool:
	if has_audio(id):
		stop_audio()
		var bytes: PackedByteArray
		if _daily_audio.has(id):
			var archive := ZIPReader.new()
			if archive.open(_daily_audio[id]) == OK:
				bytes = archive.read_file(id + ".mp3")
				archive.close()
		else:
			bytes = _audio_pack.read_file(id + ".mp3")
		player.stream = AudioStreamMP3.load_from_buffer(bytes) if not bytes.is_empty() else null
		if player.stream:
			player.play()
			return true
	if OS.has_feature("android") and not _speech_text(id).is_empty():
		player.stop()
		if android_speech:
			android_speech.speak(_speech_text(id))
			return true
		else:
			_speech_error("plugin_missing")
	return false


func can_play_audio(id: String) -> bool:
	return has_audio(id) or (OS.has_feature("android") and not _speech_text(id).is_empty())


func is_japanese_text(value: String) -> bool:
	return _japanese_character.search(value) != null and _japanese_text.search(value) != null


func _speech_error(reason: String) -> void:
	match reason:
		"voice_missing":
			audio_problem.emit(t(
				"Android nenašiel nainštalovaný offline hlas pre japončinu. V nastaveniach syntézy reči skontroluj japonské hlasové dáta a skús to znova.",
				"Android did not find an installed offline Japanese voice. Check the Japanese voice data in text-to-speech settings and try again."))
		"plugin_missing":
			audio_problem.emit(t("V tomto zostavení chýba modul hlasu Androidu.", "The Android speech plugin is missing from this build."))
		_:
			audio_problem.emit(t("Android nedokázal prehrať japonský text.", "Android could not speak the Japanese text."))


func play_feedback(correct: bool) -> void:
	var stream: AudioStream = _feedback_streams.get(correct)
	if stream:
		_feedback_player.stream = stream
		_feedback_player.play()


func stop_audio() -> void:
	player.stop()
	if android_speech:
		android_speech.stop()


func _speech_text(id: String) -> String:
	if _speech_text_cache.has(id):
		return _speech_text_cache[id]
	var row: Dictionary = word_index.get(id, _speech_rows.get(id, {}))
	var value := ""
	if not row.is_empty():
		var reading: String = row.get("romaji", row.get("kunyomi", row.get("onyomi", "")))
		reading = _reading_notes.sub(reading.get_slice("/", 0), "", true).strip_edges()
		var candidates := [
			audio_data.get(id, {}).get("text", ""),
			str(row.get("hiragana", "")),
			str(row.get("kanji", "")) if id.begins_with("kt-") else "",
			Japanese.hiragana(reading),
			str(row.get("kanji", "")).get_slice("/", 0),
		]
		for candidate: String in candidates:
			if is_japanese_text(candidate):
				value = candidate
				break
	_speech_text_cache[id] = value
	return value


func due() -> Array:
	var result: Array = []
	var now := int(Time.get_unix_time_from_system())
	for row: Dictionary in word_index.values():
		if int(profile.reviews.get(row.id, {}).get("next", 0)) <= now:
			result.append(row)
	return result


func review(id: String, correct: bool, kind: String = "choice", reverse: bool = false) -> void:
	var item: Dictionary = profile.reviews.get(id, {"correct": 0, "wrong": 0, "streak": 0})
	var counter := "correct" if correct else "wrong"
	item[counter] = int(item[counter]) + 1
	item.streak = int(item.get("streak", 0)) + 1 if correct else 0
	var intervals := [1, 2, 4, 7, 14, 30]
	var days: int = intervals[mini(int(item.streak), 5)] if correct else 1
	item.next = int(Time.get_unix_time_from_system()) + days * DAY
	profile.reviews[id] = item
	if correct:
		profile.pending_mistakes.erase(id)
	else:
		_remember_mistake(id, kind, reverse)
	save()


func mark_mistake(id: String, kind: String) -> void:
	_remember_mistake(id, kind, false)
	save()


func _remember_mistake(id: String, kind: String, reverse: bool) -> void:
	var today := Time.get_date_string_from_system()
	var previous: Dictionary = profile.pending_mistakes.get(id, {})
	profile.pending_mistakes[id] = {"kind": kind, "reverse": reverse, "date": previous.get("date", today)}


func _restore_pending_mistakes(mistakes: Dictionary) -> void:
	var dates := mistakes.keys()
	dates.sort()
	for date: String in dates:
		for id: String in mistakes[date]:
			if int(profile.reviews.get(id, {}).get("streak", 0)) > 0:
				continue
			var attempt: Dictionary = mistakes[date][id].duplicate()
			attempt.date = date
			profile.pending_mistakes[id] = attempt


func record(mode: String, score: int, total: int, points: int = 0, results: Array = []) -> void:
	var session := {
		"mode": mode, "score": score, "total": total, "points": points,
		"date": Time.get_date_string_from_system(),
	}
	if not results.is_empty():
		session.results = results.duplicate(true)
	profile.sessions.push_front(session)
	if mode == "game":
		profile.game_best = maxi(int(profile.game_best), points)
	elif mode == "train":
		profile.train_best = maxi(int(profile.train_best), points)
	save()


func statistics() -> Dictionary:
	var result := {"learned": 0, "reviewed": 0, "correct": 0, "total": 0}
	for id in profile.reviews:
		if not word_index.has(id):
			continue
		var entry: Dictionary = profile.reviews[id]
		result.reviewed += 1
		result.correct += int(entry.correct)
		result.total += int(entry.correct) + int(entry.wrong)
		if int(entry.get("streak", 0)) >= 3:
			result.learned += 1
	return result
