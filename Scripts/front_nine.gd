extends CanvasLayer

signal continued
signal finished

const PIXEL_FONT = preload("res://Assets/Fonts/PressStart2P-Regular.ttf")
const GOLD := Color("#ffda69")
const MINT := Color("#b8e6bf")
const INK := Color("#092619")
var card: Panel
var message: Label
var chosen := false

func _ready() -> void:
	var complete := GameManager.hole_number == 18
	name = "RoundFinish" if complete else "FrontNine"
	layer = 25
	var shade := ColorRect.new()
	shade.color = Color("#03170ebf")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = Panel.new()
	shade.add_child(card)
	card.size = Vector2(316, 372)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	card.add_theme_stylebox_override("panel", box(Color("#123e2b"), GOLD, 5))
	var trophy := preload("res://Scripts/trophy_icon.gd").new()
	var nine := GameManager.round_holes == 9
	trophy.kind = "cup" if nine or complete else "flag"
	card.add_child(trophy)
	trophy.unlocked = true
	trophy.size = Vector2(48, 48)
	trophy.position = Vector2(134, 18)
	for point in [Vector2(82, 43), Vector2(111, 31), Vector2(205, 31), Vector2(234, 43)]:
		for bar in [Vector2(12, 4), Vector2(4, 12)]:
			var spark := ColorRect.new()
			spark.color = GOLD
			spark.size = bar
			spark.position = point - bar / 2
			card.add_child(spark)
	var primary := build_finish() if complete else build_turn(nine)
	primary.grab_focus()
	var end := card.position
	card.position.y += 14
	create_tween().tween_property(card, "position", end, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func build_finish() -> Button:
	line("ROUND COMPLETE!", 77, 15, GOLD)
	message = line("CONGRATULATIONS!", 103, 11, Color.WHITE)
	line("ALL 18 HOLES IN THE BOOKS!", 126, 8, MINT)
	var strokes := [0, 0, GameManager.get_round_strokes()]
	var scores := [0, 0, GameManager.get_round_score()]
	for hole in GameManager.completed_holes:
		var side := 0 if int(hole.hole) <= 9 else 1
		strokes[side] += int(hole.strokes)
		scores[side] += int(hole.score)
	for i in 3:
		var x := 17 + i * 94
		line(["FRONT 9", "BACK 9", "TOTAL"][i], 164, 8, MINT, x, 94)
		line(str(strokes[i]), 187, 16, GOLD if i == 2 else Color.WHITE, x, 94)
		line("E" if scores[i] == 0 else "%+d" % scores[i], 210, 9, MINT, x, 94)
	line("PAR %d   PUTTS %d" % [GameManager.get_round_par(), GameManager.get_round_putts()], 241, 9, Color.WHITE)
	line("HOLE 18  " + GameManager.get_score_name(), 264, 8, MINT)
	return action("MainMenu", "MAIN MENU", 300, finish_round, GOLD, INK)

func finish_round() -> void:
	if not chosen:
		chosen = true
		finished.emit()

func build_turn(nine: bool) -> Button:
	line("ROUND COMPLETE!" if nine else "FRONT 9 COMPLETE!", 77, 15, GOLD)
	message = line("GREAT ROUND!" if nine else "HALFWAY HOME!", 101, 10, Color.WHITE)
	line("READY FOR ANOTHER NINE?" if nine else "THE BACK NINE AWAITS!", 120, 8, MINT)
	var score := GameManager.get_round_score()
	var values := [str(GameManager.get_round_strokes()), "E" if score == 0 else "%+d" % score, str(GameManager.get_round_putts())]
	for i in 3:
		line(["STROKES", "TO PAR", "PUTTS"][i], 143, 8, MINT, 17 + i * 94, 94)
		line(values[i], 166, 15, Color.WHITE, 17 + i * 94, 94)
	line("HOLE 9  " + GameManager.get_score_name(), 199, 8, MINT)
	var primary: Button
	if nine:
		primary = action("LogNine", "SAVE ROUND & EXIT", 234, choose.bind(9), GOLD, INK)
		action("Continue", "CONTINUE TO HOLE 10", 295, choose.bind(18), Color("#22593c"), Color.WHITE)
	else:
		primary = action("Continue", "CONTINUE TO HOLE 10", 234, choose.bind(18), GOLD, INK)
		action("LogNine", "FINISH AT 9 HOLES", 295, choose.bind(9), Color("#22593c"), Color.WHITE)
	return primary

func box(fill: Color, edge: Color, depth: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.anti_aliasing = false
	style.shadow_color = Color("#04170f") if depth > 0 else Color.TRANSPARENT
	style.shadow_offset = Vector2(0, depth)
	return style

func line(copy: String, y: int, pixels: int, tint: Color, x := 0, width := 316) -> Label:
	var label := Label.new()
	label.text = copy
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", PIXEL_FONT)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	label.position = Vector2(x, y)
	label.size = Vector2(width, 20)
	card.add_child(label)
	return label

func action(id: String, copy: String, y: int, callback: Callable, fill: Color, ink: Color) -> Button:
	var button := Button.new()
	button.name = id
	button.text = copy
	button.position = Vector2(18, y)
	button.size = Vector2(280, 48)
	button.add_theme_font_override("font", PIXEL_FONT)
	button.add_theme_font_size_override("font_size", 10 if fill == GOLD else 9)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var pressed: bool = state in ["pressed", "hover_pressed"]
		var shade := fill.darkened(0.12) if pressed else fill
		if state == "hover":
			shade = fill.lightened(0.12)
		if state == "focus":
			shade = Color.TRANSPARENT
		button.add_theme_stylebox_override(state, box(shade, Color.WHITE if state == "focus" else fill.lightened(0.45), 0 if pressed or state == "focus" else 4))
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
	card.add_child(button)
	button.pressed.connect(callback)
	return button

func choose(target: int) -> void:
	if chosen:
		return
	chosen = true
	if not GameManager.stats.choose_round_length(GameManager.stats_round_id, target):
		message.text = "SAVE FAILED. TRY AGAIN."
		chosen = false
		return
	GameManager.round_holes = target
	if target == 18:
		continued.emit()
	else:
		finished.emit()
