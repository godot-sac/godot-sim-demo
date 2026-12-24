class_name ShowcaseHud
extends Control
## The panels over the 3D view: flight instruments, the air defence post's view of the UAV, a status strip, messages,
## the help and the data credits (one line; C shows the full notices). showcase.gd fills them every frame.

const ACCENT := Color(0.45, 0.85, 1.0)
const MUTED := Color(1, 1, 1, 0.6)
const DANGER := Color(1.0, 0.36, 0.3)
const SAFE := Color(0.45, 0.9, 0.55)
const PANEL := Color(0.04, 0.07, 0.1, 0.66)

var _title: Label
var _subtitle: Label
var _values: Array[Label] = []
var _captions: Array[Label] = []
var _progress_text: Label
var _progress: ProgressBar
var _sight_panel: PanelContainer
var _sight_state: Label
var _sight_detail: Label
var _strip: Label
var _record: Label
var _conditions: Label
var _conditions_panel: ShowcaseConditionsPanel
var _fill_clock := 0.0
var _toast: PanelContainer
var _toast_text: Label
var _help: PanelContainer
var _help_keys: GridContainer
var _help_note: Label
var _credits_line: Label
var _credits: PanelContainer
var _credits_text: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := VBoxContainer.new()
	left.position = Vector2(16, 16)
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	_build_flight(left)
	_build_sight(left)
	_help = _panel(left)
	var help_box := _column(_help)
	_help_keys = GridContainer.new()
	_help_keys.columns = 2
	_help_keys.add_theme_constant_override("h_separation", 18)
	_help_keys.add_theme_constant_override("v_separation", 2)
	help_box.add_child(_help_keys)
	_help_note = _label(help_box, 11, MUTED)
	_help.visible = false
	_build_strip()
	_build_toast()
	_build_credits()


func _build_flight(parent: Control) -> void:
	var box := _column(_panel(parent, 400.0))
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = _label(head, 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle = _label(head, 13, MUTED)
	var row := HBoxContainer.new()
	box.add_child(row)
	for i in 4:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", -4)
		row.add_child(cell)
		_captions.append(_label(cell, 11, MUTED))
		_values.append(_label(cell, 26))
	_progress_text = _label(box, 13, Color(1, 1, 1, 0.85))
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.step = 0.0
	_progress.custom_minimum_size.y = 4.0
	_progress.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.14), 2))
	_progress.add_theme_stylebox_override("fill", _flat(ACCENT, 2))
	box.add_child(_progress)


func _build_sight(parent: Control) -> void:
	_sight_panel = _panel(parent, 400.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_sight_panel.add_child(row)
	_sight_state = _label(row, 14)
	_sight_detail = _label(row, 13, Color(1, 1, 1, 0.8))


func _build_strip() -> void:
	var panel := _panel(self)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var box := _column(panel)
	box.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_END
	_record = _label(row, 13, DANGER)
	_strip = _label(row, 13, Color(1, 1, 1, 0.85))
	_conditions = _label(box, 13, Color(1, 1, 1, 0.85))
	_conditions.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_toast() -> void:
	_toast = _panel(self)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_text = _label(_toast, 15)
	_toast.visible = false


func _build_credits() -> void:
	var line := _panel(self)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	line.add_theme_stylebox_override("panel", _flat(Color(0, 0, 0, 0.4), 4, Vector2(7, 2)))
	_credits_line = _label(line, 11, Color(1, 1, 1, 0.8))
	_credits = _panel(self)
	_credits.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_credits.offset_left = 16.0
	_credits.offset_bottom = -40.0
	_credits.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_credits_text = _label(_credits, 12, Color(1, 1, 1, 0.9))
	_credits_text.custom_minimum_size.x = 900.0
	_credits_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credits.visible = false


## The four instruments: [caption, value] each.
func show_flight(title: String, subtitle: String, instruments: Array, progress_text: String, progress: float) -> void:
	_title.text = title
	_subtitle.text = subtitle
	for i in 4:
		_captions[i].text = instruments[i][0]
		_values[i].text = instruments[i][1]
	_progress_text.text = progress_text
	_progress.value = clampf(progress, 0.0, 1.0)


## The post's view of the UAV; an empty state hides the panel.
func show_sight(state: String, detail: String, in_view: bool) -> void:
	_sight_panel.visible = not state.is_empty()
	_sight_state.text = state
	_sight_state.add_theme_color_override("font_color", DANGER if in_view else SAFE)
	_sight_detail.text = detail


func show_status(text: String, recording: String) -> void:
	_strip.text = text
	_record.text = recording
	_record.visible = not recording.is_empty()


func show_conditions(text: String) -> void:
	_conditions.text = text


func add_conditions(conditions: ShowcaseConditions) -> void:
	_conditions_panel = ShowcaseConditionsPanel.new()
	_conditions_panel.visible = false
	add_child(_conditions_panel)
	_conditions_panel.setup(conditions, _flat(Color(PANEL, 0.86), 8, Vector2(14, 10)))
	_conditions_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_conditions_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_conditions_panel.offset_top = 84.0


func toggle_conditions() -> void:
	_conditions_panel.visible = not _conditions_panel.visible


func _process(delta: float) -> void:
	_fill_clock -= delta
	if _conditions_panel and _conditions_panel.visible and _fill_clock <= 0.0:
		_fill_clock = 0.5
		_conditions_panel.fill()


func show_message(text: String) -> void:
	_toast.visible = not text.is_empty()
	if _toast_text.text != text:
		_toast_text.text = text
		_toast.reset_size()


## Lines of "key<tab>what it does"; a line without a tab is the note under them.
func set_help(text: String) -> void:
	for line in text.split("\n"):
		var cells := line.split("\t")
		if cells.size() < 2:
			_help_note.text = line
			continue
		_label(_help_keys, 13, ACCENT).text = cells[0]
		_label(_help_keys, 13).text = cells[1]


func toggle_help() -> void:
	_help.visible = not _help.visible


func set_credits(short: String, full: String) -> void:
	_credits_line.text = short
	_credits_text.text = full


func toggle_credits() -> void:
	_credits.visible = not _credits.visible


func _panel(parent: Control, width := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = width
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", _flat(PANEL, 8, Vector2(14, 9)))
	parent.add_child(p)
	return p


func _column(panel: PanelContainer) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	return v


func _label(parent: Control, font_size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


static func _flat(color: Color, radius: int, margin := Vector2.ZERO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	return s
