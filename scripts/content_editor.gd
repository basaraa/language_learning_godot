extends RefCounted

const Interface = preload("res://scripts/ui.gd")
const TABLES := ["words", "grammar", "examples", "kanji"]

var app
var ui: Interface:
	get: return app.ui
var table := "words"
var search := ""
var editing := false
var pending_delete := false
var draft: Dictionary = {}


func _init(shell: Control) -> void:
	app = shell


func show(parent: VBoxContainer) -> void:
	app.heading("editor", Store.t("Pridávaj a upravuj slovíčka, gramatiku, vety a kanji.", "Add and edit words, grammar, sentences, and kanji."))
	if editing:
		_form(parent)
		return
	var toolbar: Container = ui.h(parent) if not app.tiny else ui.v(parent)
	ui.option(toolbar, [
		app.name_for("vocabulary"), app.name_for("grammar"),
		Store.t("Príkladové vety", "Example sentences"), app.name_for("kanji"),
	], TABLES.find(table), func(index: int):
		table = TABLES[index]
		search = ""
		app.request_render()
	, true)
	ui.button(toolbar, Store.t("Pridať záznam", "Add entry"), func(): _edit({}), "primary", "add")
	var results := VBoxContainer.new()
	results.add_theme_constant_override("separation", 6)
	ui.search(parent, Store.t("Hľadať záznam na úpravu…", "Find an entry to edit…"), search, func(value: String):
		search = value
		_results(results)
	)
	parent.add_child(results)
	_results(results)


func _results(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var query := search.strip_edges().to_lower()
	var entries := Store.rows(table)
	entries.reverse()
	var count := 0
	for row: Dictionary in entries:
		var title := _entry_title(row)
		if not query.is_empty() and not (query in title.to_lower() or query in str(row.get("romaji", "")).to_lower()
			or query in Store.localized(row).to_lower() or query in str(row.id).to_lower()):
			continue
		var button := ui.button(parent, title, func(): _edit(row))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = title
		count += 1
		if count == 18:
			ui.label(parent, Store.t("Zobrazených je prvých 18 výsledkov. Spresni vyhľadávanie.", "Showing the first 18 results. Refine your search to see others."), 13, ui.c.dim)
			return
	if count == 0:
		ui.label(parent, Store.t("Nenašli sa žiadne záznamy.", "No entries found."), 14, ui.c.dim)


func _entry_title(row: Dictionary) -> String:
	match table:
		"words", "examples":
			return "%s · %s" % [Store.japanese(row), Store.localized(row)]
		"kanji":
			return "%s · %s" % [row.kanji, Store.localized(row)]
	return Store.localized(row)


func _edit(row: Dictionary) -> void:
	editing = true
	pending_delete = false
	draft = row.duplicate(true)
	if draft.has("id"):
		var original: Dictionary = Store.seed_index.get(draft.id, {})
		for key in ["en", "detail_en"]:
			if not draft.has(key) and original.has(key):
				draft[key] = original[key]
	if table == "words":
		draft.get_or_add("type", "noun")
		draft.get_or_add("categories", [])
		draft.get_or_add("added", Time.get_date_string_from_system())
	if table == "examples":
		var grammar := Store.rows("grammar")
		draft.get_or_add("grammar_id", grammar[0].id if not grammar.is_empty() else "")
	_top()


func _form(parent: Node) -> void:
	var card := ui.v(ui.panel(parent, ui.c.panel, 16, ui.c.line), 10)
	ui.label(card, Store.t("Upraviť záznam", "Edit entry") if draft.has("id") else Store.t("Nový záznam", "New entry"), 23, ui.c.ink, true)
	if table in ["words", "examples"]:
		_field(card, Store.t("Japonské čítanie v romaji", "Japanese reading in romaji"), "romaji")
		_field(card, Store.t("Hiragana (voliteľná)", "Hiragana (optional)"), "hiragana")
	if table in ["words", "kanji"]:
		_field(card, "Kanji", "kanji")
	if table == "kanji":
		_field(card, "Kun (romaji)", "kunyomi")
		_field(card, "On (romaji)", "onyomi")
	_field(card, Store.t("Slovenský text", "Slovak text"), "sk")
	_field(card, Store.t("Anglický text", "English text"), "en")
	if table == "grammar":
		_field(card, Store.t("Vysvetlenie (SK)", "Explanation (SK)"), "detail_sk", true)
		_field(card, Store.t("Vysvetlenie (EN)", "Explanation (EN)"), "detail_en", true)
	if table == "words":
		ui.label(card, Store.t("Druh a kategórie", "Part of speech and categories"), 14, ui.c.dim, true)
		app.library.choice(card, app.library.type_items().slice(1), draft.type, func(id: String): draft.type = id)
		_category_options(card)
	if table == "examples":
		var items: Array = Store.rows("grammar").map(func(row: Dictionary) -> Dictionary:
			return {"id": row.id, "label": Store.localized(row)})
		if not items.is_empty():
			ui.label(card, Store.t("Gramatická téma", "Grammar topic"), 14, ui.c.dim, true)
			app.library.choice(card, items, draft.grammar_id, func(id: String): draft.grammar_id = id)
		else:
			ui.label(card, Store.t("Príklad potrebuje gramatickú tému.", "Choose a grammar topic for the example."), 14, ui.c.dim)
	var message := ui.label(card, "", 13, ui.c.coral)
	message.hide()
	var actions := ui.flow(card)
	ui.button(actions, Store.t("Uložiť", "Save"), func(): _save(message), "primary", "check")
	ui.button(actions, Store.t("Zrušiť", "Cancel"), func():
		editing = false
		_top()
	)
	if draft.has("id"):
		ui.button(actions, Store.t("Odstrániť", "Delete"), func():
			pending_delete = true
			app.request_render()
		, "ghost")
	if pending_delete:
		_confirm_delete(card)


func _field(parent: Node, title: String, key: String, long_text: bool = false) -> void:
	ui.label(parent, title, 13, ui.c.dim, true)
	if long_text:
		var input := TextEdit.new()
		input.custom_minimum_size.y = 90
		input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		input.text = draft.get(key, "")
		parent.add_child(input)
		input.text_changed.connect(func(): draft[key] = input.text)
	else:
		ui.search(parent, "", draft.get(key, ""), func(value: String): draft[key] = value)


func _category_options(parent: Node) -> void:
	var group := ui.flow(parent, 5)
	for row: Dictionary in Store.rows("categories"):
		var control := CheckButton.new()
		control.text = Store.topic_name(row)
		control.button_pressed = row.id in draft.categories
		group.add_child(control)
		control.toggled.connect(func(enabled: bool):
			if enabled:
				draft.categories.append(row.id)
			else:
				draft.categories.erase(row.id)
		)


func _save(message: Label) -> void:
	var need := ["sk", "en"]
	if table in ["words", "examples"]:
		need.append("romaji")
	if table == "kanji":
		need.append("kanji")
	if table == "grammar":
		need.append_array(["detail_sk", "detail_en"])
	if table == "examples":
		need.append("grammar_id")
	for key in need:
		if str(draft.get(key, "")).strip_edges().is_empty():
			message.text = Store.t("Vyplň povinné polia vrátane oboch jazykov.", "Fill in the required fields in both languages.")
			message.show()
			return
	Store.write_row(table, draft)
	editing = false
	_top()


func _confirm_delete(parent: Node) -> void:
	var warning := ui.v(ui.panel(parent, ui.c.warm, 13), 7)
	var prompt := Store.t("Odstrániť tento záznam?", "Delete this entry?")
	if table == "grammar":
		prompt = Store.t("Odstrániť túto tému aj s jej príkladmi?", "Delete this topic and its examples?")
	ui.label(warning, prompt, 15, ui.c.coral, true)
	var actions := ui.flow(warning)
	ui.button(actions, Store.t("Áno, odstrániť", "Delete entry"), func():
		Store.remove_row(table, draft.id)
		editing = false
		pending_delete = false
		_top()
	, "wrong")
	ui.button(actions, Store.t("Ponechať záznam", "Keep entry"), func():
		pending_delete = false
		app.request_render()
	)


func _top() -> void:
	app.scroll.scroll_vertical = 0
	app.request_render()
