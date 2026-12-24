
extends Control

const GolfCourse = preload("res://Scripts/golf_course.gd")

var changing_scene: bool = false
var scroll_hint := Control.new()


# COURSE SELECTION STARTUP
func _ready() -> void:
	_update_music_button()
	scroll_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scroll_hint)
	scroll_hint.draw.connect(_draw_scroll_hint)
	var bar: VScrollBar = $CourseScroll.get_v_scroll_bar()
	bar.changed.connect(scroll_hint.queue_redraw)
	bar.value_changed.connect(func(_value: float): scroll_hint.queue_redraw())
	# Container-managed course tiles keep their existing selection group and actions.
	for option in $CourseScroll/CourseList.get_children():
		if option is BaseButton:
			var selected: StyleBoxFlat = option.get_theme_stylebox("pressed").duplicate()
			selected.bg_color = Color("#2B603B")
			option.add_theme_stylebox_override("pressed", selected)
			option.add_theme_stylebox_override("hover_pressed", selected)
			if option.has_method("set_course_info"):
				option.set_course_info(
					GameManager.round_holes, GolfCourse.OPENING_HOLE_PAR, GolfCourse.OPENING_HOLE_YARDAGE
				)


func _draw_scroll_hint() -> void:
	var list: ScrollContainer = $CourseScroll
	var bar := list.get_v_scroll_bar()
	var bounds := list.get_rect()
	var x := bounds.end.x + 12.0
	if bar.value > bar.min_value:
		_draw_arrows(Vector2(x, bounds.position.y + 20), -1)
	if bar.value + bar.page < bar.max_value:
		_draw_arrows(Vector2(x, bounds.end.y - 20), 1)


func _draw_arrows(center: Vector2, direction: int) -> void:
	for offset in [-5, 5]:
		for row in range(4):
			var half_width := 7 - (row if direction > 0 else 3 - row) * 2
			var y: float = center.y + offset + row * 2 - 3
			var strip := Rect2(center.x - half_width, y, half_width * 2, 2)
			scroll_hint.draw_rect(Rect2(strip.position + Vector2.DOWN * 2, strip.size), Color("#102219"))
			scroll_hint.draw_rect(strip, Color.WHITE)


# MUSIC BUTTON APPEARANCE
func _update_music_button() -> void:
	if not has_node("MusicToggleButton"):
		return

	var music_off: bool = GameManager.music_muted
	$MusicToggleButton.set_pressed_no_signal(music_off)
	$MusicToggleButton.tooltip_text = "Music OFF" if music_off else "Music ON"
	$MusicToggleButton.queue_redraw()


# MUSIC ON / OFF
func _on_music_toggle_button_toggled(toggled_on: bool) -> void:
	GameManager.music_muted = toggled_on
	MusicManager.stream_paused = GameManager.music_muted

	if not toggled_on and not MusicManager.playing:
		MusicManager.play()

	_update_music_button()


# BACK BUTTON
func _on_back_button_pressed() -> void:
	if changing_scene:
		return

	changing_scene = true

	get_tree().change_scene_to_file("res://main_menu.tscn")


# PLAY COURSE
# Starts the round from the button-down handler after playing its sound
func _on_play_course_button_pressed() -> void:
	if changing_scene:
		return

	changing_scene = true

	# Stop menu music when gameplay starts
	MusicManager.stop()

	# Start the selected round
	var selected_holes: int = GameManager.round_holes
	GameManager.start_new_round(selected_holes)

	# Open the golf course
	get_tree().change_scene_to_file("res://golf_course.tscn")


# PLAY COURSE SOUND
# Plays immediately when the button is pushed down
func _on_play_course_button_button_down() -> void:
	if changing_scene:
		return

	if has_node("PlaySound"):
		_play_sound_after_scene_change($PlaySound)


# BACK BUTTON SOUND / ACTION
func _on_back_button_button_down() -> void:
	if changing_scene:
		return
	if has_node("BackSound"):
		_play_sound_after_scene_change($BackSound)


# SOUND PLAYER
# Allows sounds to finish after switching scenes
func _play_sound_after_scene_change(source: AudioStreamPlayer) -> void:
	if source.stream == null:
		return

	var player: AudioStreamPlayer = AudioStreamPlayer.new()

	player.stream = source.stream
	player.volume_db = source.volume_db
	player.bus = source.bus

	get_tree().root.add_child(player)

	player.finished.connect(player.queue_free)
	player.play()


# MUSIC TOGGLE SOUND
func _on_music_toggle_button_button_down() -> void:
	if has_node("MusicToggleSound"):
		$MusicToggleSound.play()


# COURSE SELECTION SOUND
func _on_course_selected() -> void:
	if changing_scene:
		return

	if has_node("CourseSelectSound"):
		if $CourseSelectSound.stream != null:
			$CourseSelectSound.play()


# LAKESIDE LINKS
func _on_lakeside_links_button_pressed() -> void:
	pass
