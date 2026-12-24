@tool
extends McpTestSuite
var paths: Array[String] = []

func suite_name() -> String:
	return "stats"

func store() -> RefCounted:
	var result: RefCounted = load("res://Scripts/stats_store.gd").new()
	result.auto_save = false
	result.save_path = "user://test_fore_stats_" + Crypto.new().generate_random_bytes(6).hex_encode() + ".json"
	paths.append(result.save_path)
	return result

func teardown() -> void:
	for path in paths:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)
	paths.clear()

func hole(number: int, strokes: int = 4, par: int = 4, putts: int = 2) -> Dictionary:
	return {"hole": number, "strokes": strokes, "par": par, "putts": putts}

func full_round(stats: RefCounted, target: int, difference: int = 0) -> String:
	var id: String = stats.begin_round(target, "Lakeside Links")
	var remaining: int = difference
	for number in range(1, target + 1):
		var offset: int = clampi(remaining, -3, 20)
		remaining -= offset
		assert_true(stats.record_hole(id, hole(number, 4 + offset)), "Accept completed hole")
	return id

func test_new_player_and_practice() -> void:
	var stats := store()
	assert_true(stats.data.handicap == null and stats.data.recent.is_empty(), "New players have no invented results")
	assert_true(stats.TROPHIES.size() == 25, "Twenty-five coherent trophies")
	var manager: Node = load("res://Scripts/game_manager.gd").new()
	track(manager)
	manager.stats = stats
	manager.total_strokes = 3
	manager.save_completed_hole()
	assert_true(stats.data.counts.holes == 0, "Direct practice without a started round does not count")

func test_hole_scoring_and_duplicate_event() -> void:
	var stats := store()
	var id: String = stats.begin_round(9)
	assert_true(stats.record_hole(id, hole(1, 3, 4, 1)), "Real completed hole counts")
	assert_true(stats.data.counts.birdies == 1 and stats.data.counts.one_putts == 1, "Birdie and one-putt update immediately")
	assert_true(not stats.record_hole(id, hole(1, 3, 4, 1)), "Duplicate event is rejected")
	assert_true(stats.data.counts.holes == 1, "Duplicate never increments lifetime holes")
	assert_true(stats.data.handicap == null and stats.data.recent.is_empty(), "Incomplete round cannot enter history or handicap")
	assert_true(not stats.record_hole(id, hole(3)), "Out-of-order holes cannot forge a complete card")

func test_each_score_category() -> void:
	var stats := store()
	var id: String = stats.begin_round(9)
	for index in range(7):
		stats.record_hole(id, hole(index + 1, index + 1, 4, 0))
	for key in ["albatrosses", "eagles", "birdies", "pars", "bogeys", "double_bogeys", "triple_bogeys"]:
		assert_true(int(stats.data.counts[key]) == 1, key + " counted exactly")
	assert_true(stats.data.counts.aces == 1, "An ace is tracked separately from relative score")

func test_restart_hole_cannot_duplicate() -> void:
	var stats := store()
	var manager: Node = load("res://Scripts/game_manager.gd").new()
	track(manager)
	manager.stats = stats
	manager.start_new_round(9)
	manager.total_strokes = 4
	manager.save_completed_hole()
	manager.reset_hole()
	manager.total_strokes = 4
	manager.save_completed_hole()
	assert_true(stats.data.counts.holes == 1 and stats.data.counts.pars == 1, "Restart preserves identity of recorded hole")
	manager.advance_to_next_hole()
	assert_true(stats.data.counts.holes == 1 and manager.hole_number == 2, "Next-hole caller does not double-save")

func test_penalty_tokens_and_persistence() -> void:
	var stats := store()
	stats.auto_save = true
	var id: String = stats.begin_round(9)
	var token: String = stats.begin_shot(id)
	assert_true(stats.record_penalty(id, token, "water"), "Real water event counts")
	assert_true(not stats.record_penalty(id, token, "water"), "Repeated penalty does not count twice")
	var second: String = stats.begin_shot(id)
	assert_true(stats.record_penalty(id, second, "out_of_bounds"), "OOB is distinct")
	var loaded := store()
	assert_true(loaded.load_save(stats.save_path) == OK, "Load after restart")
	assert_true(loaded.data.counts.water_penalties == 1 and loaded.data.counts.out_of_bounds_penalties == 1, "Penalties survive restart mid-round")
	assert_true(not loaded.record_penalty(id, token, "water"), "Penalty dedup survives restart")
	assert_true(loaded.data.recent.is_empty(), "Penalty alone cannot complete a round")

func test_midround_trophies_survive_restart() -> void:
	var stats := store()
	stats.auto_save = true
	var id: String = stats.begin_round(9)
	for number in range(1, 6):
		stats.record_hole(id, hole(number, 1, 3, 0))
	assert_true(stats.data.unlocked.has("ace"), "Rare trophy unlocks at actual target")
	var awards: int = stats.data.unlocked.size()
	stats.record_hole(id, hole(5, 1, 3, 0))
	assert_true(stats.data.unlocked.size() == awards, "No duplicate awards")
	var loaded := store()
	assert_true(loaded.load_save(stats.save_path) == OK, "Read immediately saved hole progress")
	assert_true(loaded.data.counts.aces == 5 and loaded.data.unlocked.has("ace"), "Quit mid-round preserves trophy")
	assert_true(loaded.data.handicap == null, "Partial round never changes handicap")
	assert_true(not loaded.record_hole(id, hole(5, 1, 3, 0)), "Restart cannot replay old hole reward")

func test_mixed_handicap_and_estimation_boundary() -> void:
	var stats := store()
	full_round(stats, 9, 3)
	assert_true(stats.data.handicap == 6.0 and stats.data.counts.rounds == 1, "First 9-hole round normalized to 18")
	assert_true(stats.data.handicap_change == null, "No prior calculation")
	full_round(stats, 18, 9)
	assert_true(stats.data.handicap == 7.5, "Mixed lengths weighted on equal 18-hole basis")
	full_round(stats, 9, -1)
	assert_true(absf(stats.data.handicap - 4.3) < 0.001, "First three use their average")
	full_round(stats, 18, 4)
	assert_true(absf(stats.data.handicap - 2.7) < 0.001 and stats.data.counts.rounds == 4, "Fourth uses best three, estimated label ends")
	assert_true(absf(stats.data.handicap_change - (-1.6)) < 0.001, "Change compares previous calculation")

func test_history_limit_and_lifetime_bests() -> void:
	var stats := store()
	for difference in range(12):
		full_round(stats, 9, difference)
	assert_true(stats.data.recent.size() == 10, "Store last ten only")
	assert_true(stats.data.counts.rounds == 12 and stats.data.counts.rounds_9 == 12, "Lifetime totals are not capped")
	assert_true(stats.data.best_9 == 36, "All-time best survives history trimming")
	assert_true(stats.data.best_18 == null, "Best lengths are separate")
	assert_true(stats.data.handicap == 6.0, "Use best three of last ten, not all-time results")

func test_round_finalization_is_idempotent() -> void:
	var stats := store()
	var id: String = full_round(stats, 18, 0)
	stats.finalize_round()
	stats.record_hole(id, hole(18))
	assert_true(stats.data.counts.rounds == 1 and stats.data.recent.size() == 1, "Repeated finalization never creates another round")
	assert_true(stats.data.counts.bogey_free_rounds == 1, "Bogey-free checks whole round")
	assert_true(stats.data.counts.best_par_streak == 18, "Longest streak is saved")
	assert_true(stats.data.best_18 == 72, "Best 18-hole raw strokes are saved")

func test_abandoned_round_and_streak_reset() -> void:
	var stats := store()
	var first: String = stats.begin_round(9)
	for number in range(1, 4):
		stats.record_hole(first, hole(number))
	var second: String = stats.begin_round(9)
	for number in range(1, 4):
		stats.record_hole(second, hole(number))
	assert_true(stats.data.counts.holes == 6 and stats.data.counts.best_par_streak == 3, "New round resets active streak, preserves earned holes")
	assert_true(not stats.record_hole(first, hole(4)), "Abandoned round cannot inject events into new round")
	assert_true(stats.data.recent.is_empty(), "Neither partial round enters history")

func test_atomic_save_backup_and_reload() -> void:
	var stats := store()
	var id: String = stats.begin_round(9)
	stats.record_hole(id, hole(1))
	assert_true(stats.save() == OK, "First save succeeds")
	stats.record_hole(id, hole(2))
	assert_true(stats.save() == OK, "Atomic overwrite succeeds")
	var loaded := store()
	assert_true(loaded.load_save(stats.save_path) == OK and loaded.data.counts.holes == 2, "Newest complete snapshot loads")
	var corrupt := FileAccess.open(stats.save_path, FileAccess.WRITE)
	corrupt.store_string("{broken")
	corrupt.close()
	var recovered := store()
	assert_true(recovered.load_save(stats.save_path) == OK, "Recover previous snapshot from backup")
	assert_true(recovered.data.counts.holes == 1, "Backup contains prior valid data")

func test_unknown_version_is_preserved() -> void:
	var stats := store()
	var future := FileAccess.open(stats.save_path, FileAccess.WRITE)
	future.store_string('{"version":999,"precious":"keep me"}')
	future.close()
	var loaded := store()
	assert_true(loaded.load_save(stats.save_path) == ERR_UNAVAILABLE, "Newer formats are not overwritten")
	assert_true(loaded.begin_round(9).is_empty(), "Writes remain blocked")
	assert_true(loaded.save() == ERR_UNAVAILABLE, "Saving is safely refused")
	assert_true(FileAccess.get_file_as_string(stats.save_path).contains("keep me"), "Original file stays intact")
