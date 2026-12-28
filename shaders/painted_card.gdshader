shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind_reach = 0.06;
uniform float washed_out_from = 7.0;
uniform float washed_out_at = 4.5;
uniform float sunlight : hint_range(0.0, 2.0) = 1.15;

varying float seen_from;
varying float tint_shift;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + foot.x * 0.5 + foot.z * 0.35) + 0.4 * sin(TIME * 2.7 + foot.x * 1.3);
	VERTEX.x += gust * wind_reach * (1.0 - UV.y);
	seen_from = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	tint_shift = fract(sin(dot(foot.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

float paper_grain(vec2 p) {
	return fract(sin(dot(floor(p / 3.0), vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 paint = texture(painting, UV);
	float washed = smoothstep(washed_out_at, washed_out_from, seen_from);
	if (paint.a < 0.5 || (!IN_SHADOW_PASS && paper_grain(FRAGCOORD.xy) > washed + 0.001)) {
		discard;
	}
	ALBEDO = paint.rgb * mix(vec3(0.94, 0.98, 0.94), vec3(1.05, 1.02, 0.96), tint_shift);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, LIGHT_COLOR / PI * sunlight);
}
