
extends Node

signal settings_changed
# Statistics are isolated from settings and existing per-round scorekeeping.
var stats: RefCounted = preload("res://Scripts/stats_store.gd").new()
var stats_round_id: String = ""
var stats_shot_token: String = ""
const SETTINGS_PATH: String = "user://fore_settings.cfg"
var music_volume: float = 100.0
var sfx_volume: float = 100.0
var haptics_enabled: bool = true
var wind_enabled: bool = true
var _music_muted: bool = false
var music_muted: bool:
	get:
		return _music_muted or music_volume <= 0.0
	set(value):
		_music_muted = value
		if not value and music_volume <= 0.0:
			music_volume = 100.0
		_commit_settings()
var _settings_loaded: bool = false
var _settings_overlay: CanvasLayer
var _settings_was_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	stats.load_save()
	_ensure_audio_bus(&"Music")
	_ensure_audio_bus(&"SFX")
	get_tree().node_added.connect(_route_audio)
	_route_audio_tree(get_tree().root)
	apply_audio_settings()

func _ensure_audio_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, &"Master")

func _route_audio(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		if node.name == &"MusicManager":
			node.bus = &"Music"
			node.process_mode = Node.PROCESS_MODE_ALWAYS
		elif node.bus == &"Master":
			node.bus = &"SFX"

func _route_audio_tree(node: Node) -> void:
	_route_audio(node)
	for child in node.get_children():
		_route_audio_tree(child)

func apply_audio_settings() -> void:
	_ensure_audio_bus(&"Music")
	_ensure_audio_bus(&"SFX")
	for pair in [[&"Music", music_volume], [&"SFX", sfx_volume]]:
		var index: int = AudioServer.get_bus_index(pair[0])
		var percent: float = clampf(float(pair[1]), 0.0, 100.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent / 100.0, 0.0001)))
		AudioServer.set_bus_mute(index, percent <= 0.0 or (pair[0] == &"Music" and _music_muted))
	var music: AudioStreamPlayer = get_node_or_null("/root/MusicManager")
	if music != null:
		music.stream_paused = music_muted

func _commit_settings() -> void:
	if is_inside_tree() and not Engine.is_editor_hint():
		apply_audio_settings()
	settings_changed.emit()
	if _settings_loaded and is_inside_tree():
		save_settings()

func set_music_volume(percent: float) -> void:
	music_volume = clampf(percent, 0.0, 100.0)
	_music_muted = music_volume <= 0.0
	_commit_settings()

func set_sfx_volume(percent: float) -> void:
	sfx_volume = clampf(percent, 0.0, 100.0)
	_commit_settings()

func set_haptics_enabled(enabled: bool) -> void:
	haptics_enabled = enabled
	if not enabled:
		for device in Input.get_connected_joypads():
			Input.stop_joy_vibration(device)
	_commit_settings()

func set_wind_enabled(enabled: bool) -> void:
	wind_enabled = enabled
	_commit_settings()

func effective_wind_speed(speed: float) -> float:
	return maxf(1.0, speed) if wind_enabled else 0.0

func vibrate(duration_ms: int = 35) -> bool:
	if not haptics_enabled or Engine.is_editor_hint():
		return false
	if OS.has_feature("mobile") or OS.has_feature("web"):
		Input.vibrate_handheld(duration_ms)
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, 0.15, 0.3, float(duration_ms) / 1000.0)
	return true

func save_settings(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "music_muted", _music_muted)
	config.set_value("gameplay", "haptics_enabled", haptics_enabled)
	config.set_value("gameplay", "wind_enabled", wind_enabled)
	return config.save(path)

func _volume_value(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		return clampf(float(value), 0.0, 100.0) if is_finite(float(value)) else fallback
	return fallback

func load_settings(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	var result: Error = config.load(path)
	if result == OK:
		music_volume = _volume_value(config.get_value("audio", "music_volume", 100.0), 100.0)
		sfx_volume = _volume_value(config.get_value("audio", "sfx_volume", 100.0), 100.0)
		var muted: Variant = config.get_value("audio", "music_muted", false)
		_music_muted = muted if muted is bool else false
		var haptics: Variant = config.get_value("gameplay", "haptics_enabled", true)
		haptics_enabled = haptics if haptics is bool else true
		var wind: Variant = config.get_value("gameplay", "wind_enabled", true)
		wind_enabled = wind if wind is bool else true
	_settings_loaded = true
	return result

func open_settings() -> void:
	if is_instance_valid(_settings_overlay):
		return
	var scene: PackedScene = load("res://settings.tscn")
	_settings_overlay = scene.instantiate()
	_settings_was_paused = get_tree().paused
	_settings_overlay.closed.connect(_close_settings)
	get_tree().root.add_child(_settings_overlay)
	get_tree().paused = true

func _close_settings() -> void:
	get_tree().paused = _settings_was_paused
	_settings_overlay = null
	var current: Node = get_tree().current_scene
	if current != null and current.has_method("_update_music_button"):
		current.call("_update_music_button")


var hole_number: int = 1
var hole_par: int = 4

var total_strokes: int = 0
var putt_count: int = 0

func record_shot() -> void:
	if not stats_round_id.is_empty():
		stats_shot_token = stats.begin_shot(stats_round_id)
	vibrate(35)
	total_strokes += 1
	print("STROKES: ", total_strokes)

func record_putt() -> void:
	if not stats_round_id.is_empty():
		stats_shot_token = stats.begin_shot(stats_round_id)
	vibrate(20)
	total_strokes += 1
	putt_count += 1
	print("STROKES: ", total_strokes, " | PUTTS: ", putt_count)
func get_score_name() -> String:
	if total_strokes == 1:
		return "HOLE IN ONE!"
	var difference: int = total_strokes - hole_par

	match difference:
		-3:
			return "ALBATROSS!"
		-2:
			return "EAGLE!"
		-1:
			return "BIRDIE!"
		0:
			return "PAR!"
		1:
			return "BOGEY"
		2:
			return "DOUBLE BOGEY"
		3:
			return "TRIPLE BOGEY"
		_:
			if difference < -3:
				return "AMAZING!"
			return str(difference) + " OVER PAR"


func reset_hole() -> void:
	stats_shot_token = ""
	total_strokes = 0
	putt_count = 0

	putting_start_position = Vector2.ZERO
	putting_distance_feet = 0.0
	putting_edge_fraction = 0.0

var putting_start_position: Vector2 = Vector2.ZERO
var putting_distance_feet: float = 0.0
var putting_edge_fraction: float = 0.0
# Course-space transfer data; reset distance gates whether a transfer is active.
var putting_cup_position: Vector2 = Vector2(180.0, 125.0)
var putting_pixels_per_yard: float = 1.0

# Round scorecard
var round_holes: int = 9	
var completed_holes: Array[Dictionary] = []


func save_completed_hole(pending_front_nine: bool = false) -> void:
	if total_strokes < 1:
		return
	# Prevent saving the same hole twice.
	for hole in completed_holes:
		if int(hole["hole"]) == hole_number:
			return

	completed_holes.append({
		"hole": hole_number,
		"par": hole_par,
		"strokes": total_strokes,
		"putts": putt_count,
		"score": total_strokes - hole_par
	})

	if not stats_round_id.is_empty():
		stats.record_hole(stats_round_id, completed_holes.back(), pending_front_nine)

	print("HOLE SAVED: ", hole_number)
	print("SCORECARD: ", completed_holes)


func get_round_score() -> int:
	var score: int = 0

	for hole in completed_holes:
		score += int(hole["score"])

	return score


func get_round_strokes() -> int:
	var strokes: int = 0

	for hole in completed_holes:
		strokes += int(hole["strokes"])

	return strokes


func advance_to_next_hole() -> bool:
	save_completed_hole()

	if hole_number >= round_holes:
		return false

	hole_number += 1
	reset_hole()
	return true

func get_round_par() -> int:
	var total_par: int = 0

	for hole in completed_holes:
		total_par += int(hole["par"])

	return total_par


func get_round_putts() -> int:
	var total_putts: int = 0

	for hole in completed_holes:
		total_putts += int(hole["putts"])

	return total_putts


func is_final_hole() -> bool:
	return hole_number >= round_holes


func start_new_round(number_of_holes: int = 9, course_name: String = "Lakeside Links") -> void:
	stats_round_id = stats.begin_round(number_of_holes, course_name)
	round_holes = number_of_holes
	hole_number = 1
	hole_par = 4
	completed_holes.clear()
	reset_hole()

	putting_start_position = Vector2.ZERO
	putting_distance_feet = 0.0
	putting_edge_fraction = 0.0

	print("NEW ROUND STARTED: ", round_holes, " HOLES")


# Only real penalty requests reach this function; shot tokens make repeat signals harmless.
func record_penalty(kind: String) -> void:
	if kind not in ["water", "out_of_bounds"]:
		return
	if not stats_round_id.is_empty():
		if not stats.record_penalty(stats_round_id, stats_shot_token, kind):
			return
	total_strokes += 1
