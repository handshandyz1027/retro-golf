extends ScrollContainer

@export var wheel_distance: float = 50.0
@export var wheel_response: float = 15.0

@onready var scroll_tick_sound: AudioStreamPlayer = $ScrollTickSound

var wheel_target := 0.0
var wheel_position := 0.0
var wheel_active := false
var last_scroll := 0
var tick_origin := 0
var idle_time := 0.0
var tick_cooldown := 0.0
var first_tick := true
var finger := -1
var touch_start := 0.0
var initial_scroll := 0.0
var swiping := false
var last_drag_time := 0
var glide := 0.0


func _ready() -> void:
	last_scroll = scroll_vertical
	tick_origin = last_scroll


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1 and Rect2(Vector2.ZERO, size).has_point(make_input_local(event).position):
			finger = event.index
			first_tick = true
			tick_origin = scroll_vertical
			touch_start = event.position.y
			initial_scroll = scroll_vertical
			swiping = false
			glide = 0.0
			wheel_active = false
		elif not event.pressed and event.index == finger:
			finger = -1
			if swiping and not event.canceled and Time.get_ticks_msec() - last_drag_time < 100:
				wheel_position = scroll_vertical
				wheel_target = clampf(wheel_position + glide, 0.0, _limit())
				wheel_active = true
		return
	if event is InputEventScreenDrag and event.index == finger:
		var distance: float = touch_start - event.position.y
		if not swiping and absf(distance) <= scroll_deadzone:
			return
		swiping = true
		scroll_vertical = roundi(clampf(initial_scroll + distance, 0.0, _limit()))
		last_drag_time = Time.get_ticks_msec()
		glide = lerpf(glide, clampf(-event.velocity.y * 0.09, -120.0, 120.0), 0.5)
		return
	if event is InputEventPanGesture:
		wheel_active = false
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		wheel_active = false
		return
	if not is_visible_in_tree() or not Rect2(Vector2.ZERO, size).has_point(make_input_local(event).position):
		return

	# Consume wheel input before the built-in scroll handler can jump the list.
	get_viewport().set_input_as_handled()
	if not wheel_active:
		first_tick = true
		tick_origin = scroll_vertical
		wheel_position = scroll_vertical
		wheel_target = wheel_position
	var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
	var amount: float = event.factor if event.factor > 0.0 else 1.0
	wheel_target = clampf(wheel_target + direction * wheel_distance * amount, 0.0, _limit())
	wheel_active = true


func _limit() -> float:
	var bar := get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _process(delta: float) -> void:
	if wheel_active:
		wheel_position = lerpf(wheel_position, wheel_target, 1.0 - exp(-wheel_response * delta))
		if absf(wheel_target - wheel_position) < 0.5:
			wheel_position = wheel_target
			wheel_active = false
		scroll_vertical = roundi(wheel_position)

	_update_ticks(delta)


func _update_ticks(delta: float) -> void:
	tick_cooldown = maxf(0.0, tick_cooldown - delta)
	if scroll_vertical == last_scroll:
		idle_time += delta
		if idle_time >= 0.16 and finger == -1 and not wheel_active:
			first_tick = true
			tick_origin = last_scroll
		return
	last_scroll = scroll_vertical
	idle_time = 0.0

	# Give short nudges feedback, then tick every four-fifths of a card.
	var list: VBoxContainer = $CourseList
	if list.get_child_count() < 2:
		return
	var card: Control = list.get_child(0)
	var spacing := card.get_combined_minimum_size().y + list.get_theme_constant("separation")
	var threshold := 2.0 if first_tick else spacing * 0.8
	if tick_cooldown <= 0.0 and absi(last_scroll - tick_origin) >= threshold:
		scroll_tick_sound.play()
		tick_origin = last_scroll
		first_tick = false
		tick_cooldown = 0.09
