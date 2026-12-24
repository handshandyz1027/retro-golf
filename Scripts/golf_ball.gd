
extends Node2D

signal shot_finished
signal penalty_requested(penalty_type: String)
signal ball_holed
signal obstacle_hit(obstacle_type: String, message: String)

@export_group("Ball Appearance")
@export_range(2.0, 12.0, 1.0) var ball_radius: float = 5.0

@export_group("Arcade Landing")
@export var cup_capture_radius: float = 3.0
@export var green_bounce_pixels: float = 2.0
@export var fairway_bounce_pixels: float = 1.5
@export var green_roll_pixels: float = 1.5
@export var fairway_roll_pixels: float = 3.0
@export var bounce_duration: float = 0.11
@export var roll_duration: float = 0.18
@export var screen_width: float = 360.0
@export var screen_height: float = 640.0
@export var ball_edge_margin: float = 10.0

@export_group("Course Obstacles")
@export var enable_obstacle_collisions: bool = true
@export var obstacle_sample_spacing: float = 1.5
@export var obstacle_stop_margin: float = 7.0
@export var impact_flash_duration: float = 0.18
@export var impact_popup_duration: float = 1.15

# Add Polygon2D children named Tree1, Tree2, Rock1, etc. under
# CourseGraphics/ObstacleRegions. Their visibility may be disabled.
# Trees and rocks block all shots unless their polygon specifies a clearance height.

var impact_flash_remaining: float = 0.0
var impact_popup_tween: Tween

var landing_surface: String = "rough"
var landing_roll_distance: float = 0.0
var is_holed: bool = false

# Read the configured cup from the parent GolfCourse scene.
# Fallback is only used if the scene has not configured a cup yet.
func get_cup_position() -> Vector2:
	var course: Node = get_parent()
	if course != null:
		var configured: Variant = course.get("cup_position")
		if configured is Vector2:
			return configured
	return Vector2(215, 184)

@export_group("Shot Power Physics")
@export var perfect_power_low: float = 34.0
@export var perfect_power_high: float = 36.0
@export var chunk_threshold: float = 39.0
@export var maximum_overhit_multiplier: float = 1.15
@export var minimum_thin_multiplier: float = 0.10

@export_group("Extreme Power Shots")
@export var crushed_distance_multiplier: float = 1.30
@export var chunked_distance_multiplier: float = 0.15
@export var skulled_distance_multiplier: float = 1.10
@export var duffed_distance_multiplier: float = 0.05

@export_group("Bounce and Roll Settings")
@export var normal_first_bounce: float = 5.0
@export var normal_second_bounce: float = 2.0
@export var normal_roll_speed: float = 20.0
@export var roll_friction: float = 60.0

var ball_position: Vector2 = Vector2(180, 542)
var previous_shot_position: Vector2 = Vector2.ZERO
var water_drop_position: Vector2 = Vector2.ZERO
var show_water_splash := false
const SAND_DURATION := 0.32
var sand_time := SAND_DURATION
var sand_origin := Vector2.ZERO
var touching_sand := false
var is_flying: bool = false
var is_moving: bool = false

var flight_start: Vector2 = Vector2.ZERO
var flight_end: Vector2 = Vector2.ZERO
var flight_progress: float = 0.0
@export_group("Flight Timing")
@export var short_shot_flight_duration: float = 0.44
@export var long_shot_flight_duration: float = 0.88
var flight_duration: float = 0.8
var flight_height: float = 0.0
var flight_peak_height: float = 35.0

@export_group("Flight Visual Effects")
@export var maximum_ball_scale: float = 1.8
@export var flight_height_visual_multiplier: float = 0.65
@export var minimum_shadow_scale: float = 0.55

var visual_ball_scale: float = 1.0

@export_group("Automatic Shot Trajectory")
@export var low_loft_angle: float = 10.0
@export var high_loft_angle: float = 60.0
@export var low_trajectory_height: float = 18.0
@export var high_trajectory_height: float = 75.0
@export var low_trajectory_ball_scale: float = 1.3
@export var high_trajectory_ball_scale: float = 2.0

var shot_max_ball_scale: float = 1.8

@export_group("Hook and Slice")
@export var maximum_curve_pixels: float = 45.0
@export var curve_strength: float = 0.65

var shot_curve_offset: float = 0.0
var shot_perpendicular: Vector2 = Vector2.ZERO
var shot_wind_offset: Vector2 = Vector2.ZERO

@export_group("Wind Physics")
@export var wind_distance_effect: float = 0.006
@export var wind_sideways_effect: float = 3.0

@export_range(0.0, 3.0, 0.1)
var wind_loft_multiplier: float = 1.0

var bounce_start: Vector2 = Vector2.ZERO
var bounce_end: Vector2 = Vector2.ZERO
var bounce_progress: float = 0.0
var bounce_number: int = 0

var roll_direction: Vector2 = Vector2.ZERO
var roll_speed: float = 0.0

var roll_start_position: Vector2 = Vector2.ZERO
var roll_end_position: Vector2 = Vector2.ZERO
var roll_progress: float = 0.0

var shot_result: String = "PURE!"
var previous_flight_position: Vector2 = Vector2.ZERO

var first_bounce_distance: float = 15.0
var second_bounce_distance: float = 8.0
var first_bounce_height: float = 10.0
var second_bounce_height: float = 4.0
var shot_roll_speed: float = 35.0
var shot_roll_friction: float = 45.0


# INITIAL SETUP
func _ready() -> void:
	position = ball_position

	var old_sprite: Node2D = get_node_or_null("BallSprite")
	if old_sprite != null:
		old_sprite.visible = false

	queue_redraw()


# MAIN BALL UPDATE
func _process(delta: float) -> void:
	sand_time = minf(sand_time + delta, SAND_DURATION)
	impact_flash_remaining = maxf(0.0, impact_flash_remaining - delta)
	if is_flying:
		process_flight(delta)
	elif bounce_number > 0:
		process_bounce(delta)
	elif is_moving:
		process_roll(delta)

	queue_redraw()


# HIT BALL
func hit_ball(target: Vector2, power: int, accuracy: int) -> void:
	if is_flying or is_moving or bounce_number > 0:
		return

	var direction: Vector2 = target - position
	var requested_distance: float = direction.length()

	if requested_distance < 0.01:
		return

	GameManager.record_shot()
	touching_sand = false

	is_holed = false
	flight_start = position
	previous_flight_position = position
	previous_shot_position = position

	var aim_system: Node = get_node("../AimSystem")

	var pixels_per_yard: float = maxf(
		float(aim_system.get("pixels_per_yard")),
		0.001
	)

	var maximum_shot_yards: float = maxf(
		aim_system.carry_yards(),
		1.0
	)

	var maximum_distance: float = (
		maximum_shot_yards * pixels_per_yard
	)

	var intended_distance: float = minf(
		requested_distance,
		maximum_distance
	)

	var shot_direction: Vector2 = direction.normalized()
	var power_value: float = float(power)
	var power_ratio: float = 1.0

	print("ACTIVE PERFECT LOW: ", perfect_power_low)
	print("ACTIVE PERFECT HIGH: ", perfect_power_high)
	print("ACTIVE CHUNK THRESHOLD: ", chunk_threshold)

	var shot_yards: float = intended_distance / pixels_per_yard

	var loft_factor: float = 1.0 - clampf(
		shot_yards / aim_system.maximum_shot_yards,
		0.0,
		1.0
	)

	shot_result = "PURE!"

	flight_peak_height = lerpf(
		low_trajectory_height,
		high_trajectory_height,
		loft_factor
	)

	shot_max_ball_scale = lerpf(
		low_trajectory_ball_scale,
		high_trajectory_ball_scale,
		loft_factor
	)

	first_bounce_distance = normal_first_bounce
	second_bounce_distance = normal_second_bounce
	first_bounce_height = 10.0
	second_bounce_height = 4.0
	shot_roll_speed = normal_roll_speed
	shot_roll_friction = roll_friction

	# POWER METER RESULTS
	if power_value < perfect_power_low:
		power_ratio = lerpf(
			minimum_thin_multiplier,
			0.925,
			clampf(
				power_value / maxf(perfect_power_low - 1.0, 0.01),
				0.0,
				1.0
			)
		)

		if power_value < 8.0:
			shot_result = "TOPPED IT!"
		else:
			shot_result = "THIN!"

		flight_peak_height *= 0.65
		first_bounce_distance *= 0.50
		second_bounce_distance *= 0.50
		shot_roll_speed *= 0.55

	elif power_value <= perfect_power_high:
		power_ratio = 1.0
		shot_result = "PURE!"

	elif power_value < chunk_threshold:
		power_ratio = lerpf(
			1.0,
			maximum_overhit_multiplier,
			(power_value - perfect_power_high)
			/ maxf(chunk_threshold - perfect_power_high, 0.01)
		)

		shot_result = "TOO MUCH CLUB!"
		shot_roll_speed *= 1.15

	else:
		var gamble: float = randf()

		if gamble < 0.40:
			shot_result = "CRUSHED IT!"
			power_ratio = crushed_distance_multiplier
			flight_peak_height = 45.0
			first_bounce_distance = 10.0
			second_bounce_distance = 5.0
			first_bounce_height = 10.0
			second_bounce_height = 4.0
			shot_roll_speed = 35.0

		elif gamble < 0.70:
			shot_result = "CHUNKED IT!"
			power_ratio = chunked_distance_multiplier
			flight_peak_height = 5.0
			first_bounce_distance = 2.0
			second_bounce_distance = 0.0
			first_bounce_height = 2.0
			second_bounce_height = 0.0
			shot_roll_speed = 5.0

		elif gamble < 0.90:
			shot_result = "SKULLED IT!"
			power_ratio = skulled_distance_multiplier
			flight_peak_height = 3.0
			first_bounce_distance = 4.0
			second_bounce_distance = 2.0
			first_bounce_height = 2.0
			second_bounce_height = 1.0
			shot_roll_speed = 40.0
			shot_roll_friction = 50.0

		else:
			shot_result = "DUFFED IT!"
			power_ratio = duffed_distance_multiplier
			flight_peak_height = 2.0
			first_bounce_distance = 0.0
			second_bounce_distance = 0.0
			first_bounce_height = 0.0
			second_bounce_height = 0.0
			shot_roll_speed = 3.0

	# ACCURACY / HOOK / SLICE
	var accuracy_error: float = float(accuracy - 20)

	var accuracy_fraction: float = clampf(
		accuracy_error / 20.0,
		-1.0,
		1.0
	)

	shot_perpendicular = Vector2(
		-shot_direction.y,
		shot_direction.x
	)

	shot_curve_offset = (
		accuracy_fraction * maximum_curve_pixels
	)

	var landing_distance: float = maxf(
		intended_distance * power_ratio,
		0.0
	)

	flight_end = position + shot_direction * landing_distance
	flight_end += shot_perpendicular * shot_curve_offset

	# WIND PHYSICS
	var wind_gauge = get_node("../WindGauge")

	var wind_direction: Vector2 = Vector2.RIGHT.rotated(
		deg_to_rad(wind_gauge.wind_direction_degrees)
	)

	var wind_speed: float = wind_gauge.get_effective_wind_speed()

	var loft_wind_factor: float = lerpf(
		0.5,
		1.5,
		loft_factor
	) * wind_loft_multiplier

	var forward_wind: float = wind_direction.dot(shot_direction)

	var distance_adjustment: float = (
		landing_distance
		* forward_wind
		* wind_speed
		* wind_distance_effect
		* loft_wind_factor
	)

	var sideways_wind: float = (
		wind_direction.dot(shot_perpendicular)
	)

	var sideways_adjustment: float = (
		sideways_wind
		* wind_speed
		* wind_sideways_effect
		* loft_wind_factor
	)

	flight_end += shot_direction * distance_adjustment
	flight_end += shot_perpendicular * sideways_adjustment

	shot_wind_offset = shot_direction * distance_adjustment
	shot_wind_offset += shot_perpendicular * sideways_adjustment

	# Bound total carry even when extra power and a tailwind coincide.
	var carry_ceiling := minf(300.0 * pixels_per_yard, maximum_distance * 1.12)
	flight_end = position + (flight_end - position).limit_length(carry_ceiling)
	roll_direction = (flight_end - position).normalized()

	# Short shots stay snappy; longer carries have time to read on screen.
	var travel_fraction: float = clampf(
		position.distance_to(flight_end) / maximum_distance, 0.0, 1.0
	)
	flight_duration = maxf(0.1, lerpf(
		short_shot_flight_duration,
		long_shot_flight_duration,
		sqrt(travel_fraction)
	))

	flight_progress = 0.0
	flight_height = 0.0
	roll_speed = 0.0
	bounce_number = 0

	is_flying = true
	is_moving = true

	if get_parent().has_node("ClubStrikeSound"):
		get_parent().get_node("ClubStrikeSound").play()

	print("SHOT RESULT: ", shot_result)
	print("FINAL LANDING POSITION: ", flight_end)


# A brisk launch that gently loses pace without stalling before touchdown.
# The derivative decreases smoothly from 1.35 to 0.65; endpoints stay exact.
func get_flight_path_progress(progress: float) -> float:
	return progress + 0.35 * sin(progress * PI) / PI


# PROCESS FLIGHT
func process_flight(delta: float) -> void:
	var previous_position: Vector2 = position
	var previous_height: float = flight_height
	flight_progress = minf(
		flight_progress + delta / flight_duration,
		1.0
	)

	var t: float = get_flight_path_progress(flight_progress)

	var straight_position: Vector2 = (
		flight_start.lerp(flight_end, t)
	)

	var bend: float = (
		sin(t * PI)
		* shot_curve_offset
		* curve_strength
	)

	var wind_curve: Vector2 = (
		shot_wind_offset * (t * t - t)
	)

	position = (
		straight_position
		- shot_perpendicular * bend
		+ wind_curve
	)

	var arc: float = sin(get_flight_path_progress(flight_progress) * PI)

	flight_height = (
		arc
		* flight_peak_height
		* flight_height_visual_multiplier
	)

	visual_ball_scale = lerpf(
		1.0,
		shot_max_ball_scale,
		arc
	)

	if check_screen_boundary():
		trigger_penalty("out_of_bounds")
		return

	if check_obstacle_segment(previous_position, position, flight_height, previous_height):
		return

	if flight_progress >= 1.0:
		position = flight_end
		flight_height = 0.0
		visual_ball_scale = 1.0
		is_flying = false

		# Never allow a resting position inside a tree or rock.
		if resolve_obstacle_landing():
			return

		if check_cup_at(position):
			return

		var course_graphics = get_node("../CourseGraphics")
		landing_surface = course_graphics.get_surface_at(position)

		if landing_surface == "water":
			water_drop_position = calculate_water_drop()
			trigger_penalty("water")
			return

		if landing_surface == "out_of_bounds":
			trigger_penalty("out_of_bounds")
			return

		update_sand_contact(landing_surface)
		play_landing_sound(landing_surface)
		start_bounce()


# START BOUNCE
func start_bounce() -> void:
	bounce_number = 0
	bounce_progress = 0.0
	flight_height = 0.0
	landing_roll_distance = 0.0

	match landing_surface:
		"green":
			first_bounce_distance = green_bounce_pixels
			second_bounce_distance = green_bounce_pixels * 0.5
			first_bounce_height = 4.0
			second_bounce_height = 2.0
			landing_roll_distance = green_roll_pixels

		"fairway":
			first_bounce_distance = fairway_bounce_pixels
			second_bounce_distance = 0.0
			first_bounce_height = 2.0
			second_bounce_height = 0.0
			landing_roll_distance = fairway_roll_pixels

		_:
			finish_shot()
			return

	bounce_number = 1
	bounce_start = position

	bounce_end = (
		position + roll_direction * first_bounce_distance
	)


# PROCESS BOUNCE
func process_bounce(delta: float) -> void:
	var previous_position: Vector2 = position

	bounce_progress = minf(
		bounce_progress + delta / maxf(bounce_duration, 0.01),
		1.0
	)

	position = bounce_start.lerp(
		bounce_end,
		bounce_progress
	)

	var height: float = first_bounce_height

	if bounce_number == 2:
		height = second_bounce_height

	flight_height = sin(bounce_progress * PI) * height

	if check_screen_boundary():
		trigger_penalty("out_of_bounds")
		return

	if check_obstacle_segment(previous_position, position, 0.0):
		return

	if check_cup_segment(previous_position, position):
		return

	if bounce_progress >= 1.0:
		if check_ground_contact():
			return

		if (
			bounce_number == 1
			and second_bounce_distance > 0.0
		):
			bounce_number = 2
			bounce_progress = 0.0
			bounce_start = position

			bounce_end = (
				position + roll_direction * second_bounce_distance
			)
		else:
			bounce_number = 0
			flight_height = 0.0
			start_roll()


# START ROLL
func start_roll() -> void:
	bounce_number = 0
	flight_height = 0.0

	if landing_roll_distance <= 0.0:
		finish_shot()
		return

	roll_start_position = position

	roll_end_position = (
		position + roll_direction * landing_roll_distance
	)

	roll_progress = 0.0
	is_moving = true


# PROCESS ROLL
func process_roll(delta: float) -> void:
	var previous_position: Vector2 = position

	roll_progress = minf(
		roll_progress + delta / maxf(roll_duration, 0.01),
		1.0
	)

	# Ease out into a settled lie instead of stopping at full rolling speed.
	var eased_roll: float = 1.0 - pow(1.0 - roll_progress, 2.0)
	position = roll_start_position.lerp(
		roll_end_position,
		eased_roll
	)

	if check_screen_boundary():
		trigger_penalty("out_of_bounds")
		return

	if check_obstacle_segment(previous_position, position, 0.0):
		return

	if check_cup_segment(previous_position, position):
		return

	if check_ground_contact():
		return

	if roll_progress >= 1.0:
		finish_shot()


func update_sand_contact(surface: String) -> void:
	if surface == "bunker" and not touching_sand:
		sand_origin = global_position.round()
		sand_time = 0.0
	touching_sand = surface == "bunker"


func check_ground_contact() -> bool:
	var course_graphics = get_node("../CourseGraphics")
	var surface: String = course_graphics.get_surface_at(position)
	update_sand_contact(surface)
	if surface != "water":
		return false

	water_drop_position = calculate_water_drop()
	trigger_penalty("water")
	return true


# CHECK CUP AT BALL POSITION
func check_cup_at(point: Vector2) -> bool:
	if point.distance_to(get_cup_position()) <= cup_capture_radius:
		hole_out()
		return true

	return false


# CHECK CUP ALONG BOUNCE OR ROLL
func check_cup_segment(
	start_point: Vector2,
	end_point: Vector2
) -> bool:
	var segment: Vector2 = end_point - start_point
	var length_squared: float = segment.length_squared()

	if length_squared < 0.0001:
		return check_cup_at(end_point)

	var t: float = clampf(
		(get_cup_position() - start_point).dot(segment)
		/ length_squared,
		0.0,
		1.0
	)

	var closest_point: Vector2 = (
		start_point + segment * t
	)

	if closest_point.distance_to(get_cup_position()) <= cup_capture_radius:
		hole_out()
		return true

	return false


# HOLE OUT
func hole_out() -> void:
	if is_holed:
		return

	is_holed = true
	position = get_cup_position()

	is_flying = false
	is_moving = false
	bounce_number = 0

	flight_height = 0.0
	visual_ball_scale = 1.0

	print("HOLED OUT!")

	if get_parent().has_node("CupSound"):
		get_parent().get_node("CupSound").play()

	GameManager.vibrate(80)
	ball_holed.emit()


# FINISH SHOT
func finish_shot() -> void:
	# Validate the final resting position after bounces, rolls and impacts.
	move_ball_out_of_obstacles()
	is_flying = false
	is_moving = false
	bounce_number = 0

	roll_speed = 0.0
	flight_height = 0.0
	visual_ball_scale = 1.0

	shot_finished.emit()


# PENALTY
func trigger_penalty(penalty_type: String) -> void:
	is_flying = false
	is_moving = false
	bounce_number = 0

	roll_speed = 0.0
	flight_height = 0.0
	visual_ball_scale = 1.0

	if penalty_type == "out_of_bounds":
		if get_parent().has_node("OutOfBoundsSound"):
			get_parent().get_node("OutOfBoundsSound").play()

	penalty_requested.emit(penalty_type)


# CALCULATE WATER DROP
func calculate_water_drop() -> Vector2:
	var course_graphics = get_node("../CourseGraphics")

	var last_entry: Vector2 = Vector2.ZERO
	var found_entry: bool = false
	var previous_point: Vector2 = flight_start

	for i in range(1, 1001):
		var t: float = float(i) / 1000.0

		var straight: Vector2 = (
			flight_start.lerp(flight_end, t)
		)

		var bend: float = (
			sin(t * PI)
			* shot_curve_offset
			* curve_strength
		)

		var wind_curve: Vector2 = (
			shot_wind_offset * (t * t - t)
		)

		var point: Vector2 = (
			straight
			- shot_perpendicular * bend
			+ wind_curve
		)

		var was_water: bool = (
			course_graphics.get_surface_at(previous_point) == "water"
		)

		var is_water: bool = (
			course_graphics.get_surface_at(point) == "water"
		)

		if not was_water and is_water:
			last_entry = point
			found_entry = true

		previous_point = point

	if not found_entry:
		var ground_start: Vector2 = flight_end
		var ground_end: Vector2 = position

		for i in range(1, 201):
			var t: float = float(i) / 200.0

			var point: Vector2 = (
				ground_start.lerp(ground_end, t)
			)

			var previous_t: float = (
				float(i - 1) / 200.0
			)

			var before: Vector2 = (
				ground_start.lerp(ground_end, previous_t)
			)

			if (
				course_graphics.get_surface_at(before) != "water"
				and course_graphics.get_surface_at(point) == "water"
			):
				last_entry = point
				found_entry = true

	if not found_entry:
		return previous_shot_position

	var crossing_distance: float = (
		last_entry.distance_to(get_cup_position())
	)

	for radius in range(6, 31, 2):
		for angle_index in range(32):
			var angle: float = (
				TAU * float(angle_index) / 32.0
			)

			var candidate: Vector2 = (
				last_entry
				+ Vector2(cos(angle), sin(angle)) * float(radius)
			)

			var surface: String = (
				course_graphics.get_surface_at(candidate)
			)

			if surface == "water" or surface == "out_of_bounds":
				continue

			if candidate.distance_to(get_cup_position()) < crossing_distance:
				continue

			return candidate

	return previous_shot_position


# OBSTACLE RESTING-POSITION VALIDATION
# Trees and rocks are always solid; never use them as a resting lie.
func obstacle_at_point(point: Vector2) -> String:
	if not enable_obstacle_collisions:
		return ""
	var regions: Node = get_node_or_null("../CourseGraphics/ObstacleRegions")
	if regions == null:
		return ""
	for child in regions.get_children():
		if not child is Polygon2D:
			continue
		var polygon_node: Polygon2D = child as Polygon2D
		if polygon_node.polygon.size() < 3:
			continue
		var kind: String = ""
		if polygon_node.name.begins_with("Tree"):
			kind = "tree"
		elif polygon_node.name.begins_with("Rock"):
			kind = "rock"
		if kind == "":
			continue
		if Geometry2D.is_point_in_polygon(
			polygon_node.to_local(get_parent().to_global(point)), polygon_node.polygon
		):
			return kind
	return ""


func is_safe_resting_point(candidate: Vector2) -> bool:
	if candidate.x < ball_edge_margin or candidate.x > screen_width - ball_edge_margin:
		return false
	if candidate.y < ball_edge_margin or candidate.y > screen_height - ball_edge_margin:
		return false
	var graphics: Node = get_node_or_null("../CourseGraphics")
	if graphics != null:
		var surface: String = str(graphics.call("get_surface_at", candidate))
		if surface == "water" or surface == "out_of_bounds":
			return false
	# Leave a margin around every obstacle, not just its interior.
	for offset in [Vector2.ZERO, Vector2(1, 0) * obstacle_stop_margin,
		Vector2(-1, 0) * obstacle_stop_margin,
		Vector2(0, 1) * obstacle_stop_margin,
		Vector2(0, -1) * obstacle_stop_margin]:
		if obstacle_at_point(candidate + offset) != "":
			return false
	return true


func move_ball_out_of_obstacles() -> void:
	if obstacle_at_point(position) == "":
		return
	var origin: Vector2 = position
	# Prefer a nearby clear lie; radial search avoids trapping the ball.
	for radius in range(1, 121, 2):
		for index in range(48):
			var angle: float = TAU * float(index) / 48.0
			var candidate: Vector2 = origin + Vector2(cos(angle), sin(angle)) * float(radius)
			if is_safe_resting_point(candidate):
				position = candidate
				return
	# Do not leave the ball inside a tree even if no nearby space is found.
	if is_safe_resting_point(previous_shot_position):
		position = previous_shot_position


func resolve_obstacle_landing() -> bool:
	var kind: String = obstacle_at_point(position)
	if kind == "":
		return false
	move_ball_out_of_obstacles()
	impact_flash_remaining = impact_flash_duration
	var message: String = get_random_obstacle_message(kind)
	GameManager.vibrate(55)
	play_obstacle_impact_sound(kind)
	show_obstacle_popup(message)
	obstacle_hit.emit(kind, message)
	finish_shot()
	return true


# OBSTACLE COLLISIONS
# Obstacles are editable Polygon2D nodes inside:
# CourseGraphics/ObstacleRegions
# Names beginning Tree or Rock are recognized automatically.
# Collision stops the shot without adding a penalty stroke.
func check_obstacle_segment(start_point: Vector2, end_point: Vector2, end_height: float, start_height: float = 0.0) -> bool:
	if not enable_obstacle_collisions:
		return false

	var regions: Node = get_node_or_null("../CourseGraphics/ObstacleRegions")
	if regions == null:
		return false

	var displacement: Vector2 = end_point - start_point
	var segment_length: float = displacement.length()
	if segment_length < 0.001:
		return false

	var obstacles: Array[Polygon2D] = []
	var kinds: Array[String] = []
	for child in regions.get_children():
		if not child is Polygon2D:
			continue
		var polygon_node: Polygon2D = child as Polygon2D
		if polygon_node.polygon.size() < 3:
			continue
		var kind: String = ""
		if polygon_node.name.begins_with("Tree"):
			kind = "tree"
		elif polygon_node.name.begins_with("Rock"):
			kind = "rock"
		if kind == "":
			continue
		obstacles.append(polygon_node)
		kinds.append(kind)

	# If the previous step started inside a polygon, immediately escape
	# rather than ignoring that obstacle for the entire movement segment.
	for index in range(obstacles.size()):
		var obstacle: Polygon2D = obstacles[index]
		if start_height > float(obstacle.get_meta("clearance_height", INF)):
			continue
		if Geometry2D.is_point_in_polygon(obstacle.to_local(get_parent().to_global(start_point)), obstacle.polygon):
			position = start_point
			move_ball_out_of_obstacles()
			register_obstacle_impact(obstacle.name, kinds[index], start_point)
			return true

	# Only explicitly marked low obstacles can be cleared in flight.
	var steps: int = maxi(1, ceili(segment_length / maxf(obstacle_sample_spacing, 0.5)))
	for step in range(1, steps + 1):
		var t: float = float(step) / float(steps)
		var sample_point: Vector2 = start_point.lerp(end_point, t)
		for index in range(obstacles.size()):
			var obstacle: Polygon2D = obstacles[index]
			if not Geometry2D.is_point_in_polygon(obstacle.to_local(get_parent().to_global(sample_point)), obstacle.polygon):
				continue
			if lerpf(start_height, end_height, t) > float(obstacle.get_meta("clearance_height", INF)):
				continue

			# Stop short of the first boundary, then find clear ground if
			# a neighboring or overlapping obstacle is still in the way.
			var safe_t: float = maxf(0.0, t - obstacle_stop_margin / segment_length)
			position = start_point.lerp(end_point, safe_t)
			if not is_safe_resting_point(position):
				move_ball_out_of_obstacles()
			register_obstacle_impact(obstacle.name, kinds[index], sample_point)
			return true

	return false


func register_obstacle_impact(obstacle_name: String, kind: String, contact_point: Vector2) -> void:
	flight_height = 0.0
	visual_ball_scale = 1.0
	impact_flash_remaining = impact_flash_duration
	var message: String = get_random_obstacle_message(kind)
	print("OBSTACLE HIT: ", obstacle_name, " at ", contact_point)
	GameManager.vibrate(55)
	play_obstacle_impact_sound(kind)
	show_obstacle_popup(message)
	obstacle_hit.emit(kind, message)
	finish_shot()


func get_random_obstacle_message(obstacle_type: String) -> String:
	var messages: Array[String] = []
	if obstacle_type == "tree":
		messages = ["BRANCH MANAGER!", "TREE-MENDOUS!", "LEAF IT ALONE!", "TIMBER!", "FORE-ST TROUBLE!", "NICE TRY, TARZAN!", "BARKING UP THE WRONG TREE!"]
	else:
		messages = ["ROCK SOLID!", "STONE COLD!", "THAT'S A HARD NO!", "ROCK BOTTOM!", "HARD PLACE!", "GEOLOGICAL ERROR!", "HIT ROCK. NO ROLL."]
	return messages.pick_random()


func play_obstacle_impact_sound(obstacle_type: String) -> void:
	var sound_name: String = "TreeImpactSound" if obstacle_type == "tree" else "RockImpactSound"
	var sound: AudioStreamPlayer = get_parent().get_node_or_null(sound_name) as AudioStreamPlayer
	if sound == null:
		sound = get_parent().get_node_or_null("ObstacleImpactSound") as AudioStreamPlayer
	if sound != null and sound.stream != null:
		sound.play()


func show_obstacle_popup(message: String) -> void:
	var popup: Label = get_parent().get_node_or_null("ShotUI/ShotResultLabel") as Label
	if popup == null:
		return
	if impact_popup_tween != null and impact_popup_tween.is_running():
		impact_popup_tween.kill()
	popup.text = message
	popup.modulate.a = 1.0
	popup.show()
	impact_popup_tween = create_tween()
	impact_popup_tween.tween_interval(impact_popup_duration)
	impact_popup_tween.tween_property(popup, "modulate:a", 0.0, 0.22)
	impact_popup_tween.tween_callback(popup.hide)


# Pixel-snapped presentation; collision coordinates remain full precision.
# One side of the splash, drawn from the ball outward in two-pixel blocks.
const SPRAY := [
	"....w.....",
	".w..c...w.",
	"......w.c.",
	"...w..c...",
	"...cd...wc",
	".w.cbd.wd.",
	".cdbbwwd..",
	"..wcbcd...",
	"wccbbd....",
	"bbccd..c..",
	"ccwwwwcd..",
	"bddd......",
]
const SPRAY_COLORS := {
	"w": Color("#F2FFFF"), "c": Color("#84F4FF"),
	"b": Color("#28C3F2"), "d": Color("#075492"),
}

func _draw_water_splash(origin: Vector2) -> void:
	for row in range(SPRAY.size()):
		for col in range(SPRAY[row].length()):
			var pixel: String = SPRAY[row][col]
			if pixel == ".":
				continue
			var y := (row - 8) * 2
			var x := col * 2
			draw_rect(Rect2(origin + Vector2(x, y), Vector2(2, 2)), SPRAY_COLORS[pixel])
			draw_rect(Rect2(origin + Vector2(-x - 2, y), Vector2(2, 2)), SPRAY_COLORS[pixel])


func _draw_sand() -> void:
	# Short, staggered arcs stay at the contact point as the ball rolls on.
	var origin := sand_origin - global_position
	var grains := [Vector2(-9, 3), Vector2(-6, 6), Vector2(-3, 4),
		Vector2(4, 6), Vector2(7, 4), Vector2(9, 2)]
	for i in grains.size():
		var t := sand_time / (SAND_DURATION - 0.025 * (i % 3))
		if t >= 1.0:
			continue
		var grain: Vector2 = grains[i]
		var offset := Vector2(signf(grain.x) * 3.0 + grain.x * t, 2.0 * t - 4.0 * grain.y * t * (1.0 - t))
		var tint := Color("#FFF1B9") if i % 2 == 0 else Color("#C58A46")
		tint.a = 1.0 - smoothstep(0.55, 1.0, t)
		var size := 2 if i % 3 != 0 and t < 0.65 else 1
		draw_rect(Rect2(origin + offset.round(), Vector2(size, size)), tint)


func _draw() -> void:
	if is_holed:
		return

	# Draw the current frame's actual position and height, with crisp pixel edges.
	var snap_offset: Vector2 = global_position.round() - global_position
	if sand_time < SAND_DURATION:
		_draw_sand()
	if show_water_splash:
		_draw_water_splash(snap_offset)
	var center: Vector2 = snap_offset + Vector2(0.0, -roundf(flight_height))
	var cell: float = 1.5

	# A stepped, flat pixel shadow stays anchored to the ground.
	var arc: float = sin(get_flight_path_progress(flight_progress) * PI) if is_flying else 0.0
	var shadow_width: float = roundf(lerpf(8.0, 4.0, arc))
	draw_rect(Rect2(snap_offset + Vector2(-shadow_width * 0.5, 3).round(), Vector2(shadow_width, 2)), Color("#203A24"))

	# A compact stepped silhouette, dark border, cream body and white glint.
	var radius_cells: int = maxi(1, ceili(ball_radius / 2.0))
	for y in range(-radius_cells, radius_cells):
		for x in range(-radius_cells, radius_cells):
			var sample: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if sample.length_squared() > float(radius_cells * radius_cells):
				continue
			var origin: Vector2 = (center + Vector2(x, y) * cell).round()
			var end: Vector2 = (center + Vector2(x + 1, y + 1) * cell).round()
			draw_rect(Rect2(origin - Vector2.ONE, end - origin + Vector2(2, 2)), Color("#203A24"))
	for y in range(-radius_cells, radius_cells):
		for x in range(-radius_cells, radius_cells):
			var sample: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if sample.length_squared() > float(radius_cells * radius_cells):
				continue
			var tint: Color = Color("#FFF5DB") if y < radius_cells - 1 else Color("#B7D6B4")
			if x < 0 and y < 0:
				tint = Color.WHITE
			var origin: Vector2 = (center + Vector2(x, y) * cell).round()
			var end: Vector2 = (center + Vector2(x + 1, y + 1) * cell).round()
			draw_rect(Rect2(origin, end - origin), tint)

	if impact_flash_remaining > 0.0:
		var flash_radius: float = ball_radius + 5.0
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_rect(Rect2((center + direction * flash_radius).round() - Vector2.ONE, Vector2(2, 2)), Color("#FFF5DB"))


# SCREEN BOUNDARY PENALTIES
func check_screen_boundary() -> bool:
	var half_size: float = (
		4.0 * visual_ball_scale
	)

	var left_edge: float = position.x - half_size
	var right_edge: float = position.x + half_size

	var top_edge: float = (
		position.y - flight_height - half_size
	)

	var bottom_edge: float = (
		position.y - flight_height + half_size
	)

	var hit_left: bool = left_edge <= 0.0
	var hit_right: bool = right_edge >= screen_width
	var hit_top: bool = top_edge <= 0.0
	var hit_bottom: bool = bottom_edge >= screen_height

	if hit_left or hit_right or hit_top or hit_bottom:
		if hit_left:
			position.x = half_size
		elif hit_right:
			position.x = screen_width - half_size

		if hit_top:
			position.y = half_size
		elif hit_bottom:
			position.y = screen_height - half_size

		position.x = clampf(
			position.x,
			half_size,
			screen_width - half_size
		)

		position.y = clampf(
			position.y,
			half_size,
			screen_height - half_size
		)

		return true

	return false


# LANDING SOUNDS
func play_landing_sound(surface: String) -> void:
	var course = get_parent()

	match surface:
		"fairway", "green":
			if course.has_node("GrassLandingSound"):
				course.get_node("GrassLandingSound").play()

		"rough":
			if course.has_node("RoughSound"):
				course.get_node("RoughSound").play()

		"bunker":
			if course.has_node("BunkerLandingSound"):
				course.get_node("BunkerLandingSound").play()
