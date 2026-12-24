
extends Node2D

const HoleMessages = preload("res://Scripts/hole_complete_messages.gd")
const SLOPE_COLUMNS: int = 5
const SLOPE_ROWS: int = 5
const SLOPE_AREA := Rect2(0, 240, 360, 309)

@onready var score_label: Label = $ScoreUI/ScoreLabel
@onready var putting_ball: Node2D = $PuttingBall
var putt_button_sound: AudioStreamPlayer
var distance_label: Label

@export_group("Random Green Slopes")
@export var maximum_side_slope: float = 90.0
@export var maximum_uphill_downhill_slope: float = 70.0

var green_side_slope: float = 0.0
var green_vertical_slope: float = 0.0
var slope_zones: Array[Vector2] = []

var popup_layer: CanvasLayer
var popup_panel: PanelContainer
var popup_title: Label
var popup_result: Label
var popup_message: Label
var popup_stats: Label
var popup_putts: Label
var next_hole_button: Button

var hole_complete: bool = false
var changing_scene: bool = false


# PUTTING GREEN STARTUP
func _ready() -> void:
	MusicManager.stop()
	putt_button_sound = AudioStreamPlayer.new()
	putt_button_sound.name = "PuttButtonSound"
	putt_button_sound.stream = preload("res://Assets/Sounds/bong_001.wav")
	add_child(putt_button_sound)
	$PuttButton.button_down.connect(_on_putt_button_button_down)
	distance_label = Label.new()
	distance_label.position = Vector2(12, 12)
	distance_label.add_theme_font_size_override("font_size", 16)
	distance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$PuttingUI.add_child(distance_label)

	putting_ball.putt_holed.connect(show_score_popup)

	build_hole_complete_popup()
	score_label.visible = false

	generate_slopes()


func generate_slopes() -> void:
	# A broad tilt, two shallow rolls, and a shared cross-slope shape the whole green.
	var limits := Vector2(maximum_side_slope, maximum_uphill_downhill_slope)
	var tilt := Vector2(randf_range(-0.68, 0.68), randf_range(-0.68, 0.68))
	var roll_phase := Vector2(randf_range(0.0, TAU), randf_range(0.0, TAU))
	var cross_slope: float = randf_range(-0.12, 0.12)
	green_side_slope = tilt.x * limits.x
	green_vertical_slope = tilt.y * limits.y

	slope_zones.clear()
	for row in range(SLOPE_ROWS):
		var y: float = remap(row, 0, SLOPE_ROWS - 1, -1.0, 1.0)
		for column in range(SLOPE_COLUMNS):
			var x: float = remap(column, 0, SLOPE_COLUMNS - 1, -1.0, 1.0)
			var roll := Vector2(sin(x * PI * 0.5 + roll_phase.x), sin(y * PI * 0.5 + roll_phase.y))
			var slope: Vector2 = tilt + roll * 0.20 + Vector2(y, x) * cross_slope
			slope_zones.append(slope * limits)


func _process(_delta: float) -> void:
	if distance_label == null:
		return
	var units: float = maxf(putting_ball.ground_units_per_foot, 0.001)
	var feet: float = putting_ball.ground_position.distance_to(putting_ball.cup_ground_position) / units
	distance_label.text = "TO CUP: %.1f FT" % feet
	var aim: Node2D = $PuttingAim
	if aim.has_target:
		var target: Vector2 = putting_ball.screen_to_ground(aim.aim_position)
		var aimed_feet: float = putting_ball.ground_position.distance_to(target) / units
		distance_label.text += "\nAIM: %.1f FT" % aimed_feet


# GET GREEN SLOPE
func get_slope_at(screen_position: Vector2) -> Vector2:
	if slope_zones.size() != SLOPE_COLUMNS * SLOPE_ROWS:
		return Vector2(green_side_slope, green_vertical_slope)

	var normalized: Vector2 = (screen_position - SLOPE_AREA.position) / SLOPE_AREA.size
	var column: float = clampf(normalized.x * SLOPE_COLUMNS - 0.5, 0.0, SLOPE_COLUMNS - 1)
	var row: float = clampf(normalized.y * SLOPE_ROWS - 0.5, 0.0, SLOPE_ROWS - 1)
	var left: int = floori(column)
	var top: int = floori(row)
	var right: int = mini(left + 1, SLOPE_COLUMNS - 1)
	var bottom: int = mini(top + 1, SLOPE_ROWS - 1)
	var horizontal: float = smoothstep(0.0, 1.0, column - left)
	var vertical: float = smoothstep(0.0, 1.0, row - top)
	var upper: Vector2 = slope_zones[top * SLOPE_COLUMNS + left].lerp(
		slope_zones[top * SLOPE_COLUMNS + right], horizontal
	)
	var lower: Vector2 = slope_zones[bottom * SLOPE_COLUMNS + left].lerp(
		slope_zones[bottom * SLOPE_COLUMNS + right], horizontal
	)
	return upper.lerp(lower, vertical)


# Match the course button click when starting the meter; strike audio stays on contact.
func _on_putt_button_button_down() -> void:
	if hole_complete or changing_scene:
		return
	if putting_ball.is_rolling or putting_ball.ball_in_cup:
		return
	if $PuttingUI/PuttingPowerMeter.stage == 0:
		putt_button_sound.play()


# PUTT BUTTON
func _on_putt_button_pressed() -> void:
	if hole_complete or changing_scene:
		return

	$PuttingUI/PuttingPowerMeter.advance_meter()


# BUILD HOLE COMPLETION POPUP
func build_hole_complete_popup() -> void:
	popup_layer = CanvasLayer.new()
	popup_layer.layer = 20
	add_child(popup_layer)

	var overlay: Control = Control.new()
	overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	popup_layer.add_child(overlay)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.04, 0.10, 0.06, 0.52)
	dim.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)

	popup_panel = PanelContainer.new()
	popup_panel.position = Vector2(25, 190)
	popup_panel.size = Vector2(310, 0)
	popup_panel.custom_minimum_size = Vector2(310, 0)
	overlay.add_child(popup_panel)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("#18251B")
	style.border_color = Color.WHITE
	style.set_border_width_all(3)
	style.set_content_margin_all(15)

	popup_panel.add_theme_stylebox_override(
		"panel", style
	)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	popup_panel.add_child(stack)

	popup_title = make_popup_label(
		stack,
		"HOLE COMPLETE",
		19,
		Color("#B4DF7D")
	)

	popup_result = make_popup_label(
		stack,
		"BIRDIE!",
		27,
		Color.WHITE
	)

	popup_message = make_popup_label(
		stack,
		"NICE SHOOTING!",
		15,
		Color("#F2D77B")
	)

	popup_stats = make_popup_label(
		stack,
		"PAR 4 | STROKES 3 | -1",
		13,
		Color.WHITE
	)

	popup_putts = make_popup_label(
		stack,
		"1 PUTT",
		14,
		Color("#B4DF7D")
	)

	popup_putts.hide()

	# Keep the container from resetting the button's press displacement.
	var next_hole_holder := Control.new()
	next_hole_holder.name = "NextHoleButtonHolder"
	next_hole_holder.custom_minimum_size = Vector2(260, 44)
	stack.add_child(next_hole_holder)
	next_hole_button = preload("res://retro_button.gd").new()
	next_hole_button.name = "NextHoleButton"
	next_hole_button.theme = preload("res://retro_menu_theme.tres")
	next_hole_button.text = "NEXT HOLE >"
	next_hole_button.custom_minimum_size = Vector2(260, 44)
	next_hole_button.button_down.connect(_play_next_hole_sound)
	next_hole_button.pressed.connect(go_to_next_hole)
	next_hole_holder.add_child(next_hole_button)
	next_hole_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	popup_layer.visible = false


# CREATE POPUP TEXT
func make_popup_label(
	parent: VBoxContainer,
	value: String,
	font_size: int,
	color: Color
) -> Label:

	var label: Label = Label.new()

	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", preload("res://Assets/Fonts/PressStart2P-Regular.ttf"))
	label.add_theme_font_size_override(
		"font_size", roundi(font_size * 0.7)
	)

	label.add_theme_color_override(
		"font_color", color
	)

	parent.add_child(label)
	return label


# BALL ENTERED THE CUP
func show_score_popup() -> void:
	if hole_complete or changing_scene:
		return

	hole_complete = true

	# Save completed hole once.
	GameManager.save_completed_hole(GameManager.hole_number == 9)
	if GameManager.hole_number in [9, 18]:
		var celebration := preload("res://Scripts/front_nine.gd").new()
		celebration.continued.connect(go_to_next_hole)
		celebration.finished.connect(return_to_main_menu)
		add_child(celebration)
		return

	var score_name: String = GameManager.get_score_name()

	var difference: int = (
		GameManager.total_strokes - GameManager.hole_par
	)

	var score_text: String = str(difference)

	if difference > 0:
		score_text = "+" + score_text

	popup_title.text = (
		"HOLE %d COMPLETE" % GameManager.hole_number
	)

	popup_result.text = score_name

	popup_message.text = (
		HoleMessages.select_message(GameManager.total_strokes, GameManager.hole_par, GameManager.putt_count, true)
	)

	popup_stats.text = (
		"PAR %d | STROKES %d | %s"
		% [
			GameManager.hole_par,
			GameManager.total_strokes,
			score_text
		]
	)

	popup_putts.hide()

	popup_layer.visible = true

	print("====================")
	print("HOLE COMPLETED: ", score_name)
	print("HOLE NUMBER: ", GameManager.hole_number)
	print("ROUND HOLES: ", GameManager.round_holes)
	print("STROKES: ", GameManager.total_strokes)
	print("PUTTS: ", GameManager.putt_count)
	print("====================")

	if GameManager.is_final_hole():
		show_round_complete()


# CONGRATULATORY MESSAGES

# FUNNY PUTTING MESSAGES



# ADVANCE TO NEXT HOLE
func _play_next_hole_sound() -> void:
	# Use the same click as HIT, with playback surviving the scene transition.
	var player := AudioStreamPlayer.new()
	player.stream = preload("res://Assets/Sounds/bong_001.wav")
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func go_to_next_hole() -> void:
	if not hole_complete or changing_scene:
		return

	if GameManager.is_final_hole():
		show_round_complete()
		return

	changing_scene = true
	next_hole_button.disabled = true

	# Hole was already saved in show_score_popup().
	GameManager.advance_to_next_hole()

	print("STARTING HOLE: ", GameManager.hole_number)
	print("ROUND SCORE: ", GameManager.get_round_score())

	get_tree().change_scene_to_file(
		"res://golf_course.tscn"
	)


# ROUND COMPLETE
func show_round_complete() -> void:
	popup_putts.show()
	var total_score: int = GameManager.get_round_score()

	var score_text: String = "E"

	if total_score > 0:
		score_text = "+" + str(total_score)
	elif total_score < 0:
		score_text = str(total_score)

	popup_title.text = "ROUND COMPLETE!"
	popup_result.text = "FINAL SCORE: " + score_text

	if total_score < 0:
		popup_message.text = "GREAT ROUND!"
	elif total_score == 0:
		popup_message.text = "NICE ROUND!"
	else:
		popup_message.text = "BETTER LUCK NEXT TIME!"

	popup_stats.text = (
		"PAR %d | STROKES %d"
		% [
			GameManager.get_round_par(),
			GameManager.get_round_strokes()
		]
	)

	popup_putts.text = (
		"TOTAL PUTTS: %d"
		% GameManager.get_round_putts()
	)

	next_hole_button.text = "MAIN MENU"
	next_hole_button.disabled = false

	if next_hole_button.pressed.is_connected(
		go_to_next_hole
	):
		next_hole_button.pressed.disconnect(
			go_to_next_hole
		)

	if not next_hole_button.pressed.is_connected(
		return_to_main_menu
	):
		next_hole_button.pressed.connect(
			return_to_main_menu
		)

	popup_layer.visible = true

	print("ROUND COMPLETE!")
	print("TOTAL STROKES: ", GameManager.get_round_strokes())
	print("TOTAL PUTTS: ", GameManager.get_round_putts())
	print("FINAL SCORE: ", score_text)


# RETURN TO MAIN MENU
func return_to_main_menu() -> void:
	if changing_scene:
		return

	changing_scene = true

	get_tree().change_scene_to_file(
		"res://main_menu.tscn"
	)
