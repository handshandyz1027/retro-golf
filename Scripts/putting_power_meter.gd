
extends Control

const METER_FRAME: StyleBoxFlat = preload("res://Assets/UI/retro_meter_frame.tres")
const METER_FONT: Font = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")

signal putt_requested(power: float, accuracy: float)

# 0 = ready, 1 = power, 2 = accuracy, 3 = ball rolling
var stage: int = 0

var power: float = 0.0
var accuracy: float = 0.5

var power_direction: float = 1.0
var accuracy_direction: float = 1.0

@export_group("Meter Settings")
@export var power_meter_speed: float = 1.8
@export var accuracy_meter_speed: float = 2.5

@export_group("Distance-Based Putting Speed")
@export var short_putt_distance: float = 50.0
@export var long_putt_distance: float = 800.0
@export var short_putt_speed: float = 1.0
@export var long_putt_speed: float = 2.2

var current_power_speed: float = 1.8
var current_accuracy_speed: float = 2.5

@export var perfect_power_center: float = 0.875
@export var perfect_power_width: float = 0.075
@export var perfect_accuracy_width: float = 0.12


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var ball = get_node("../../PuttingBall")
	ball.putt_finished.connect(reset_meters)


func _process(delta: float) -> void:
	if stage == 1:
		power += power_direction * current_power_speed * delta

		if power >= 1.0:
			power = 1.0
			power_direction = -1.0
		elif power <= 0.0:
			power = 0.0
			power_direction = 1.0

	elif stage == 2:
		accuracy += accuracy_direction * current_accuracy_speed * delta

		if accuracy >= 1.0:
			accuracy = 1.0
			accuracy_direction = -1.0
		elif accuracy <= 0.0:
			accuracy = 0.0
			accuracy_direction = 1.0

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_SPACE and event.pressed and not event.echo:
			advance_meter()


func advance_meter() -> void:
	var aim = get_node("../../PuttingAim")
	var ball = get_node("../../PuttingBall")

	if ball.is_rolling or ball.ball_in_cup:
		return

	if stage == 0:
		if not aim.has_target:
			return

		# Calculate putting distance.
		var target_ground: Vector2 = ball.screen_to_ground(aim.aim_position)
		var putt_distance: float = ball.ground_position.distance_to(target_ground)

		# Normalize distance between 0 and 1.
		var distance_factor: float = clampf(
			(putt_distance - short_putt_distance)
			/ maxf(long_putt_distance - short_putt_distance, 1.0),
			0.0,
			1.0
		)

		# Power speed is controlled by the Inspector.
		current_power_speed = power_meter_speed

		# Accuracy speed is controlled by the Inspector.
		# Longer putts remain slightly faster.
		current_accuracy_speed = lerpf(
			accuracy_meter_speed * 0.8,
			accuracy_meter_speed * 1.2,
			distance_factor
		)

		print("PUTT DISTANCE: ", putt_distance)
		print("PUTTING SLIDER SPEED: ", current_power_speed)
		print("PUTTING ACCURACY SPEED: ", current_accuracy_speed)

		power = 0.0
		power_direction = 1.0
		stage = 1

	elif stage == 1:
		stage = 2
		accuracy = 0.5
		accuracy_direction = 1.0

	elif stage == 2:
		stage = 3
		putt_requested.emit(power, accuracy)


func reset_meters() -> void:
	stage = 0
	power = 0.0
	accuracy = 0.5
	power_direction = 1.0
	accuracy_direction = 1.0
	queue_redraw()


func _draw() -> void:
	if stage == 1:
		draw_meter(560.0, true)
	elif stage == 2:
		draw_meter(560.0, true)
		draw_meter(605.0, false)


func draw_meter(y: float, is_power: bool) -> void:
	var bar_width: float = 180.0
	var bar_height: float = 14.0
	var bar_x: float = (360.0 - bar_width) / 2.0

	var border_color: Color = Color.WHITE
	var green_color: Color = Color("#28C85A")
	var yellow_color: Color = Color("#EAC53B")
	var red_color: Color = Color("#E85D4A")
	var blue_color: Color = Color("#62C5F5")

	# Same 40-step pixel positions as the course meter.
	var steps: float = 40.0
	var segment_width: float = bar_width / steps

	draw_style_box(
		METER_FRAME,
		Rect2(bar_x - 2.0, y - 2.0, bar_width + 4.0, bar_height + 4.0)
	)

	if is_power:
		# Perfect zone: steps 34 through 36.
		var sweet_start: float = 34.0
		var sweet_end: float = 36.0
		var perfect_step: float = 35.0

		var green_left: float = bar_x + (sweet_start - 0.5) * segment_width
		var green_right: float = bar_x + (sweet_end + 0.5) * segment_width

		draw_rect(
			Rect2(green_left, y, green_right - green_left, bar_height),
			green_color
		)

		var perfect_x: float = bar_x + perfect_step * segment_width

		draw_rect(
			Rect2(perfect_x - 1.0, y - 2.0, 2.0, bar_height + 4.0),
			Color.WHITE
		)

		# Convert putting power (0–1) into 40 steps.
		var power_step: float = power * steps
		var fill_color: Color = Color.WHITE

		if stage >= 2:
			if power_step < sweet_start:
				fill_color = yellow_color
			elif power_step <= sweet_end:
				fill_color = green_color
			else:
				fill_color = red_color

		draw_rect(
			Rect2(bar_x, y, power_step * segment_width, bar_height),
			fill_color
		)

		if stage == 1 and power_step < sweet_start:
			draw_rect(
				Rect2(green_left, y, green_right - green_left, bar_height),
				green_color
			)

		if stage == 1:
			draw_rect(
				Rect2(perfect_x - 1.0, y - 2.0, 2.0, bar_height + 4.0),
				Color.WHITE
			)

		draw_string(
			METER_FONT,
			Vector2(bar_x, y - 7.0),
			"POWER",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			border_color
		)

	else:
		# Accuracy target at exact center.
		draw_rect(
			Rect2(bar_x + bar_width * 0.49, y, bar_width * 0.02, bar_height),
			green_color
		)

		var accuracy_x: float = bar_x + accuracy * bar_width

		draw_colored_polygon(
			PackedVector2Array([
				Vector2(accuracy_x, y - 7.0),
				Vector2(accuracy_x - 6.0, y - 16.0),
				Vector2(accuracy_x + 6.0, y - 16.0)
			]),
			blue_color
		)

		draw_string(
			METER_FONT,
			Vector2(bar_x, y - 7.0),
			"ACCURACY",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			border_color
		)
