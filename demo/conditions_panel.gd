class_name ShowcaseConditionsPanel
extends PanelContainer
## Date, time and weather controls (key T). No control but the date fields takes the keyboard, so the demo's keys keep
## working while it is open.

var conditions: ShowcaseConditions
var _day: SpinBox
var _month: SpinBox
var _year: SpinBox
var _slider: HSlider
var _clock: Label
var _sun: Label
var _choice: OptionButton
var _summary: Label
var _origin: Label
var _filling := false


func setup(shown: ShowcaseConditions, style: StyleBox) -> void:
	conditions = shown
	custom_minimum_size.x = 372.0
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var date := HBoxContainer.new()
	box.add_child(date)
	_day = _spin(date, 1, 31)
	_month = _spin(date, 1, 12)
	_year = _spin(date, 1950, 2050)
	var now := Button.new()
	now.text = "Now"
	now.focus_mode = Control.FOCUS_NONE
	now.pressed.connect(conditions.set_now)
	date.add_child(now)

	var hours := HBoxContainer.new()
	box.add_child(hours)
	_clock = _label(hours, 20, Color.WHITE)
	_clock.custom_minimum_size.x = 64.0
	_slider = HSlider.new()
	_slider.max_value = 1439.0
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.value_changed.connect(func(_v: float) -> void: _take())
	hours.add_child(_slider)
	_sun = _label(box, 12, ShowcaseHud.MUTED)

	var row := HBoxContainer.new()
	box.add_child(row)
	_label(row, 13, Color.WHITE).text = "Weather"
	_choice = OptionButton.new()
	_choice.focus_mode = Control.FOCUS_NONE
	_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice.add_item("Real: report or forecast (internet)")
	for name: String in ShowcaseWeather.PRESETS:
		_choice.add_item(name)
	_choice.item_selected.connect(func(i: int) -> void:
			conditions.set_source(ShowcaseConditions.LIVE if i == 0 else _choice.get_item_text(i)))
	row.add_child(_choice)
	_summary = _label(box, 13, Color.WHITE)
	_origin = _label(box, 11, ShowcaseHud.MUTED)
	for l: Label in [_summary, _origin]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 340.0
	conditions.changed.connect(fill)
	conditions.service.updated.connect(fill)
	visibility_changed.connect(fill)


## Shows the present state; the clock runs, so showcase.gd calls it regularly while the panel is open.
func fill() -> void:
	if not visible or _day.get_line_edit().has_focus() or _month.get_line_edit().has_focus() \
			or _year.get_line_edit().has_focus():
		return
	_filling = true
	var t := conditions.local_datetime()
	_day.max_value = ShowcaseConditions.days_in_month(t.year, t.month)
	_day.value = t.day
	_month.value = t.month
	_year.value = t.year
	_slider.value = t.hour * 60 + t.minute
	_filling = false
	_clock.text = "%02d:%02d" % [t.hour, t.minute]
	var midnight: float = conditions.time - (t.hour * 3600 + t.minute * 60 + t.second)
	var day := ShowcaseSunMoon.rise_set(midnight, conditions.latitude, conditions.longitude)
	_sun.text = "Local time (UTC+3)   sun %.0f°   rises %s, sets %s   moon %.0f %%" % [conditions.sun_elevation,
			_hhmm(day.x), _hhmm(day.y), 100.0 * ShowcaseSunMoon.moon_phase(conditions.time)]
	if conditions.source == ShowcaseConditions.LIVE:
		_choice.select(0)
	else:
		_choice.select(ShowcaseWeather.PRESETS.keys().find(conditions.source) + 1
				if conditions.source in ShowcaseWeather.PRESETS else -1)
	_summary.text = conditions.weather.summary()
	_origin.text = conditions.origin


func _take() -> void:
	if _filling:
		return
	var month := int(_month.value)
	var year := int(_year.value)
	var day := mini(int(_day.value), ShowcaseConditions.days_in_month(year, month))
	var minutes := int(_slider.value)
	conditions.set_time(ShowcaseConditions.from_local("%04d-%02d-%02dT%02d:%02d" % [year, month, day, minutes / 60,
			minutes % 60]))


func _spin(parent: Control, low: int, high: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = low
	s.max_value = high
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(_v: float) -> void:
			_take()
			s.get_line_edit().release_focus())
	s.get_line_edit().text_submitted.connect(func(_t: String) -> void: s.get_line_edit().release_focus())
	parent.add_child(s)
	return s


func _label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


static func _hhmm(seconds: float) -> String:
	return "--:--" if is_nan(seconds) else "%02d:%02d" % [int(seconds) / 3600, int(seconds) / 60 % 60]
