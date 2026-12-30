shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

const int MOST_LANES = 96;
const int SQUARE_PARTS = 5;

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobbles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lanes[MOST_LANES];
uniform float lane_half_widths[MOST_LANES];
uniform int lane_ways[MOST_LANES];
uniform int lane_count = 0;
uniform vec3 square[SQUARE_PARTS];
uniform float rounded_corners = 1.8;
uniform vec4 river = vec4(38.0, 1.6, -40.0, 60.0);
uniform vec4 meander = vec4(2.6, 0.12, 60.0, 0.9);
uniform vec4 pond = vec4(0.0, 34.0, 7.0, 3.5);
uniform vec4 paper : source_color = vec4(0.985, 0.965, 0.91, 1.0);
uniform vec4 water_deep : source_color = vec4(0.45, 0.66, 0.80, 1.0);
uniform vec4 bank : source_color = vec4(0.62, 0.66, 0.42, 1.0);
uniform vec4 earth : source_color = vec4(0.72, 0.62, 0.42, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform float sun_strength = 1.05;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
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

float to_lane(vec2 p, vec4 lane) {
	vec2 along = lane.zw - lane.xy;
	float reached = clamp(dot(p - lane.xy, along) / max(dot(along, along), 0.001), 0.0, 1.0);
	return distance(p, lane.xy + along * reached);
}

float smooth_union(float nearest, float other) {
	float blend = max(rounded_corners - abs(nearest - other), 0.0) / rounded_corners;
	return min(nearest, other) - blend * blend * rounded_corners * 0.25;
}

float to_square(vec2 p) {
	float nearest = distance(p, square[0].xy) - square[0].z;
	for (int i = 1; i < SQUARE_PARTS; i++) {
		nearest = smooth_union(nearest, distance(p, square[i].xy) - square[i].z);
	}
	return nearest;
}

float to_paving(vec2 p) {
	float nearest = to_square(p);
	float this_way = 1e6;
	for (int i = 0; i < lane_count; i++) {
		this_way = min(this_way, to_lane(p, lanes[i]) - lane_half_widths[i]);
		if (i + 1 == lane_count || lane_ways[i + 1] != lane_ways[i]) {
			nearest = smooth_union(nearest, this_way);
			this_way = 1e6;
		}
	}
	return nearest;
}

float to_water(vec2 p) {
	float away_from_the_bridge = p.y * p.y / (p.y * p.y + meander.z);
	float centre = river.x + sin(p.y * meander.y) * meander.x * away_from_the_bridge;
	float half_width = river.y + meander.w * away_from_the_bridge;
	float to_river = max(abs(p.x - centre) - half_width, max(river.z - p.y, p.y - river.w));
	float to_pond = (length((p - pond.xy) / pond.zw) - 1.0) * min(pond.z, pond.w);
	return min(to_river, to_pond);
}

void fragment() {
	vec2 p = world_pos.xz;
	float wobble = (vnoise(p * 0.9) - 0.5) * 0.7 + (vnoise(p * 3.7) - 0.5) * 0.22;
	float patches = vnoise(p * 0.11);
	float blooms = vnoise(p * 0.45 + 17.0);

	vec3 meadow = texture(grass, p / 6.0).rgb;
	meadow = mix(meadow, meadow * vec3(1.22, 1.10, 0.78), smoothstep(0.35, 0.8, patches));
	meadow = mix(meadow, paper.rgb, 0.28 + 0.24 * smoothstep(0.5, 0.95, blooms));

	float paving_edge = to_paving(p) + wobble;
	vec3 stones = mix(texture(cobbles, p / 2.6).rgb, paper.rgb, 0.26 + 0.24 * smoothstep(0.35, 0.85, blooms));
	stones *= mix(vec3(1.0), vec3(0.95, 0.93, 1.0), smoothstep(0.55, 0.9, vnoise(p * 0.23 + 5.0)));
	float reserved_white = smoothstep(0.34, 0.10, abs(paving_edge - 0.05));
	vec3 painted = mix(stones, meadow, smoothstep(-0.04, 0.10, paving_edge));
	painted = mix(painted, paper.rgb, reserved_white * 0.55);
	painted *= 1.0 - 0.13 * smoothstep(0.16, 0.0, abs(paving_edge - 0.34));

	float shore = to_water(p) + wobble * 0.45;
	float wet = smoothstep(0.05, -0.9, shore);
	vec3 bed = mix(bank.rgb, water_deep.rgb, 0.35 + 0.45 * wet) * mix(0.86, 1.08, vnoise(p * 2.3));
	painted = mix(painted, earth.rgb, smoothstep(1.5, 0.3, shore) * 0.5 * smoothstep(-0.05, 0.3, paving_edge));
	painted = mix(painted, painted * vec3(1.10, 1.04, 0.88), smoothstep(0.4, 3.0, world_pos.y) * 0.5);
	painted = mix(painted, painted * vec3(0.88, 0.96, 0.98), smoothstep(-0.1, -1.4, world_pos.y) * 0.6);
	float steep = smoothstep(0.965, 0.90, world_normal.y) * smoothstep(0.1, 0.5, paving_edge);
	float strokes = vnoise(vec2(p.x * 0.7 + p.y * 0.4, world_pos.y * 5.0));
	painted = mix(painted, painted * vec3(0.80, 0.86, 0.80), steep * smoothstep(0.35, 0.7, strokes) * 0.7);
	ALBEDO = mix(painted, bed, smoothstep(0.08, -0.08, shore));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(0.1, 0.9, clamp(dot(NORMAL, LIGHT) * 1.3, 0.0, 1.0) * ATTENUATION);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * sun_strength, lit));
}
