
extends Node2D

# ============================================================
# COURSE GRAPHICS / SURFACE DETECTION
# Andy Foslin's FORE!
#
# CourseBackground displays the imported course PNG.
# SurfaceRegion contains editable Polygon2D regions.
#
# Each hole can use different polygon shapes and sizes
# without modifying this script.
# ============================================================

@export_group("Course Dimensions")
@export var course_width: float = 360.0
@export var course_height: float = 640.0

@onready var surface_region: Node2D = $SurfaceRegion


# ------------------------------------------------------------
# SURFACE DETECTION
# ------------------------------------------------------------

func get_surface_at(point: Vector2) -> String:

	var course_bounds := Rect2(
		0.0,
		0.0,
		course_width,
		course_height
	)

	if not course_bounds.has_point(point):
		return "out_of_bounds"

	# Hazards have highest priority.
	if is_inside_surface_group(point, "Water"):
		return "water"

	if is_inside_surface_group(point, "Bunker"):
		return "bunker"

	# Putting green takes priority over fairway.
	if is_inside_surface_group(point, "Green"):
		return "green"

	# Tee box behaves like fairway.
	if is_inside_surface_group(point, "TeeBox"):
		return "fairway"

	if is_inside_surface_group(point, "Fairway"):
		return "fairway"

	# Remaining playable grass is rough.
	return "rough"


# ------------------------------------------------------------
# POLYGON SURFACE DETECTION
# ------------------------------------------------------------

func is_inside_surface_group(
	point: Vector2,
	surface_name: String
) -> bool:

	if not is_instance_valid(surface_region):
		return false

	for child in surface_region.get_children():

		if not child is Polygon2D:
			continue

		# Supports Green, Fairway, TeeBox,
		# Bunker1, Bunker2, Water1, Water2, etc.
		if not child.name.begins_with(surface_name):
			continue

		var polygon_node: Polygon2D = child

		if polygon_node.polygon.size() < 3:
			continue

		# Transform course-space point into polygon-local
		# coordinates. Works with translated or scaled polygons.
		var local_point: Vector2 = polygon_node.to_local(
			to_global(point)
		)

		if Geometry2D.is_point_in_polygon(
			local_point,
			polygon_node.polygon
		):
			return true

	return false


func get_green_edge_fraction(cup: Vector2, lie: Vector2) -> float:
	var offset: Vector2 = lie - cup
	var distance: float = offset.length()
	if distance <= 0.001:
		return 0.0

	var ray_end: Vector2 = cup + offset.normalized() * maxf(course_width, course_height) * 2.0
	var edge_distance: float = INF
	for child in surface_region.get_children():
		if not child is Polygon2D or not child.name.begins_with("Green"):
			continue
		var region: Polygon2D = child
		var polygon: PackedVector2Array = region.polygon
		var start: Vector2 = region.to_local(to_global(cup))
		var end: Vector2 = region.to_local(to_global(ray_end))
		for index in range(polygon.size()):
			var a: Vector2 = polygon[index]
			var b: Vector2 = polygon[(index + 1) % polygon.size()]
			var hit: Variant = Geometry2D.segment_intersects_segment(start, end, a, b)
			if hit != null:
				var crossing: float = cup.distance_to(to_local(region.to_global(hit)))
				if crossing + 0.01 >= distance:
					edge_distance = minf(edge_distance, crossing)
	return clampf(distance / edge_distance, 0.0, 1.0)
