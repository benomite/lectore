shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

const int MOST_WATERS = 3;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 ink_color : source_color = vec4(0.20, 0.15, 0.16, 1.0);
uniform float ink_opacity : hint_range(0.0, 1.0) = 0.9;
uniform float line_width_px = 2.1;
uniform float hand_tremble_px = 1.8;
uniform vec4 paper_color : source_color = vec4(0.984, 0.965, 0.922, 1.0);
uniform float reserved_white = 0.8;
uniform float faded_from = 14.0;
uniform float faded_at = 60.0;
uniform vec4 water_bounds[MOST_WATERS];
uniform float water_levels[MOST_WATERS];

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float distance_at(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return min(-view.z / view.w, 400.0);
}

bool is_already_drawn_in_ink(vec2 uv, float seen_from) {
	return seen_from < 399.0 && abs(texture(normal_texture, uv).w - 0.5) > 0.3;
}

bool is_in(vec4 bounds, vec2 spot) {
	return all(greaterThan(spot, bounds.xy)) && all(lessThan(spot, bounds.zw));
}

bool is_under_water(vec2 uv, mat4 inverse_projection, mat4 inverse_view) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	vec3 seen = (inverse_view * vec4(view.xyz / view.w, 1.0)).xyz;
	float level = -1000.0;
	for (int i = 0; i < MOST_WATERS; i++) {
		level = is_in(water_bounds[i], seen.xz) ? water_levels[i] : level;
	}
	return seen.y < level;
}

vec3 normal_at(vec2 uv) {
	return normalize(texture(normal_texture, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec2 at = FRAGCOORD.xy;
	vec2 tremble = (vec2(vnoise(at * 0.045), vnoise(at * 0.045 + 31.0)) - 0.5) * 2.0 * hand_tremble_px;
	vec2 uv = SCREEN_UV + tremble * pixel;
	vec2 dx = vec2(line_width_px * pixel.x, 0.0);
	vec2 dy = vec2(0.0, line_width_px * pixel.y);
	float here = distance_at(uv, INV_PROJECTION_MATRIX);
	float left = distance_at(uv - dx, INV_PROJECTION_MATRIX);
	float right = distance_at(uv + dx, INV_PROJECTION_MATRIX);
	float up = distance_at(uv - dy, INV_PROJECTION_MATRIX);
	float down = distance_at(uv + dy, INV_PROJECTION_MATRIX);
	float nearest = min(here, min(min(left, right), min(up, down)));
	float jump = (abs(left + right - 2.0 * here) + abs(up + down - 2.0 * here)) / nearest;
	float silhouette = smoothstep(0.025, 0.07, jump);
	float fold = 2.0 - dot(normal_at(uv - dx), normal_at(uv + dx)) - dot(normal_at(uv - dy), normal_at(uv + dy));
	float crease = smoothstep(0.35, 1.1, fold) * 0.6;
	float pen_pressure = 0.25 + 1.05 * smoothstep(0.2, 0.8, vnoise(at * 0.022 + 77.0));
	float far = 1.0 - smoothstep(faded_from, faded_at, nearest) * 0.8;
	bool drawn = is_already_drawn_in_ink(uv, here) || is_already_drawn_in_ink(uv - dx, left) || is_already_drawn_in_ink(uv + dx, right)
			|| is_already_drawn_in_ink(uv - dy, up) || is_already_drawn_in_ink(uv + dy, down);
	float wet = drawn || is_under_water(uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) ? 0.0 : 1.0;
	float is_left_unpainted = smoothstep(0.56, 0.64, vnoise(at * 0.013 + 40.0)) * silhouette;
	float line = clamp(max(silhouette, crease) * pen_pressure, 0.0, 1.0) * ink_opacity * far;
	ALBEDO = mix(ink_color.rgb, paper_color.rgb, is_left_unpainted);
	ALPHA = mix(line, reserved_white * far, is_left_unpainted) * wet;
}
