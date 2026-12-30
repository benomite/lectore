shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 paper_color : source_color;
uniform vec4 wash_color : source_color;
uniform vec4 ink_color : source_color;
uniform vec2 sheet = vec2(1.0);
uniform float wash_width = 0.045;
uniform float bristles = 0.07;
uniform float wavering = 0.03;
uniform float brush_streaks = 0.07;
uniform float wash_strength = 0.35;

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

void fragment() {
	vec2 at = UV * sheet;
	vec2 to_edge = min(at, sheet - at);
	float end_of_the_stroke = vnoise(vec2(at.y * 26.0, step(sheet.x * 0.5, at.x) * 9.0)) * bristles;
	float side_of_the_stroke = vnoise(vec2(at.x * 7.0, step(sheet.y * 0.5, at.y) * 9.0)) * wavering;
	float from_edge = min(to_edge.x - end_of_the_stroke, to_edge.y - side_of_the_stroke);
	if (from_edge < 0.0) {
		discard;
	}
	float wash = 1.0 - smoothstep(0.0, wash_width, from_edge + (vnoise(at * 14.0) - 0.5) * wash_width * 0.8);
	float streak = vnoise(vec2(at.x * 2.2, at.y * 70.0)) * 0.6 + vnoise(vec2(at.x * 5.0, at.y * 24.0)) * 0.4;
	vec3 paint = mix(paper_color.rgb, ink_color.rgb, streak * brush_streaks);
	ALBEDO = mix(paint, wash_color.rgb, wash * wash_strength);
}
