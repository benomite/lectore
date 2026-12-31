shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

global uniform vec4 daylight_on_words : source_color;

uniform vec4 paper_color : source_color;
uniform vec4 wash_color : source_color;
uniform vec4 ink_color : source_color;
uniform vec2 sheet = vec2(1.0);
uniform vec2 words = vec2(0.5);
uniform float arrow_point = 0.0;
uniform float line_inset = 0.055;
uniform float line_width = 0.012;
uniform float worn_width = 0.028;
uniform float veins_strength = 0.1;
uniform float shade = 0.05;
uniform float seed = 0.0;

varying vec2 at;
varying vec3 paint;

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

float distance_to_the_edge(vec2 spot) {
	vec2 half_sheet = sheet * 0.5;
	float toward_the_point = spot.x * sign(arrow_point);
	float to_the_ends = half_sheet.x - abs(spot.x);
	if (arrow_point != 0.0 && toward_the_point > 0.0) {
		float slope = half_sheet.y / abs(arrow_point);
		to_the_ends = (half_sheet.y - abs(spot.y) - (toward_the_point - half_sheet.x) * slope) / sqrt(1.0 + slope * slope);
	}
	return min(half_sheet.y - abs(spot.y), to_the_ends);
}

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	float from_edge = distance_to_the_edge(at);
	vec2 past_the_words = abs(at) - words * 0.5;
	float away_from_the_words = smoothstep(0.02, 0.1, max(past_the_words.x, past_the_words.y));
	float along = at.x + seed;
	float wear = vnoise(vec2(along * 4.0, at.y * 48.0)) * 0.7 + vnoise(vec2(along, at.y) * 11.0) * 0.3;
	bool is_worn = from_edge < worn_width * smoothstep(0.25, 0.85, wear) * 2.0;
	bool is_scratched = away_from_the_words > 0.9 && vnoise(vec2(along * 2.6, at.y * 70.0)) * vnoise(vec2(along, at.y) * 5.0 + 7.0) > 0.7;
	if (is_worn || is_scratched) {
		discard;
	}
	float veins = vnoise(vec2(along * 1.7, at.y * 60.0)) * 0.6 + vnoise(vec2(along * 5.0, at.y * 130.0)) * 0.4;
	paint = mix(paper_color.rgb, ink_color.rgb, veins * veins_strength * mix(0.4, 1.0, away_from_the_words));
	float hand = (vnoise(vec2(along, at.y) * 4.0) - 0.5) * 0.01;
	float line = 1.0 - smoothstep(line_width * 0.35, line_width * 0.65, abs(from_edge - line_inset + hand));
	line *= smoothstep(0.12, 0.3, vnoise(vec2(along * 9.0, at.y * 30.0))) * away_from_the_words;
	paint = mix(paint, wash_color.rgb, line);
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(0.05, 0.3, clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(paint, ink_color.rgb, shade * (1.0 - lit)) * daylight_on_words.rgb);
}
