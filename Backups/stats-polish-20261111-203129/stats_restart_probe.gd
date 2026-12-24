extends Node
func _ready() -> void:
	call_deferred("verify_restart")

func verify_restart() -> void:
	var stats: RefCounted = load("res://Scripts/stats_store.gd").new()
	stats.auto_save = false
	var path: String = "user://test_fore_stats_restart.json"
	var passed: bool = stats.load_save(path) == OK
	passed = passed and int(stats.data.counts.rounds) == 5 and int(stats.data.counts.aces) == 1
	passed = passed and stats.data.recent.size() == 5 and stats.data.handicap != null
	var id: String = str(stats.data.active.get("id", ""))
	passed = passed and not stats.record_hole(id, {"hole":1, "par":3, "strokes":1, "putts":0})
	print("FORE_STATS_FRESH_PROCESS_RELOAD: ", "PASS" if passed else "FAIL")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	get_tree().change_scene_to_file("res://stats.tscn")
