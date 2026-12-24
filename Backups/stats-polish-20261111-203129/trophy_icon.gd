extends Control
var kind: String = "cup"
var unlocked: bool = false

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(32, 32))
	var edge := Color("#E4D17A") if unlocked else Color("#688573")
	var ink := Color("#FFF8CF") if unlocked else Color("#A4B6AA")
	draw_rect(Rect2(1, 1, 30, 30), Color("#071C11"))
	draw_rect(Rect2(1, 1, 30, 30), edge, false, 2)
	match kind:
		"flag":
			draw_rect(Rect2(5, 23, 22, 4), Color("#427D36"))
			draw_rect(Rect2(13, 6, 3, 20), ink)
			draw_rect(Rect2(16, 7, 10, 5), Color("#F06A57") if unlocked else edge)
		"bird":
			draw_rect(Rect2(11, 13, 12, 9), ink)
			draw_rect(Rect2(7, 10, 6, 9), edge)
			draw_rect(Rect2(4, 7, 5, 6), ink)
			draw_rect(Rect2(20, 10, 6, 7), ink)
			draw_rect(Rect2(24, 12, 4, 3), edge)
			draw_rect(Rect2(14, 22, 3, 4), edge)
		"water":
			for row in range(3):
				for column in range(3):
					draw_rect(Rect2(5 + column * 8, 9 + row * 6 + (column % 2) * 2, 6, 2), Color("#74C7D7") if unlocked else edge)
		"card":
			draw_rect(Rect2(7, 6, 18, 22), ink)
			for y in [10, 15, 20]:
				draw_rect(Rect2(10, y, 12, 2), edge)
		"plus":
			draw_rect(Rect2(7, 14, 18, 4), ink)
			draw_rect(Rect2(14, 7, 4, 18), ink)
		_:
			draw_rect(Rect2(9, 7, 14, 12), ink)
			draw_rect(Rect2(5, 8, 4, 8), edge)
			draw_rect(Rect2(23, 8, 4, 8), edge)
			draw_rect(Rect2(12, 19, 8, 3), edge)
			draw_rect(Rect2(14, 22, 4, 4), ink)
			draw_rect(Rect2(9, 26, 14, 2), edge)
