
extends Node2D

const BACKGROUND: Texture2D = preload("res://Assets/Holes/Putter Screens/Pixel-Art Golf Course with Drooping Flag.png")
const BACKGROUND_CUP_Y: float = 768.0
const PLAYFIELD_SIZE: Vector2 = Vector2(360, 640)

@onready var putting_ball: Node2D = get_node("../PuttingBall")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	# Fit the full artwork to the viewport width and keep the cup aligned.
	var fit_scale: float = PLAYFIELD_SIZE.x / BACKGROUND.get_width()
	var fit_size: Vector2 = BACKGROUND.get_size() * fit_scale
	var top: float = putting_ball.cup_screen_position.y - BACKGROUND_CUP_Y * fit_scale
	draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color("#102219"))
	draw_texture_rect(BACKGROUND, Rect2(Vector2(0, top), fit_size), false)

	draw_mowing_stripes()
	draw_slope_chevrons()


func draw_mowing_stripes() -> void:
	# Keep the stripes on the turf and leave the flag and its shadow clear.
	var outline: PackedVector2Array = putting_ball.GREEN_OUTLINE
	var bands: Array[Vector2] = [
		Vector2(244, 258), Vector2(347, 369), Vector2(393, 421),
		Vector2(451, 484), Vector2(518, 549),
	]
	for band in bands:
		var rectangle := PackedVector2Array([
			Vector2(0, band.x), Vector2(360, band.x),
			Vector2(360, band.y), Vector2(0, band.y),
		])
		for stripe in Geometry2D.intersect_polygons(outline, rectangle):
			draw_colored_polygon(stripe, Color(0.10, 0.34, 0.12, 0.15))


const SLOPE_COLOR := Color("#206B2C")
const CHEVRON_PIXELS: Array[Vector2] = [
	Vector2(-3, -4), Vector2(-2, -3), Vector2(-1, -2), Vector2(0, -1),
	Vector2(1, 0),
	Vector2(0, 1), Vector2(-1, 2), Vector2(-2, 3), Vector2(-3, 4),
]


func draw_slope_chevrons() -> void:
	# Reserve space for the flag, cup, and shadow, including the chevron width.
	var flag_area := Rect2(144, 252, 84, 87)
	var outline: PackedVector2Array = putting_ball.GREEN_OUTLINE
	for row in range(7):
		var y: float = 267.0 + row * 43.0
		var stagger: float = 11.0 * (row % 2)
		for column in range(8):
			var center := Vector2(20.0 + column * 45.0 + stagger, y)
			if flag_area.has_point(center):
				continue
			if (
				not Geometry2D.is_point_in_polygon(center + Vector2(-6, -6), outline)
				or not Geometry2D.is_point_in_polygon(center + Vector2(6, -6), outline)
			):
				continue

			var slope: Vector2 = putting_ball.get_blended_slope(center)
			if slope.length_squared() < 25.0:
				continue

			# Project the same ground-space slope used by the rolling ball.
			var ground: Vector2 = putting_ball.screen_to_ground(center)
			var downhill: Vector2 = putting_ball.ground_to_screen(ground + slope * 0.1)
			var angle: float = snappedf((downhill - center).angle(), PI / 4.0)
			draw_chevron(center, angle)


func draw_chevron(center: Vector2, angle: float) -> void:
	for pixel in CHEVRON_PIXELS:
		var offset: Vector2 = pixel.rotated(angle).round()
		draw_rect(Rect2(center + offset, Vector2(2, 2)), SLOPE_COLOR)
