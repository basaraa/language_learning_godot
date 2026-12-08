extends RefCounted

const Japanese = preload("res://scripts/japanese.gd")
static var brackets := RegEx.create_from_string("\\([^)]*\\)")
static var tokens := RegEx.create_from_string("[\\p{L}\\p{N}]+")


static func build(word: Dictionary, source: Array, reverse: bool) -> Array:
	var correct := _features(word)
	var categories: Array = word.get("categories", [])
	var sentence: bool = word.get("type") == "sentence"
	var candidates: Array = []
	for option: Dictionary in source:
		if option.id == word.id or option.get("type") != word.get("type"):
			continue
		var details := _features(option)
		if not _fits(correct, details, sentence, reverse):
			continue
		var distance := 0
		for field: String in ["sk", "en", "romaji"]:
			var a: int = correct[field].count
			var b: int = details[field].count
			distance += absi(a - b) * (3 if (field == "romaji") == reverse else 1)
			if correct[field].question != details[field].question:
				distance += 8
		var matching_category := false
		for category in option.get("categories", []):
			if category in categories:
				matching_category = true
				break
		if matching_category:
			distance -= 5
		candidates.append({"item": option, "features": details, "weight": distance})

	candidates.shuffle()
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.weight < b.weight)
	var result := [word]
	var used := [correct]
	for candidate: Dictionary in candidates:
		if used.any(func(item: Dictionary) -> bool: return _overlap(item, candidate.features)):
			continue
		if reverse:
			var reading := Store.hiragana_for(candidate.item)
			if result.any(func(item: Dictionary) -> bool:
				return Japanese.normalize(reading) == Japanese.normalize(Store.hiragana_for(item))):
				continue
		result.append(candidate.item)
		used.append(candidate.features)
		if result.size() == 4:
			break
	result.shuffle()
	return result


static func _features(row: Dictionary) -> Dictionary:
	var summary := {}
	for field: String in ["sk", "en", "romaji"]:
		var original: String = str(row.get(field, row.get("sk", "")))
		var text: String = brackets.sub(original, "", true).strip_edges()
		if text.is_empty():
			text = original.strip_edges()
		var alternatives := text.split("/", false)
		var main := alternatives[0].strip_edges() if not alternatives.is_empty() else ""
		var keys: Array[String] = []
		for alternative in alternatives:
			var key := Japanese.normalize(alternative)
			if not key.is_empty():
				keys.append(key)
		summary[field] = {
			"count": tokens.search_all(main).size(),
			"question": main.ends_with("?") or main.ends_with("？"),
			"keys": keys,
		}
	return summary


static func _fits(correct: Dictionary, other: Dictionary, sentence: bool, reverse: bool) -> bool:
	if _overlap(correct, other):
		return false
	for field: String in ["sk", "en", "romaji"]:
		var length: int = other[field].count
		if length == 0:
			return false
		var target: int = correct[field].count
		if sentence and (field == "romaji") == reverse and target >= 2 and length < 2:
			return false
	return true


static func _overlap(a: Dictionary, b: Dictionary) -> bool:
	for field: String in ["sk", "en", "romaji"]:
		for key in a[field].keys:
			if key in b[field].keys:
				return true
	return false
