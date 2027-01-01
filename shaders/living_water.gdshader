shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, cull_disabled;

const int MOST_WAKES = 16;
const float TURN_SECONDS = 2.4;
const float LOWEST_SHOWN = 0.006;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D flow_before : filter_linear, repeat_disable;
uniform sampler2D flow_now : filter_linear, repeat_disable;
uniform float between = 1.0;
uniform vec4 wakes[MOST_WAKES];
uniform float wake_seconds = 2.6;
uniform vec4 paper : source_color = vec4(0.985, 0.965, 0.91, 1.0);
uniform vec4 water_deep : source_color = vec4(0.30, 0.58, 0.78, 1.0);
uniform vec4 water_light : source_color = vec4(0.64, 0.85, 0.93, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform float sun_strength = 1.05;

varying vec3 world_pos;

vec4 flow_at(vec2 uv) {
	return mix(textureLod(flow_before, uv, 0.0), textureLod(flow_now, uv, 0.0), between);
}

void vertex() {
	VERTEX.y = flow_at(UV).r;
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

float brushed(vec2 p, vec2 along, float fine) {
	float stroke = 0.0;
	for (int i = -2; i <= 2; i++) {
		stroke += vnoise((p + along * float(i) * 0.16) * fine);
	}
	return stroke * 0.2;
}

vec3 painted(vec2 p, vec2 along) {
	float wash = vnoise(p * 0.7 + 3.0);
	float strokes = brushed(p, along, 5.0);
	float glints = smoothstep(0.60, 0.68, strokes) * smoothstep(0.4, 0.7, vnoise(p * 0.6 + 9.0));
	return vec3(wash, strokes, glints);
}

void fragment() {
	vec4 flow = flow_at(UV);
	float speed = length(flow.ba);
	vec2 along = flow.ba / max(speed, 0.001) * min(speed * 1.6, 1.0);
	vec2 p = world_pos.xz;
	float turn = TIME / TURN_SECONDS + vnoise(p * 0.5) * 0.6;
	float first = fract(turn);
	float second = fract(turn + 0.5);
	vec3 look = mix(
			painted(p - flow.ba * (first - 0.5) * TURN_SECONDS + floor(turn) * 7.3, along),
			painted(p - flow.ba * (second - 0.5) * TURN_SECONDS + floor(turn + 0.5) * 7.3 + 3.1, along),
			abs(first - 0.5) * 2.0);
	float thickness = max(distance_behind(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0);
	vec3 water = mix(water_deep.rgb, water_light.rgb, smoothstep(0.25, 0.8, look.x));
	water = mix(water, water_deep.rgb * 0.9, smoothstep(0.52, 0.40, look.y) * 0.22);
	float tumbling = smoothstep(0.85, 1.9, speed) * smoothstep(0.42, 0.58, look.y);
	float edge = thickness + (vnoise(p * 5.0) - 0.5) * 0.035;
	float reserved_white = smoothstep(0.075, 0.03, edge) * 0.8;
	float white = max(max(look.z * 0.65, tumbling * 0.9), max(reserved_white, rings(p) * 0.9));
	ALBEDO = mix(water, paper.rgb, white);
	ALPHA = max(mix(0.58, 0.88, smoothstep(0.05, 1.3, thickness)), white) * smoothstep(0.0, 0.04, thickness) * smoothstep(0.0, LOWEST_SHOWN, flow.g);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * sun_strength, mix(0.45, 1.0, ATTENUATION)));
}
