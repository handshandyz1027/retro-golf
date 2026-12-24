extends Control
var kind: String = "cup"
var trophy_id: String = ""
var unlocked: bool = false
const FONT = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")
const PIXELS: Dictionary = {
	"flag": [
		"................", "......WW........", "......WRRRR.....", "......WRRRRR....",
		"......WRRRR.....", "......WW........", "......WW........", "......WW........",
		"....GGWWGGG.....", "...GGGWWGGGG....", "..GGGGKKGGGGG...", "...GGGGGGGGG....",
		"....GGGGGGG.....", "................", "................", "................"
	],
	"bird": [
		"................", "................", "..WW............", "..WWW...........",
		"...WWW....WWW...", "....WWW..WWWY...", ".....WWWWWW.....", ".....WWWWWWW....",
		"....WWWWWWWW....", "...WWWWWWWW.....", "..WWW..YY.......", ".......YY.......",
		"......YYYY......", "................", "................", "................"
	],
	"eagle": [
		"................", ".YY..........YY.", ".YYY........YYY.", "..YYY......YYY..",
		"..YYYY.WW.YYYY..", "...YYYYWWYYYY...", "....YYYWWYYY....", ".....WWWWY......",
		".....WWWWW......", "......WWW.......", ".....YYYYY......", "....YY...YY.....",
		"................", "................", "................", "................"
	],
	"cup": [
		"................", "....WWWWWWWW....", "..YYYYYYYYYYYY..", "..Y.YYYYYYYY.Y..",
		"..Y.YYYYYYYY.Y..", "..YY.YYYYYY.YY..", "...YY.YYYY.YY...", ".....YYYYYY.....",
		"......YYYY......", ".......WW.......", ".......WW.......", "......YYYY......",
		".....YYYYYY.....", "....WWWWWWWW....", "................", "................"
	],
	"water": [
		"................", ".......BB.......", "......BBBB......", ".....BBWBBB.....",
		".....BWBBBB.....", ".....BBBBBB.....", "......BBBB......", "................",
		"..BB..BB..BB....", "...BBBBBBBBBB...", "................", "....BB..BB..BB..",
		"..BBBBBBBBBBB...", "................", "................", "................"
	],
	"card": [
		"................", "...WWWWWWWWWW...", "...WGGGGGGGGW...", "...WWWWWWWWWW...",
		"...WKKWKKWKKW...", "...WWWWWWWWWW...", "...WKKWKKWKKW...", "...WWWWWWWWWW...",
		"...WKKWKKWKKW...", "...WWWWWWWWWW...", "...WKKWKKWKKW...", "...WWWWWWWWWW...",
		"...WGGGGGGGGW...", "...WWWWWWWWWW...", "................", "................"
	],
	"putter": [
		"................", "..........WW....", ".........WW.....", "........WW......",
		".......WW.......", "......WW........", ".....WW.........", "....WW..........",
		"...WWWWWW.......", "...WWWWWW.......", "................", ".......WW.......",
		"......WWWW......", ".......WW.......", "..GGGGGGGGGGGG..", "................"
	]
}

func _draw() -> void:
	# A 16x16 sprite rendered at integer scale stays crisp and square.
	var pixel_scale: float = maxf(1.0, floorf(minf(size.x, size.y) / 16.0))
	var origin: Vector2 = ((size - Vector2(16, 16) * pixel_scale) * 0.5).round()
	draw_set_transform(origin, 0.0, Vector2.ONE * pixel_scale)
	var edge := Color("#E4D17A") if unlocked else Color("#688573")
	var ink := Color("#FFF8CF") if unlocked else Color("#C0CEC5")
	var palette: Dictionary = {
		"W": ink, "Y": Color("#DBAD42") if unlocked else Color("#879C8D"),
		"G": Color("#6CA949") if unlocked else Color("#486B53"),
		"R": Color("#F06953") if unlocked else Color("#92A99B"),
		"B": Color("#73C7DD") if unlocked else Color("#7F9D93"), "K": Color("#102319")
	}
	draw_rect(Rect2(0, 0, 16, 16), Color("#071C11"))
	draw_rect(Rect2(0, 0, 16, 1), edge)
	draw_rect(Rect2(0, 15, 16, 1), edge)
	draw_rect(Rect2(0, 1, 1, 14), edge)
	draw_rect(Rect2(15, 1, 1, 14), edge)
	if kind == "plus":
		var mark: String = "+1"
		if trophy_id == "double":
			mark = "+2"
		elif trophy_id == "triple":
			mark = "+3"
		elif trophy_id == "bounds":
			mark = "OB"
		draw_string(FONT, Vector2(3, 10), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, ink)
		return
	var sprite: String = kind
	if trophy_id in ["eagle", "albatross"]:
		sprite = "eagle"
	elif trophy_id in ["oneputt", "noputt"]:
		sprite = "putter"
	var pattern: Array = PIXELS.get(sprite, PIXELS.cup)
	for y in range(pattern.size()):
		var row: String = pattern[y]
		for x in range(row.length()):
			var color: String = row.substr(x, 1)
			if palette.has(color):
				draw_rect(Rect2(x, y, 1, 1), palette[color])
