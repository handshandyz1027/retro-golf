
extends Node2D

signal putt_finished
signal putt_holed

@export_group("Putting Physics")
@export var rolling_friction: float = 250.0
@export var maximum_putt_speed: float = 850.0
@export var directional_error_degrees: float = 12.0
@export var minimum_rolling_speed: float = 0.5

@export_group("Green Slopes")
@export_range(0.0, 1.0, 0.05) var break_start: float = 0.0
@export_range(0.0, 3.0, 0.05) var break_strength_multiplier: float = 1.35

@export_group("Camera Perspective")
@export var camera_depth: float = 350.0
@export var horizon_y: float = 235.0
@export var starting_ball_y: float = 525.0
@export var minimum_ball_scale: float = 0.75
@export var ball_scale_at_cup: float = 1.25
@export var maximum_ball_scale: float = 2.75
@export var course_to_ground_scale: float = 8.0
@export var putting_depth_stretch: float = 4.0

var ground_units_per_foot: float = 8.0

@export_group("Cup Physics")
@export var maximum_capture_speed: float = 260.0

const CUP_OPENING_RADII: Vector2 = Vector2(6.5, 3.5)
const SLOW_CAPTURE_RADII := Vector2(8.0, 6.5)
const SCREEN_CENTER_X: float = 180.0
# The far edge follows the silhouette of the green in the putting artwork.
const GREEN_OUTLINE: PackedVector2Array = [
	Vector2(0, 285), Vector2(22, 275), Vector2(41, 271), Vector2(61, 265),
	Vector2(83, 260), Vector2(106, 248), Vector2(126, 244), Vector2(146, 240),
	Vector2(215, 240), Vector2(239, 246), Vector2(262, 256), Vector2(290, 265),
	Vector2(318, 272), Vector2(338, 275), Vector2(359, 285),
	Vector2(359, 549), Vector2(0, 549)
]
const EDGE_BRAKING_DECELERATION: float = 800.0

var putt_start_position: Vector2 = Vector2.ZERO
var intended_putt_distance: float = 1.0

var putt_time_scale: float = 1.0
var is_rolling: bool = false
var ball_in_cup: bool = false

var velocity: Vector2 = Vector2.ZERO
var ground_position: Vector2 = Vector2.ZERO

var cup_screen_position: Vector2 = Vector2(180.0, 325.0)
var cup_ground_position: Vector2 = Vector2.ZERO



func _ready() -> void:
	cup_ground_position = screen_to_ground(cup_screen_position)
	ground_position = Vector2.ZERO

	if GameManager.putting_distance_feet > 0.0:
		# Map the real landing offset into ONE ground plane before projection.
		# Ground +Y goes away from camera; course +Y goes toward camera.
		var offset: Vector2 = GameManager.putting_start_position - GameManager.putting_cup_position
		ground_position = get_starting_lie(offset, GameManager.putting_edge_fraction)
		# Keep the course yardage after fitting this lie to the artwork.
		ground_units_per_foot = ground_position.distance_to(cup_ground_position) / GameManager.putting_distance_feet
	else:
		ground_units_per_foot = maxf(course_to_ground_scale, 0.001)

	update_visual_position()

	var meter = get_node("../PuttingUI/PuttingPowerMeter")
	meter.putt_requested.connect(start_putt)



func get_starting_lie(offset: Vector2, edge_fraction: float) -> Vector2:
	var displacement: Vector2 = course_offset_to_ground(offset) - cup_ground_position
	var distance: float = displacement.length()
	if distance <= 0.001:
		return cup_ground_position

	# Map the outer part of the course green into more of the visible turf.
	# Blend in screen space so perspective cannot bunch front-edge lies near the cup.
	var direction: Vector2 = displacement / distance
	var edge: float = find_edge_distance(cup_ground_position, direction, 6000.0)
	if not is_finite(edge):
		return cup_ground_position + displacement

	# Preserve the fraction of the visible radius, leaving room for the sprite.
	if edge_fraction <= 0.0:
		return cup_ground_position + direction * minf(distance, edge * 0.92)
	var edge_screen := ground_to_screen(cup_ground_position + direction * edge)
	var fraction := clampf(edge_fraction, 0.0, 1.0) * 0.92
	return screen_to_ground(cup_screen_position.lerp(edge_screen, fraction))

func course_offset_to_ground(offset: Vector2) -> Vector2:
	return cup_ground_position + Vector2(offset.x, -offset.y) * maxf(course_to_ground_scale, 0.001)


func get_power_distance_ratio(power: float, center: float, width: float) -> float:
	if absf(power - center) <= width * 0.5:
		return 1.0
	return clampf(power, 0.0, 1.0) / maxf(center, 0.01)


func get_putt_direction(direction: Vector2, accuracy: float, perfect_width: float) -> Vector2:
	var error: float = clampf((accuracy - 0.5) * 2.0, -1.0, 1.0)
	if absf(accuracy - 0.5) <= perfect_width * 0.5:
		error = 0.0
	return direction.normalized().rotated(deg_to_rad(error * directional_error_degrees))


func start_putt(power: float, accuracy: float) -> void:
	if is_rolling or ball_in_cup:
		return

	var aim = get_node("../PuttingAim")
	if not aim.has_target:
		return

	var target: Vector2 = screen_to_ground(aim.aim_position)
	var direction: Vector2 = target - ground_position
	var target_distance: float = direction.length()

	if target_distance < 0.01:
		return

	putt_start_position = ground_position
	intended_putt_distance = maxf(target_distance, 1.0)

	GameManager.record_putt()

	var meter = get_node("../PuttingUI/PuttingPowerMeter")
	var power_ratio: float = get_power_distance_ratio(
		power, meter.perfect_power_center, meter.perfect_power_width
	)
	var shot_direction: Vector2 = get_putt_direction(
		direction, accuracy, meter.perfect_accuracy_width
	)

	var desired_distance: float = maxf(
		target_distance * power_ratio,
		0.0
	)

	var required_speed: float = sqrt(
		2.0 * rolling_friction * desired_distance
	)

	# Preserve the full distance response, including overpowered long putts.
	# Shortening presentation time must not cap physical travel distance.
	var launch_speed: float = required_speed
	velocity = shot_direction * launch_speed
	putt_time_scale = clampf(
		(launch_speed / maxf(rolling_friction, 1.0)) / 1.6, 1.0, 6.0
	)

	is_rolling = true
	aim.has_target = false
	aim.dragging = false
	aim.queue_redraw()

	# Play the putter sound when the accuracy meter finishes.
	# This happens at the same moment the ball begins rolling.
	var putter_sound: AudioStreamPlayer = get_node_or_null(
		"../Puttersound"
	)

	if putter_sound != null:
		if putter_sound.stream != null:
			putter_sound.play()
			print("PUTTER SOUND PLAYED")
		else:
			push_warning("Puttersound has no audio file assigned.")
	else:
		push_warning("Puttersound node not found in PuttingGreen.")


func _physics_process(delta: float) -> void:
	if not is_rolling:
		return
	# Small steps keep slope integration and cup capture stable at faster pacing.
	var simulated_delta: float = delta * putt_time_scale
	var steps: int = maxi(1, ceili(simulated_delta / (1.0 / 120.0)))
	for step in range(steps):
		if not is_rolling:
			break
		advance_putt(simulated_delta / float(steps))


func advance_putt(delta: float) -> void:
	var previous_position: Vector2 = ground_position

	var distance_traveled: float = ground_position.distance_to(
		putt_start_position
	)
	var progress: float = distance_traveled / intended_putt_distance

	if progress >= break_start:
		var local_slope: Vector2 = get_blended_slope(
			ground_to_screen(ground_position)
		)

		# As momentum fades, let cross-slope turn the ball more visibly.
		# The along-path component still controls uphill and downhill speed.
		var travel_direction: Vector2 = velocity.normalized()
		var cross_slope: Vector2 = local_slope - travel_direction * local_slope.dot(travel_direction)
		var slow_roll: float = 1.0 - smoothstep(60.0, 650.0, velocity.length())
		var break_acceleration: Vector2 = local_slope + cross_slope * (0.15 + slow_roll * 0.65)
		velocity += break_acceleration * break_strength_multiplier * delta

	var speed: float = velocity.length()

	if speed <= minimum_rolling_speed:
		if crosses_cup_opening(ground_position, ground_to_screen(ground_position), speed):
			sink_putt()
			return
		stop_putt()
		return

	var direction: Vector2 = velocity / speed
	var deceleration: float = maxf(rolling_friction, 0.001)
	var braking_distance: float = speed * speed / (2.0 * EDGE_BRAKING_DECELERATION)
	var edge_distance: float = find_edge_distance(ground_position, direction, braking_distance + speed * delta)
	if edge_distance < INF:
		# Begin braking before contact and use the available distance to come to rest.
		var stopping_deceleration: float = speed * speed / (2.0 * maxf(edge_distance, 0.001))
		deceleration = maxf(deceleration, stopping_deceleration)

	var moving_time: float = minf(delta, speed / deceleration)
	var new_speed: float = maxf(speed - deceleration * moving_time, 0.0)
	var travel: float = (speed + new_speed) * 0.5 * moving_time
	ground_position += direction * minf(travel, edge_distance)

	if new_speed <= minimum_rolling_speed or travel >= edge_distance:
		new_speed = 0.0

	var screen_position: Vector2 = ground_to_screen(
		ground_position
	)

	# Sweep the ball's center through the opening so rim grazes stay out.
	if crosses_cup_opening(previous_position, screen_position, new_speed):
		sink_putt()
		return

	var bounded_position: Vector2 = clamp_to_green(screen_position)
	if not bounded_position.is_equal_approx(screen_position):
		ground_position = screen_to_ground(bounded_position)
		stop_putt()
		return

	if new_speed <= 0.0:
		stop_putt()
		return

	velocity = velocity.normalized() * new_speed
	update_visual_position()


func crosses_cup_opening(previous_ground: Vector2, current_screen: Vector2, speed: float = 0.0) -> bool:
	if speed > maximum_capture_speed:
		return false
	# Slow balls can tip over the lip. Firmer rolls need a cleaner line.
	var radii := SLOW_CAPTURE_RADII.lerp(CUP_OPENING_RADII, smoothstep(30.0, 150.0, speed))
	var start: Vector2 = (ground_to_screen(previous_ground) - cup_screen_position) / radii
	var finish: Vector2 = (current_screen - cup_screen_position) / radii
	if finish.length_squared() <= 1.0:
		return true
	var center: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2.ZERO, start, finish)
	return center.length_squared() < 1.0


func stop_putt() -> void:
	velocity = Vector2.ZERO
	is_rolling = false
	update_visual_position()
	putt_finished.emit()


func get_blended_slope(screen_position: Vector2) -> Vector2:
	return get_parent().get_slope_at(screen_position)


func find_edge_distance(origin: Vector2, direction: Vector2, lookahead: float) -> float:
	var ray_end: Vector2 = origin + direction * lookahead
	var closest: float = INF
	for index in range(GREEN_OUTLINE.size()):
		var start: Vector2 = screen_to_ground(GREEN_OUTLINE[index])
		var end: Vector2 = screen_to_ground(GREEN_OUTLINE[(index + 1) % GREEN_OUTLINE.size()])
		var hit: Variant = Geometry2D.segment_intersects_segment(origin, ray_end, start, end)
		if hit != null:
			var distance: float = origin.distance_to(hit)
			if distance > 0.001:
				closest = minf(closest, distance)
	return closest


func clamp_to_green(point: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(point, GREEN_OUTLINE):
		return point

	var closest: Vector2 = GREEN_OUTLINE[0]
	for index in range(GREEN_OUTLINE.size()):
		var start: Vector2 = GREEN_OUTLINE[index]
		var end: Vector2 = GREEN_OUTLINE[(index + 1) % GREEN_OUTLINE.size()]
		var candidate: Vector2 = Geometry2D.get_closest_point_to_segment(point, start, end)
		if point.distance_squared_to(candidate) < point.distance_squared_to(closest):
			closest = candidate
	return closest


func ground_to_screen(point: Vector2) -> Vector2:
	var depth: float = maxf(point.y + camera_depth, 20.0)
	var perspective: float = camera_depth / depth

	var projected_y: float = horizon_y + (starting_ball_y - horizon_y) * perspective
	# Show front/back separation clearly while keeping the cup anchored.
	return Vector2(
		SCREEN_CENTER_X + point.x * perspective,
		cup_screen_position.y + (projected_y - cup_screen_position.y) * maxf(putting_depth_stretch, 0.001)
	)


func screen_to_ground(screen_point: Vector2) -> Vector2:
	# Invert the same depth framing before recovering physical ground distance.
	var projected_y: float = cup_screen_position.y + (
		(screen_point.y - cup_screen_position.y) / maxf(putting_depth_stretch, 0.001)
	)
	var screen_height: float = maxf(
		projected_y - horizon_y,
		5.0
	)

	var perspective: float = (
		screen_height / (starting_ball_y - horizon_y)
	)

	return Vector2(
		(screen_point.x - SCREEN_CENTER_X) / perspective,
		camera_depth / perspective - camera_depth
	)


func update_visual_position() -> void:
	var screen_position: Vector2 = ground_to_screen(
		ground_position
	)

	position = clamp_to_green(screen_position)
	# Keep the sprite inside the artwork at the side and foreground edges.
	position = position.clamp(Vector2(8, 0), Vector2(351, GREEN_OUTLINE[-1].y - 9.0))

	var depth: float = maxf(
		ground_position.y + camera_depth,
		20.0
	)

	var perspective: float = camera_depth / depth
	# Size is relative to the cup, rather than nearly invisible at cup depth.
	var cup_perspective: float = camera_depth / (cup_ground_position.y + camera_depth)
	var ball_scale: float = clampf(
		perspective / cup_perspective * ball_scale_at_cup,
		minimum_ball_scale,
		maximum_ball_scale
	)

	scale = Vector2(ball_scale, ball_scale)


func sink_putt() -> void:
	if ball_in_cup:
		return

	ball_in_cup = true
	is_rolling = false
	velocity = Vector2.ZERO

	ground_position = cup_ground_position
	update_visual_position()

	visible = false
	print("PUTT SUNK!")

	# Play the cup sound once, even if the scene changes.
	var source: AudioStreamPlayer = get_node_or_null("../CupSound")

	if source != null and source.stream != null:
		var cup_audio: AudioStreamPlayer = AudioStreamPlayer.new()

		cup_audio.stream = source.stream
		cup_audio.volume_db = source.volume_db
		cup_audio.bus = source.bus
		cup_audio.pitch_scale = source.pitch_scale

		get_tree().root.add_child(cup_audio)
		cup_audio.finished.connect(cup_audio.queue_free)
		cup_audio.play()

		print("CUP SOUND PLAYED")
	else:
		push_warning("CupSound node or audio stream not found.")

	GameManager.vibrate(80)
	putt_holed.emit()
	putt_finished.emit()


func _draw() -> void:
	if ball_in_cup:
		return

	# Match the course ball's six-pixel body and stepped dark outline.
	# The node's existing perspective scale still controls its apparent size.
	var cell: float = 1.5
	var radius_cells: int = 2
	draw_rect(Rect2(-4, 3, 8, 2), Color("#203A24"))

	for y in range(-radius_cells, radius_cells):
		for x in range(-radius_cells, radius_cells):
			var sample: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if sample.length_squared() > float(radius_cells * radius_cells):
				continue
			var origin: Vector2 = (Vector2(x, y) * cell).round()
			var end: Vector2 = (Vector2(x + 1, y + 1) * cell).round()
			draw_rect(Rect2(origin - Vector2.ONE, end - origin + Vector2(2, 2)), Color("#203A24"))

	for y in range(-radius_cells, radius_cells):
		for x in range(-radius_cells, radius_cells):
			var sample: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if sample.length_squared() > float(radius_cells * radius_cells):
				continue
			var tint: Color = Color("#FFF5DB") if y < radius_cells - 1 else Color("#B7D6B4")
			if x < 0 and y < 0:
				tint = Color.WHITE
			var origin: Vector2 = (Vector2(x, y) * cell).round()
			var end: Vector2 = (Vector2(x + 1, y + 1) * cell).round()
			draw_rect(Rect2(origin, end - origin), tint)
