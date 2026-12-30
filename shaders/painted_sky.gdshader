shader_type sky;

uniform sampler2D painting : source_color, filter_linear, repeat_enable;
uniform vec4 horizon_paper : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform vec4 daylight : source_color = vec4(1.0);
uniform float painted_elevation = 0.62;

float mirrored(float turn) {
	return abs(fract(turn * 0.5) * 2.0 - 1.0);
}

void sky() {
	float turn = atan(EYEDIR.x, -EYEDIR.z) / PI + 0.5;
	float elevation = asin(clamp(EYEDIR.y, -1.0, 1.0)) / painted_elevation;
	vec3 painted = textureLod(painting, vec2(mirrored(turn), 1.0 - clamp(elevation, 0.01, 0.99)), 0.0).rgb;
	COLOR = mix(horizon_paper.rgb, painted, smoothstep(-0.05, 0.25, elevation)) * daylight.rgb;
}
