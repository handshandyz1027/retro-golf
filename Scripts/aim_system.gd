
extends Node2D

const AIM_FONT: Font = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")

@onready var golf_ball: Node2D = $"../GolfBall"
@onready var shot_meters: Control = $"../ShotUI/ShotMeters"

const SCREEN_WIDTH: float = 360.0
const SCREEN_HEIGHT: float = 640.0
const AIM_MARGIN: float = 15.0

@export_group("Shot Distance Settings")
@export_range(1.0, 350.0, 1.0)
var maximum_shot_yards: float = 270.0

@export_range(0.2, 4.0, 0.05)
var pixels_per_yard: float = 0.65

@export_group("Aiming Yardage Text")
@export_range(6, 16, 1)
var aim_font_size: int = 9

var target_position: Vector2 = Vector2.ZERO
var last_ball_position: Vector2 = Vector2.ZERO

var dragging: bool = false
var has_aim_target: bool = false
var previous_meter_stage: int = 0
var aim_locked: bool = false


func _ready() -> void:
	last_ball_position = to_local(golf_ball.global_position)
	target_position = last_ball_position


func ball_is_stopped() -> bool:
	return (
		not golf_ball.is_moving
		and not golf_ball.is_flying
		and golf_ball.bounce_number == 0
	)


func aiming_is_blocked() -> bool:
	return (
		aim_locked
		or shot_meters.stage != 0
		or not ball_is_stopped()
		or golf_ball.is_holed
	)


func _process(_delta: float) -> void:
	if shot_meters.stage != 0:
		aim_locked = true
		dragging = false

	if previous_meter_stage == 2 and shot_meters.stage == 3:
		clear_aim()

	previous_meter_stage = shot_meters.stage

	if aim_locked and shot_meters.stage == 0:
		if ball_is_stopped():
			aim_locked = false

	if ball_is_stopped():
		var current_ball_position: Vector2 = to_local(
			golf_ball.global_position
		)

		if current_ball_position.distance_to(
			last_ball_position
		) > 0.01:
			clear_aim()
			last_ball_position = current_ball_position

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if aiming_is_blocked():
		dragging = false
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed

			if dragging:
				update_target(get_local_mouse_position())

	elif event is InputEventMouseMotion and dragging:
		update_target(get_local_mouse_position())


func carry_yards() -> float:
	var course = get_parent()
	if golf_ball.position.distance_to(course.tee_position) < 1.0:
		return maximum_shot_yards
	var graphics = get_node("../CourseGraphics")
	match graphics.get_surface_at(golf_ball.position):
		"fairway":
			return minf(235.0, maximum_shot_yards)
		"bunker":
			return minf(120.0, maximum_shot_yards)
		_:
			return minf(200.0, maximum_shot_yards)


func update_target(mouse_position: Vector2) -> void:
	if aiming_is_blocked():
		return

	var ball_pos: Vector2 = to_local(
		golf_ball.global_position
	)

	var clamped_mouse: Vector2 = Vector2(
		clampf(
			mouse_position.x,
			AIM_MARGIN,
			SCREEN_WIDTH - AIM_MARGIN
		),
		clampf(
			mouse_position.y,
			AIM_MARGIN,
			SCREEN_HEIGHT - AIM_MARGIN
		)
	)

	var direction: Vector2 = clamped_mouse - ball_pos

	if direction.length_squared() < 0.0001:
		return

	# Dragging past reach still steers the shot. Leave room to play into a headwind.
	var reach := carry_yards() * pixels_per_yard
	var course = get_parent()
	if golf_ball.position.distance_to(course.tee_position) < 1.0:
		reach = minf(reach, course.hole_yardage * 1.15 * pixels_per_yard)
	target_position = ball_pos + direction.limit_length(reach)

	has_aim_target = true
	queue_redraw()


func clear_aim() -> void:
	dragging = false
	has_aim_target = false
	target_position = to_local(
		golf_ball.global_position
	)
	queue_redraw()


func _draw() -> void:
	if not has_aim_target:
		return

	if shot_meters.stage == 3 or not ball_is_stopped():
		return

	var start: Vector2 = to_local(
		golf_ball.global_position
	)
	var end: Vector2 = target_position

	if shot_meters.stage == 0:
		var direction: Vector2 = end - start
		var distance: float = direction.length()

		if distance > 0.0:
			direction = direction.normalized()

			for i in range(0, int(distance), 12):
				var dot_pos: Vector2 = start + direction * i

				draw_rect(
					Rect2(
						dot_pos.x - 1.0,
						dot_pos.y - 1.0,
						3.0,
						3.0
					),
					Color.WHITE
				)

	draw_arc(
		end,
		12.0,
		0.0,
		TAU,
		24,
		Color.WHITE,
		2.0
	)

	draw_rect(
		Rect2(
			end.x - 2.0,
			end.y - 2.0,
			4.0,
			4.0
		),
		Color("#FFDD55")
	)

	var aim_distance_pixels: float = start.distance_to(end)

	var aim_distance_yards: int = roundi(
		aim_distance_pixels / maxf(pixels_per_yard, 0.001)
	)

	var distance_text: String = str(aim_distance_yards) + " YDS"

	var font: Font = AIM_FONT
	var font_size: int = aim_font_size

	var text_width: float = font.get_string_size(
		distance_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size
	).x

	var text_position: Vector2 = (
		end + Vector2(18.0, -8.0)
	)

	if text_position.x + text_width > SCREEN_WIDTH - 4.0:
		text_position.x = end.x - text_width - 18.0

	if text_position.y < 15.0:
		text_position.y = end.y + 25.0

	text_position.x = clampf(
		text_position.x,
		4.0,
		maxf(4.0, SCREEN_WIDTH - text_width - 4.0)
	)

	text_position.y = clampf(
		text_position.y,
		float(font_size) + 4.0,
		SCREEN_HEIGHT - 4.0
	)

	draw_string_outline(
		font,
		text_position,
		distance_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		2,
		Color("#15291B")
	)

	draw_string(
		font,
		text_position,
		distance_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.WHITE
	)
