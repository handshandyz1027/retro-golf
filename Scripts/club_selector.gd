
extends Control

signal club_changed(club_data: Dictionary)

const CLUBS = [
	{"name": "Driver", "short": "DR", "min_yards": 180, "yards": 230, "loft": 10},
	{"name": "3 Wood", "short": "3W", "min_yards": 160, "yards": 210, "loft": 15},
	{"name": "5 Wood", "short": "5W", "min_yards": 145, "yards": 190, "loft": 18},
	{"name": "3 Hybrid", "short": "3H", "min_yards": 130, "yards": 175, "loft": 21},
	{"name": "4 Iron", "short": "4I", "min_yards": 120, "yards": 165, "loft": 24},
	{"name": "5 Iron", "short": "5I", "min_yards": 110, "yards": 155, "loft": 27},
	{"name": "6 Iron", "short": "6I", "min_yards": 100, "yards": 145, "loft": 30},
	{"name": "7 Iron", "short": "7I", "min_yards": 90, "yards": 135, "loft": 34},
	{"name": "8 Iron", "short": "8I", "min_yards": 75, "yards": 125, "loft": 38},
	{"name": "9 Iron", "short": "9I", "min_yards": 65, "yards": 115, "loft": 42},
	{"name": "Pitching Wedge", "short": "PW", "min_yards": 45, "yards": 100, "loft": 46},
	{"name": "Gap Wedge", "short": "GW", "min_yards": 25, "yards": 85, "loft": 50},
	{"name": "Sand Wedge", "short": "SW", "min_yards": 5, "yards": 65, "loft": 56},
	{"name": "Putter", "short": "PT", "min_yards": 0, "yards": 20, "loft": 3}
]

var selected_club: Dictionary = CLUBS[0]
var menu_open: bool = false

var club_button: Button
var club_panel: PanelContainer
var club_grid: GridContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	build_interface()
	select_club(0)


func build_interface() -> void:
	club_button = Button.new()
	club_button.text = "DR  CLUBS"
	club_button.position = Vector2(12, 490)
	club_button.size = Vector2(105, 32)
	club_button.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(club_button)
	club_button.pressed.connect(toggle_menu)

	club_panel = PanelContainer.new()
	club_panel.position = Vector2(12, 230)
	club_panel.custom_minimum_size = Vector2(336, 250)
	club_panel.visible = false
	club_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(club_panel)

	club_grid = GridContainer.new()
	club_grid.columns = 4

	club_grid.add_theme_constant_override(
		"h_separation", 4
	)
	club_grid.add_theme_constant_override(
		"v_separation", 4
	)

	club_panel.add_child(club_grid)

	for i in range(CLUBS.size()):
		var index: int = i
		var button: Button = Button.new()

		button.text = CLUBS[i]["short"]
		button.custom_minimum_size = Vector2(76, 52)

		button.pressed.connect(
			func(): select_club(index)
		)

		club_grid.add_child(button)


func toggle_menu() -> void:
	menu_open = not menu_open
	club_panel.visible = menu_open


func select_club(index: int) -> void:
	if index < 0 or index >= CLUBS.size():
		return

	selected_club = CLUBS[index]

	club_button.text = selected_club["short"] + "  CLUBS"

	menu_open = false
	club_panel.visible = false

	club_changed.emit(selected_club)


func reset_to_driver() -> void:
	select_club(0)
