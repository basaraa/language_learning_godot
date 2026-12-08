extends RefCounted

const Icon = preload("res://scripts/ui_icon.gd")
const FONT = preload("res://assets/fonts/NotoSansJP.ttf")
var c: Dictionary
var theme: Theme
var bold: FontVariation


func _init(dark: bool) -> void:
	c = {
		"bg": Color("#141d1a") if dark else Color("#f5f3ed"),
		"panel": Color("#202b26") if dark else Color("#fffdf8"),
		"side": Color("#19231e") if dark else Color("#fcfaf4"),
		"line": Color("#36443b") if dark else Color("#e5e3d8"),
		"ink": Color("#f1f2e7") if dark else Color("#20352d"),
		"dim": Color("#aab8aa") if dark else Color("#56685f"),
		"accent": Color("#94c8ab") if dark else Color("#24624b"),
		"tint": Color("#31483b") if dark else Color("#e3eee4"),
		"warm": Color("#5d3b31") if dark else Color("#f9e9df"),
		"coral": Color("#ffb299") if dark else Color("#a44730"),
		"hero": Color("#15392f"),
		"on_hero": Color("#fffbef"),
		"on_accent": Color("#142a22") if dark else Color("#ffffff"),
	}
	var weight := TextServerManager.get_primary_interface().name_to_tag("wght")
	var japanese_regular := FontVariation.new()
	japanese_regular.base_font = FONT
	japanese_regular.variation_opentype = {weight: 400}
	var japanese_bold := FontVariation.new()
	japanese_bold.base_font = FONT
	japanese_bold.variation_opentype = {weight: 670}

	# The built-in Latin font covers Slovak accents. Noto Sans JP supplies kana and kanji.
	var regular := FontVariation.new()
	regular.base_font = ThemeDB.fallback_font
	regular.fallbacks = [japanese_regular]
	bold = FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.3
	bold.fallbacks = [japanese_bold]
	theme = Theme.new()
	theme.default_font = regular
	theme.default_font_size = 15
	for node_type in ["Label", "Button", "OptionButton", "LineEdit", "TextEdit", "PopupMenu", "CheckButton"]:
		theme.set_color("font_color", node_type, c.ink)
		theme.set_color("font_hover_color", node_type, c.ink)
		theme.set_color("font_pressed_color", node_type, c.ink)
		theme.set_color("font_focus_color", node_type, c.ink)
		theme.set_color("font_disabled_color", node_type, c.dim)
		theme.set_color("font_placeholder_color", node_type, c.dim)
	theme.set_stylebox("panel", "PopupMenu", box(c.panel, c.line, 10, 5))
	theme.set_stylebox("hover", "PopupMenu", box(c.tint, Color.TRANSPARENT, 5, 5))
	theme.set_constant("v_separation", "PopupMenu", 11)
	for node_type in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", node_type, box(c.panel, c.line, 10, 11))
		theme.set_stylebox("focus", node_type, box(Color.TRANSPARENT, c.accent, 10, 11))
		theme.set_color("caret_color", node_type, c.accent)
	theme.set_stylebox("scroll", "VScrollBar", box(Color.TRANSPARENT, Color.TRANSPARENT, 3, 3))
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(key, "VScrollBar", box(c.line, Color.TRANSPARENT, 3, 3))
	theme.set_stylebox("background", "ProgressBar", box(c.line, Color.TRANSPARENT, 4))
	theme.set_stylebox("fill", "ProgressBar", box(c.accent, Color.TRANSPARENT, 4))


func box(fill: Color, stroke: Color = Color.TRANSPARENT, radius: int = 14, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	if stroke.a > 0.0:
		style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style


func panel(parent: Node, fill: Color, padding: int = 16, stroke: Color = Color.TRANSPARENT, radius: int = 14) -> PanelContainer:
	var node := PanelContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_stylebox_override("panel", box(fill, stroke, radius, padding))
	parent.add_child(node)
	return node


func v(parent: Node, gap: int = 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


func h(parent: Node, gap: int = 10) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


func flow(parent: Node, gap: int = 8) -> HFlowContainer:
	var node := HFlowContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("h_separation", gap)
	node.add_theme_constant_override("v_separation", gap)
	parent.add_child(node)
	return node


func margins(parent: Node, horizontal: int, vertical: int) -> MarginContainer:
	var node := MarginContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	node.add_theme_constant_override("margin_left", horizontal)
	node.add_theme_constant_override("margin_right", horizontal)
	node.add_theme_constant_override("margin_top", vertical)
	node.add_theme_constant_override("margin_bottom", vertical)
	parent.add_child(node)
	return node


func label(parent: Node, value: String, font_size: int = 15, color: Color = Color.TRANSPARENT,
		strong: bool = false, wrap: bool = true) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", c.ink if color.a == 0.0 else color)
	if strong:
		node.add_theme_font_override("font", bold)
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)
	return node


func icon(parent: Node, key: String, color: Color, width: int = 24) -> Control:
	var node := Icon.new()
	node.glyph = key
	node.ink = color
	node.custom_minimum_size = Vector2(width, 24)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func button(parent: Node, value: String, callback: Callable, variant: String = "",
		icon_key: String = "") -> Button:
	var node := Button.new()
	node.text = value
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size.y = 44
	paint_button(node, variant, icon_key)
	parent.add_child(node)
	if callback.is_valid():
		node.pressed.connect(callback)
	return node


func paint_button(node: BaseButton, variant: String = "", icon_key: String = "") -> void:
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	var fill: Color = c.panel
	var color: Color = c.ink
	var stroke: Color = c.line
	if variant == "primary":
		fill = c.accent
		color = c.on_accent
		stroke = Color.TRANSPARENT
	elif variant == "hero":
		fill = Color("#e5eece")
		color = Color("#17392e")
		stroke = Color.TRANSPARENT
	elif variant in ["ghost", "nav"]:
		fill = Color.TRANSPARENT
		stroke = Color.TRANSPARENT
		color = c.dim
	elif variant in ["selected", "correct"]:
		fill = c.tint
		color = c.accent
		stroke = Color.TRANSPARENT
	elif variant == "wrong":
		fill = c.warm
		color = c.coral
		stroke = Color.TRANSPARENT

	for state in ["normal", "hover", "pressed", "disabled"]:
		var background := fill
		if state in ["hover", "pressed"]:
			background = c.tint if fill.a == 0.0 else fill.lerp(color, 0.09 if state == "hover" else 0.16)
		if state == "disabled":
			background = fill.lerp(c.bg, 0.30)
		var style := box(background, stroke, 10, 10)
		if not icon_key.is_empty() and not node.text.is_empty():
			style.content_margin_left = 40
		node.add_theme_stylebox_override(state, style)
	var focus := box(Color.TRANSPARENT, c.accent, 10)
	focus.set_border_width_all(2)
	node.add_theme_stylebox_override("focus", focus)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(key, color)
	node.add_theme_color_override("font_disabled_color", c.dim.lerp(c.bg, 0.30))
	node.add_theme_font_override("font", bold)
	if not icon_key.is_empty():
		var glyph := icon(node, icon_key, color)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 11
		glyph.offset_right = 35
		glyph.offset_top = -12
		glyph.offset_bottom = 12
		if node.text.is_empty():
			node.custom_minimum_size.x = 46


func option(parent: Node, labels: Array, selected: int, changed: Callable, expand: bool = false) -> OptionButton:
	var node := OptionButton.new()
	node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	node.fit_to_longest_item = false
	node.custom_minimum_size = Vector2(118, 44)
	if expand:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_button(node)
	for value in labels:
		node.add_item(str(value))
	node.select(clampi(selected, 0, node.item_count - 1))
	node.item_selected.connect(changed)
	parent.add_child(node)
	return node


func search(parent: Node, placeholder: String, value: String, changed: Callable) -> LineEdit:
	var node := LineEdit.new()
	node.text = value
	node.placeholder_text = placeholder
	node.clear_button_enabled = true
	node.custom_minimum_size.y = 46
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	node.text_changed.connect(changed)
	return node


func space(parent: Node, height: int = 0, expand: bool = false) -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.custom_minimum_size.y = height
	if expand:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node


func grid(parent: Node, columns: int, count: int, gap: int = 12) -> Array:
	var slots: Array = []
	var row: HBoxContainer
	for index in range(count):
		if index % columns == 0:
			row = h(parent, gap)
		var cell := v(row, 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = 1.0
		slots.append(cell)
	if count > 0 and count % columns != 0:
		for i in range(columns - count % columns):
			space(row, 0, true)
	return slots


func progress(parent: Node, value: float, maximum: float) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(1.0, maximum)
	bar.value = value
	bar.custom_minimum_size.y = 7
	parent.add_child(bar)
