
extends Control

const METER_FRAME: StyleBoxFlat = preload("res://Assets/UI/retro_meter_frame.tres")
const METER_FONT: Font = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")

@export_group("Meter Size")
@export var bar_width: float = 180.0
@export var bar_height: float = 14.0

@export_group("Meter Speed")
@export var power_meter_speed: float = 1.8
@export var accuracy_meter_speed: float = 1.8

@export_group("Power Zones")
@export_range(0, 40, 1) var sweet_start: int = 34
@export_range(0, 40, 1) var sweet_end: int = 36
@export_range(0, 40, 1) var perfect_step: int = 35
@export_range(0, 40, 1) var red_start: int = 39

const STEPS: int = 40
const POWER_Y: float = 560.0
const ACCURACY_Y: float = 605.0

const BORDER: Color = Color.WHITE
const YELLOW: Color = Color("#EAC53B")
const GREEN: Color = Color("#28C85A")
const RED: Color = Color("#E85D4A")
const BLUE: Color = Color("#62C5F5")

var power_step: int = 0
var accuracy_step: int = 20

var power_progress: float = 0.0
var accuracy_progress: float = 0.5

var power_direction: float = 1.0
var accuracy_direction: float = 1.0

var current_accuracy_speed: float = 1.8

# 0 = Ready
# 1 = Power meter
# 2 = Accuracy meter
# 3 = Shot launched / ball moving
var stage: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	get_node("../../GolfBall").shot_finished.connect(
		reset_meters
	)

	queue_redraw()


func _process(delta: float) -> void:
	if stage == 1:
		# POWER METER
		power_progress += (
			power_direction * power_meter_speed * delta
		)

		if power_progress >= 1.0:
			power_progress = 1.0
			power_direction = -1.0

		elif power_progress <= 0.0:
			power_progress = 0.0
			power_direction = 1.0

		power_step = clampi(
			int(round(power_progress * float(STEPS))),
			0,
			STEPS
		)

	elif stage == 2:
		# ACCURACY METER
		accuracy_progress += (
			accuracy_direction * current_accuracy_speed * delta
		)

		if accuracy_progress >= 1.0:
			accuracy_progress = 1.0
			accuracy_direction = -1.0

		elif accuracy_progress <= 0.0:
			accuracy_progress = 0.0
			accuracy_direction = 1.0

		accuracy_step = clampi(
			int(round(accuracy_progress * float(STEPS))),
			0,
			STEPS
		)

	queue_redraw()


# SPACEBAR SUPPORT
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if (
			event.keycode == KEY_SPACE
			and event.pressed
			and not event.echo
		):
			advance_meter()


# HIT BUTTON / SHOT SEQUENCE
func advance_meter() -> void:
	var aim = get_node("../../AimSystem")
	var ball = get_node("../../GolfBall")

	# Do not allow input while ball is moving or already holed.
	if (
		ball.is_flying
		or ball.is_moving
		or ball.bounce_number > 0
		or ball.is_holed
	):
		return

	# FIRST HIT: Start POWER meter.
	if stage == 0:
		# Must select an aiming target first.
		if not aim.has_aim_target:
			return


		# Adjust accuracy speed based on shot distance.
		var shot_distance: float = (
			ball.global_position.distance_to(
				aim.target_position
			)
		)

		var distance_factor: float = clampf(
			(shot_distance - 50.0) / 750.0,
			0.0,
			1.0
		)

		current_accuracy_speed = lerpf(
	accuracy_meter_speed * 0.8,
	accuracy_meter_speed * 1.2,
	distance_factor
)

		power_progress = 0.0
		power_step = 0
		power_direction = 1.0

		stage = 1

	# SECOND HIT: Lock POWER and start ACCURACY.
	elif stage == 1:


		stage = 2

		accuracy_progress = 0.5
		accuracy_step = 20
		accuracy_direction = 1.0

	# THIRD HIT: Launch the ball.
	elif stage == 2:


		stage = 3

		# Universal aim-and-hit system.
		# No ClubSelector required.
		ball.hit_ball(
			aim.target_position,
			power_step,
			accuracy_step
		)

		get_node("../..").show_shot_result()

	queue_redraw()


# RESET AFTER SHOT FINISHES
func reset_meters() -> void:
	stage = 0

	power_step = 0
	accuracy_step = 20

	power_progress = 0.0
	accuracy_progress = 0.5

	power_direction = 1.0
	accuracy_direction = 1.0

	queue_redraw()


# DRAW POWER / ACCURACY METERS
func _draw() -> void:
	if stage == 1:
		draw_meter(POWER_Y, true)

	elif stage == 2:
		draw_meter(POWER_Y, true)
		draw_meter(ACCURACY_Y, false)


func draw_meter(y: float, is_power: bool) -> void:
	var bar_x: float = (360.0 - bar_width) / 2.0
	var segment_width: float = (
		bar_width / float(STEPS)
	)

	draw_style_box(
		METER_FRAME,
		Rect2(bar_x - 2.0, y - 2.0, bar_width + 4.0, bar_height + 4.0)
	)

	if is_power:
		var green_left: float = (
			bar_x
			+ (float(sweet_start) - 0.5) * segment_width
		)

		var green_right: float = (
			bar_x
			+ (float(sweet_end) + 0.5) * segment_width
		)

		var perfect_x: float = (
			bar_x + float(perfect_step) * segment_width
		)

		# Green perfect-power zone.
		draw_rect(
			Rect2(
				green_left,
				y,
				green_right - green_left,
				bar_height
			),
			GREEN
		)

		# White perfect-power center line.
		draw_rect(
			Rect2(
				perfect_x - 1.0,
				y - 2.0,
				2.0,
				bar_height + 4.0
			),
			Color.WHITE
		)

		var fill_color: Color = Color.WHITE

		if stage >= 2:
			if power_step < sweet_start:
				fill_color = YELLOW
			elif power_step <= sweet_end:
				fill_color = GREEN
			else:
				fill_color = RED

		# Filled power bar.
		draw_rect(
			Rect2(
				bar_x,
				y,
				float(power_step) * segment_width,
				bar_height
			),
			fill_color
		)

		# Keep the green zone visible while timing POWER.
		if stage == 1 and power_step < sweet_start:
			draw_rect(
				Rect2(
					green_left,
					y,
					green_right - green_left,
					bar_height
				),
				GREEN
			)

		if stage == 1:
			draw_rect(
				Rect2(
					perfect_x - 1.0,
					y - 2.0,
					2.0,
					bar_height + 4.0
				),
				Color.WHITE
			)

		draw_string(
			METER_FONT,
			Vector2(bar_x, y - 7.0),
			"POWER",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			BORDER
		)

	else:
		# Green perfect-accuracy target.
		draw_rect(
			Rect2(
				bar_x + bar_width * 0.49,
				y,
				bar_width * 0.02,
				bar_height
			),
			GREEN
		)

		var accuracy_x: float = (
			bar_x
			+ float(accuracy_step) * segment_width
		)

		# Blue retro accuracy pointer.
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(accuracy_x, y - 7.0),
				Vector2(accuracy_x - 6.0, y - 16.0),
				Vector2(accuracy_x + 6.0, y - 16.0)
			]),
			BLUE
		)

		draw_string(
			METER_FONT,
			Vector2(bar_x, y - 7.0),
			"ACCURACY",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			BORDER
		)
