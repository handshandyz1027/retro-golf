extends Button

@export var press_depth: float = 2.0
var resting_position: Vector2
var mouse_held: bool = false

func _ready() -> void:
	resting_position = position
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	focus_exited.connect(_release_if_held)

func _on_button_down() -> void:
	mouse_held = true
	# A small, immediate displacement pairs with the pressed style's flat shadow.
	position = resting_position + Vector2(0, press_depth)

func _on_button_up() -> void:
	mouse_held = false
	position = resting_position

func _release_if_held() -> void:
	if mouse_held:
		_on_button_up()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and mouse_held:
			_release_if_held()
