shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, cull_disabled;

const int MOST_WAKES = 16;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 wakes[MOST_WAKES];
uniform float wake_seconds = 2.6;
uniform vec2 metres_per_uv = vec2(1.0);
uniform vec2 current = vec2(0.0, 0.36);
uniform vec4 paper : source_color = vec4(0.985, 0.965, 0.91, 1.0);
uniform vec4 water_deep : source_color = vec4(0.36, 0.60, 0.76, 1.0);
uniform vec4 water_light : source_color = vec4(0.74, 0.88, 0.92, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform float sun_strength = 1.05;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

float distance_behind(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return -view.z / view.w;
}

float rings(vec2 p) {
	float white = 0.0;
	float tremble = (vnoise(p * 2.6) - 0.5) * 0.22;
	for (int i = 0; i < MOST_WAKES; i++) {
		float age = wakes[i].z;
		if (age < wake_seconds) {
			float ring = abs(distance(p, wakes[i].xy) - age * 0.75 - wakes[i].w + tremble);
			float faded = 1.0 - age / wake_seconds;
			white = max(white, smoothstep(0.02 + 0.07 * faded, 0.01, ring) * faded);
		}
	}
	return white;
}

void fragment() {
	vec2 p = UV * metres_per_uv - current * TIME;
	float thickness = max(distance_behind(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0);
	float wash = vnoise(vec2(p.x * 0.55 + sin(p.y * 0.5) * 0.5, p.y * 0.4));
	float strokes = vnoise(vec2(p.x * 1.1, p.y * 3.4) + vnoise(p * 0.6) * 1.4);
	float glints = smoothstep(0.76, 0.80, strokes) * smoothstep(0.5, 0.75, vnoise(p * 0.35 + 9.0));
	vec3 water = mix(water_deep.rgb, water_light.rgb, smoothstep(0.2, 0.85, wash));
	water = mix(water, water_deep.rgb * 0.9, smoothstep(0.6, 0.72, vnoise(p * 0.8 + 40.0)) * 0.25);
	float edge = thickness + (vnoise(world_pos.xz * 5.0) - 0.5) * 0.10;
	float reserved_white = smoothstep(0.24, 0.12, edge);
	float white = max(max(glints * 0.7, reserved_white * 0.85), rings(world_pos.xz) * 0.9);
	ALBEDO = mix(water, paper.rgb, white);
	ALPHA = max(mix(0.35, 0.84, smoothstep(0.05, 2.6, thickness)), white) * smoothstep(0.0, 0.05, thickness);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * sun_strength, mix(0.45, 1.0, ATTENUATION)));
}
