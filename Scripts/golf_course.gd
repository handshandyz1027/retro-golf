
extends Node2D

const HoleMessages = preload("res://Scripts/hole_complete_messages.gd")
const OPENING_HOLE_LAYOUT := preload("res://lakeside_links_hole_1.tscn")
const PINE_BEND_LAYOUT := preload("res://lakeside_links_hole_2.tscn")
const COVE_CARRY_LAYOUT := preload("res://lakeside_links_hole_3.tscn")
const HERON_POINT_LAYOUT := preload("res://lakeside_links_hole_4.tscn")
const STAGGERED_PINES_LAYOUT := preload("res://lakeside_links_hole_5.tscn")
const STONE_FORD_LAYOUT := preload("res://lakeside_links_hole_6.tscn")
const PLANTATION_PALMS_LAYOUT := preload("res://lakeside_links_hole_7.tscn")
const PALM_BEND_LAYOUT := preload("res://lakeside_links_hole_8.tscn")
const CLUBHOUSE_FINISH_LAYOUT := preload("res://lakeside_links_hole_9.tscn")
const BACK_NINE := {
	10: [preload("res://lakeside_links_hole_10.tscn"), 4, 410.0],
	11: [preload("res://lakeside_links_hole_11.tscn"), 4, 430.0],
	12: [preload("res://lakeside_links_hole_12.tscn"), 3, 155.0],
	13: [preload("res://lakeside_links_hole_13.tscn"), 5, 535.0],
	14: [preload("res://lakeside_links_hole_14.tscn"), 4, 375.0],
	15: [preload("res://lakeside_links_hole_15.tscn"), 4, 425.0],
	16: [preload("res://lakeside_links_hole_16.tscn"), 3, 145.0],
	17: [preload("res://lakeside_links_hole_17.tscn"), 4, 415.0],
	18: [preload("res://lakeside_links_hole_18.tscn"), 5, 550.0],
}
const OPENING_HOLE_PAR: int = 4
const OPENING_HOLE_YARDAGE: float = 470.0

@export_group("Putting Transition")
@export var green_center: Vector2 = Vector2(180, 145)
@export var green_radius: float = 65.0

@export_group("Hole Information")
@export var hole_yardage: float = 520.0
@export var tee_position: Vector2 = Vector2(180, 542)
@export var cup_position: Vector2 = Vector2(180, 125)

@export_group("Hole Scoring")
@export var hole_par: int = 4

@onready var golf_ball: Node2D = $GolfBall
@onready var penalty_label: Label = $PenaltyUI/PenaltyLabel
@onready var score_label: Label = $ScoreUI/ScoreLabel
@onready var yardage_label: Label = $GameHUD/DistanceToPin/YardageLabel
@onready var aim_system: Node2D = $AimSystem
@onready var hit_button_sound: AudioStreamPlayer = $HitButtonSound
@onready var shot_meters: Control = $ShotUI/ShotMeters


var hole_complete: bool = false
var changing_scene: bool = false

var popup_layer: CanvasLayer
var popup_title: Label
var popup_result: Label
var popup_message: Label
var popup_stats: Label
var popup_putts: Label
var next_hole_button: Button


func _ready() -> void:
	if GameManager.hole_number == 1:
		load_hole_layout(OPENING_HOLE_LAYOUT, OPENING_HOLE_PAR, OPENING_HOLE_YARDAGE)
	elif GameManager.hole_number == 2:
		load_hole_layout(PINE_BEND_LAYOUT, 4, 415.0)
	elif GameManager.hole_number == 3:
		load_hole_layout(COVE_CARRY_LAYOUT, 3, 165.0)
	elif GameManager.hole_number == 4:
		load_hole_layout(HERON_POINT_LAYOUT, 5, 525.0)
	elif GameManager.hole_number == 5:
		load_hole_layout(STAGGERED_PINES_LAYOUT, 4, 380.0)
	elif GameManager.hole_number == 6:
		load_hole_layout(STONE_FORD_LAYOUT, 4, 435.0)
	elif GameManager.hole_number == 7:
		load_hole_layout(PLANTATION_PALMS_LAYOUT, 3, 188.0)
	elif GameManager.hole_number == 8:
		load_hole_layout(PALM_BEND_LAYOUT, 4, 415.0)
	elif GameManager.hole_number == 9:
		load_hole_layout(CLUBHOUSE_FINISH_LAYOUT, 5, 540.0)
	elif BACK_NINE.has(GameManager.hole_number):
		var entry: Array = BACK_NINE[GameManager.hole_number]
		load_hole_layout(entry[0], entry[1], entry[2])

	MusicManager.stop()
	$GameHUD/HoleInfo/HoleParLabel.text = "HOLE %d\nPAR %d" % [GameManager.hole_number, hole_par]

	_connect_hit_button_down(self)

	GameManager.hole_par = hole_par

	if hole_yardage <= 0.0 or tee_position.is_equal_approx(cup_position):
		push_error("Set valid tee, cup, and hole yardage values in GolfCourse Inspector.")
		return

	# All distances are measured in the same global coordinate space.
	# This remains correct even if the ball or course has a parent transform.
	var tee_global: Vector2 = to_global(tee_position)
	var cup_global: Vector2 = to_global(cup_position)
	var pixels_per_yard: float = tee_global.distance_to(cup_global) / hole_yardage
	aim_system.pixels_per_yard = pixels_per_yard
	print("COURSE SETUP | TEE: ", tee_position, " | CUP: ", cup_position,
		" | YARDS: ", hole_yardage, " | PIXELS/YARD: ", pixels_per_yard)
	golf_ball.position = tee_position
	golf_ball.ball_position = tee_position

	golf_ball.shot_finished.connect(check_for_putting)
	golf_ball.ball_holed.connect(on_ball_holed)
	golf_ball.penalty_requested.connect(on_penalty_requested)

	$ShotUI/ShotResultLabel.visible = false
	score_label.visible = false

	build_hole_complete_popup()


func load_hole_layout(scene: PackedScene, par_value: int, yards: float) -> void:
	var previous: Node2D = $CourseGraphics
	var layout_index: int = previous.get_index()
	var layout: Node2D = scene.instantiate()
	remove_child(previous)
	previous.queue_free()
	add_child(layout)
	move_child(layout, layout_index)
	hole_par = par_value
	hole_yardage = yards
	tee_position = layout.get_node("Tee").position
	cup_position = layout.get_node("Cup").position


# CONNECT SOUND TO THE EXISTING HIT BUTTON
func _connect_hit_button_down(node: Node) -> bool:
	if node is BaseButton:
		for connection in node.get_signal_connection_list("pressed"):
			if connection["callable"] == Callable(self, "_on_hit_button_pressed"):
				if not node.button_down.is_connected(_on_hit_button_button_down):
					node.button_down.connect(_on_hit_button_button_down)
				return true

	for child in node.get_children():
		if _connect_hit_button_down(child):
			return true

	return false


# CHECK WHETHER BALL SHOULD ENTER PUTTING
func check_for_putting() -> void:
	if hole_complete or changing_scene:
		return

	if golf_ball.is_holed:
		return

	if golf_ball.is_flying or golf_ball.is_moving or golf_ball.bounce_number > 0:
		return

	var surface: String = $CourseGraphics.get_surface_at(
		golf_ball.position
	)

	print("PUTTING CHECK")
	print("BALL POSITION: ", golf_ball.position)
	print("SURFACE: ", surface)

	if surface != "green":
		print("BALL NOT ON GREEN - CONTINUE PLAYING")
		return

	changing_scene = true

	# Transfer actual course coordinates and the same yardage calibration used by aiming.
	GameManager.putting_edge_fraction = $CourseGraphics.get_green_edge_fraction(
		cup_position, golf_ball.position
	)
	GameManager.putting_start_position = golf_ball.global_position
	GameManager.putting_cup_position = to_global(cup_position)
	GameManager.putting_pixels_per_yard = maxf(float(aim_system.pixels_per_yard), 0.001)
	GameManager.putting_distance_feet = (
		golf_ball.global_position.distance_to(GameManager.putting_cup_position)
		/ GameManager.putting_pixels_per_yard * 3.0
	)

	print("BALL ON GREEN - START PUTTING")
	print("PUTT DISTANCE: ", GameManager.putting_distance_feet)

	get_tree().call_deferred(
		"change_scene_to_file",
		"res://putting_green.tscn"
	)


# BALL HOLED DIRECTLY FROM COURSE
func on_ball_holed() -> void:
	if hole_complete or changing_scene:
		return

	GameManager.hole_par = hole_par
	golf_ball.visible = false

	show_score_popup()


# BUILD HOLE COMPLETE POPUP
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

	var popup_panel: PanelContainer = PanelContainer.new()
	popup_panel.position = Vector2(25, 190)
	popup_panel.custom_minimum_size = Vector2(310, 0)
	popup_panel.size = Vector2(310, 0)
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
		stack, "HOLE COMPLETE", 19, Color("#B4DF7D")
	)

	popup_result = make_popup_label(
		stack, "BIRDIE!", 27, Color.WHITE
	)

	popup_message = make_popup_label(
		stack, "NICE SHOOTING!", 15, Color("#F2D77B")
	)

	popup_stats = make_popup_label(
		stack, "PAR 4 | STROKES 3 | -1", 13, Color.WHITE
	)

	popup_putts = make_popup_label(
		stack, "NO PUTTS NEEDED!", 14, Color("#B4DF7D")
	)

	popup_putts.hide()

	next_hole_button = Button.new()
	next_hole_button.text = "NEXT HOLE >"
	next_hole_button.custom_minimum_size = Vector2(260, 44)

	next_hole_button.add_theme_font_size_override(
		"font_size", 19
	)

	var button_style: StyleBoxFlat = StyleBoxFlat.new()
	button_style.bg_color = Color("#8CC56C")
	button_style.set_content_margin_all(6)

	next_hole_button.add_theme_stylebox_override(
		"normal", button_style
	)

	var hover_style: StyleBoxFlat = button_style.duplicate()
	hover_style.bg_color = Color("#B4DF7D")

	next_hole_button.add_theme_stylebox_override(
		"hover", hover_style
	)

	next_hole_button.add_theme_color_override(
		"font_color", Color("#18251B")
	)

	next_hole_button.add_theme_color_override(
		"font_hover_color", Color("#18251B")
	)

	next_hole_button.pressed.connect(go_to_next_hole)
	stack.add_child(next_hole_button)

	popup_layer.visible = false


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


# SHOW HOLE COMPLETION
func show_score_popup() -> void:
	if hole_complete:
		return

	hole_complete = true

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
		HoleMessages.select_message(GameManager.total_strokes, GameManager.hole_par, GameManager.putt_count, false)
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

	print("HOLE COMPLETED: ", score_name)
	print("STROKES: ", GameManager.total_strokes)
	print("PUTTS: ", GameManager.putt_count)

	if GameManager.is_final_hole():
		show_round_complete()



# NEXT HOLE
func go_to_next_hole() -> void:
	if changing_scene or not hole_complete:
		return

	if GameManager.is_final_hole():
		show_round_complete()
		return

	changing_scene = true

	if not GameManager.advance_to_next_hole():
		changing_scene = false
		show_round_complete()
		return

	print("STARTING HOLE: ", GameManager.hole_number)
	print("ROUND SCORE: ", GameManager.get_round_score())

	get_tree().change_scene_to_file(
		"res://golf_course.tscn"
	)


# FINAL ROUND RESULTS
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
		"TOTAL PUTTS: %d" % GameManager.get_round_putts()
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
	print("FINAL SCORE: ", score_text)


func return_to_main_menu() -> void:
	if changing_scene:
		return

	changing_scene = true

	get_tree().change_scene_to_file(
		"res://main_menu.tscn"
	)


# HIT SOUND
# Plays on button-down only when ready to start a shot.
# Does not require an aim target.
func _on_hit_button_button_down() -> void:
	if hole_complete or changing_scene:
		return

	if shot_meters.stage != 0:
		return

	if (
		golf_ball.is_flying
		or golf_ball.is_moving
		or golf_ball.bounce_number > 0
		or golf_ball.is_holed
	):
		return

	hit_button_sound.play()


# HIT GAMEPLAY
# Preserves POWER -> ACCURACY -> SHOT sequence.
func _on_hit_button_pressed() -> void:
	if hole_complete or changing_scene:
		return

	shot_meters.advance_meter()


# PENALTY SYSTEM
func on_penalty_requested(penalty_type: String) -> void:
	if hole_complete or changing_scene:
		return

	GameManager.record_penalty(penalty_type)

	if penalty_type == "water":
		if has_node("WaterSound"):
			$WaterSound.play()

		penalty_label.text = "SPLASH!\n+1 PENALTY STROKE"

		penalty_label.add_theme_color_override(
			"font_color", Color("#62C5F5")
		)
	else:
		penalty_label.text = (
			"OUT OF BOUNDS!\n+1 PENALTY STROKE"
		)

		penalty_label.add_theme_color_override(
			"font_color", Color("#FF6655")
		)

	golf_ball.show_water_splash = penalty_type == "water"
	penalty_label.visible = true

	golf_ball.visible = true
	golf_ball.queue_redraw()

	print("PENALTY STARTED: ", penalty_type)

	await get_tree().create_timer(0.65, false).timeout

	if not is_inside_tree() or hole_complete:
		return

	var reset_position: Vector2 = (
		golf_ball.previous_shot_position
	)

	if penalty_type == "water":
		reset_position = golf_ball.water_drop_position

	golf_ball.is_flying = false
	golf_ball.is_moving = false
	golf_ball.bounce_number = 0
	golf_ball.flight_progress = 0.0
	golf_ball.flight_height = 0.0
	golf_ball.visual_ball_scale = 1.0

	golf_ball.show_water_splash = false
	golf_ball.position = reset_position
	golf_ball.visible = true
	golf_ball.queue_redraw()

	penalty_label.visible = false

	$AimSystem.clear_aim()
	shot_meters.reset_meters()

	print("PENALTY FINISHED: ", penalty_type)
	print("BALL RESET TO: ", golf_ball.position)
	print("TOTAL STROKES: ", GameManager.total_strokes)


# SHOT RESULT TEXT
func show_shot_result() -> void:
	if hole_complete or changing_scene:
		return

	var result_label: Label = $ShotUI/ShotResultLabel
	var result: String = golf_ball.shot_result

	var sayings: Array[String] = []

	match result:
		"PURE!":
			sayings = [
				"NICE SHOT!",
				"FLUSHED IT!",
				"PURE STRIKE!",
				"PIPED IT!"
			]
		"THIN!":
			sayings = [
				"THINNED IT!",
				"CAUGHT IT THIN!",
				"A LITTLE THIN!"
			]
		"TOPPED IT!":
			sayings = [
				"TOPPED IT!",
				"TOPPED THAT ONE!"
			]
		"TOO MUCH CLUB!":
			sayings = [
				"TOO MUCH CLUB!",
				"A BIT STRONG!",
				"OVERCOOKED IT!"
			]
		"CRUSHED IT!":
			sayings = [
				"CRUSHED IT!",
				"BOMBED IT!",
				"SMOKED IT!",
				"ABSOLUTELY PIPED!"
			]
		"CHUNKED IT!":
			sayings = [
				"CHUNKED IT!",
				"HIT IT FAT!",
				"BIG CHUNK!"
			]
		"SKULLED IT!":
			sayings = [
				"SKULLED IT!",
				"CAUGHT IT CLEAN... TOO CLEAN!"
			]
		"DUFFED IT!":
			sayings = [
				"DUFFED IT!",
				"OOF!",
				"WHAT A DUFF!"
			]
		_:
			sayings = [result]

	var message: String = sayings.pick_random()

	result_label.text = message

	result_label.add_theme_color_override(
		"font_color", Color.WHITE
	)

	for old_tween in get_tree().get_processed_tweens():
		if old_tween.is_running() and old_tween.has_meta(
			"shot_popup"
		):
			old_tween.kill()

	result_label.modulate.a = 1.0
	result_label.scale = Vector2.ONE
	result_label.visible = true

	var tween: Tween = create_tween()
	tween.set_meta("shot_popup", true)

	tween.tween_interval(0.5)

	tween.tween_property(
		result_label,
		"modulate:a",
		0.0,
		0.2
	)

	await tween.finished

	if not is_inside_tree():
		return

	result_label.visible = false
	result_label.modulate.a = 1.0


# PAUSE MENU
func _on_menu_button_pressed() -> void:
	if hole_complete or changing_scene:
		return

	$PauseMenu.open_menu()


func _on_resume_button_pressed() -> void:
	$PauseMenu.resume_game()


func _on_main_menu_button_pressed() -> void:
	$PauseMenu.confirm_quit()


func _on_settings_button_pressed() -> void:
	$PauseMenu.open_settings()


func _process(_delta: float) -> void:
	if golf_ball.is_holed:
		yardage_label.text = "0 YDS"
		return

	# Use the same global ball position and calibrated pixel scale
	# as AimSystem. Do not use a cached ball_position value.
	var cup_global: Vector2 = to_global(cup_position)
	var distance_pixels: float = golf_ball.global_position.distance_to(cup_global)
	var scale: float = maxf(float(aim_system.pixels_per_yard), 0.001)
	var distance_yards: int = roundi(distance_pixels / scale)
	yardage_label.text = str(distance_yards) + " YDS"
