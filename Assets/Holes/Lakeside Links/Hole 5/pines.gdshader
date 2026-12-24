shader_type canvas_item;

void fragment() {
	// Match Lakeside's turf colors without tinting sand, flowers or rocks.
	vec3 c = COLOR.rgb * 255.0;
	float turf = smoothstep(80.0, 145.0, c.g) * smoothstep(20.0, 65.0, c.g - max(c.r, c.b));
	float stripe = smoothstep(25.0, 110.0, c.r);
	vec2 cell = floor(UV * vec2(180.0, 240.0));
	float grain = mod(cell.x + cell.y, 2.0) * 2.0 - 1.0;
	vec3 shade = vec3(22.0 - 30.0 * stripe, -21.0 - 13.0 * stripe, -9.0 + 6.0 * stripe);
	float water = smoothstep(185.0, 245.0, c.b) * smoothstep(40.0, 90.0, c.b - c.g);
	COLOR.rgb = clamp((c + turf * (shade + grain * (3.0 - 2.0 * stripe)) - water * vec3(0.0, 21.0, 4.0)) / 255.0, 0.0, 1.0);
}
