shader_type canvas_item;

const int SPOKES = 16;
const int RINGS = 3;

uniform sampler2D world : filter_linear, repeat_disable;
uniform vec4 paper_color : source_color = vec4(0.984, 0.965, 0.922, 1.0);
uniform vec4 cool_shadow : source_color = vec4(0.53, 0.60, 0.86, 1.0);

uniform float tremble_px = 2.6;
uniform float tremble_scale = 0.014;
uniform float brush_px = 4.5;
uniform float brush_firmness = 900.0;
uniform float fine_detail = 0.3;

uniform float dilution = 0.985;
uniform float freshness = 1.22;
uniform float shadow_glaze = 0.16;

uniform float dried_edge_px = 2.6;
uniform float dried_edge = 6.5;
uniform float paper_reserve = 0.6;
uniform float depth_of_tone = 0.42;
uniform float granulation = 0.24;
uniform float paper_relief = 0.055;

global uniform vec4 daylight_on_words : source_color;
uniform int sheet_count = 0;
uniform int painted_sheet_count = 0;
uniform vec2 sheet_corners[128];
uniform int face_count = 0;
uniform vec3 faces[16];
uniform vec4 sheet_paper : source_color = vec4(0.961, 0.910, 0.800, 1.0);
uniform vec4 sheet_ink : source_color = vec4(0.141, 0.110, 0.090, 1.0);

int sheet_under(vec2 at) {
	for (int sheet = 0; sheet < sheet_count; sheet++) {
		vec2 last = sheet_corners[sheet * 4 + 3];
		int right_turns = 0;
		for (int i = 0; i < 4; i++) {
			vec2 next = sheet_corners[sheet * 4 + i];
			vec2 side = next - last;
			vec2 to_here = at - last;
			right_turns += side.x * to_here.y - side.y * to_here.x > 0.0 ? 1 : 0;
			last = next;
		}
		if (right_turns == 4 || right_turns == 0) {
			return sheet;
		}
	}
	return -1;
}

bool is_ink_or_paper(vec3 color) {
	vec3 ink = sheet_ink.rgb * daylight_on_words.rgb;
	vec3 from_ink = color - ink;
	vec3 to_paper = sheet_paper.rgb * daylight_on_words.rgb - ink;
	float along = clamp(dot(from_ink, to_paper) / dot(to_paper, to_paper), 0.0, 1.0);
	return distance(from_ink, to_paper * along) < 0.05;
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
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v / 0.875;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 with_pigment(vec3 color, float load) {
	return clamp(color - (color - color * color) * (load - 1.0), 0.0, 1.0);
}

vec3 with_full_range(vec3 color) {
	float light = luma(color);
	float dark_side = light * light * (3.0 - 2.0 * light);
	float wanted = mix(light, dark_side, depth_of_tone);
	wanted = mix(wanted, 1.0, smoothstep(0.74, 0.96, light) * paper_reserve);
	return clamp(color * wanted / max(light, 0.001), 0.0, 1.0);
}

float nearness_to_a_face(vec2 at) {
	float near = 0.0;
	for (int i = 0; i < face_count; i++) {
		near = max(near, 1.0 - smoothstep(0.75, 1.25, distance(at, faces[i].xy) / faces[i].z));
	}
	return near;
}

vec3 brushed(vec2 uv, vec2 reach) {
	vec3 middle = texture(world, uv).rgb;
	vec3 total[SPOKES];
	vec3 squares[SPOKES];
	for (int spoke = 0; spoke < SPOKES; spoke++) {
		float turn = TAU * float(spoke) / float(SPOKES);
		vec2 way = vec2(cos(turn), sin(turn)) * reach;
		float shorter = spoke % 2 == 0 ? 1.0 : 0.84;
		total[spoke] = vec3(0.0);
		squares[spoke] = vec3(0.0);
		for (int ring = 1; ring <= RINGS; ring++) {
			vec3 seen = texture(world, uv + way * shorter * float(ring) / float(RINGS)).rgb;
			total[spoke] += seen;
			squares[spoke] += seen * seen;
		}
	}
	vec3 laid = vec3(0.0);
	float weights = 0.0;
	float samples = float(RINGS * 3 + 1);
	for (int spoke = 0; spoke < SPOKES; spoke += 2) {
		int before = (spoke + SPOKES - 1) % SPOKES;
		vec3 mean = (middle + total[before] + total[spoke] + total[spoke + 1]) / samples;
		vec3 mean_square = (middle * middle + squares[before] + squares[spoke] + squares[spoke + 1]) / samples;
		float unevenness = dot(max(mean_square - mean * mean, vec3(0.0)), vec3(1.0));
		float weight = 1.0 / pow(1.0 + unevenness * brush_firmness, 4.0);
		laid += mean * weight;
		weights += weight;
	}
	return laid / weights;
}

float wetness_around(vec2 uv, vec2 reach) {
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = TAU * float(i) / 8.0 + 0.3;
		sum += luma(texture(world, uv + vec2(cos(turn), sin(turn)) * reach * (i % 2 == 0 ? 1.0 : 0.55)).rgb);
	}
	return sum / 8.0;
}

float paper_height(vec2 p) {
	return vnoise(p * 0.5) * 0.45 + vnoise(p * 1.1 + 19.0) * 0.35 + hash(p) * 0.2;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / px;
	int sheet = sheet_under(p);
	float written = sheet >= 0 ? 1.0 : 0.0;
	float careful = max(written, nearness_to_a_face(p));

	vec2 hand = vec2(fbm(p * tremble_scale), fbm(p * tremble_scale + vec2(37.0, 11.0))) - 0.5;
	hand += (vec2(vnoise(p * 0.11), vnoise(p * 0.11 + 53.0)) - 0.5) * 0.35;
	vec2 uv = UV + hand * 2.0 * tremble_px * (1.0 - careful) * px;

	vec3 untouched = texture(world, uv).rgb;
	vec3 color = mix(brushed(uv, px * brush_px), untouched, mix(fine_detail, 0.9, careful));
	float light = luma(color);

	float shade = 1.0 - smoothstep(0.12, 0.62, light);
	color = mix(color, (color + 0.10) * cool_shadow.rgb * 1.45, shade * shadow_glaze * (1.0 - careful));
	color = mix(vec3(luma(color)), color, freshness);
	color = 1.0 - (1.0 - color) * dilution;
	color = mix(with_full_range(color), color, careful * 0.5);

	float pooled = clamp((wetness_around(uv, px * dried_edge_px) - light) * dried_edge, -0.8, 1.6);
	float height = paper_height(p);
	float pigment = 1.0 - luma(color);
	float load = 1.0 + pooled * (0.45 + 1.1 * vnoise(p * 0.02 + 7.0));
	load += (0.5 - height) * granulation * smoothstep(0.22, 0.6, pigment) * (1.0 - 0.75 * smoothstep(0.6, 0.85, pigment)) * 2.0;
	color = with_pigment(color, mix(load, 1.0, careful * 0.7));

	color *= paper_color.rgb;
	color *= 1.0 + (height - 0.5) * paper_relief;
	color = mix(color, untouched, written * mix(1.0, 0.7, smoothstep(0.15, 0.45, luma(untouched))));

	bool is_painted_paper = sheet >= 0 && sheet < painted_sheet_count && is_ink_or_paper(untouched);
	COLOR = vec4(is_painted_paper ? untouched : clamp(color, 0.0, 1.0), 1.0);
}
