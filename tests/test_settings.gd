@tool
extends McpTestSuite

func suite_name() -> String:
	return "settings"

func manager() -> Node:
	var settings: Node = load("res://Scripts/game_manager.gd").new()
	track(settings)
	return settings

func test_save_reload() -> void:
	var first := manager()
	first.set_music_volume(37.0)
	first.set_sfx_volume(64.0)
	first.set_haptics_enabled(false)
	first.set_wind_enabled(false)
	first.music_muted = true
	var path: String = "user://fore_settings_test.cfg"
	assert_true(first.save_settings(path) == OK, "Save must succeed")
	var second := manager()
	assert_true(second.load_settings(path) == OK, "Reload must succeed")
	assert_true(second.music_volume == 37.0, "Music volume persists")
	assert_true(second.sfx_volume == 64.0, "SFX volume persists")
	assert_true(second.music_muted, "Legacy mute persists")
	assert_true(not second.haptics_enabled and not second.wind_enabled, "Toggles persist")
	DirAccess.remove_absolute(path)

func test_volume_limits_and_legacy_mute() -> void:
	var settings := manager()
	settings.set_music_volume(200.0)
	settings.set_sfx_volume(-10.0)
	assert_true(settings.music_volume == 100.0, "Music clamps at 100")
	assert_true(settings.sfx_volume == 0.0, "SFX clamps at zero")
	settings.set_music_volume(0.0)
	assert_true(settings.music_muted, "Zero music updates existing mute button")
	settings.music_muted = false
	assert_true(settings.music_volume > 0.0 and not settings.music_muted, "Existing music button restores audible music")
	settings.set_music_volume(25.0)
	assert_true(not settings.music_muted, "Slider unmutes music")

func test_wind_switch_and_minimum() -> void:
	var settings := manager()
	settings.set_wind_enabled(false)
	for speed in [0.0, 1.0, 5.0, 18.0]:
		assert_true(settings.effective_wind_speed(speed) == 0.0, "OFF disables wind")
	settings.set_wind_enabled(true)
	assert_true(settings.effective_wind_speed(0.0) == 1.0, "ON enforces minimum 1 mph")
	assert_true(settings.effective_wind_speed(18.0) == 18.0, "ON retains generated wind")

func test_haptics_off_blocks_feedback() -> void:
	var settings := manager()
	settings.set_haptics_enabled(false)
	assert_true(not settings.vibrate(35), "OFF must bypass device vibration")
