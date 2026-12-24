extends "res://retro_button.gd"

func _ready() -> void:
	super._ready()
	# Draw a consistent square border rather than inheriting the menu's green one.
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggled.connect(func(_muted: bool) -> void: queue_redraw())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _draw() -> void:
	var fill := Color("#5B6265") if button_pressed else Color("#173D27")
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), fill)
	# Two connected eighth notes, constructed from crisp white pixel blocks.
	var origin: Vector2 = ((size - Vector2(48, 48)) * 0.5).round()
	for block in [
		Rect2(16, 10, 20, 4),
		Rect2(16, 12, 4, 22),
		Rect2(32, 12, 4, 18),
		Rect2(10, 32, 10, 4),
		Rect2(12, 30, 8, 8),
		Rect2(26, 28, 10, 4),
		Rect2(28, 26, 8, 8)
	]:
		draw_rect(Rect2(origin + block.position, block.size), Color.WHITE)
	if button_pressed:
		# A stepped red slash reads clearly at native pixel resolution.
		for step in range(15):
			draw_rect(Rect2(origin + Vector2(9 + step * 2, 8 + step * 2), Vector2(4, 4)), Color("#F04444"))
	if has_focus():
		draw_rect(Rect2(Vector2(-3, -3), size + Vector2(6, 6)), Color.WHITE, false, 1.0)
