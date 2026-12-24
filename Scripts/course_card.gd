extends Button

@export var course_name: String = "LAKESIDE LINKS"
@export var preview: Texture2D = preload("res://Assets/Holes/Lakeside Links/Hole 1/Retro Pixel Art Dogleg Golf Hole.png")
var rounds_label: Label
var opening_label: Label
var held := false

func _ready() -> void:
	button_down.connect(_set_held.bind(true))
	button_up.connect(_set_held.bind(false))
	focus_exited.connect(_set_held.bind(false))
	var scroll := get_parent().get_parent() as ScrollContainer
	if scroll:
		scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _set_held(false))
	# Child controls are presentation only; the original button handles selection.
	text = ""
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var picture := TextureRect.new()
	picture.name = "CoursePreview"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture = preview
	picture.custom_minimum_size = Vector2(64, 64)
	picture.clip_contents = true
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var border := Panel.new()
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.border_color = Color("#9FC6A8")
	frame.set_border_width_all(1)
	frame.anti_aliasing = false
	border.add_theme_stylebox_override("panel", frame)
	picture.add_child(border)
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 7)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(details)
	add_label(details, course_name, 11, Color.WHITE)
	rounds_label = add_label(details, "", 8, Color("#E4EDE5"))
	opening_label = add_label(details, "", 7, Color("#9FC6A8"))

func _set_held(active: bool) -> void:
	if held == active:
		return
	held = active
	# The list assigns each card's position after ready.
	position.y += 2.0 if active else -2.0

func add_label(parent: Node, caption: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func set_course_info(holes: int, par: int, yards: float) -> void:
	rounds_label.text = "%d-HOLE ROUND" % holes
	opening_label.text = "OPENING: PAR %d / %d YD" % [par, roundi(yards)]
