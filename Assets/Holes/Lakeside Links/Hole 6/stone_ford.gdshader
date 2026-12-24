shader_type canvas_item;

void fragment() {
	// Bring the brighter source grass into the Lakeside Links palette.
	vec3 c = COLOR.rgb * 255.0;
	float grass = smoothstep(90.0, 160.0, c.g) * smoothstep(15.0, 65.0, c.g - max(c.r, c.b));
	float stripe = smoothstep(45.0, 96.0, c.r);
	vec2 cell = floor(UV * vec2(180.0, 240.0));
	float checks = mod(cell.x + cell.y, 2.0) * 2.0 - 1.0;
	vec3 shade = mix(vec3(38.0, -36.0, 4.0), vec3(15.0, -36.0, 9.0), stripe);
	float water = smoothstep(170.0, 240.0, c.b) * smoothstep(40.0, 90.0, c.b - c.g);
	COLOR.rgb = clamp((c + grass * (shade + checks * (3.0 - stripe * 2.0)) - water * vec3(0.0, 24.0, 4.0)) / 255.0, 0.0, 1.0);
}
