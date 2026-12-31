shader_type canvas_item;

uniform vec4 pigment_color : source_color;
uniform float drawn = 0.0;
uniform vec2 size = vec2(400.0, 30.0);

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
	vec2 at = UV * size;
	float wave = (vnoise(vec2(at.x * 0.012, 4.0)) - 0.5) * size.y * 0.35;
	float thickness = size.y * mix(0.32, 0.16, UV.x) * (0.75 + 0.5 * vnoise(vec2(at.x * 0.03, 9.0)));
	float from_middle = abs(at.y - size.y * 0.5 - wave) + (vnoise(at * vec2(0.05, 0.4)) - 0.5) * 5.0;
	float body = 1.0 - smoothstep(thickness - 2.0, thickness + 1.0, from_middle);
	float bristles = mix(1.0, smoothstep(0.25, 0.6, vnoise(vec2(at.x * 0.02, at.y * 0.9))), smoothstep(0.55, 1.0, UV.x));
	float tip = drawn * (size.x + 60.0) - 30.0 + (vnoise(vec2(at.y * 0.3, 2.0)) - 0.5) * 30.0;
	float painted = 1.0 - smoothstep(tip - 14.0, tip, at.x);
	float pooled = 0.6 + 0.3 * smoothstep(thickness - 7.0, thickness, from_middle) + 0.2 * vnoise(at * 0.03);
	COLOR = vec4(pigment_color.rgb, body * bristles * painted * pooled * smoothstep(0.0, 8.0, at.x));
}
