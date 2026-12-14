class_name Screens
extends RefCounted
## Builds each menu. Main decides what the buttons do.


static func confirm(text: String, yes: String, on_yes: Callable, on_no: Callable) -> Control:
	var column := UiKit.column()
	column.add_child(UiKit.label(text, 26))
	column.add_child(UiKit.button("confirm-cancel-button", "Go back", on_no))
	column.add_child(UiKit.button("confirm-accept-button", yes, on_yes))
	return _wrap(column, 0.6)


static func pause(actions: Dictionary) -> Control:
	var column := UiKit.column()
	column.add_child(UiKit.label("Paused", 44, UiKit.GOLD))
	column.add_child(UiKit.button("pause-resume-button", "Resume", actions.resume))
	column.add_child(UiKit.button("pause-settings-button", "Settings", actions.settings))
	column.add_child(UiKit.button("pause-quit-button", String(actions.get("quit_label", "Save and quit")), actions.quit))
	# The note only makes sense mid-night; the title's Quit leaves the game.
	var note := String(actions.get("quit_note", "You will start this night again."))
	if not note.is_empty():
		column.add_child(UiKit.label(note, 17, UiKit.MUTED))
	return _wrap(column, 0.7)


static func settings(on_change: Callable, on_close: Callable) -> Control:
	var column := UiKit.column(10)
	column.add_child(UiKit.label("Settings", 44, UiKit.GOLD))
	for row: Array in [["volume", "Volume", 0.05], ["sensitivity", "Look sensitivity", 0.1], ["fov", "Field of view", 1.0], ["brightness", "Brightness", 0.1]]:
		column.add_child(_slider(row[0], row[1], row[2], on_change))
	for row: Array in [["fullscreen", "Fullscreen"], ["detailed", "Detailed graphics (from the next night)"], ["reduce_flashing", "Reduce flashing and distortion"], ["gentle", "Gentle Sleep (easier, from your next week)"]]:
		var toggle := CheckButton.new()
		toggle.name = "settings-%s-toggle" % row[0]
		var caption := func(on: bool) -> String: return "%s:  %s" % [row[1], "On" if on else "Off"]
		toggle.text = caption.call(Store.settings[row[0]])
		toggle.button_pressed = Store.settings[row[0]]
		toggle.toggled.connect(func(on: bool) -> void:
			toggle.text = caption.call(on)
			Store.settings[row[0]] = on
			on_change.call())
		column.add_child(toggle)
	# Frame rate limit: a lower cap keeps the GPU (and fans) calm; looks are unchanged.
	var fps_row := HBoxContainer.new()
	fps_row.add_theme_constant_override(&"separation", 18)
	var fps_label := UiKit.label("Frame rate limit", 21, UiKit.PAPER, false)
	fps_label.custom_minimum_size.x = 230
	fps_row.add_child(fps_label)
	var fps := OptionButton.new()
	fps.name = "settings-max_fps-option"
	for choice: int in Store.FPS_CHOICES:
		fps.add_item("Unlimited" if choice == 0 else "%d fps" % choice)
	fps.selected = Store.FPS_CHOICES.find(Store.settings.max_fps)
	fps.custom_minimum_size = Vector2(160, 34)
	fps.item_selected.connect(func(index: int) -> void:
		Store.settings.max_fps = Store.FPS_CHOICES[index]
		on_change.call())
	fps_row.add_child(fps)
	column.add_child(fps_row)
	# The co-op port (G1): unit 4 hosts on it.
	var port_row := HBoxContainer.new()
	port_row.add_theme_constant_override(&"separation", 18)
	var port_label := UiKit.label("Co-op port", 21, UiKit.PAPER, false)
	port_label.custom_minimum_size.x = 230
	port_row.add_child(port_label)
	var port := SpinBox.new()
	port.name = "settings-coop_port-spin"
	port.min_value = 1024
	port.max_value = 65535
	port.step = 1
	port.value = Store.settings.coop_port
	port.custom_minimum_size = Vector2(160, 34)
	port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port.value_changed.connect(func(value: float) -> void:
		Store.settings.coop_port = int(value)
		on_change.call())
	port_row.add_child(port)
	column.add_child(port_row)
	column.add_child(_gap(6))
	var done := UiKit.button("settings-done-button", "Done", on_close)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(done)
	return _wrap(column, 0.8)


## The morning Habits screen (W2). `read_only` is the co-op guest's copy (W3):
## the buys are inert, a note says the host is choosing, and the sleep button
## waits - the next night arrives as the host's NIGHT_START, not a local start.
static func morning(run: RunState, gained: int, on_buy: Callable, on_sleep: Callable, read_only := false) -> Control:
	var column := UiKit.column(16)
	var last := run.night - 1
	column.add_child(UiKit.label("Morning", 50, UiKit.GOLD))
	if gained > 0:
		column.add_child(UiKit.label("You got out. %s night is over.\nThe house will be bigger tonight." % Days.day_name(last), 23))
	var status := "Insight %d" % run.insight + ("  (+%d)" % gained if gained > 0 else "") + "      Lucidity %d" % run.lucidity
	column.add_child(UiKit.label(status, 24, UiKit.GOLD))
	if read_only:
		column.add_child(UiKit.label("Your friend is choosing.", 19, UiKit.MUTED))
	var table := HBoxContainer.new()
	table.alignment = BoxContainer.ALIGNMENT_CENTER
	table.add_theme_constant_override(&"separation", 18)
	for id in run.offers():
		table.add_child(_offer(run, id, on_buy, read_only))
	column.add_child(table)
	var sleep := UiKit.button("morning-sleep-button", "Waiting for your friend" if read_only else "Sleep until %s" % Days.day_name(run.night), on_sleep)
	sleep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sleep.disabled = read_only
	column.add_child(sleep)
	return _wrap(column, 0.5)


static func ending(won: bool, run: RunState, killer: String, actions: Dictionary) -> Control:
	var column := UiKit.column()
	if won:
		column.add_child(UiKit.label("You Wake Up", 60, UiKit.GOLD))
		column.add_child(UiKit.label("Seven of you walked to the door.\nOne of you went through it.\nYou are almost sure it was you.", 25))
	else:
		column.add_child(UiKit.label("Fast Asleep", 60, UiKit.GOLD))
		column.add_child(UiKit.label("%s pulls you down under the balls, and it is quiet." % killer, 25))
	column.add_child(_gap(8))
	column.add_child(UiKit.label("Nights survived  %d\nTime in the house  %s\nTimes caught  %d\nFalls into the pit  %d\nInsight gained  %d" % [
		run.nights_survived(), UiKit.time_text(run.stats.time), run.stats.caught, run.stats.deaths, run.stats.insight], 20, UiKit.MUTED))
	column.add_child(_gap(8))
	if won:
		column.add_child(UiKit.button("ending-insomnia-button", "Go back in (Insomnia)", actions.insomnia))
	else:
		column.add_child(UiKit.button("ending-retry-button", "New Week", actions.start))
	column.add_child(UiKit.button("ending-title-button", "Title", actions.title))
	return _wrap(column, 0.9)


static func message(title_text: String, body: String) -> Control:
	var column := UiKit.column()
	column.add_child(UiKit.label(title_text, 46, UiKit.DANGER))
	column.add_child(UiKit.label(body, 24))
	return _wrap(column, 0.9, false)


static func _offer(run: RunState, id: StringName, on_buy: Callable, read_only := false) -> Control:
	var habit: Dictionary = Habits.CATALOGUE[id]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", UiKit.box(Color(0.09, 0.11, 0.24, 0.95), Color(0.30, 0.34, 0.58), 18))
	card.custom_minimum_size = Vector2(290, 220)
	var column := UiKit.column(10)
	card.add_child(column)
	column.add_child(UiKit.label(habit.name, 25))
	var text := UiKit.label(habit.text, 18, UiKit.MUTED)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(250, 78)
	column.add_child(text)
	var caption := "%d Insight" % habit.cost
	if id in run.bought:
		caption = "Learned"
	elif run.insight < habit.cost:
		caption = "%d Insight (need %d more)" % [habit.cost, habit.cost - run.insight]
	var buy := UiKit.button("morning-buy-%s-button" % id, caption, on_buy.bind(id))
	buy.custom_minimum_size.x = 250
	buy.add_theme_font_size_override(&"font_size", 18)
	# W3: only the host buys; the guest's buttons are inert.
	buy.disabled = read_only or not run.can_buy(id)
	column.add_child(buy)
	return card


static func _slider(key: String, text: String, step: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	var name_label := UiKit.label(text, 21, UiKit.PAPER, false)
	name_label.custom_minimum_size.x = 230
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.name = "settings-%s-slider" % key
	slider.min_value = Store.RANGES[key][0]
	slider.max_value = Store.RANGES[key][1]
	slider.step = step
	slider.value = Store.settings[key]
	slider.custom_minimum_size = Vector2(330, 34)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_text := func(v: float) -> String: return str(int(v)) if key == "fov" else "%d%%" % roundi(v * 100)
	var value := UiKit.label(value_text.call(slider.value), 21, UiKit.MUTED)
	value.custom_minimum_size.x = 76
	row.add_child(value)
	slider.focus_entered.connect(func() -> void: name_label.add_theme_color_override(&"font_color", UiKit.GOLD))
	slider.focus_exited.connect(func() -> void: name_label.add_theme_color_override(&"font_color", UiKit.PAPER))
	slider.value_changed.connect(func(v: float) -> void:
		value.text = value_text.call(v)
		Store.settings[key] = v
		on_change.call())
	return row


static func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


static func _wrap(content: Control, shade: float, panel := true) -> Control:
	var root := ColorRect.new()
	root.color = Color(0.01, 0.015, 0.05, shade)
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	if panel:
		var frame := PanelContainer.new()
		frame.add_child(content)
		centre.add_child(frame)
	else:
		for child in content.find_children("*", "Label", true, false):
			child.add_theme_color_override(&"font_outline_color", Color(UiKit.INK, 0.8))
			child.add_theme_constant_override(&"outline_size", 10)
		for child in content.get_children():
			if child is Button:
				child.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		centre.add_child(content)
	return root
