
extends Control

signal next_hole_pressed

const BG_COLOR: Color = Color("#18251B")
const BORDER_COLOR: Color = Color("#8CC56C")
const PANEL_COLOR: Color = Color("#304C32")
const TEXT_COLOR: Color = Color("#FFFFFF")
const ACCENT_COLOR: Color = Color("#B4DF7D")

var hole_number: int = 1
var hole_par: int = 4
var hole_strokes: int = 3

var next_button_rect: Rect2 = Rect2(60, 465, 240, 55)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func set_results(number: int, par: int, strokes: int) -> void:
	hole_number = number
	hole_par = par
	hole_strokes = strokes
	queue_redraw()


func get_score_name() -> String:
	var difference: int = hole_strokes - hole_par

	if hole_strokes == 1:
		return "HOLE IN ONE!"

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
			return "BOGEY!"
		2:
			return "DOUBLE BOGEY!"
		3:
			return "TRIPLE BOGEY!"
		_:
			if difference < -3:
				return "INCREDIBLE!"
			return "HOLE COMPLETE!"


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR)

	draw_rect(
		Rect2(25, 130, 310, 400),
		BORDER_COLOR,
		false,
		3.0
	)

	draw_string(
		font,
		Vector2(62, 185),
		"HOLE %d COMPLETE" % hole_number,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		23,
		ACCENT_COLOR
	)

	draw_string(
		font,
		Vector2(45, 275),
		get_score_name(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		28,
		TEXT_COLOR
	)

	var labels: Array[String] = ["PAR", "STROKES", "SCORE"]
	var score_difference: int = hole_strokes - hole_par
	var score_text: String = str(score_difference)

	if score_difference > 0:
		score_text = "+" + score_text

	var values: Array[String] = [
		str(hole_par),
		str(hole_strokes),
		score_text
	]

	for i in range(3):
		var x: float = 40.0 + i * 96.0

		draw_rect(
			Rect2(x, 330, 88, 95),
			PANEL_COLOR
		)

		draw_string(
			font,
			Vector2(x + 8, 360),
			labels[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			ACCENT_COLOR
		)

		draw_string(
			font,
			Vector2(x + 24, 402),
			values[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			27,
			TEXT_COLOR
		)

	draw_rect(next_button_rect, BORDER_COLOR)

	draw_string(
		font,
		Vector2(100, 499),
		"NEXT HOLE >",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		22,
		BG_COLOR
	)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if next_button_rect.has_point(event.position):
				next_hole_pressed.emit()

	if event is InputEventScreenTouch:
		if event.pressed:
			if next_button_rect.has_point(event.position):
				next_hole_pressed.emit()
	
