shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float blooms_per_view = 3.6;
uniform float bloom_depth = 0.30;
uniform float dried_rim = 0.20;
uniform vec3 warm_pigment = vec3(1.08, 0.97, 0.84);
uniform vec3 cool_pigment = vec3(0.86, 0.95, 1.10);
uniform float pigments_part = 0.85;
uniform float faded_from = 60.0;
uniform float faded_at = 160.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)));
	vec4 high = vec4(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)));
	vec4 depth = mix(low, high, f.z);
	vec2 row = mix(depth.xy, depth.zw, f.y);
	return mix(row.x, row.y, f.x);
}

float water_at(vec3 spot) {
	return vnoise(spot) * 0.68 + vnoise(spot * 2.9 + 11.0) * 0.32;
}

float bloom(vec3 spot) {
	float water = water_at(spot);
	float inside = smoothstep(0.50, 0.515, water);
	float rim = inside * (1.0 - smoothstep(0.515, 0.60, water));
	float dried_here = smoothstep(0.42, 0.68, vnoise(spot * 0.9 + 31.0));
	return 1.0 - bloom_depth * (1.0 - smoothstep(0.28, 0.66, water)) - dried_rim * rim * dried_here;
}

vec3 pigment_parted(vec3 spot) {
	float drift = smoothstep(0.30, 0.70, vnoise(spot * 0.55 + 71.0) * 0.65 + vnoise(spot * 1.7 + 5.0) * 0.35);
	return mix(vec3(1.0), mix(cool_pigment, warm_pigment, drift), pigments_part);
}

bool is_written_on(vec2 uv) {
	return abs(texture(normal_texture, uv).w - 0.25) < 0.05;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float seen_from = -view.z;
	float layer = 1.0;
	vec3 tint = vec3(1.0);
	if (depth > 0.0 && seen_from < faded_at && !is_written_on(SCREEN_UV)) {
		vec3 spot = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
		float octave = log2(max(seen_from, 0.5) / blooms_per_view);
		float near_size = exp2(-floor(octave));
		layer = mix(bloom(spot * near_size), bloom(spot * near_size * 0.5), smoothstep(0.0, 1.0, fract(octave)));
		tint = mix(pigment_parted(spot * near_size), pigment_parted(spot * near_size * 0.5), smoothstep(0.0, 1.0, fract(octave)));
		tint = mix(tint, vec3(1.0), smoothstep(faded_from, faded_at, seen_from));
		layer = mix(layer, 1.0, smoothstep(faded_from, faded_at, seen_from));
	}
	ALBEDO = layer * tint;
}
