extends CanvasLayer

# Reusable, self-contained scorecard overlay for the course and putting green.
# Requires GameManager.completed_holes, round_holes, hole_number,
# get_round_score(), get_round_strokes().

var overlay: ColorRect
var panel: PanelContainer
var heading: Label
var summary: Label
var rows: VBoxContainer


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	overlay.visible = false


func toggle_scorecard() -> void:
	if overlay.visible:
		overlay.visible = false
		var pause_menu := get_parent().get_node_or_null("PauseMenu")
		if pause_menu != null and pause_menu.opened:
			pause_menu.pause_panel.get_node("ScoreButton").grab_focus()
	else:
		refresh_scorecard()
		overlay.visible = true
		panel.find_child("CloseButton", true, false).grab_focus()


func _input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		toggle_scorecard()

func refresh_scorecard() -> void:
	for child in rows.get_children():
		child.queue_free()

	var completed: Dictionary = {}
	var total_par: int = 0
	var total_putts: int = 0
	for result in GameManager.completed_holes:
		var number: int = int(result.get("hole", 0))
		completed[number] = result
		total_par += int(result.get("par", 0))
		total_putts += int(result.get("putts", 0))

	heading.text = "SCORECARD  •  %d HOLES" % GameManager.round_holes
	var score: int = GameManager.get_round_score()
	var score_text: String = "E" if score == 0 else ("+%d" % score if score > 0 else str(score))
	summary.text = "THRU %d   STROKES %d   PUTTS %d   TOTAL %s" % [
		GameManager.completed_holes.size(),
		GameManager.get_round_strokes(),
		total_putts,
		score_text
	]

	_add_row("HOLE", "PAR", "STK", "PUTT", "+/-", true)
	for hole_number in range(1, GameManager.round_holes + 1):
		if completed.has(hole_number):
			var result: Dictionary = completed[hole_number]
			var difference: int = int(result.get("score", 0))
			var difference_text: String = "E" if difference == 0 else ("+%d" % difference if difference > 0 else str(difference))
			_add_row(
				str(hole_number),
				str(result.get("par", "-")),
				str(result.get("strokes", "-")),
				str(result.get("putts", "-")),
				difference_text,
				false
			)
		else:
			_add_row(str(hole_number), "-", "-", "-", "-", false)


func _build_ui() -> void:
	overlay = ColorRect.new()
	overlay.name = "ScorecardOverlay"
	overlay.color = Color(0.01, 0.04, 0.02, 0.78)
	overlay.theme = preload("res://retro_menu_theme.tres")
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#102B1D")
	panel_style.border_color = Color.WHITE
	panel_style.set_border_width_all(2)
	panel_style.anti_aliasing = false
	panel_style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	heading = Label.new()
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color.WHITE)
	heading.add_theme_font_size_override("font_size", 12)
	content.add_child(heading)

	summary = Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_color_override("font_color", Color.WHITE)
	summary.add_theme_font_size_override("font_size", 7)
	content.add_child(summary)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Maximum table height for 18 holes, leaving room for heading/button.
	scroll.custom_minimum_size.y = 400
	content.add_child(scroll)

	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 2)
	scroll.add_child(rows)

	var close_holder := Control.new()
	close_holder.name = "CloseButtonHolder"
	close_holder.custom_minimum_size.y = 36
	content.add_child(close_holder)
	var close_button: Button = preload("res://retro_button.gd").new()
	close_button.name = "CloseButton"
	close_button.text = "CLOSE"
	close_button.custom_minimum_size.y = 36
	close_button.button_down.connect(_play_close_sound)
	close_button.pressed.connect(toggle_scorecard)
	close_holder.add_child(close_button)
	close_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _play_close_sound() -> void:
	# Read the Settings scene template so Inspector sound changes stay shared.
	var settings_template := preload("res://settings.tscn").instantiate()
	var player := settings_template.get_node("BackButtonSound").duplicate() as AudioStreamPlayer
	settings_template.free()
	if player.stream == null:
		player.free()
		return
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _add_row(hole: String, par: String, strokes: String, putts: String, score: String, header: bool) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 22
	line.add_theme_constant_override("separation", 0)
	rows.add_child(line)
	var values: Array[String] = [hole, par, strokes, putts, score]
	var widths: Array[float] = [58.0, 55.0, 55.0, 58.0, 55.0]
	for i in range(values.size()):
		var label := Label.new()
		label.text = values[i]
		label.custom_minimum_size.x = widths[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 9 if header else 10)
		label.add_theme_color_override(
			"font_color",
			Color("#E4D17A") if header else Color.WHITE
		)
		line.add_child(label)
