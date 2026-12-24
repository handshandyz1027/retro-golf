extends CanvasLayer

# Shared course/putting modal. Gameplay nodes retain their process modes.
@export var add_menu_button: bool = false
var overlay: Control
var pause_panel: Panel
var quit_panel: Panel
var resume_button: Button
var cancel_button: Button
var menu_button: Button
var opened: bool = false
var leaving: bool = false
var previous_focus: Control
var click: AudioStreamPlayer

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	click = AudioStreamPlayer.new()
	click.stream = preload("res://Assets/Sounds/bong_001.wav")
	click.volume_db = -7.0
	click.bus = &"SFX"
	add_child(click)
	if add_menu_button:
		menu_button = make_button(null, "MENU", Vector2(264, 12), Vector2(84, 32), open_menu)
		menu_button.name = "MenuButton"
		add_child(menu_button)
		menu_button.button_down.connect(play_open_sound)
	else:
		var course_menu := get_parent().get_node_or_null("GameHUD/MenuButton") as BaseButton
		if course_menu != null:
			course_menu.button_down.connect(play_open_sound)
	overlay = Control.new()
	overlay.name = "PauseOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.theme = preload("res://retro_menu_theme.tres")
	add_child(overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.04, 0.02, 0.65)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	pause_panel = make_panel("PausePanel", Vector2(28, 118), Vector2(304, 404))
	make_label(pause_panel, "PAUSED", 24, 34, 40)
	make_rule(pause_panel, 92)
	resume_button = make_button(pause_panel, "RESUME GAME", Vector2(30, 124), Vector2(244, 44), resume_game)
	resume_button.name = "ResumeButton"
	make_button(pause_panel, "SCORECARD", Vector2(30, 188), Vector2(244, 44), open_scorecard).name = "ScoreButton"
	make_button(pause_panel, "SETTINGS", Vector2(30, 252), Vector2(244, 44), open_settings).name = "SettingsButton"
	make_button(pause_panel, "MAIN MENU", Vector2(30, 316), Vector2(244, 44), confirm_quit).name = "MainMenuButton"
	quit_panel = make_panel("QuitPanel", Vector2(28, 208), Vector2(304, 224))
	make_label(quit_panel, "QUIT CURRENT\nROUND?", 14, 28, 54)
	make_rule(quit_panel, 104)
	cancel_button = make_button(quit_panel, "CANCEL", Vector2(20, 144), Vector2(126, 42), cancel_quit)
	cancel_button.name = "CancelButton"
	make_button(quit_panel, "QUIT", Vector2(158, 144), Vector2(126, 42), quit_round).name = "QuitButton"
	quit_panel.hide()
	overlay.hide()

func make_panel(node_name: String, at: Vector2, dimensions: Vector2) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = at
	panel.size = dimensions
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#102B1D")
	style.border_color = Color.WHITE
	style.set_border_width_all(2)
	style.shadow_color = Color("#05170D")
	style.shadow_size = 2
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = false
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)
	return panel

func make_label(parent: Control, caption: String, font_size: int, top: float, height: float) -> void:
	var label := Label.new()
	label.text = caption
	label.position = Vector2(12, top)
	label.size = Vector2(280, height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)

func make_rule(parent: Control, top: float) -> void:
	var rule := ColorRect.new()
	rule.position = Vector2(30, top)
	rule.size = Vector2(244, 2)
	rule.color = Color("#E4D17A")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func make_button(parent: Control, caption: String, at: Vector2, dimensions: Vector2, action: Callable) -> Button:
	var button: Button = preload("res://retro_button.gd").new()
	button.text = caption
	button.position = at
	button.size = dimensions
	button.theme = preload("res://retro_menu_theme.tres")
	var disabled_style: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate()
	disabled_style.bg_color = Color("#1A2F23")
	disabled_style.border_color = Color("#637969")
	disabled_style.shadow_size = 0
	button.add_theme_stylebox_override("disabled", disabled_style)
	button.add_theme_color_override("font_disabled_color", Color("#8B9E90"))
	if caption == "QUIT":
		button.button_down.connect(play_quit_sound)
	elif caption != "MENU":
		button.button_down.connect(func() -> void: click.play())
	button.pressed.connect(action)
	if parent != null:
		parent.add_child(button)
	return button

func play_quit_sound() -> void:
	# Keep the sound alive when QUIT replaces the current scene.
	var player := $QuitButtonSound.duplicate() as AudioStreamPlayer
	if player.stream == null:
		player.free()
		return
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func play_open_sound() -> void:
	if opened or get_tree().paused or not can_open():
		return
	$PauseOpenSound.play()

func can_open() -> bool:
	var game := get_parent()
	return not leaving and not game.hole_complete and not game.changing_scene

func open_menu() -> void:
	if opened or get_tree().paused or not can_open():
		return
	previous_focus = get_viewport().gui_get_focus_owner()
	opened = true
	pause_panel.show()
	quit_panel.hide()
	overlay.show()
	if menu_button != null:
		menu_button.hide()
	get_tree().paused = true
	resume_button.grab_focus()

func resume_game() -> void:
	if not opened or settings_active() or leaving:
		return
	opened = false
	overlay.hide()
	if menu_button != null:
		menu_button.show()
	get_tree().paused = false
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()

func open_scorecard() -> void:
	if not opened or settings_active() or leaving:
		return
	var scorecard := get_parent().get_node_or_null("ScorecardPopup")
	if scorecard != null:
		scorecard.toggle_scorecard()

func open_settings() -> void:
	if settings_active() or not opened:
		return
	GameManager.open_settings()
	GameManager._settings_overlay.closed.connect(_settings_closed, CONNECT_ONE_SHOT)

func _settings_closed() -> void:
	# Settings restores the already-paused tree; leave the same round untouched.
	call_deferred("_focus_settings_button")

func _focus_settings_button() -> void:
	if opened:
		pause_panel.get_node("SettingsButton").grab_focus()

func settings_active() -> bool:
	return is_instance_valid(GameManager._settings_overlay)

func confirm_quit() -> void:
	if not opened:
		return
	pause_panel.hide()
	quit_panel.show()
	cancel_button.grab_focus()

func cancel_quit() -> void:
	quit_panel.hide()
	pause_panel.show()
	pause_panel.get_node("MainMenuButton").grab_focus()

func quit_round() -> void:
	if leaving or not opened or not quit_panel.visible:
		return
	leaving = true
	# Never save the current unfinished hole or finalize an incomplete round here.
	# Completed-hole lifetime rewards already live in the existing StatsStore.
	# Scene changes detach this menu immediately, so keep the tree reference first.
	var tree: SceneTree = get_tree()
	var result: Error = tree.change_scene_to_file("res://main_menu.tscn")
	if result == OK:
		tree.paused = false
	else:
		leaving = false
		push_error("Unable to open main menu: %s" % error_string(result))

func _input(event: InputEvent) -> void:
	var scorecard := get_parent().get_node_or_null("ScorecardPopup")
	if scorecard != null and scorecard.overlay.visible:
		return
	if settings_active():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not opened:
			open_menu()
		elif quit_panel.visible:
			cancel_quit()
		else:
			resume_game()

func _unhandled_input(_event: InputEvent) -> void:
	if opened:
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(overlay):
		open_menu()
