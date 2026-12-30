shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 paper_color : source_color;
uniform vec4 wash_color : source_color;
uniform vec2 sheet = vec2(1.0);
uniform float wash_width = 0.05;
uniform float wash_strength = 0.55;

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
	float from_edge = min(to_edge.x, to_edge.y) + (vnoise(at * 14.0) - 0.5) * wash_width * 0.8;
	float wash = 1.0 - smoothstep(0.0, wash_width, from_edge);
	ALBEDO = mix(paper_color.rgb, wash_color.rgb, wash * wash_strength);
}
