shader_type canvas_item;

float rock_patch(vec2 p, vec2 center) {
	return 1.0 - smoothstep(0.9, 1.1, length((p - center) / vec2(47.0, 33.0)));
}

void fragment() {
	// Match the rough and mowing stripes to the opening hole's sampled colors.
	vec2 pixel = UV * vec2(textureSize(TEXTURE, 0));
	// Sample on the course's 360 x 480 grid so the scenery has crisp steps.
	vec2 grid = vec2(360.0, 480.0);
	vec2 cell = floor(UV * grid);
	vec2 center = (cell + 0.5) / grid;
	vec3 c = texture(TEXTURE, center).rgb * 255.0;
	vec2 dx = vec2(1.0 / grid.x, 0.0);
	vec2 dy = vec2(0.0, 1.0 / grid.y);
	vec3 nearby = (texture(TEXTURE, center + dx).rgb + texture(TEXTURE, center - dx).rgb
		+ texture(TEXTURE, center + dy).rgb + texture(TEXTURE, center - dy).rgb) * 63.75;
	float turf = smoothstep(75.0, 165.0, c.g)
		* smoothstep(10.0, 55.0, c.g - max(c.r, c.b));
	float fairway = smoothstep(10.0, 78.0, c.r);
	float light_stripe = smoothstep(78.0, 120.0, c.r);
	vec3 grass = vec3(
		c.r + mix(35.0, 9.0, fairway) - 17.0 * light_stripe,
		c.g - 48.0 - 3.0 * fairway,
		c.b - 8.0 + 6.0 * light_stripe
	);
	// Keep the putting surface a little brighter than the light fairway stripes.
	vec2 green = (pixel - vec2(785.5, 234.5)) / vec2(149.0, 85.0);
	grass += vec3(12.0, 6.0, 4.0) * light_stripe * (1.0 - smoothstep(0.9, 1.04, length(green)));
	float water = smoothstep(160.0, 235.0, c.b) * smoothstep(35.0, 90.0, c.b - c.g);
	// Dither the rough in small patches, keeping the putting surface smooth.
	float checks = mod(floor(cell.x * 0.5) + floor(cell.y * 0.5), 2.0) * 2.0 - 1.0;
	float patches = smoothstep(-0.7, 1.2, sin(cell.x * 0.08) + cos(cell.y * 0.065));
	grass += checks * (1.0 - fairway) * (1.5 + patches * 4.0);
	vec3 result = mix(c, grass, turf) - water * vec3(0.0, 20.0, 6.0);
	// Neutralize pink stone highlights and bring out the pine highlights.
	float stone = rock_patch(pixel, vec2(978.0, 280.0)) + rock_patch(pixel, vec2(676.0, 501.0))
		+ rock_patch(pixel, vec2(897.0, 600.0)) + rock_patch(pixel, vec2(57.0, 630.0))
		+ rock_patch(pixel, vec2(813.0, 1024.0));
	stone *= smoothstep(25.0, 80.0, c.b) * (1.0 - max(water, turf));
	result = mix(result, vec3(dot(c, vec3(0.3, 0.6, 0.1))) + vec3(2.0, 2.0, -5.0), stone);
	result += vec3(6.0, 14.0, 0.0) * turf * smoothstep(130.0, 180.0, c.r);
	result += clamp((c - nearby) * 0.24, vec3(-13.0), vec3(13.0));
	COLOR.rgb = clamp(result / 255.0, 0.0, 1.0);
}
