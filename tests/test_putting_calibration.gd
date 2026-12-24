@tool
extends McpTestSuite

func suite_name() -> String:
	return "putting_calibration"

func make_ball() -> Node2D:
	var ball: Node2D = load("res://Scripts/putting_ball.gd").new()
	track(ball)
	ball.cup_ground_position = ball.screen_to_ground(ball.cup_screen_position)
	return ball

func test_projection_round_trip() -> void:
	var ball := make_ball()
	for screen in [Vector2(180, 325), Vector2(90, 300), Vector2(280, 500), Vector2(180, 275)]:
		var result: Vector2 = ball.ground_to_screen(ball.screen_to_ground(screen))
		assert_true(result.distance_to(screen) < 0.001, "Projection must invert without changing the lie")

func test_landing_sides_and_distance() -> void:
	var ball := make_ball()
	for offset in [Vector2(-30, -20), Vector2(30, -20), Vector2(-30, 20), Vector2(30, 20)]:
		var ground: Vector2 = ball.course_offset_to_ground(offset)
		var screen: Vector2 = ball.ground_to_screen(ground)
		assert_true(signf(screen.x - 180.0) == signf(offset.x), "Keep left/right")
		assert_true(signf(screen.y - 325.0) == signf(offset.y), "Keep front/back")
		assert_true(absf(ground.distance_to(ball.cup_ground_position) - offset.length() * 8.0) < 0.001, "Uniform ground scale")
	var pixels_per_yard: float = 1.19019
	var units_per_foot: float = 8.0 * pixels_per_yard / 3.0
	var offset := Vector2(20, -10)
	var feet: float = ball.course_offset_to_ground(offset).distance_to(ball.cup_ground_position) / units_per_foot
	assert_true(absf(feet - offset.length() / pixels_per_yard * 3.0) < 0.001, "Course and putting feet agree")

func test_ball_size_at_camera_depths() -> void:
	var ball := make_ball()
	ball.ground_position = ball.cup_ground_position
	ball.update_visual_position()
	assert_true(absf(ball.scale.x - 1.25) < 0.001, "Cup ball has ten-pixel outlined diameter")
	var cup_scale: float = ball.scale.x
	ball.ground_position = Vector2.ZERO
	ball.update_visual_position()
	assert_true(ball.scale.x > cup_scale, "Near-camera ball must be larger")
	ball.ground_position = ball.cup_ground_position + Vector2(0, 600)
	ball.update_visual_position()
	assert_true(ball.scale.x < cup_scale, "Far ball must be smaller")

func test_flat_putt_distance_and_frame_rate() -> void:
	var parent: Node2D = load("res://Scripts/putting_green.gd").new()
	track(parent)
	parent.green_side_slope = 0.0
	parent.green_vertical_slope = 0.0
	for hz in [60.0, 120.0, 240.0]:
		for ratio in [0.5, 1.0, 1.14]:
			var ball := make_ball()
			parent.add_child(ball)
			ball.cup_ground_position = Vector2(100000, 777.7778)
			ball.cup_screen_position.x = 100000.0
			ball.ground_position = Vector2(-60, ball.screen_to_ground(Vector2(180, 325)).y)
			ball.putt_start_position = ball.ground_position
			ball.intended_putt_distance = 100.0
			ball.velocity = Vector2(sqrt(2.0 * ball.rolling_friction * 100.0 * ratio), 0)
			ball.is_rolling = true
			for frame in range(2000):
				if not ball.is_rolling:
					break
				ball.advance_putt(1.0 / hz)
			var traveled: float = ball.ground_position.x + 60.0
			assert_true(not ball.is_rolling, "Putt must stop")
			assert_true(absf(traveled - 100.0 * ratio) < 0.03, "Distance must follow power at every frame rate")
			parent.remove_child(ball)

func test_power_band_and_accuracy() -> void:
	var ball := make_ball()
	assert_true(absf(ball.get_power_distance_ratio(0.4375, 0.875, 0.075) - 0.5) < 0.0001, "Half power means half target distance")
	for power in [0.85, 0.875, 0.9]:
		assert_true(ball.get_power_distance_ratio(power, 0.875, 0.075) == 1.0, "Highlighted power band matches target")
	assert_true(ball.get_power_distance_ratio(1.0, 0.875, 0.075) > 1.14, "Overpower travels beyond target")
	var straight: Vector2 = Vector2.UP
	for accuracy in [0.45, 0.5, 0.55]:
		assert_true(ball.get_putt_direction(straight, accuracy, 0.12).distance_to(straight) < 0.001, "Perfect accuracy stays on line")
	var left: Vector2 = ball.get_putt_direction(straight, 0.0, 0.12)
	var right: Vector2 = ball.get_putt_direction(straight, 1.0, 0.12)
	assert_true(absf(left.angle_to(straight) + right.angle_to(straight)) < 0.001, "Misses are symmetric")
	assert_true(absf(absf(rad_to_deg(left.angle_to(straight))) - 12.0) < 0.001, "Maximum accuracy error is 12 degrees")

func test_front_edge_has_readable_separation() -> void:
	var ball := make_ball()
	# Current front edge is around y=125, with the cup at y=103.
	var front: Vector2 = ball.course_offset_to_ground(Vector2(0, 22))
	var screen: Vector2 = ball.ground_to_screen(front)
	assert_true(screen.y - ball.cup_screen_position.y > 60.0, "Front-edge lie must look clearly short of the cup")
	assert_true(screen.y < 540.0, "Front-edge ball stays clear of putting controls")
	assert_true(ball.screen_to_ground(screen).distance_to(front) < 0.001, "Framing must not alter physical lie")
	assert_true(ball.ground_to_screen(ball.cup_ground_position).distance_to(ball.cup_screen_position) < 0.001, "Cup remains anchored")

func test_edge_lies_follow_visible_green() -> void:
	var ball := make_ball()
	for offset in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var outer: Vector2 = ball.ground_to_screen(ball.get_starting_lie(offset * 24.0, 0.98))
		var inner: Vector2 = ball.ground_to_screen(ball.get_starting_lie(offset * 12.0, 0.49))
		var cup: Vector2 = ball.cup_screen_position
		assert_true((outer - cup).dot(offset) > 75.0, "Edge lies start well away from the pin")
		assert_true(inner.distance_to(cup.lerp(outer, 0.5)) < 0.01, "Halfway lies preserve screen fraction")

func test_cup_lip_and_speed() -> void:
	var ball := make_ball()
	var cup: Vector2 = ball.cup_screen_position
	var start: Vector2 = ball.screen_to_ground(cup + Vector2(4, -6))
	assert_true(ball.crosses_cup_opening(start, cup + Vector2(4, -5), 10.0), "Slow overlap drops")
	assert_true(not ball.crosses_cup_opening(start, cup + Vector2(4, -5), 180.0), "Firm graze stays out")
	assert_true(not ball.crosses_cup_opening(start, cup, 300.0), "Overhit putts skip the cup")
