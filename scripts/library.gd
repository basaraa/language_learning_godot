extends RefCounted

const Interface = preload("res://scripts/ui.gd")
const PAGE_SIZE := 18

var app
var ui: Interface:
	get: return app.ui
var category := ""
var type := ""
var sort := 0
var page_number := 0
var queries: Dictionary = {}
var grammar_id := ""
var form_id := ""
var kana_mode := 0
var audio_page := 0


func _init(shell: Control) -> void:
	app = shell


func show(route: String, parent: VBoxContainer) -> void:
	match route:
		"vocabulary": _vocabulary(parent)
		"categories": _categories(parent)
		"audio": _audio(parent)
		"grammar": _grammar(parent)
		"kana": _kana(parent)
		"kanji": _kanji(parent)
		"verbs": _verbs(parent)


func category_items() -> Array:
	var result := [{"id": "", "label": Store.t("Všetky kategórie", "All categories")}]
	for row: Dictionary in Store.rows("categories"):
		result.append({"id": row.id, "label": Store.topic_name(row)})
	result.append({"id": "none", "label": Store.t("Bez kategórie", "Uncategorized")})
	return result


func type_items() -> Array:
	return [
		{"id": "", "label": Store.t("Všetky druhy", "All parts of speech")},
		{"id": "noun", "label": Store.t("Podstatné mená", "Nouns")},
		{"id": "adjective", "label": Store.t("Prídavné mená", "Adjectives")},
		{"id": "verb", "label": Store.t("Slovesá", "Verbs")},
		{"id": "sentence", "label": Store.t("Frázy a vety", "Phrases and sentences")},
	]


func choice(parent: Node, items: Array, current: String, changed: Callable, expand: bool = true) -> OptionButton:
	var selected := 0
	var labels: Array = []
	for item: Dictionary in items:
		if item.id == current:
			selected = labels.size()
		labels.append(item.label)
	return ui.option(parent, labels, selected, func(index: int): changed.call(items[index].id), expand)


func open_category(id: String) -> void:
	category = id
	type = ""
	queries["vocabulary"] = ""
	page_number = 0
	app.go("vocabulary")


func _vocabulary(parent: VBoxContainer) -> void:
	app.heading("vocabulary", Store.t("Vyhľadávaj podľa prekladu, romaji, hiragany alebo kanji.", "Search by translation, romaji, hiragana, or kanji."))
	var controls := ui.v(ui.panel(parent, ui.c.panel, 13, ui.c.line), 9)
	var results := VBoxContainer.new()
	results.add_theme_constant_override("separation", 8)
	_search(controls, "vocabulary", func():
		page_number = 0
		_vocabulary_results(results)
	)
	var filters: Container = ui.v(controls, 7) if app.tiny else ui.h(controls, 8)
	choice(filters, category_items(), category, func(id: String):
		category = id
		page_number = 0
		_vocabulary_results(results)
	)
	choice(filters, type_items(), type, func(id: String):
		type = id
		page_number = 0
		_vocabulary_results(results)
	)
	ui.option(filters, [Store.t("Od najnovších", "Newest first"), "JP A–Z",
		Store.t("Preklad A–Z", "Translation A–Z")], sort, func(index: int):
		sort = index
		page_number = 0
		_vocabulary_results(results)
	, true)
	parent.add_child(results)
	_vocabulary_results(results)


func _vocabulary_results(results: VBoxContainer) -> void:
	_clear(results)
	var entries := Store.words(category, type, queries.get("vocabulary", ""))
	match sort:
		0: entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_date: String = a.get("scheduled_on", a.get("added", ""))
			var b_date: String = b.get("scheduled_on", b.get("added", ""))
			return a_date > b_date if a_date != b_date else a.id.naturalnocasecmp_to(b.id) > 0)
		1: entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Store.japanese(a).nocasecmp_to(Store.japanese(b)) < 0)
		2: entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Store.localized(a).nocasecmp_to(Store.localized(b)) < 0)
	var pages := maxi(1, ceili(entries.size() / float(PAGE_SIZE)))
	page_number = mini(page_number, pages - 1)
	var bar := ui.h(results, 5)
	var count := ui.label(bar, "%d %s" % [entries.size(), Store.t("záznamov", "entries")], 13, ui.c.dim, false, false)
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(bar, 0, true)
	_paging(bar, results, pages, false)
	for index in range(page_number * PAGE_SIZE, mini(entries.size(), (page_number + 1) * PAGE_SIZE)):
		word_row(results, entries[index])
	if entries.is_empty():
		_empty(results)
	elif pages > 1:
		var bottom := ui.h(results)
		bottom.alignment = BoxContainer.ALIGNMENT_CENTER
		_paging(bottom, results, pages, true)


func _paging(parent: Node, results: VBoxContainer, pages: int, scroll_to_start: bool) -> void:
	if pages < 2:
		return
	var previous := ui.button(parent, "‹", func(): _turn_page(results, -1, scroll_to_start))
	previous.disabled = page_number == 0
	var counter := ui.label(parent, "%d / %d" % [page_number + 1, pages], 13, ui.c.dim, true, false)
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var next := ui.button(parent, "›", func(): _turn_page(results, 1, scroll_to_start))
	next.disabled = page_number == pages - 1


func _turn_page(results: VBoxContainer, delta: int, scroll_to_start: bool) -> void:
	page_number += delta
	_vocabulary_results(results)
	if scroll_to_start:
		app.scroll.scroll_vertical = 0


func word_row(parent: Node, word: Dictionary, voice: String = "") -> void:
	var card := ui.panel(parent, ui.c.panel, 12, ui.c.line, 12)
	var row := ui.h(card, 10)
	var text := ui.v(row, 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.label(text, Store.japanese(word), 19, ui.c.ink, true)
	ui.label(text, Store.localized(word), 14, ui.c.dim)
	if not voice.is_empty():
		ui.label(text, "Supertonic · " + voice, 12, ui.c.accent)
	elif not str(word.get("kanji", "")).is_empty():
		ui.label(text, word.kanji, 13, ui.c.accent)
	sound(row, word.id)


func sound(parent: Node, id: String, explained: bool = false) -> Button:
	if not Store.can_play_audio(id):
		return null
	var value := Store.t("Prehrať", "Play") if explained else ""
	var play := ui.button(parent, value, func(): Store.play_audio(id), "selected", "sound")
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var recording: Dictionary = Store.audio_data.get(id, {})
	play.tooltip_text = Store.t("Prehrať japončinu", "Play Japanese audio")
	if not Store.has_audio(id):
		play.tooltip_text = Store.t("Offline hlas Androidu", "Android offline voice")
	if recording.get("example", false):
		play.tooltip_text = Store.t("Prehrať konkrétny príklad", "Play a concrete example") + "\n" + str(recording.text)
	return play


func _categories(parent: VBoxContainer) -> void:
	app.heading("categories", Store.t("Vyber tému pre slovník, kartičky alebo test.", "Pick a topic for vocabulary, flashcards, or a quiz."))
	var counts := {}
	for word: Dictionary in Store.word_index.values():
		var ids: Array = word.get("categories", [])
		if ids.is_empty():
			ids = ["none"]
		for id: String in ids:
			counts[id] = int(counts.get(id, 0)) + 1
	var results := VBoxContainer.new()
	_search(parent, "categories", func(): _category_results(results, counts))
	parent.add_child(results)
	_category_results(results, counts)


func _category_results(results: VBoxContainer, counts: Dictionary) -> void:
	_clear(results)
	var search := str(queries.get("categories", "")).to_lower().strip_edges()
	var items: Array = category_items().slice(1).filter(func(item: Dictionary) -> bool:
		return search.is_empty() or search in item.label.to_lower())
	var slots := ui.grid(results, 1 if app.tiny else 2, items.size())
	for index in range(items.size()):
		var item: Dictionary = items[index]
		var block := ui.v(ui.panel(slots[index], ui.c.panel, 13, ui.c.line), 8)
		ui.label(block, item.label, 19, ui.c.ink, true)
		ui.label(block, "%d %s" % [counts.get(item.id, 0), Store.t("slov a fráz", "words and phrases")], 13, ui.c.dim)
		var actions := ui.flow(block, 5)
		ui.button(actions, app.name_for("vocabulary"), func(): open_category(item.id), "selected")
		ui.button(actions, app.name_for("flash"), func(): app.practice.from_category("flash", item.id))
		ui.button(actions, app.name_for("exam"), func(): app.practice.from_category("exam", item.id))
	if items.is_empty():
		_empty(results)


func _audio(parent: VBoxContainer) -> void:
	app.heading("audio", Store.t("Slovníkové frázy a gramatické príklady so Supertonicom.", "Vocabulary phrases and grammar examples voiced with Supertonic."))
	ui.button(parent, app.name_for("game"), func(): app.go("game"), "primary", "game")
	var results := VBoxContainer.new()
	results.add_theme_constant_override("separation", 8)
	_search(parent, "audio", func():
		audio_page = 0
		_audio_results(results)
	)
	parent.add_child(results)
	_audio_results(results)


func _audio_results(parent: Node) -> void:
	_clear(parent)
	var examples := {}
	for row: Dictionary in Store.rows("examples"):
		examples[row.id] = row
	var search := str(queries.get("audio", "")).strip_edges().to_lower()
	var entries: Array = []
	for id in Store.audio_data:
		var row: Dictionary = Store.word_index.get(id, examples.get(id, {}))
		if not row.is_empty() and Store.has_audio(id) and (search.is_empty() or Store.word_matches(row, search)):
			entries.append(row)
	if entries.is_empty():
		_empty(parent)
		return
	var pages := ceili(entries.size() / float(PAGE_SIZE))
	audio_page = mini(audio_page, pages - 1)
	var navigation := ui.h(parent, 5)
	var label := ui.label(navigation, "%d · %d / %d" % [entries.size(), audio_page + 1, pages], 14, ui.c.dim, true, false)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(navigation, 0, true)
	ui.button(navigation, "‹", func():
		audio_page -= 1
		_audio_results(parent)
	).disabled = audio_page == 0
	ui.button(navigation, "›", func():
		audio_page += 1
		_audio_results(parent)
	).disabled = audio_page == pages - 1
	for row: Dictionary in entries.slice(audio_page * PAGE_SIZE, (audio_page + 1) * PAGE_SIZE):
		word_row(parent, row, Store.audio_data[row.id].voice)


func _grammar(parent: VBoxContainer) -> void:
	app.heading("grammar", Store.t("Pravidlá, vzory a ukážky vo vetách.", "Rules, patterns, and example sentences."))
	var items := Store.rows("grammar")
	for row: Dictionary in items:
		if row.id == grammar_id:
			ui.button(parent, Store.t("Späť na témy", "Back to topics"), func():
				grammar_id = ""
				_redraw_top()
			, "selected")
			var content := ui.v(ui.panel(parent, ui.c.panel, 18, ui.c.line))
			ui.label(content, Store.localized(row), 24, ui.c.ink, true)
			ui.label(content, Store.grammar_detail(row), 16, ui.c.dim)
			for example: Dictionary in Store.rows("examples"):
				if example.grammar_id == grammar_id:
					word_row(parent, example)
			return
	var results := VBoxContainer.new()
	_search(parent, "grammar", func(): _topic_results(results, items, "grammar"))
	parent.add_child(results)
	_topic_results(results, items, "grammar")


func _verbs(parent: VBoxContainer) -> void:
	app.heading("verbs", Store.t("Prípony podľa tvaru a zakončenia slovesa.", "Endings by conjugation and verb type."))
	var items := Store.rows("verb_forms")
	for row: Dictionary in items:
		if row.id != form_id:
			continue
		ui.button(parent, Store.t("Späť na tvary", "Back to verb forms"), func():
			form_id = ""
			_redraw_top()
		, "selected")
		ui.label(parent, Store.topic_name(row), 23, ui.c.ink, true)
		for version: Dictionary in Store.rows("verb_endings"):
			if version.form_id != row.id:
				continue
			var card := ui.h(ui.panel(parent, ui.c.panel, 13, ui.c.line))
			ui.label(card, Store.japanese(version, "origin"), 19, ui.c.accent, true, false)
			var details := ui.v(card, 1)
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_ending(details, version, "plain", Store.t("Neformálne", "Plain"))
			_ending(details, version, "polite", Store.t("Zdvorilo", "Polite"))
			sound(card, version.id)
		return
	var results := VBoxContainer.new()
	_search(parent, "verbs", func(): _topic_results(results, items, "verbs"))
	parent.add_child(results)
	_topic_results(results, items, "verbs")


func _ending(parent: Node, row: Dictionary, field: String, title: String) -> void:
	var value := Store.japanese(row, field)
	ui.label(parent, "%s · %s" % [title, value if not value.is_empty() else "–"], 14, ui.c.dim)


func _topic_results(parent: Node, source: Array, route: String) -> void:
	_clear(parent)
	var search := str(queries.get(route, "")).to_lower().strip_edges()
	var items := source.filter(func(row: Dictionary) -> bool:
		return search.is_empty() or search in Store.localized(row).to_lower() or search in str(row.get("sk", "")).to_lower())
	var slots := ui.grid(parent, 1 if app.tiny else 2, items.size())
	for index in range(items.size()):
		var row: Dictionary = items[index]
		var title := Store.topic_name(row)
		var link := ui.button(slots[index], title, func():
			if route == "grammar":
				grammar_id = row.id
			else:
				form_id = row.id
			_redraw_top()
		)
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		link.tooltip_text = title
	if items.is_empty():
		_empty(parent)


func _kana(parent: VBoxContainer) -> void:
	app.heading("kana", Store.t("Prezri si znaky a ich čítanie.", "Explore the characters and their readings."))
	var results := VBoxContainer.new()
	var filters: Container = ui.h(parent) if not app.tiny else ui.v(parent)
	_search(filters, "kana", func(): _kana_results(results))
	ui.option(filters, ["Hiragana", "Katakana", Store.t("Obe sady", "Both charts")], kana_mode, func(index: int):
		kana_mode = index
		_kana_results(results)
	)
	parent.add_child(results)
	_kana_results(results)


func _kana_results(parent: Node) -> void:
	_clear(parent)
	var search := str(queries.get("kana", "")).to_lower().strip_edges()
	var items := Store.rows("kana").filter(func(row: Dictionary) -> bool:
		return search.is_empty() or search in row.romaji.to_lower() or search in row.hiragana or search in row.katakana)
	var slots := ui.grid(parent, 2 if app.tiny else 4, items.size())
	for index in range(items.size()):
		var row: Dictionary = items[index]
		var card := ui.v(ui.panel(slots[index], ui.c.panel, 10, ui.c.line), 3)
		var symbols: String = row.hiragana if kana_mode == 0 else row.katakana
		if kana_mode == 2:
			symbols = row.hiragana + "\n" + row.katakana
		ui.label(card, symbols, 21, ui.c.accent, true)
		if Store.script_mode == "romaji":
			ui.label(card, row.romaji, 13, ui.c.dim)
		sound(card, row.id)
	if items.is_empty():
		_empty(parent)


func _kanji(parent: VBoxContainer) -> void:
	app.heading("kanji", Store.t("Znaky s významom a japonským aj sinojaponským čítaním.", "Characters with meanings, native readings, and Sino-Japanese readings."))
	var results := VBoxContainer.new()
	_search(parent, "kanji", func(): _kanji_results(results))
	parent.add_child(results)
	_kanji_results(results)


func _kanji_results(parent: Node) -> void:
	_clear(parent)
	var search := str(queries.get("kanji", "")).to_lower().strip_edges()
	var items := Store.rows("kanji").filter(func(row: Dictionary) -> bool:
		return (search.is_empty() or search in row.kanji or search in Store.localized(row).to_lower() or search in row.kunyomi.to_lower()
			or search in row.onyomi.to_lower() or search in Store.Japanese.hiragana(row.kunyomi, false)
			or search in Store.Japanese.hiragana(row.onyomi, false)))
	var slots := ui.grid(parent, 1 if app.tiny else 3, items.size())
	for index in range(items.size()):
		var row: Dictionary = items[index]
		var card := ui.v(ui.panel(slots[index], ui.c.panel, 12, ui.c.line), 4)
		var header := ui.h(card)
		ui.label(header, row.kanji, 26, ui.c.accent, true)
		ui.space(header, 0, true)
		sound(header, row.id)
		ui.label(card, Store.localized(row), 15, ui.c.ink, true)
		_ending(card, row, "kunyomi", "Kun")
		_ending(card, row, "onyomi", "On")
	if items.is_empty():
		_empty(parent)


func _search(parent: Node, key: String, callback: Callable) -> void:
	ui.search(parent, Store.t("Hľadať…", "Search…"), queries.get(key, ""), func(value: String):
		queries[key] = value
		callback.call()
	)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _empty(parent: Node) -> void:
	ui.label(ui.panel(parent, ui.c.panel, 16, ui.c.line), Store.t("Nenašli sa žiadne záznamy.", "No entries found."), 15, ui.c.dim)


func _redraw_top() -> void:
	app.scroll.scroll_vertical = 0
	app.request_render()
