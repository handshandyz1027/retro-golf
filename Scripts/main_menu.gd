
extends Control

@onready var music_toggle_button: Button = $MusicToggleButton
@onready var new_round_sound: AudioStreamPlayer = $NewRoundSound



# MAIN MENU STARTUP
func _ready() -> void:
	# Highlight only the selected round length; keep the existing button group.
	for option in [$NineHolesButton, $EighteenHolesButton]:
		var selected: StyleBoxFlat = option.get_theme_stylebox("pressed").duplicate()
		selected.bg_color = Color("#2B603B")
		option.add_theme_stylebox_override("pressed", selected)
		option.add_theme_stylebox_override("hover_pressed", selected)

	if GameManager.round_holes == 18:
		$EighteenHolesButton.set_pressed_no_signal(true)
	else:
		GameManager.round_holes = 9
		$NineHolesButton.set_pressed_no_signal(true)

	_sync_menu_music()
	_update_music_button()
	$SettingsButton.pressed.connect(GameManager.open_settings)
	$StatsButton.pressed.connect(_open_stats)


# MUSIC MANAGEMENT
func _sync_menu_music() -> void:
	if GameManager.music_muted:
		MusicManager.stream_paused = true
	else:
		MusicManager.stream_paused = GameManager.music_muted

		if not MusicManager.playing:
			MusicManager.play()


# NEW ROUND
func _on_new_round_button_pressed() -> void:
	get_tree().change_scene_to_file("res://course_selection.tscn")


# 9 HOLES
func _on_nine_holes_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		GameManager.round_holes = 9


# 18 HOLES
func _on_eighteen_holes_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		GameManager.round_holes = 18


# REGULAR BUTTON CLICK SOUND
func _play_button_click() -> void:
	$ButtonClickSound.play()


# NEW ROUND SPECIAL SOUND
func _on_new_round_button_button_down() -> void:
	new_round_sound.play()


# 9 HOLES CLICK SOUND
func _on_nine_holes_button_pressed() -> void:
	_play_button_click()


# 18 HOLES CLICK SOUND
func _on_eighteen_holes_button_pressed() -> void:
	_play_button_click()


func _open_stats() -> void:
	get_tree().change_scene_to_file("res://stats.tscn")


# STATS CLICK SOUND
func _on_stats_button_button_down() -> void:
	_play_button_click()


# SETTINGS CLICK SOUND
func _on_settings_button_button_down() -> void:
	_play_button_click()


# MUSIC BUTTON APPEARANCE
func _update_music_button() -> void:
	var music_off: bool = GameManager.music_muted

	music_toggle_button.set_pressed_no_signal(music_off)

	music_toggle_button.text = ""
	music_toggle_button.tooltip_text = "Music OFF" if music_off else "Music ON"
	music_toggle_button.queue_redraw()


# MUSIC ON / OFF
func _on_music_toggle_button_toggled(toggled_on: bool) -> void:
	GameManager.music_muted = toggled_on

	if toggled_on:
		# Pause music without losing its position
		MusicManager.stream_paused = true
	else:
		# Resume music from where it stopped
		MusicManager.stream_paused = GameManager.music_muted

		# Restart only if audio was fully stopped
		if not MusicManager.playing:
			MusicManager.play()

	_update_music_button()


# 9 HOLES SELECTION SOUND
func _on_nine_holes_button_button_down() -> void:
	$HoleSelect.play()


# 18 HOLES SELECTION SOUND
func _on_eighteen_holes_button_button_down() -> void:
	$HoleSelect.play()


# MUSIC TOGGLE SOUND
func _on_music_toggle_button_button_down() -> void:
	$MusicToggleSound.play()
