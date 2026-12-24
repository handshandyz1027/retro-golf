
@tool
extends Node2D

# ============================================================
# WIND GAUGE
# Andy Foslin's FORE!
#
# Generates realistic arcade-style wind conditions.
# Light winds are common, strong winds are rare.
# ============================================================

@export_group("Wind Settings")
@export_range(1.0, 18.0, 1.0) var wind_speed_mph: float = 5.0
@export_range(0.0, 359.0, 1.0) var wind_direction_degrees: float = 45.0

@onready var wind_arrow: Node2D = $WindArrow
@onready var wind_label: Label = $WindLabel


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	generate_wind()
	GameManager.settings_changed.connect(update_wind_display)
	update_wind_display()

	print("WIND SPEED: ", wind_speed_mph, " MPH")
	print("WIND DIRECTION: ", wind_direction_degrees, " DEGREES")


# ------------------------------------------------------------
# GENERATE WEIGHTED RANDOM WIND
# ------------------------------------------------------------

func generate_wind() -> void:
	var roll: int = randi_range(1, 100)

	if roll <= 45:
		# 45% chance: light wind
		wind_speed_mph = float(randi_range(1, 5))

	elif roll <= 80:
		# 35% chance: moderate wind
		wind_speed_mph = float(randi_range(6, 10))

	elif roll <= 97:
		# 17% chance: breezy
		wind_speed_mph = float(randi_range(11, 15))

	else:
		# 3% chance: strong wind
		wind_speed_mph = float(randi_range(16, 18))

	wind_direction_degrees = float(randi_range(0, 359))


# ------------------------------------------------------------
# UPDATE WIND DISPLAY
# ------------------------------------------------------------

func get_effective_wind_speed() -> float:
	if Engine.is_editor_hint():
		return maxf(1.0, wind_speed_mph)
	return GameManager.effective_wind_speed(wind_speed_mph)


func update_wind_display() -> void:
	var enabled: bool = Engine.is_editor_hint() or GameManager.wind_enabled
	wind_arrow.visible = enabled
	wind_arrow.rotation_degrees = wind_direction_degrees
	wind_label.text = str(int(maxf(1.0, wind_speed_mph))) + " MPH" if enabled else "WIND OFF"
