shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind_reach = 0.06;
uniform float washed_out_from = 7.0;
uniform float washed_out_at = 4.5;
uniform float painted_share : hint_range(0.0, 1.0) = 1.0;
uniform vec3 hiding_ink : source_color = vec3(0.36, 0.42, 0.58);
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

float wet_edge(vec2 at) {
	return 0.05 * sin(at.x * 9.0) + 0.03 * sin(at.x * 23.0 + 1.7) + 0.015 * sin(at.x * 51.0);
}

vec3 still_hidden(vec3 paint, vec2 at) {
	float height = 1.0 - at.y;
	float level = painted_share * 1.2 - 0.1 + wet_edge(at);
	float pool = 0.5 + 0.5 * sin(at.x * 7.0 + sin(at.y * 5.0) * 2.0);
	vec3 ink = hiding_ink * mix(0.88, 1.18, pool * at.y);
	return mix(paint, ink, smoothstep(level - 0.02, level + 0.03, height));
}

void fragment() {
	vec4 paint = texture(painting, UV);
	float washed = smoothstep(washed_out_at, washed_out_from, seen_from);
	if (paint.a < 0.5 || (!IN_SHADOW_PASS && washed < 1.0 && paper_grain(FRAGCOORD.xy) >= washed)) {
		discard;
	}
	vec3 shown = painted_share < 1.0 ? still_hidden(paint.rgb, UV) : paint.rgb;
	ALBEDO = shown * mix(vec3(0.94, 0.98, 0.94), vec3(1.05, 1.02, 0.96), tint_shift);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, LIGHT_COLOR / PI * sunlight);
}
