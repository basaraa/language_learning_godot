extends Control

const Interface = preload("res://scripts/ui.gd")
const Library = preload("res://scripts/library.gd")
const Practice = preload("res://scripts/practice.gd")
const SentenceTrain = preload("res://scripts/sentence_train.gd")
const Editor = preload("res://scripts/content_editor.gd")
const FUJI = preload("res://assets/art/fuji.webp")
const DAILY_REQUEST := "res://.godot/daily-start.request"
const DAILY_PROCESS := "res://.godot/daily-process.txt"
const NAV := {
	"home": ["Prehľad", "Overview", "home"],
	"vocabulary": ["Slovník", "Vocabulary", "book"],
	"categories": ["Kategórie", "Categories", "book"],
	"grammar": ["Gramatika", "Grammar", "book"],
	"kana": ["Kana", "Kana", "book"],
	"kanji": ["Kanji", "Kanji", "book"],
	"verbs": ["Tvary slovies", "Verb forms", "book"],
	"training": ["Tréning", "Practice", "cards"],
	"flash": ["Kartičky", "Flashcards", "cards"],
	"review": ["Opakovanie", "Review", "repeat"],
	"exam": ["Test", "Quiz", "target"],
	"daily": ["Denný test", "Daily quiz", "target"],
	"game": ["Cesta zvukom", "Listening Trail", "game"],
	"train": ["Vlak viet", "Sentence Express", "game"],
	"audio": ["Nahrávky", "Recordings", "headphones"],
	"progress": ["Pokrok", "Progress", "chart"],
	"session": ["Výsledok testu", "Test result", "chart"],
	"editor": ["Správa obsahu", "Manage content", "add"],
	"more": ["Viac", "More", "more"],
}

var ui: Interface
var library: Library
var practice: Practice
var sentence_train: SentenceTrain
var editor: Editor
var audio_notice: AcceptDialog
var root: Control
var scroll: ScrollContainer
var page: VBoxContainer
var route := "home"
var history_session: Dictionary = {}
var compact := false
var tiny := false
var visual_width := 0.0
var deferred_render := false


func _ready() -> void:
	library = Library.new(self)
	practice = Practice.new(self)
	sentence_train = SentenceTrain.new(self)
	editor = Editor.new(self)
	if OS.has_feature("mobile"):
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		get_window().content_scale_size = Vector2i(400, 640)
	resized.connect(_resized)
	audio_notice = AcceptDialog.new()
	add_child(audio_notice)
	audio_notice.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Store.audio_problem.connect(_show_audio_problem)
	render()
	if "--daily-test" in OS.get_cmdline_user_args():
		_open_daily()
	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" and FileAccess.file_exists("res://project.godot"):
		var marker := FileAccess.open(DAILY_PROCESS, FileAccess.WRITE)
		if marker:
			marker.store_string(str(OS.get_process_id()))
			marker.close()
			var watcher := Timer.new()
			watcher.wait_time = 1.0
			watcher.autostart = true
			watcher.timeout.connect(_check_daily_request)
			add_child(watcher)


func _check_daily_request() -> void:
	if not FileAccess.file_exists(DAILY_REQUEST):
		return
	var date := FileAccess.get_file_as_string(DAILY_REQUEST).strip_edges()
	if date == Time.get_date_string_from_system():
		_open_daily()
		get_window().grab_focus()
	DirAccess.remove_absolute(DAILY_REQUEST)


func _open_daily() -> void:
	Store.reload_daily_words()
	go("daily")
	practice.start_daily()


func _show_audio_problem(message: String) -> void:
	audio_notice.title = Store.t("Japonské audio", "Japanese audio")
	audio_notice.dialog_text = message
	audio_notice.popup_centered(Vector2i(mini(400, int(size.x) - 36), 0))


func _resized() -> void:
	if absf(visual_width - size.x) >= 1:
		request_render()


func request_render() -> void:
	if not deferred_render:
		deferred_render = true
		render.call_deferred()


func go(destination: String) -> void:
	if route != destination:
		Store.stop_audio()
		if is_instance_valid(scroll):
			scroll.scroll_vertical = 0
	route = destination
	request_render()


func name_for(destination: String) -> String:
	var info: Array = NAV[destination]
	return Store.t(info[0], info[1])


func render() -> void:
	deferred_render = false
	visual_width = size.x
	compact = visual_width < 820
	tiny = visual_width < 540
	var saved_scroll := scroll.scroll_vertical if is_instance_valid(scroll) else 0
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()

	ui = Interface.new(Store.dark)
	theme = ui.theme
	root = ColorRect.new()
	root.color = ui.c.bg
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := ui.v(root, 0)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_header(frame)
	var body := ui.h(frame, 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not compact:
		_sidebar(body)
	scroll = ScrollContainer.new()
	scroll.scroll_deadzone = 12
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var margin := 16 if compact else int(clampf((visual_width - 1190) * 0.45, 28, 110))
	var gutter := ui.margins(scroll, margin, 22 if compact else 28)
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page = ui.v(gutter, 17 if tiny else 20)
	_show_route()
	if compact:
		_bottom_nav(frame)
	scroll.set_deferred("scroll_vertical", saved_scroll)


func _settings(key: String, value: Variant) -> void:
	Store.setting(key, value)
	render()


func _header(parent: Node) -> void:
	var strip := ui.panel(parent, ui.c.side, 0, ui.c.line, 0)
	var row := ui.h(ui.margins(strip, 14 if tiny else 22, 9), 7 if tiny else 10)
	var brand := ui.button(row, "言", func(): go("home"), "primary")
	brand.add_theme_font_size_override("font_size", 19)
	brand.custom_minimum_size = Vector2(42, 42)
	var title := ui.label(row, "Kotoba", 21 if not tiny else 18, ui.c.ink, true, false)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(row, 0, true)
	var writing := "かな" if Store.script_mode == "hiragana" else "Romaji"
	if not tiny and Store.script_mode == "hiragana":
		writing = "Hiragana"
	var writing_button := ui.button(row, writing, func(): _settings(
		"script", "romaji" if Store.script_mode == "hiragana" else "hiragana"), "selected")
	writing_button.tooltip_text = Store.t("Prepnúť romaji a hiraganu", "Switch between romaji and hiragana")
	var language := ui.button(row, Store.language.to_upper(),
		func(): _settings("language", "sk" if Store.language == "en" else "en"))
	language.tooltip_text = "Slovenčina / English"
	var theme_button := ui.button(row, "", func(): _settings("dark", not Store.dark), "", "sun" if Store.dark else "moon")
	theme_button.tooltip_text = Store.t("Prepnúť svetlý a tmavý motív", "Switch between light and dark themes")


func _sidebar(parent: Node) -> void:
	var shell := ui.panel(parent, ui.c.side, 0, ui.c.line, 0)
	shell.custom_minimum_size.x = 205
	var list := ScrollContainer.new()
	list.scroll_deadzone = 12
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(list)
	var margin := ui.margins(list, 13, 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var links := ui.v(margin, 2)
	_nav_link(links, "home")
	_nav_group(links, Store.t("UČEBNICA", "LIBRARY"), ["vocabulary", "categories", "grammar", "kana", "kanji", "verbs"])
	_nav_group(links, Store.t("TRÉNING", "PRACTICE"), ["daily", "flash", "review", "exam", "train", "game", "audio"])
	_nav_group(links, Store.t("MÔJ PREHĽAD", "MY ACTIVITY"), ["progress", "editor"])


func _nav_group(parent: Node, title: String, destinations: Array) -> void:
	ui.label(ui.margins(parent, 11, 6), title, 11, ui.c.dim, true)
	for destination: String in destinations:
		_nav_link(parent, destination)


func _nav_link(parent: Node, destination: String) -> void:
	var link := ui.button(parent, name_for(destination), func(): go(destination),
		"selected" if route == destination else "nav", NAV[destination][2])
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.custom_minimum_size.y = 37
	link.add_theme_font_size_override("font_size", 14)


func _bottom_nav(parent: Node) -> void:
	var bar := ui.panel(parent, ui.c.side, 0, ui.c.line, 0)
	var row := ui.h(ui.margins(bar, 7, 5), 3)
	var active := route
	if route in ["daily", "flash", "review", "exam", "train", "game", "audio"]:
		active = "training"
	elif route in ["categories", "grammar", "kana", "kanji", "verbs", "progress", "session", "editor"]:
		active = "more"
	for destination: String in ["home", "vocabulary", "training", "more"]:
		var tab := ui.button(row, "", func(): go(destination), "selected" if active == destination else "ghost")
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 56
		tab.tooltip_text = name_for(destination)
		var content := ui.v(tab, 0)
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var color: Color = ui.c.accent if active == destination else ui.c.dim
		ui.icon(content, NAV[destination][2], color)
		var caption := ui.label(content, name_for(destination), 11, color, true, false)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _show_route() -> void:
	match route:
		"home": _home()
		"training":
			heading("training")
			_links(page, ["daily", "flash", "review", "exam", "train", "game", "audio"])
		"more":
			heading("more")
			_links(page, ["categories", "grammar", "kana", "kanji", "verbs", "progress", "editor"])
		"vocabulary", "categories", "grammar", "kana", "kanji", "verbs", "audio":
			library.show(route, page)
		"flash", "review", "exam", "game", "daily":
			practice.show(route, page)
		"train":
			sentence_train.show(page)
		"progress": _progress()
		"session": _show_session()
		"editor": editor.show(page)


func heading(destination: String, subtitle: String = "") -> void:
	var group := ui.v(page, 4)
	ui.label(group, name_for(destination), 29 if tiny else 38, ui.c.ink, true)
	if not subtitle.is_empty():
		ui.label(group, subtitle, 15, ui.c.dim)


func _home() -> void:
	_hero()
	var stats := Store.statistics()
	var stat_slots := ui.grid(page, 3, 3, 9 if tiny else 13)
	_stat(stat_slots[0], str(Store.word_index.size()), Store.t("slová a frázy", "words and phrases"), "book")
	_stat(stat_slots[1], str(stats.learned), Store.t("zvládnuté", "mastered"), "check")
	_stat(stat_slots[2], str(Store.profile.sessions.size()), Store.t("tréningy", "sessions"), "chart")
	_section(Store.t("Precvičovanie", "Practice"), "training")
	_links(page, ["daily", "train", "flash", "review", "exam", "game"])
	_section(Store.t("Učebnica", "Library"), "more")
	_links(page, ["vocabulary", "grammar", "kana", "audio"])


func _hero() -> void:
	var hero := ui.panel(page, ui.c.hero, 0, Color.TRANSPARENT, 20)
	hero.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image_layer := Control.new()
	image_layer.clip_contents = true
	hero.add_child(image_layer)
	var art := TextureRect.new()
	art.texture = FUJI
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	image_layer.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.anchor_left = 0.0 if tiny else 0.42
	var fade := TextureRect.new()
	var gradient := Gradient.new()
	var color: Color = ui.c.hero
	gradient.offsets = PackedFloat32Array([0.0, 0.45 if tiny else 0.40, 0.72 if tiny else 0.63, 1.0])
	gradient.colors = PackedColorArray([color, color, Color(color, 0.60 if tiny else 0.0), Color(color, 0.12 if tiny else 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 512
	texture.height = 4
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = MOUSE_FILTER_IGNORE
	image_layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var copy := ui.v(ui.margins(hero, 19 if tiny else 29, 22 if tiny else 28), 10)
	var headline := Store.t("Trénuj\njapončinu", "Practice\nJapanese")
	ui.label(copy, headline, 35 if tiny else 49, ui.c.on_hero, true, false)
	ui.label(copy, Store.t("Slová, vety a výslovnosť\nv krátkych lekciách.", "Words, sentences, and pronunciation\nin short sessions."), 14 if tiny else 16, Color("#deebd8"), false, false)
	var actions := ui.flow(copy, 8)
	ui.button(actions, Store.t("Začať tréning", "Start practicing"), func(): go("review"), "hero", "arrow")
	if not tiny:
		ui.button(actions, Store.t("Vypočuť vety", "Listen to sentences"), func(): go("audio"), "hero", "headphones")


func _section(title: String, link: String) -> void:
	var line := ui.h(page)
	var label := ui.label(line, title, 23, ui.c.ink, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.button(line, Store.t("Všetko", "View all"), func(): go(link), "ghost", "arrow")


func _stat(parent: Node, value: String, caption: String, glyph: String) -> void:
	var card := ui.panel(parent, ui.c.panel, 11 if tiny else 14, ui.c.line)
	var row := ui.h(card, 11)
	if not tiny:
		var badge := ui.panel(row, ui.c.tint, 7, Color.TRANSPARENT, 10)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ui.icon(badge, glyph, ui.c.accent)
	var stack := ui.v(row, 0)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.label(stack, value, 23 if tiny else 26, ui.c.ink, true)
	ui.label(stack, caption, 11 if tiny else 13, ui.c.dim)


func _links(parent: Node, destinations: Array) -> void:
	var descriptions := {
		"flash": Store.t("Otoč kartu a skontroluj preklad.", "Flip a card to check the translation."),
		"review": Store.t("Zopakuj si slová, ktoré sú na rade.", "Review the words that are due."),
		"exam": Store.t("Zvoľ tému, smer a počet otázok.", "Choose a topic, direction, and quiz length."),
		"daily": Store.t("Precvič si nové slovíčka, posluch a skladanie viet.", "Practice new words, listening, and building sentences."),
		"game": Store.t("Počúvaj vety a zbieraj body v sérii.", "Listen to sentences and score points for streaks."),
		"train": Store.t("Pripájaj vagóny a skladaj japonské vety.", "Connect carriages to build Japanese sentences."),
		"vocabulary": Store.t("Vyhľadávaj slová, frázy a vety.", "Look up words, phrases, and sentences."),
		"grammar": Store.t("Pravidlá a príklady vo vetách.", "Grammar rules and example sentences."),
		"kana": Store.t("Tabuľka hiragany a katakany.", "Hiragana and katakana charts."),
		"audio": Store.t("Japonské vety so štyrmi hlasmi.", "Japanese sentences spoken by four voices."),
	}
	var slots := ui.grid(parent, 1 if tiny else 2, destinations.size(), 11)
	for index in range(destinations.size()):
		var destination: String = destinations[index]
		var card := ui.panel(slots[index], ui.c.panel, 12, ui.c.line, 14)
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var line := ui.h(card, 12)
		var warm := destination in ["train", "game", "audio"]
		var badge := ui.panel(line, ui.c.warm if warm else ui.c.tint, 8, Color.TRANSPARENT, 10)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ui.icon(badge, NAV[destination][2], ui.c.coral if warm else ui.c.accent)
		var copy := ui.v(line, 1)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var link := ui.button(copy, name_for(destination), func(): go(destination), "ghost")
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.custom_minimum_size.y = 36
		link.add_theme_color_override("font_color", ui.c.ink)
		if descriptions.has(destination):
			ui.label(copy, descriptions[destination], 12, ui.c.dim)
		var open := ui.button(line, "", func(): go(destination), "ghost", "arrow")
		open.tooltip_text = name_for(destination)
		open.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _progress() -> void:
	heading("progress", Store.t("Výsledky tréningov a zvládnuté slovíčka.", "Your session results and mastered words."))
	var stats := Store.statistics()
	var accuracy := int(round(100.0 * stats.correct / maxi(stats.total, 1)))
	var slots := ui.grid(page, 2 if tiny else 4, 4)
	_stat(slots[0], str(stats.learned), Store.t("zvládnuté", "mastered"), "check")
	_stat(slots[1], "%d %%" % accuracy, Store.t("úspešnosť", "accuracy"), "target")
	_stat(slots[2], str(int(Store.profile.game_best)), Store.t("rekord v počúvaní", "listening high score"), "headphones")
	_stat(slots[3], str(int(Store.profile.train_best)), Store.t("rekord vlaku", "train high score"), "game")
	var card := ui.v(ui.panel(page, ui.c.panel, 17, ui.c.line), 10)
	ui.label(card, Store.t("História", "History"), 22, ui.c.ink, true)
	if Store.profile.sessions.is_empty():
		ui.label(card, Store.t("Po prvom tréningu sa tu zobrazí výsledok.", "Your first result will appear here after you finish a session."), 15, ui.c.dim)
	for session: Dictionary in Store.profile.sessions:
		if session.has("results") or session.mode in ["daily", "exam"]:
			var title := "%s  ·  %s  ·  %d / %d" % [name_for(session.mode), session.date, session.score, session.total]
			var open := ui.button(card, title, func():
				history_session = session
				go("session")
			)
			open.alignment = HORIZONTAL_ALIGNMENT_LEFT
			continue
		var line := ui.h(card)
		ui.label(line, name_for(session.mode), 15, ui.c.ink, true, false)
		ui.space(line, 0, true)
		ui.label(line, "%d / %d" % [session.score, session.total], 14, ui.c.accent, true, false)
		ui.label(line, session.date, 13, ui.c.dim, false, false)


func _show_session() -> void:
	heading("session", "%s  ·  %s  ·  %d / %d" % [
		name_for(history_session.mode), history_session.date, history_session.score, history_session.total,
	])
	ui.button(page, Store.t("Späť na históriu", "Back to history"), func(): go("progress"), "ghost")
	if not history_session.has("results"):
		ui.label(page, Store.t("Pri tomto teste sa uložilo iba skóre.", "Only the score was saved for this test."), 15, ui.c.dim)
		return
	var number := 0
	for result: Dictionary in history_session.results:
		var word: Dictionary = Store.word_index.get(result.id, {})
		var reply: String = result.reply
		if word.is_empty() or (not reply.is_empty() and not Store.word_index.has(reply)):
			continue
		number += 1
		_show_session_answer(number, result, word)
	if number == 0:
		ui.label(page, Store.t("Otázky z tohto testu už v slovníku nie sú.", "The questions in this test are no longer in the dictionary."), 15, ui.c.dim)


func _show_session_answer(number: int, result: Dictionary, word: Dictionary) -> void:
	var correct: bool = result.correct
	var card := ui.v(ui.panel(page, ui.c.tint if correct else ui.c.warm, 13), 5)
	var status := Store.t("Správne", "Correct") if correct else Store.t("Nesprávne", "Incorrect")
	ui.label(card, "%d. %s" % [number, status], 15, ui.c.accent if correct else ui.c.coral, true)

	var reply: String = result.reply
	var solution: Dictionary = Store.word_index[reply] if not reply.is_empty() else word
	var answer_in_japanese: bool = result.reverse or result.kind == "build" or not reply.is_empty()
	var prompt_in_japanese: bool = (not result.reverse and result.kind != "build") or not reply.is_empty()
	if result.kind == "listen":
		library.sound(card, word.id, true)
	else:
		ui.label(card, Store.japanese(word) if prompt_in_japanese else Store.localized(word), 19, ui.c.ink, true)

	var selected: Dictionary = Store.word_index.get(result.selected, {})
	var response: Dictionary = result.response
	var given: String = response.get("typed", response.get(Store.script_mode, ""))
	if not selected.is_empty():
		given = Store.japanese(selected) if answer_in_japanese else Store.localized(selected)
	if not given.is_empty() and not correct:
		ui.label(card, Store.t("Tvoja odpoveď · %s", "Your answer · %s") % given, 15, ui.c.coral)
	var expected := Store.japanese(solution) if answer_in_japanese else Store.localized(solution)
	ui.label(card, Store.t("Správna odpoveď · %s", "Correct answer · %s") % expected, 15, ui.c.ink)
