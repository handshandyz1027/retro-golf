
extends Node2D

@onready var putting_ball = $"../PuttingBall"
@onready var putting_meter = $"../PuttingUI/PuttingPowerMeter"

var aim_position: Vector2 = Vector2.ZERO
var has_target: bool = false
var dragging: bool = false

var aim_locked: bool = false
var previous_meter_stage: int = 0


func _process(_delta: float) -> void:
	# Lock aiming whenever the putting meters are active.
	if putting_meter.stage != 0:
		aim_locked = true
		dragging = false

	# Unlock only when the meters are reset and the ball is stopped.
	if aim_locked and putting_meter.stage == 0:
		if not putting_ball.is_rolling:
			aim_locked = false

	previous_meter_stage = putting_meter.stage


func _unhandled_input(event: InputEvent) -> void:
	if aim_locked or putting_meter.stage != 0 or putting_ball.is_rolling:
		dragging = false
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed

			if dragging:
				update_aim(get_global_mouse_position())

	elif event is InputEventMouseMotion and dragging:
		update_aim(get_global_mouse_position())


func update_aim(mouse_position: Vector2) -> void:
	# Prevent aim changes even if another script calls this function.
	if aim_locked or putting_meter.stage != 0 or putting_ball.is_rolling:
		return

	aim_position = putting_ball.clamp_to_green(mouse_position)

	has_target = true
	queue_redraw()


func _draw() -> void:
	if not has_target:
		return

	var p: Vector2 = to_local(aim_position)
	var outline := Color("#102b18")
	var white := Color("#ffffff")

	draw_arc(p, 9.0, 0.0, TAU, 24, outline, 3.0)
	draw_arc(p, 7.0, 0.0, TAU, 24, white, 2.0)

	draw_line(p + Vector2(-14, 0), p + Vector2(-5, 0), white, 2.0)
	draw_line(p + Vector2(5, 0), p + Vector2(14, 0), white, 2.0)
	draw_line(p + Vector2(0, -14), p + Vector2(0, -5), white, 2.0)
	draw_line(p + Vector2(0, 5), p + Vector2(0, 14), white, 2.0)
