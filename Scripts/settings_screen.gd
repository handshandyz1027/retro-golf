extends CanvasLayer

signal closed
const FONT = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")
var click: AudioStreamPlayer
var closing: bool = false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	click = AudioStreamPlayer.new()
	click.bus = &"SFX"
	click.stream = preload("res://Assets/Sounds/bong_001.wav")
	click.volume_db = -7.0
	add_child(click)
	var screen := Control.new()
	screen.name = "Screen"
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.theme = make_theme()
	add_child(screen)

	var background := ColorRect.new()
	background.color = Color("#082C1B")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(background)
	var panel := Panel.new()
	panel.position = Vector2(18, 28)
	panel.size = Vector2(324, 584)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", box(Color("#102B1D"), Color.WHITE, 2))
	screen.add_child(panel)

	# A plain title and pixel rules read as a menu heading, not a button.
	var header := add_label(screen, "SETTINGS", Vector2(44, 62), Vector2(272, 34))
	header.name = "SettingsTitle"
	header.add_theme_font_size_override("font_size", 20)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for top in [48.0, 114.0]:
		var rule := ColorRect.new()
		rule.position = Vector2(44, top)
		rule.size = Vector2(272, 2)
		rule.color = Color.WHITE
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(rule)
	var music := add_volume(screen, "MusicVolume", "MUSIC VOLUME", 150, GameManager.music_volume, GameManager.set_music_volume)
	add_volume(screen, "SFXVolume", "SFX VOLUME", 248, GameManager.sfx_volume, GameManager.set_sfx_volume)
	add_toggle(screen, "HapticsToggle", "HAPTICS", 354, GameManager.haptics_enabled, GameManager.set_haptics_enabled)
	add_toggle(screen, "WindToggle", "WIND", 418, GameManager.wind_enabled, GameManager.set_wind_enabled)

	var back: Button = load("res://retro_button.gd").new()
	back.name = "BackButton"
	back.position = Vector2(100, 526)
	back.size = Vector2(160, 44)
	back.text = "BACK"
	back.button_down.connect(play_back_sound)
	back.pressed.connect(close)
	screen.add_child(back)
	music.grab_focus()

func make_theme() -> Theme:
	return load("res://retro_menu_theme.tres")


func box(fill: Color, edge: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(thickness)
	style.anti_aliasing = false
	style.set_content_margin_all(8)
	return style

func add_label(parent: Control, text: String, at: Vector2, dimensions: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dimensions
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func add_volume(parent: Control, node_name: String, caption: String, top: float, initial: float, setter: Callable) -> HSlider:
	add_label(parent, caption, Vector2(44, top), Vector2(220, 22))
	var percent := add_label(parent, "%d%%" % roundi(initial), Vector2(262, top), Vector2(54, 22))
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.name = node_name
	slider.position = Vector2(44, top + 30)
	slider.size = Vector2(272, 36)
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = initial
	slider.focus_mode = Control.FOCUS_ALL
	slider.add_theme_stylebox_override("slider", box(Color("#061B11"), Color("#547F46"), 2))
	slider.add_theme_stylebox_override("grabber_area", box(Color("#65AC4C"), Color("#9DD875"), 1))
	slider.add_theme_stylebox_override("grabber_area_highlight", box(Color("#8CCF65"), Color.WHITE, 1))
	var pixels := Image.create(12, 20, false, Image.FORMAT_RGBA8)
	pixels.fill(Color("#173D27"))
	pixels.fill_rect(Rect2i(2, 2, 8, 16), Color("#F8F5DC"))
	pixels.fill_rect(Rect2i(5, 5, 2, 10), Color("#65AC4C"))
	var knob := ImageTexture.create_from_image(pixels)
	slider.add_theme_icon_override("grabber", knob)
	slider.add_theme_icon_override("grabber_highlight", knob)
	slider.value_changed.connect(func(value: float) -> void:
		percent.text = "%d%%" % roundi(value)
		setter.call(value)
	)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		GameManager.save_settings()
		if node_name == "SFXVolume":
			play_click()
	)
	parent.add_child(slider)
	return slider

func add_toggle(parent: Control, node_name: String, caption: String, top: float, initial: bool, setter: Callable) -> void:
	add_label(parent, caption, Vector2(44, top), Vector2(170, 40))
	var toggle: Button = load("res://retro_button.gd").new()
	toggle.name = node_name
	toggle.position = Vector2(226, top)
	toggle.size = Vector2(90, 40)
	toggle.toggle_mode = true
	toggle.button_pressed = initial
	toggle.text = "ON" if initial else "OFF"
	toggle.button_down.connect(play_click)
	toggle.toggled.connect(func(enabled: bool) -> void:
		setter.call(enabled)
		toggle.text = "ON" if enabled else "OFF"
		GameManager.vibrate(20)
	)
	parent.add_child(toggle)

func play_click() -> void:
	click.play()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		close()

func close() -> void:
	if closing:
		return
	closing = true
	GameManager.save_settings()
	closed.emit()
	queue_free()


func play_back_sound() -> void:
	# Keep button-down feedback alive when its screen closes on release.
	var player := $BackButtonSound.duplicate() as AudioStreamPlayer
	if player.stream == null:
		player.free()
		return
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
