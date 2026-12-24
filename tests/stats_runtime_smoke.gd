extends Node
# Isolated integration fixture. Never writes to the player's statistics file.
var failures: int = 0
var checks: int = 0
var original: RefCounted
var fixture: RefCounted

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run_checks")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("STATS INTEGRATION: " + message)

func frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func run_checks() -> void:
	original = GameManager.stats
	fixture = load("res://Scripts/stats_store.gd").new()
	fixture.auto_save = false
	fixture.save_path = "user://test_fore_stats_runtime.json"
	GameManager.stats = fixture
	var main: Node = load("res://main_menu.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	main.get_node("StatsButton").pressed.emit()
	await frames()
	var screen: Node = get_tree().current_scene
	check(screen.scene_file_path == "res://stats.tscn", "Main menu STATS opens screen")
	check(fixture.data.recent.is_empty(), "Empty state does not invent scores")
	screen.go_back()
	await frames()
	main = get_tree().current_scene
	check(main.scene_file_path == "res://main_menu.tscn", "BACK returns to main menu")
	main.get_node("NewRoundButton").pressed.emit()
	await frames()
	var selection: Node = get_tree().current_scene
	check(selection.scene_file_path == "res://course_selection.tscn", "New Round still works")
	selection.get_node("PlayCourseButton").pressed.emit()
	await frames()
	var course: Node = get_tree().current_scene
	check(course.scene_file_path == "res://golf_course.tscn", "Course selection still launches gameplay")
	var ball: Node2D = course.get_node("GolfBall")
	ball.hit_ball(Vector2(180, 510), 35, 20)
	check(GameManager.total_strokes == 1 and not GameManager.stats_shot_token.is_empty(), "Real shot starts a unique scoring attempt")
	course.on_penalty_requested("water")
	check(fixture.data.counts.water_penalties == 1 and GameManager.total_strokes == 2, "Water penalty hook records one stroke and statistic")
	GameManager.record_penalty("water")
	check(GameManager.total_strokes == 2, "Repeated penalty cannot double-score")
	await get_tree().create_timer(0.7).timeout
	GameManager.total_strokes = 5
	ball.hole_out()
	await frames()
	check(fixture.data.counts.pars == 1 and fixture.data.counts.holes == 1, "Real course ball_holed signal saves lifetime score")
	check(fixture.data.handicap == null, "Incomplete live round does not change handicap")
	course.go_to_next_hole()
	await frames()
	course = get_tree().current_scene
	check(GameManager.hole_number == 2 and fixture.data.counts.holes == 1, "Next hole does not double-count prior event")
	ball = course.get_node("GolfBall")
	ball.position = course.cup_position + Vector2(-10, 5)
	GameManager.total_strokes = 2
	course.check_for_putting()
	await frames()
	var putting: Node = get_tree().current_scene
	check(putting.scene_file_path == "res://putting_green.tscn", "Course-to-putting transition still works")
	GameManager.total_strokes = 4
	GameManager.putt_count = 1
	putting.get_node("PuttingBall").sink_putt()
	await frames()
	check(fixture.data.counts.birdies == 1 and fixture.data.counts.one_putts == 1, "Real putt_holed signal saves trophy progress")
	GameManager.advance_to_next_hole()
	for number in range(3, 10):
		GameManager.hole_number = number
		GameManager.hole_par = 5
		GameManager.total_strokes = 5
		GameManager.putt_count = 2
		GameManager.save_completed_hole()
	check(fixture.data.counts.rounds == 1 and fixture.data.recent.size() == 1, "Ninth completed hole finalizes one official round")
	check(fixture.data.handicap == -2.0, "First actual 9-hole result normalizes to 18 holes")
	for index in range(4):
		var target: int = 18 if index % 2 == 0 else 9
		GameManager.start_new_round(target)
		for number in range(1, target + 1):
			GameManager.hole_number = number
			GameManager.hole_par = 4
			GameManager.total_strokes = 4 + (index if number == 1 else 0)
			GameManager.putt_count = 2
			GameManager.save_completed_hole()
	check(fixture.data.counts.rounds == 5, "Mixed 9- and 18-hole rounds finalize")
	check(fixture.save() == OK, "Runtime snapshot saves")
	var reloaded: RefCounted = load("res://Scripts/stats_store.gd").new()
	check(reloaded.load_save(fixture.save_path) == OK, "Runtime snapshot reloads")
	check(reloaded.data.counts == fixture.data.counts and reloaded.data.recent.size() == 5, "All progress and cards survive restart")
	reloaded.auto_save = false
	fixture = reloaded
	GameManager.stats = fixture
	get_tree().change_scene_to_file("res://main_menu.tscn")
	await frames()
	main = get_tree().current_scene
	main.get_node("StatsButton").pressed.emit()
	await frames()
	screen = get_tree().current_scene
	var recent: Node = screen.body.find_child("RecentScroll", true, false)
	check(recent.get_child(0).get_child_count() == 3, "Recent preview shows latest three selectable cards")
	var scroll: ScrollContainer = screen.body.find_child("TrophyScroll", true, false)
	scroll.scroll_vertical = 500
	await frames()
	check(scroll.scroll_vertical > 0, "Trophy list scrolls")
	recent.get_child(0).get_child(0).pressed.emit()
	await frames()
	check(screen.heading.text == "SCORECARD" and screen.view == "scorecard", "Selecting history opens complete scorecard")
	screen.go_back()
	check(screen.view == "overview", "Scorecard BACK restores history")
	screen.show_lifetime()
	check(screen.heading.text == "LIFETIME", "Lifetime totals open")
	var lifetime_text: String = all_text(screen.body)
	check(lifetime_text.contains("BEST 9-HOLE SCORE") and lifetime_text.contains("BEST 18-HOLE SCORE"), "Lifetime includes separate best scores")
	screen.go_back()
	var history_button: Button = screen.body.find_child("HistoryButton", true, false)
	history_button.pressed.emit()
	await frames()
	check(screen.view == "history", "ALL ROUNDS opens full stored history")
	var history_rows: Node = screen.body.find_child("HistoryScroll", true, false).get_child(0)
	check(history_rows.get_child_count() == 5, "Full history keeps all five fixture cards")
	history_rows.get_child(0).pressed.emit()
	await frames()
	check(screen.view == "scorecard", "History entry opens its scorecard")
	screen.go_back()
	check(screen.view == "history", "Scorecard BACK returns to the history it came from")
	screen.go_back()
	GameManager.start_new_round(9)
	GameManager.hole_par = 3
	GameManager.total_strokes = 1
	GameManager.putt_count = 0
	GameManager.save_completed_hole()
	await frames()
	check(fixture.data.counts.aces == 1 and screen.store.data.counts.aces == 1, "Open screen receives live progress updates")
	check(screen.body.size.x <= 336 and screen.body.get_combined_minimum_size().y <= screen.body.size.y + 1, "Populated UI fits 360x640")
	var trophy_scroll: ScrollContainer = screen.body.find_child("TrophyScroll", true, false)
	var entries: Node = trophy_scroll.get_child(0)
	check(entries.get_child_count() == 25, "Keep all 25 existing achievements")
	var counter: Label = screen.body.find_child("UnlockedTrophyCount", true, false)
	check(counter.text == "%d / 25" % fixture.unlocked_count(), "Counter represents unlocked trophies only")
	for definition in fixture.TROPHIES:
		var tile: Control = entries.get_node("Trophy_" + str(definition.id))
		var progress: ProgressBar = tile.find_child("Progress", true, false)
		check(progress.value == fixture.progress(definition) and progress.max_value == float(definition.target), "Saved trophy progress and targets remain correct")
		var description: Label = tile.find_child("Description", true, false)
		check(description.get_global_rect().end.x <= tile.get_global_rect().end.x - 6 and description.get_global_rect().end.y <= tile.get_global_rect().end.y - 6, "Trophy descriptions fit inside their row")
	screen.heading.text = "TEST DATA"
	print("FORE_STATS_INTEGRATION: ", checks, " checks, ", failures, " failures")
	# Leave a separate isolated snapshot for the fresh-process restart test.
	var restart_path: String = "user://test_fore_stats_restart.json"
	var restart_file := FileAccess.open(restart_path, FileAccess.WRITE)
	restart_file.store_string(JSON.stringify(fixture.data))
	restart_file.close()
	# The visible fixture is explicitly labeled; real player data stays untouched.
	GameManager.stats = original
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(fixture.save_path + suffix):
			DirAccess.remove_absolute(fixture.save_path + suffix)


func all_text(node: Node) -> String:
	var result: String = node.text if node is Label or node is Button else ""
	for child in node.get_children():
		result += "\n" + all_text(child)
	return result
