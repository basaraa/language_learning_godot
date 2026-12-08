extends RefCounted

const Interface = preload("res://scripts/ui.gd")
const STOPS := 5
const ATTEMPTS := 3

class Carriage extends Button:
	var token: int
	var stage: int

	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled:
			return null
		var preview := Button.new()
		preview.text = text
		preview.theme = theme
		preview.mouse_filter = MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return {"carriage": token, "stage": stage}


class Platform extends PanelContainer:
	var stage: int
	var accept: Callable

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("carriage") and data.get("stage") == stage

	func _drop_data(_position: Vector2, data: Variant) -> void:
		accept.call(data.carriage)


class Rails extends Control:
	var engine_color: Color
	var wheel: Color
	var metal: Color
	var windows: Color
	var departure := -1
	var cars := 0
	var traveling := false

	func _ready() -> void:
		set_process(departure >= 0)

	func _process(_delta: float) -> void:
		queue_redraw()
		if Time.get_ticks_msec() - departure >= 1250:
			set_process(false)

	func _draw() -> void:
		var y := size.y - 17.0
		for x in range(0, int(size.x), 15):
			draw_rect(Rect2(x, y - 1.0, 5, 16), metal)
		for offset in [0.0, 9.0]:
			draw_line(Vector2(0, y + offset), Vector2(size.x, y + offset), wheel, 2.0, true)
		var elapsed := clampf((Time.get_ticks_msec() - departure) / 1150.0, 0.0, 1.0) if departure >= 0 else 0.0
		var engine_x := clampf(size.x - 78.0, 144.0, 260.0) + elapsed * elapsed * (size.x + 120.0)
		for index in range(cars):
			var x := engine_x - 74.0 - 57.0 * index
			draw_line(Vector2(x + 48.0, y - 7.0), Vector2(x + 58.0, y - 7.0), wheel, 3.0, true)
			draw_rect(Rect2(x, y - 37.0, 48, 27), engine_color.lerp(windows, 0.30))
			for window_x: float in [x + 7.0, x + 20.0, x + 33.0]:
				draw_rect(Rect2(window_x, y - 32.0, 8, 11), windows)
			_wheels(x + 10, x + 38, y)
		draw_rect(Rect2(engine_x - 16.0, y - 36.0, 31, 26), engine_color)
		draw_rect(Rect2(engine_x - 13.0, y - 48.0, 25, 28), engine_color)
		draw_rect(Rect2(engine_x - 8.0, y - 43.0, 13, 12), windows)
		draw_rect(Rect2(engine_x + 9.0, y - 27.0, 42, 16), engine_color)
		draw_rect(Rect2(engine_x + 38.0, y - 40.0, 8, 14), engine_color)
		draw_rect(Rect2(engine_x + 36.0, y - 42.0, 12, 4), engine_color)
		draw_circle(Vector2(engine_x + 51.0, y - 20.0), 4, windows, true, -1.0, true)
		_wheels(engine_x - 6, engine_x + 36, y)
		if traveling and elapsed < 0.85:
			for i in range(3):
				var phase := fmod(elapsed * 2.3 + i * 0.33, 1.0)
				draw_circle(Vector2(engine_x + 43.0 - phase * 25.0, y - 45.0 - phase * 20.0),
					3.0 + phase * 3.0, Color(windows, 0.65 * (1.0 - phase)), true, -1.0, true)

	func _wheels(first: float, last: float, y: float) -> void:
		for x: float in [first, last]:
			draw_circle(Vector2(x, y - 7.0), 6, wheel, true, -1.0, true)
			draw_circle(Vector2(x, y - 7.0), 2, windows, true, -1.0, true)


var app
var ui: Interface:
	get: return app.ui
var journey: Array = []
var stop := 0
var stage := 0
var attempts := ATTEMPTS
var points := 0
var shipped := 0
var helps := 0
var used_hint := false
var yard: Array[int] = []
var attached: Array[int] = []
var error := false
var done := false
var departure := -1


func _init(shell: Control) -> void:
	app = shell


func show(parent: Node) -> void:
	app.heading("train", Store.t("Poskladaj japonské vety a vyprav vlak.", "Build Japanese sentences and send the train off."))
	if journey.is_empty():
		_intro(parent)
	elif stop >= journey.size():
		_summary(parent)
	else:
		_play(parent)


func _intro(parent: Node) -> void:
	var card := ui.v(ui.panel(parent, ui.c.tint, 18), 12)
	_rails(card, 2, -1)
	ui.label(card, Store.t("Päť staníc, päť viet", "Five stations, five sentences"), 25, ui.c.ink, true)
	ui.label(card, Store.t(
		"Vagóny sú pomiešané. Ťuknutím alebo potiahnutím ich zapoj v správnom poradí. Za každú správnu vetu vlak odíde do ďalšej stanice.",
		"The carriages are shuffled. Tap or drag them into the right order. Each correct sentence sends the train to the next station."),
		15, ui.c.dim)
	ui.label(card, Store.t("Rekord · %d bodov", "High score · %d points") % int(Store.profile.train_best), 15, ui.c.accent, true)
	ui.button(card, Store.t("Začať jazdu", "Start the journey"), _start, "primary", "arrow")


func _start() -> void:
	var pool := Store.words().filter(func(row: Dictionary) -> bool: return row.get("tiles", []).size() >= 2)
	pool.shuffle()
	journey = pool.slice(0, STOPS)
	journey.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tiles.size() < b.tiles.size())
	stop = 0
	points = 0
	shipped = 0
	if not journey.is_empty():
		_load_station()


func _load_station() -> void:
	stage += 1
	attempts = ATTEMPTS
	helps = 0
	used_hint = false
	error = false
	done = false
	departure = -1
	yard.clear()
	attached.clear()
	var count: int = journey[stop].tiles.size()
	for i in range(count):
		yard.append(i)
	yard.shuffle()
	if yard == range(count):
		yard.reverse()
	app.scroll.scroll_vertical = 0
	_refresh()


func _play(parent: Node) -> void:
	var word: Dictionary = journey[stop]
	var finished := done or attempts == 0
	var title := ui.h(parent, 5)
	var progress := ui.label(title, Store.t("Stanica %d / %d", "Station %d / %d") % [stop + 1, journey.size()],
		15, ui.c.accent, true, false)
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.space(title, 0, true)
	ui.button(title, Store.t("Ukončiť", "End journey"), _end, "ghost")
	ui.progress(parent, stop + int(finished), journey.size())
	var challenge := ui.v(ui.panel(parent, ui.c.panel, 14, ui.c.line), 5)
	ui.label(challenge, Store.localized(word), 20, ui.c.ink, true)
	ui.label(challenge, Store.t("%d bodov · pokusy %d/%d", "%d points · attempts %d/%d") % [points, attempts, ATTEMPTS],
		13, ui.c.dim)
	_rails(ui.panel(parent, ui.c.tint, 7), attached.size(), departure)
	var platform := Platform.new()
	platform.name = "CarriagePlatform"
	platform.stage = -1 if finished else stage
	platform.accept = _attach
	platform.add_theme_stylebox_override("panel", ui.box(ui.c.panel, ui.c.line, 13, 11))
	parent.add_child(platform)
	var siding := ui.v(platform, 7)
	siding.mouse_filter = Control.MOUSE_FILTER_PASS
	ui.label(siding, Store.t("Poradie vagónov", "Carriage order"), 13, ui.c.accent, true)
	if attached.is_empty():
		ui.label(siding, Store.t("Zapoj sem vagóny.", "Build your train here."), 14, ui.c.dim)
	else:
		var attached_flow := ui.flow(siding, 6)
		attached_flow.mouse_filter = Control.MOUSE_FILTER_PASS
		for token: int in attached:
			var carriage := ui.button(attached_flow, _tile(word, token), _detach.bind(token), "selected")
			carriage.disabled = finished
	if finished:
		_completed(parent, word)
		return
	var pool := ui.flow(parent, 7)
	for token: int in yard:
		if token not in attached:
			_add_carriage(pool, _tile(word, token), token)
	if error:
		ui.label(parent, Store.t("Poradie ešte nesedí. Ťukni na zapojený vagón a vráť ho na nástupište.",
			"The order is off. Tap an attached carriage to put it back."), 14, ui.c.coral)
	var actions := ui.flow(parent, 7)
	ui.button(actions, Store.t("Vypraviť vlak", "Dispatch train"), _dispatch, "primary", "arrow").disabled = attached.size() != yard.size()
	ui.button(actions, Store.t("Pomôcka", "Hint"), _hint).disabled = used_hint
	ui.button(actions, Store.t("Odpojiť všetky", "Detach all"), func():
		attached.clear()
		error = false
		_refresh()
	).disabled = attached.is_empty()


func _add_carriage(parent: Node, title: String, token: int) -> void:
	var button := Carriage.new()
	button.text = title
	button.stage = stage
	button.token = token
	button.custom_minimum_size.y = 46.0
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ui.paint_button(button, "selected")
	parent.add_child(button)
	button.pressed.connect(_attach.bind(token))


func _rails(parent: Node, cars: int, launched_at: int) -> void:
	var illustration := Rails.new()
	illustration.custom_minimum_size.y = 75
	illustration.clip_contents = true
	illustration.engine_color = ui.c.coral
	illustration.wheel = ui.c.ink
	illustration.metal = ui.c.dim
	illustration.windows = ui.c.panel
	illustration.departure = launched_at
	illustration.traveling = launched_at >= 0
	illustration.cars = cars
	parent.add_child(illustration)


func _tile(word: Dictionary, token: int) -> String:
	var parts: Array = word.kana_tiles if Store.script_mode == "hiragana" else word.tiles
	return parts[token]


func _attach(token: int) -> void:
	if not done and attempts > 0 and token in yard and not token in attached:
		attached.append(token)
		error = false
		_refresh()


func _detach(token: int) -> void:
	if not done and attempts > 0:
		attached.erase(token)
		error = false
		_refresh()


func _hint() -> void:
	if done or attempts <= 0 or used_hint:
		return
	used_hint = true
	helps += 1
	error = false
	for index in range(attached.size()):
		if attached[index] != index:
			attached.resize(index)
			break
	if attached.size() < yard.size():
		attached.append(attached.size())
	_refresh()


func _dispatch() -> void:
	if done or attempts <= 0 or attached.size() != yard.size():
		return
	var word: Dictionary = journey[stop]
	var correct := attached == range(yard.size())
	Store.play_feedback(correct)
	if correct:
		done = true
		departure = Time.get_ticks_msec()
		shipped += 1
		points += 100 + 20 * (attempts - 1) - 25 * helps
		Store.review(word.id, true)
	else:
		attempts -= 1
		error = true
		if attempts == 0:
			Store.review(word.id, false, "build")
		else:
			Store.mark_mistake(word.id, "build")
	_refresh()


func _completed(parent: Node, word: Dictionary) -> void:
	var notice := ui.v(ui.panel(parent, ui.c.tint if done else ui.c.warm, 13), 7)
	ui.label(notice, Store.t("Vlak vyrazil!", "The train is off!") if done else Store.t("Správne poradie", "Correct order"),
		18, ui.c.ink, true)
	ui.label(notice, Store.japanese(word), 16, ui.c.ink)
	app.library.sound(notice, word.id, true)
	ui.button(parent, Store.t("Ďalej", "Continue"), _advance, "primary", "arrow")


func _advance() -> void:
	if not done and attempts != 0:
		return
	stop += 1
	Store.stop_audio()
	if stop >= journey.size():
		Store.record("train", shipped, journey.size(), points)
		_refresh()
	else:
		_load_station()


func _summary(parent: Node) -> void:
	var card := ui.v(ui.panel(parent, ui.c.tint, 16), 9)
	ui.label(card, Store.t("Konečná stanica", "Final station"), 26, ui.c.ink, true)
	ui.label(card, Store.t("Doručené vety · %d z %d", "Sentences delivered · %d of %d") % [shipped, journey.size()], 16, ui.c.ink)
	ui.label(card, Store.t("Body · %d", "Points · %d") % points, 18, ui.c.accent, true)
	ui.button(card, Store.t("Nová jazda", "New journey"), _start, "primary", "repeat")
	ui.button(card, app.name_for("progress"), func(): app.go("progress"), "", "chart")


func _end() -> void:
	journey.clear()
	Store.stop_audio()
	_refresh()


func _refresh() -> void:
	app.request_render()
