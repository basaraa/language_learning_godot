extends RefCounted

const Interface = preload("res://scripts/ui.gd")
const QuizChoices = preload("res://scripts/quiz_choices.gd")
const DailyLesson = preload("res://scripts/daily_lesson.gd")
const QUIZ_LENGTHS := [5, 10, 15, 20, 30]
const RESPONSE_SHARE := 0.30
const LISTENING_LENGTH := 10

var app
var ui: Interface:
	get: return app.ui
var flash_category := ""
var flash_query := ""
var flash_deck: Array = []
var flash_index := 0
var flash_open := false
var flash_reverse := false
var exam_category := ""
var exam_type := ""
var exam_length := 1
var exam_reverse := false
var exam_responses := false
var review_type := 0
var rounds: Dictionary = {}


func _init(shell: Control) -> void:
	app = shell


func show(route: String, parent: VBoxContainer) -> void:
	match route:
		"flash": _flash(parent)
		"review": _review(parent)
		"exam": _exam(parent)
		"game": _game(parent)
		"daily": _daily(parent)


func start_daily() -> void:
	var date := Time.get_date_string_from_system()
	var has_today := Store.daily_words.any(func(row: Dictionary) -> bool: return row.scheduled_on == date)
	var current: Dictionary = rounds.get("daily", {})
	if current.get("date") == date and current.get("has_today") == has_today:
		return
	rounds.erase("daily")
	var items := DailyLesson.quiz(date, Store.words(), Store.profile.pending_mistakes, Store.has_audio)
	if not items.is_empty():
		_start("daily", items, 1, false)
		rounds.daily.date = date
		rounds.daily.has_today = has_today


func _daily(parent: VBoxContainer) -> void:
	app.heading("daily", Store.t("Dnešné a včerajšie nové položky a chyby na zopakovanie.",
		"New items from today and yesterday, plus mistakes you still need to review."))
	var today := Time.get_date_string_from_system()
	if rounds.get("daily", {}).get("date") == today:
		_round("daily", parent)
		return
	rounds.erase("daily")
	var available := DailyLesson.quiz(today, Store.words(), Store.profile.pending_mistakes, Store.has_audio)
	if available.is_empty():
		_message(parent, Store.t("Na dnes tu ešte nie sú žiadne otázky.", "There are no questions for today yet."))
		return
	ui.button(parent, Store.t("Spustiť test · %d otázok" % available.size(),
		"Start quiz · %d questions" % available.size()), start_daily, "primary", "arrow")


func from_category(route: String, id: String) -> void:
	if route == "flash":
		flash_category = id
		flash_query = ""
		flash_deck.clear()
		flash_index = 0
		flash_open = false
	else:
		exam_category = id
		exam_type = ""
		rounds.erase("exam")
	app.go(route)


func _flash(parent: VBoxContainer) -> void:
	app.heading("flash", Store.t("Spomeň si na preklad a otoč kartu.", "Recall the translation and flip the card."))
	var controls := ui.v(ui.panel(parent, ui.c.panel, 13, ui.c.line), 8)
	var filters: Container = ui.v(controls, 7) if app.tiny else ui.h(controls, 8)
	app.library.choice(filters, app.library.category_items(), flash_category, func(id: String):
		flash_category = id
		_reset_flash()
	)
	ui.option(filters, _directions(), int(flash_reverse), func(index: int):
		flash_reverse = index == 1
		flash_open = false
		app.request_render()
	, true)
	var result := ui.v(parent, 13)
	ui.search(controls, Store.t("Hľadať v kartičkách…", "Search flashcards…"), flash_query, func(value: String):
		flash_query = value
		flash_deck.clear()
		flash_index = 0
		flash_open = false
		for child in result.get_children():
			result.remove_child(child)
			child.queue_free()
		_flash_card(result)
	)
	_flash_card(result)


func _reset_flash() -> void:
	flash_deck.clear()
	flash_index = 0
	flash_open = false
	app.request_render()


func _flash_card(parent: Node) -> void:
	if flash_deck.is_empty():
		flash_deck = Store.words(flash_category, "", flash_query)
	if flash_deck.is_empty():
		_message(parent, Store.t("V tejto skupine nie sú kartičky.", "No cards in this group."))
		return
	var top := ui.h(parent)
	var counter := ui.label(top, "%d / %d" % [flash_index + 1, flash_deck.size()], 14, ui.c.dim, true, false)
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(top, 0, true)
	ui.button(top, Store.t("Zamiešať", "Shuffle"), func():
		flash_deck.shuffle()
		flash_index = 0
		flash_open = false
		app.request_render()
	, "", "repeat")
	var word: Dictionary = flash_deck[flash_index]
	var show_japanese := flash_reverse == flash_open
	_prompt(parent, _side(word, show_japanese), word.id if show_japanese else "", 142)
	var controls := ui.h(parent, 7)
	var previous := ui.button(controls, "‹", func(): _flash_step(-1))
	previous.disabled = flash_deck.size() < 2
	var turn := ui.button(controls, Store.t("Otočiť kartu", "Flip card"), func():
		flash_open = not flash_open
		app.request_render()
	, "primary", "repeat")
	turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next := ui.button(controls, "›", func(): _flash_step(1))
	next.disabled = flash_deck.size() < 2
	if flash_open:
		var rating := ui.h(parent, 8)
		for correct: bool in [false, true]:
			var button := ui.button(rating, _rating(correct), func():
				Store.review(word.id, correct)
				_flash_step(1)
			, "selected" if correct else "")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _flash_step(step: int) -> void:
	flash_index = posmod(flash_index + step, flash_deck.size())
	flash_open = false
	app.request_render()


func _review(parent: VBoxContainer) -> void:
	app.heading("review", Store.t("Opakuj slová v rozostupoch podľa svojich odpovedí.", "Review words at intervals based on your answers."))
	if rounds.has("review"):
		_round("review", parent)
		return
	var words := Store.due()
	var options := ui.v(ui.panel(parent, ui.c.panel, 17, ui.c.line), 12)
	ui.label(options, Store.t("Na rade je %d slov a fráz.", "Words and phrases due: %d") % words.size(), 20, ui.c.ink, true)
	ui.option(options, [
		Store.t("Otočiť kartičku", "Flashcards"),
		Store.t("Vybrať odpoveď", "Multiple choice"),
		Store.t("Napísať odpoveď", "Type an answer"),
	], review_type, func(index: int): review_type = index)
	var begin := ui.button(options, Store.t("Zopakovať až 10 slov", "Review up to 10 words"), func():
		words.shuffle()
		words.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(Store.profile.reviews.get(a.id, {}).get("next", 0)) > int(Store.profile.reviews.get(b.id, {}).get("next", 0)))
		_start("review", words.slice(0, 10), review_type, review_type == 2)
	, "primary", "arrow")
	begin.disabled = words.is_empty()


func _exam(parent: VBoxContainer) -> void:
	app.heading("exam", Store.t("Nastav tému, smer prekladu a dĺžku.", "Choose a topic, translation direction, and quiz length."))
	if rounds.has("exam"):
		_round("exam", parent)
		return
	var controls := ui.v(ui.panel(parent, ui.c.panel, 17, ui.c.line), 9)
	var filters: Container = ui.v(controls, 8) if app.tiny else ui.h(controls, 9)
	app.library.choice(filters, app.library.category_items(), exam_category, func(id: String):
		exam_category = id
		app.request_render()
	)
	app.library.choice(filters, app.library.type_items(), exam_type, func(id: String):
		exam_type = id
		app.request_render()
	)
	var second: Container = ui.v(controls, 8) if app.tiny else ui.h(controls, 9)
	ui.option(second, _directions(), int(exam_reverse), func(index: int):
		exam_reverse = index == 1
	, true)
	var lengths: Array = QUIZ_LENGTHS.map(func(value: int) -> String:
		return "%d %s" % [value, Store.t("otázok", "questions")])
	ui.option(second, lengths, exam_length, func(index: int): exam_length = index)
	var responses := CheckButton.new()
	responses.text = Store.t("Pridať otázky z rozhovoru", "Include conversation questions")
	responses.button_pressed = exam_responses
	responses.custom_minimum_size.y = 44
	ui.paint_button(responses)
	responses.toggled.connect(func(enabled: bool): exam_responses = enabled)
	controls.add_child(responses)
	ui.label(controls, Store.t("Približne 30 % otázok. Vyber, ako v japončine prirodzene odpovedať.",
		"About 30% of the quiz. Choose a natural reply in Japanese."), 14, ui.c.dim)
	var words := Store.words(exam_category, exam_type)
	ui.label(controls, Store.t("%d záznamov zodpovedá filtrom.", "Matching entries: %d") % words.size(), 14, ui.c.dim)
	var begin := ui.button(controls, Store.t("Spustiť test", "Start quiz"), func():
		_start("exam", _exam_words(words), 1, exam_reverse)
	, "primary", "arrow")
	begin.disabled = words.is_empty()


func _exam_words(words: Array) -> Array:
	words.shuffle()
	var count := mini(words.size(), QUIZ_LENGTHS[exam_length])
	if not exam_responses:
		return words.slice(0, count)
	var preferred: Array = []
	var other: Array = []
	for question: Dictionary in Store.response_questions:
		var prompt: Dictionary = Store.word_index.get(question.question_id, {})
		var answer: Dictionary = Store.word_index.get(question.answer_id, {})
		if prompt.is_empty() or answer.is_empty():
			continue
		var choices := [answer]
		for id: String in question.alternatives:
			if Store.word_index.has(id):
				choices.append(Store.word_index[id])
		var romaji := choices.map(func(row: Dictionary) -> String: return Store.Japanese.normalize(row.romaji))
		var kana := choices.map(func(row: Dictionary) -> String: return Store.Japanese.normalize(Store.hiragana_for(row)))
		if choices.size() != 4 or _distinct(romaji) != 4 or _distinct(kana) != 4:
			continue
		var item := prompt.duplicate()
		item.reply = answer
		item.replies = choices
		if exam_category.is_empty() or exam_category in prompt.get("categories", []):
			preferred.append(item)
		else:
			other.append(item)
	preferred.shuffle()
	other.shuffle()
	preferred.append_array(other)
	var items := preferred.slice(0, roundi(count * RESPONSE_SHARE))
	var used := {}
	for item: Dictionary in items:
		used[item.id] = true
	var translations := words.filter(func(row: Dictionary) -> bool: return not used.has(row.id))
	items.append_array(translations.slice(0, count - items.size()))
	items.shuffle()
	return items


func _distinct(values: Array) -> int:
	var seen := {}
	for value: String in values:
		if not value.is_empty():
			seen[value] = true
	return seen.size()


func _game(parent: VBoxContainer) -> void:
	app.heading("game", Store.t("Tréning porozumenia podľa sluchu.", "Practice listening comprehension."))
	if rounds.has("game"):
		_round("game", parent)
		return
	var card := ui.v(ui.panel(parent, ui.c.tint, 19), 13)
	var available := Store.words("", "", "", true).filter(func(word: Dictionary) -> bool:
		return not Store.audio_data.get(word.id, {}).get("example", false))
	ui.label(card, Store.t("Prejdi %d zastávok", "Visit %d stops") % mini(available.size(), LISTENING_LENGTH), 25, ui.c.ink, true)
	ui.label(card, Store.t("Na každej zastávke si vypočuj vetu a vyber jej význam. Správne odpovede za sebou zvyšujú počet bodov.", "Listen to a sentence at each stop and choose its meaning. Build a streak of correct answers to earn more points."), 16, ui.c.dim)
	ui.label(card, Store.t("Tvoj rekord · %d bodov", "High score · %d points") % int(Store.profile.game_best), 15, ui.c.accent, true)
	var begin := ui.button(card, Store.t("Vyraziť na cestu", "Start trail"), func():
		available.shuffle()
		_start("game", available.slice(0, LISTENING_LENGTH), 1, false)
	, "primary", "headphones")
	begin.disabled = available.size() < 2


func _start(route: String, words: Array, mode: int, reverse: bool) -> void:
	rounds[route] = {
		"words": words, "mode": mode, "reverse": reverse, "index": 0, "score": 0,
		"selected": "", "answered": false, "was_correct": false, "revealed": false, "heard": false,
		"choices": [], "points": 0, "streak": 0, "results": []
	}
	_next_choices(route)
	_render_top()


func _next_choices(route: String) -> void:
	var round: Dictionary = rounds[route]
	if round.mode != 1 or round.index >= round.words.size():
		return
	var word: Dictionary = round.words[round.index]
	if route == "daily":
		round.reverse = word.get("reverse", false)
		round.tiles = []
		if word.exercise == "build":
			round.bank = _tile_bank(word)
			return
	if word.has("reply"):
		round.choices = word.replies.duplicate()
		round.choices.shuffle()
	else:
		round.choices = QuizChoices.build(word, Store.words(), round.reverse)


func _round(route: String, parent: Node) -> void:
	var round: Dictionary = rounds[route]
	if round.index >= round.words.size():
		_summary(route, parent, round)
		return
	var word: Dictionary = round.words[round.index]
	var exercise: String = word.get("exercise", "listen" if route == "game" else "choice")
	var line := ui.h(parent)
	var count := ui.label(line, "%d / %d" % [round.index + 1, round.words.size()], 15, ui.c.accent, true, false)
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(line, 0, true)
	ui.button(line, Store.t("Ukončiť", "End session"), func(): _end(route), "ghost")
	ui.progress(parent, round.index + int(round.answered), round.words.size())
	if route == "game":
		_game_prompt(parent, round, word)
	elif exercise == "listen":
		_listen_prompt(ui.v(ui.panel(parent, ui.c.tint, 15), 9), round, word)
	elif word.has("reply"):
		ui.label(parent, Store.t("Ako by si odpovedal v tejto situácii?", "How would you reply in this situation?"), 16, ui.c.accent, true)
		_prompt(parent, Store.japanese(word), word.id, 111)
	else:
		var japanese_prompt: bool = not round.reverse and exercise != "build"
		_prompt(parent, _side(word, japanese_prompt), word.id if japanese_prompt else "", 111)
	if exercise == "build":
		_assemble(parent, round, word)
	else:
		match int(round.mode):
			0: _review_card(parent, route, round, word)
			1: _multiple_choice(parent, route, round, word)
			2: _typed(parent, route, round, word)
	if round.answered:
		var solution: Dictionary = word.get("reply", word)
		var feedback := ui.v(ui.panel(parent, ui.c.tint if round.was_correct else ui.c.warm, 13), 5)
		ui.label(feedback, Store.t("Správne!", "Correct!") if round.was_correct else Store.t("Správna odpoveď", "Correct answer"),
			16, ui.c.accent if round.was_correct else ui.c.coral, true)
		if word.has("reply"):
			ui.label(feedback, Store.localized(word), 14, ui.c.dim)
		ui.label(feedback, "%s · %s" % [Store.japanese(solution), Store.localized(solution)], 15, ui.c.ink)
		if route in ["game", "daily"] or round.reverse or word.has("reply"):
			app.library.sound(feedback, solution.id, true)
		ui.button(parent, Store.t("Pokračovať", "Continue"), func(): _advance(route), "primary", "arrow")


func _game_prompt(parent: Node, round: Dictionary, word: Dictionary) -> void:
	var card := ui.v(ui.panel(parent, ui.c.tint, 15), 9)
	var route_map := ui.flow(card, 4)
	for index in range(round.words.size()):
		var style: Color = ui.c.panel
		var symbol := str(index + 1)
		var ink: Color = ui.c.dim
		if index < round.results.size():
			style = ui.c.accent if round.results[index].correct else ui.c.warm
			symbol = "✓" if round.results[index].correct else "×"
			ink = ui.c.on_accent if round.results[index].correct else ui.c.coral
		elif index == round.index:
			style = ui.c.accent
			ink = ui.c.on_accent
		var stop := ui.panel(route_map, style, 4, Color.TRANSPARENT, 7)
		stop.custom_minimum_size.x = 24
		var number := ui.label(stop, symbol, 12, ink, true, false)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.label(card, Store.t("%d bodov · séria %d", "%d points · %d in a row") % [round.points, round.streak], 14, ui.c.accent, true)
	_listen_prompt(card, round, word)


func _listen_prompt(parent: Node, round: Dictionary, word: Dictionary) -> void:
	var listen := ui.button(parent, Store.t("Vypočuť vetu", "Play sentence"), func():
		if Store.play_audio(word.id) and not round.heard:
			round.heard = true
			app.request_render()
	, "primary", "headphones")
	listen.disabled = not Store.has_audio(word.id)
	if not round.heard:
		ui.label(parent, Store.t("Najprv si vypočuj vetu.", "Play the sentence to unlock the answers."), 13, ui.c.dim)


func _tile_bank(word: Dictionary) -> Array:
	var bank: Array = []
	var tiles: Array = word.tiles
	for index in tiles.size():
		bank.append({"romaji": tiles[index], "hiragana": _tile_reading(word, index)})
	var extras: Array = word.get("extra_tiles", [
		{"romaji": "ashita", "hiragana": "あした"}, {"romaji": "yukkuri", "hiragana": "ゆっくり"},
		{"romaji": "sukoshi", "hiragana": "すこし"}, {"romaji": "sugu", "hiragana": "すぐ"},
	])
	var size := bank.size()
	for extra: Dictionary in extras:
		if bank.any(func(tile: Dictionary) -> bool:
			return Store.Japanese.normalize(tile.romaji) == Store.Japanese.normalize(extra.romaji) or tile.hiragana == extra.hiragana):
			continue
		bank.append(extra)
		if bank.size() >= size + 2:
			break
	var original := bank.duplicate()
	bank.shuffle()
	if bank == original:
		bank.reverse()
	return bank


func _assemble(parent: Node, round: Dictionary, word: Dictionary) -> void:
	ui.label(parent, Store.t("Poskladaj vetu v japončine. Niektoré dieliky zostanú voľné.",
		"Build the Japanese sentence. Some tiles will be left over."), 15, ui.c.accent, true)
	var chosen := ui.panel(parent, ui.c.tint, 10)
	var field := Store.script_mode
	if round.tiles.is_empty():
		ui.label(chosen, Store.t("Vyber dielik nižšie.", "Select a tile below."), 15, ui.c.dim)
	else:
		var selection := ui.flow(chosen, 6)
		for index: int in round.tiles:
			var tile := ui.button(selection, round.bank[index][field], func():
				round.tiles.erase(index)
				app.request_render()
			, "selected")
			tile.disabled = round.answered
	var bank := ui.flow(parent, 6)
	for index in round.bank.size():
		if index in round.tiles:
			continue
		var tile := ui.button(bank, round.bank[index][field], func():
			round.tiles.append(index)
			app.request_render()
		)
		tile.disabled = round.answered
	if not round.answered:
		var check := ui.button(parent, Store.t("Skontrolovať vetu", "Check sentence"), func():
			var expected: Array = word.tiles
			if field == "hiragana":
				expected = []
				for index in word.tiles.size():
					expected.append(_tile_reading(word, index))
			var selected: Array = round.tiles.map(func(index: int) -> String: return round.bank[index][field])
			var response := {
				"romaji": " ".join(round.tiles.map(func(index: int) -> String: return round.bank[index].romaji)),
				"hiragana": "".join(round.tiles.map(func(index: int) -> String: return round.bank[index].hiragana)),
			}
			_answer("daily", selected == expected, "", response)
		, "primary")
		check.disabled = round.tiles.is_empty()


func _tile_reading(word: Dictionary, index: int) -> String:
	var kana: Array = word.get("kana_tiles", [])
	return kana[index] if index < kana.size() else Store.Japanese.hiragana(word.tiles[index])


func _review_card(parent: Node, route: String, round: Dictionary, word: Dictionary) -> void:
	if round.answered:
		return
	if not round.revealed:
		ui.button(parent, Store.t("Ukázať odpoveď", "Reveal answer"), func():
			round.revealed = true
			app.request_render()
		, "primary")
		return
	_prompt(parent, _side(word, false), "", 82)
	var row := ui.h(parent, 7)
	for correct: bool in [false, true]:
		var action := ui.button(row, _rating(correct), func(): _answer(route, correct), "selected" if correct else "")
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _multiple_choice(parent: Node, route: String, round: Dictionary, word: Dictionary) -> void:
	var solution: Dictionary = word.get("reply", word)
	var show_japanese: bool = word.has("reply") or round.reverse
	var labels := {}
	var displayed := 0
	for choice: Dictionary in round.choices:
		var answer := _side(choice, show_japanese)
		if answer.is_empty() or labels.has(answer.to_lower()):
			if choice.id != solution.id:
				continue
		if choice.id != solution.id and answer.to_lower() == _side(solution, show_japanese).to_lower():
			continue
		labels[answer.to_lower()] = true
		displayed += 1
		var style := ""
		if round.answered and choice.id == solution.id:
			style = "correct"
		elif round.answered and choice.id == round.selected:
			style = "wrong"
		var button := ui.button(parent, "", func(): _answer(route, choice.id == solution.id, choice.id), style)
		button.disabled = round.answered or ((route == "game" or word.get("exercise") == "listen") and not round.heard)
		var text := ui.label(button, "%d.  %s" % [displayed, answer], 15, ui.c.ink if not button.disabled else ui.c.dim, true)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		button.custom_minimum_size.y = maxi(48, ceili(answer.length() / (27.0 if app.tiny else 63.0)) * 23 + 16)


func _typed(parent: Node, route: String, round: Dictionary, word: Dictionary) -> void:
	if round.answered:
		return
	var placeholder := Store.t("Napíš odpoveď…", "Type your answer…")
	placeholder += " " + ("Hiragana" if Store.script_mode == "hiragana" else "Romaji")
	var entry := ui.search(parent, placeholder, "", func(_value: String): pass)
	var submit := func(value: String):
		var normalized := Store.Japanese.normalize(value)
		if normalized.is_empty():
			return
		var expected := [Store.Japanese.normalize(word.romaji), Store.Japanese.normalize(Store.hiragana_for(word))]
		for choice: String in str(word.romaji).split("/", false):
			expected.append(Store.Japanese.normalize(choice))
			expected.append(Store.Japanese.normalize(Store.Japanese.hiragana(choice)))
		_answer(route, normalized in expected, "", {"typed": value})
	entry.text_submitted.connect(submit)
	ui.button(parent, Store.t("Skontrolovať odpoveď", "Check answer"), func(): submit.call(entry.text), "primary")


func _answer(route: String, correct: bool, selected: String = "", response: Dictionary = {}) -> void:
	var round: Dictionary = rounds[route]
	if round.answered:
		return
	round.answered = true
	round.selected = selected
	round.was_correct = correct
	Store.stop_audio()
	Store.play_feedback(correct)
	var word: Dictionary = round.words[round.index]
	var kind: String = word.get("exercise", "listen" if route == "game" else "choice")
	Store.review(word.id, correct, kind, round.reverse)
	round.score += int(correct)
	round.results.append({
		"id": word.id, "reply": word.get("reply", {}).get("id", ""), "correct": correct,
		"kind": kind, "reverse": round.reverse, "selected": selected, "response": response,
		"mode": round.mode,
	})
	round.streak = round.streak + 1 if correct else 0
	if correct:
		round.points += 100 + (round.streak - 1) * 25
	if round.results.size() == round.words.size():
		Store.record(route, round.score, round.words.size(), round.points if route == "game" else 0, round.results)
	app.request_render()


func _advance(route: String) -> void:
	var round: Dictionary = rounds[route]
	round.index += 1
	round.answered = false
	round.revealed = false
	round.heard = false
	round.selected = ""
	Store.stop_audio()
	if round.index < round.words.size():
		_next_choices(route)
	_render_top()


func _summary(route: String, parent: Node, round: Dictionary) -> void:
	var block := ui.v(ui.panel(parent, ui.c.tint, 18), 8)
	ui.label(block, Store.t("Hotovo!", "Complete!"), 30, ui.c.ink, true)
	ui.label(block, Store.t("Správne odpovede · %d z %d", "Correct answers · %d of %d") % [round.score, round.words.size()], 17, ui.c.accent, true)
	if route == "game":
		ui.label(block, Store.t("Získané body · %d", "Points earned · %d") % round.points, 16, ui.c.dim)
	var actions := ui.flow(block)
	ui.button(actions, Store.t("Nové kolo", "New round"), func(): _end(route), "primary", "repeat")
	ui.button(actions, app.name_for("progress"), func(): app.go("progress"), "", "chart")
	for result: Dictionary in round.results:
		if not result.correct and Store.word_index.has(result.id):
			app.library.word_row(parent, Store.word_index[result.id])
			if Store.word_index.has(result.reply):
				app.library.word_row(parent, Store.word_index[result.reply])


func _end(route: String) -> void:
	rounds.erase(route)
	Store.stop_audio()
	_render_top()


func _render_top() -> void:
	app.scroll.scroll_vertical = 0
	app.request_render()


func _prompt(parent: Node, value: String, audio_id: String, height: int) -> void:
	var card := ui.panel(parent, ui.c.panel, 16, ui.c.line, 16)
	card.custom_minimum_size.y = height
	var centered := ui.v(card, 9)
	centered.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := ui.label(centered, value, 25 if app.tiny else 34, ui.c.ink, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Store.can_play_audio(audio_id):
		var play: Button = app.library.sound(centered, audio_id, true)
		play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _message(parent: Node, value: String) -> void:
	ui.label(ui.panel(parent, ui.c.panel, 15, ui.c.line), value, 15, ui.c.dim)


func _directions() -> Array:
	return [Store.t("Japončina → preklad", "Japanese → English"),
		Store.t("Preklad → japončina", "English → Japanese")]


func _side(word: Dictionary, japanese: bool) -> String:
	return Store.japanese(word) if japanese else Store.localized(word)


func _rating(correct: bool) -> String:
	if correct:
		return Store.t("Vedel som", "I knew it")
	return Store.t("Nevedel som", "I missed it")
