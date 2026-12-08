extends RefCounted

const DIRECTORY := "res://data/daily"


static func yesterday(today: String) -> String:
	var midnight := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
	return Time.get_date_string_from_unix_time(midnight - 86400)


static func read_packs() -> Array[Dictionary]:
	var lessons: Array[Dictionary] = []
	var directory := DirAccess.open(DIRECTORY)
	if directory == null:
		return lessons
	for file: String in directory.get_files():
		var date := file.get_basename()
		if not file.ends_with(".pak") or not date.match("????-??-??"):
			continue
		var path := DIRECTORY.path_join(file)
		var archive := ZIPReader.new()
		if archive.open(path) != OK:
			continue
		var rows: Variant = JSON.parse_string(archive.read_file("lesson.json").get_string_from_utf8())
		if rows is Array:
			for row in rows:
				if not row is Dictionary or not row.has("id"):
					continue
				row.scheduled_on = date
				if row.type == "sentence" and archive.file_exists(row.id + ".mp3"):
					row.recording = path
				lessons.append(row)
		archive.close()
	return lessons


static func quiz(today: String, words: Array, mistakes: Dictionary, has_audio: Callable) -> Array:
	var previous := yesterday(today)
	var repeat: Dictionary = mistakes.get(previous, {})
	var fresh: Array = []
	var due: Array = []
	for word: Dictionary in words:
		if repeat.has(word.id):
			var retry := word.duplicate()
			var attempt: Dictionary = repeat[word.id]
			var kind: String = attempt.get("kind", "choice")
			if (kind == "listen" and not has_audio.call(word.id)) or (kind == "build" and word.get("tiles", []).size() < 2):
				kind = "choice"
			retry.exercise = kind
			retry.reverse = kind == "choice" and attempt.get("reverse", false)
			due.append(retry)
		elif word.get("scheduled_on") in [today, previous]:
			fresh.append(word.duplicate())
	fresh.shuffle()
	var sentence_count := 0
	var choice_count := 0
	for word: Dictionary in fresh:
		if word.type == "sentence" and has_audio.call(word.id) and word.get("tiles", []).size() >= 2:
			word.exercise = "listen" if sentence_count % 2 == 0 else "build"
			sentence_count += 1
		else:
			word.exercise = "choice"
			word.reverse = choice_count % 4 == 3
			choice_count += 1
	due.append_array(fresh)
	due.shuffle()
	return due
