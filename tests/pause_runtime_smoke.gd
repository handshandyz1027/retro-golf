extends Node
# Real gameplay instances with an isolated in-memory store; never writes player stats.
var checks: int = 0
var failures: int = 0
var fixture: RefCounted
var original: RefCounted

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run_checks")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("PAUSE TEST: " + message)

func frames(count: int = 2) -> void:
	for index in range(count):
		await get_tree().process_frame

func wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout

func snapshot(ball: Node, meter: Node) -> Array:
	var values: Array = [ball.position, GameManager.total_strokes, GameManager.putt_count, meter.stage]
	if ball.has_method("hit_ball"):
		values.append_array([ball.flight_progress, ball.bounce_progress, ball.roll_progress, ball.is_flying, ball.is_moving, ball.bounce_number, meter.power_progress, meter.accuracy_progress])
	else:
		values.append_array([ball.ground_position, ball.velocity, ball.is_rolling, meter.power, meter.accuracy])
	return values

func assert_frozen(pause: Node, ball: Node, meter: Node, description: String) -> void:
	pause.open_menu()
	var before: Array = snapshot(ball, meter)
	await wait_seconds(0.2)
	check(before == snapshot(ball, meter), description)
	check(get_tree().paused and pause.opened, "SceneTree remains paused")
	pause.resume_game()

func run_checks() -> void:
	original = GameManager.stats
	fixture = load("res://Scripts/stats_store.gd").new()
	fixture.auto_save = false
	GameManager.stats = fixture
	GameManager.start_new_round(9)
	var game: Node = load("res://golf_course.tscn").instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	await frames()
	var pause: Node = game.get_node("PauseMenu")
	var ball: Node = game.get_node("GolfBall")
	var meter: Node = game.get_node("ShotUI/ShotMeters")
	# Keep this fixture's landing reproducible; production wind generation is untouched.
	game.get_node("WindGauge").wind_speed_mph = 1.0
	game.get_node("WindGauge").wind_direction_degrees = 0.0
	game.get_node("GameHUD/MenuButton").pressed.emit()
	check(pause.opened and get_tree().paused, "Existing MENU opens real pause")
	var old_position: Vector2 = ball.position
	var wind: Array = [game.get_node("WindGauge").wind_speed_mph, game.get_node("WindGauge").wind_direction_degrees]
	for child in pause.pause_panel.get_children():
		if child is Button:
			check(Rect2(Vector2.ZERO, Vector2(360, 640)).encloses(child.get_global_rect()), "Pause button fits native portrait")
	check(pause.pause_panel.get_node("ResumeButton") is Button, "Real text buttons are used")
	var resume: Button = pause.resume_button
	var rest: Vector2 = resume.position
	resume.button_down.emit()
	check(resume.position == rest + Vector2(0, 2), "Pressed button visibly depresses")
	resume.button_up.emit()
	check(resume.position == rest, "Button returns to rest")
	check(resume.get_theme_stylebox("disabled").bg_color != resume.get_theme_stylebox("normal").bg_color, "Disabled appearance is distinct")
	pause.pause_panel.get_node("SettingsButton").pressed.emit()
	await frames()
	check(is_instance_valid(GameManager._settings_overlay) and get_tree().paused, "Existing settings opens while paused")
	var settings: Node = GameManager._settings_overlay
	settings.get_node("Screen/BackButton").pressed.emit()
	await frames()
	check(not is_instance_valid(GameManager._settings_overlay) and pause.opened and get_tree().paused, "Settings BACK returns to paused round")
	pause.pause_panel.get_node("MainMenuButton").pressed.emit()
	check(pause.quit_panel.visible and not pause.pause_panel.visible, "MAIN MENU requests confirmation")
	pause.cancel_button.pressed.emit()
	check(pause.pause_panel.visible and get_tree().current_scene == game, "CANCEL keeps the current round")
	resume.pressed.emit()
	check(not get_tree().paused and ball.position == old_position, "RESUME retains ball position")
	check(wind == [game.get_node("WindGauge").wind_speed_mph, game.get_node("WindGauge").wind_direction_degrees], "RESUME retains wind")
	var aim: Node = game.get_node("AimSystem")
	aim.update_target(Vector2(180, 450))
	meter.advance_meter()
	await frames()
	var target: Vector2 = aim.target_position
	await assert_frozen(pause, ball, meter, "Power meter freezes without losing progress")
	check(target == aim.target_position, "Aim survives pause")
	# Launch through the actual existing shot meter and observe flight, bounce and roll.
	meter.advance_meter()
	meter.power_step = 35
	meter.accuracy_step = 20
	meter.advance_meter()
	check(ball.is_flying and GameManager.total_strokes == 1, "Shot launches exactly once")
	await assert_frozen(pause, ball, meter, "Ball flight freezes at exact progress")
	var saw_bounce: bool = false
	var saw_roll: bool = false
	for index in range(240):
		if ball.bounce_number > 0 and not saw_bounce:
			saw_bounce = true
			await assert_frozen(pause, ball, meter, "Bounce freezes and resumes")
		if not ball.is_flying and ball.bounce_number == 0 and ball.is_moving and not saw_roll:
			saw_roll = true
			await assert_frozen(pause, ball, meter, "Roll freezes and resumes")
		if not ball.is_flying and not ball.is_moving:
			break
		await frames(1)
	check(saw_bounce, "Real shot traverses bounce")
	check(saw_roll, "Real shot traverses roll")
	check(GameManager.total_strokes == 1, "Pausing never duplicates strokes")
	for index in range(12):
		pause.open_menu()
		pause.open_menu()
		pause.resume_game()
	check(game.get_node("PauseMenu") == pause and not get_tree().paused, "Repeated pause cycles do not duplicate menus")
	pause._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var focus_snapshot: Array = snapshot(ball, meter)
	pause._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait_seconds(0.1)
	check(get_tree().paused and focus_snapshot == snapshot(ball, meter), "Focus return preserves state and waits for RESUME")
	pause.resume_game()
	# A real penalty reset must wait during pause instead of firing behind the modal.
	game.on_penalty_requested("water")
	pause.open_menu()
	var penalty_position: Vector2 = ball.position
	await wait_seconds(0.75)
	check(ball.position == penalty_position and game.get_node("PenaltyUI/PenaltyLabel").visible, "Penalty timer freezes during pause")
	pause.resume_game()
	await wait_seconds(0.7)
	check(not game.get_node("PenaltyUI/PenaltyLabel").visible, "Penalty timer finishes after resume")
	# Completed hole achievements remain while an unfinished round is abandoned.
	GameManager.total_strokes = 4
	GameManager.hole_par = 5
	GameManager.save_completed_hole()
	GameManager.hole_number = 2
	GameManager.reset_hole()
	var earned: Dictionary = fixture.data.counts.duplicate(true)
	var unlocked: Dictionary = fixture.data.unlocked.duplicate(true)
	pause.open_menu()
	pause.confirm_quit()
	pause.quit_panel.get_node("QuitButton").pressed.emit()
	await frames()
	check(get_tree().current_scene.scene_file_path == "res://main_menu.tscn" and not get_tree().paused, "QUIT opens existing main menu and unpauses")
	check(fixture.data.counts == earned and fixture.data.unlocked == unlocked and fixture.data.recent.is_empty(), "QUIT preserves earned progress without completing round")
	check(MusicManager.playing or GameManager.music_muted, "Existing main menu music behavior resumes")
	get_tree().current_scene.queue_free()
	await frames()
	game = load("res://putting_green.tscn").instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	await frames()
	pause = game.get_node("PauseMenu")
	ball = game.get_node("PuttingBall")
	meter = game.get_node("PuttingUI/PuttingPowerMeter")
	pause.menu_button.pressed.emit()
	check(get_tree().paused and pause.opened, "Putting MENU opens the same modal")
	pause.resume_game()
	game.get_node("PuttingAim").update_aim(Vector2(230, 380))
	meter.advance_meter()
	await frames()
	await assert_frozen(pause, ball, meter, "Putting power meter freezes")
	meter.advance_meter()
	await assert_frozen(pause, ball, meter, "Putting accuracy meter freezes")
	meter.power = 0.8
	meter.accuracy = 0.5
	meter.advance_meter()
	check(ball.is_rolling, "Real putt starts")
	await assert_frozen(pause, ball, meter, "Putt position and velocity freeze")
	var putt_start: Vector2 = ball.ground_position
	await frames(4)
	check(ball.ground_position != putt_start and GameManager.putt_count == 1, "Putt continues without duplicate score")
	pause.open_menu()
	pause.open_settings()
	await frames()
	GameManager._settings_overlay.close()
	await frames()
	check(get_tree().paused and pause.opened, "Putting Settings BACK also stays paused")
	GameManager.stats = original
	GameManager.stats_round_id = ""
	GameManager.stats_shot_token = ""
	print("FORE_PAUSE_RUNTIME: %d checks, %d failures" % [checks, failures])
