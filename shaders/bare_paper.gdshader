shader_type canvas_item;

uniform vec4 paper_color : source_color;
uniform vec4 pigment_color : source_color;
uniform float reach = 0.0;
uniform float aspect = 1.7778;
uniform vec2 middle;
uniform vec2 half_size;
uniform float corner = 0.16;
uniform float ragged = 0.075;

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

float fbm(vec2 p) {
	return vnoise(p) * 0.53 + vnoise(p * 2.1 + 7.0) * 0.27 + vnoise(p * 4.3 + 19.0) * 0.13 + vnoise(p * 9.1 + 31.0) * 0.07;
}

float droplets(vec2 at) {
	vec2 cell = floor(at * 22.0);
	vec2 inside = fract(at * 22.0) - 0.5 - (vec2(hash(cell + 3.0), hash(cell + 8.0)) - 0.5) * 0.6;
	float size = hash(cell + 17.0) * 0.16;
	return step(0.86, hash(cell)) * (1.0 - smoothstep(size, size + 0.05, length(inside)));
}

void fragment() {
	vec2 at = (UV - middle) * vec2(aspect, 1.0);
	float spread = max(reach - 1.0, 0.0);
	vec2 past = abs(at) - half_size + corner;
	float outside = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0) - corner;
	outside += (fbm(at * 3.1 + 5.0) - 0.5) * 2.0 * ragged + (vnoise(at * 38.0) - 0.5) * 0.012 - spread * 1.5;
	float depth = clamp(-outside / 0.4, 0.0, 1.0);
	float dries_at = (1.0 - depth) * 0.55 + smoothstep(0.2, 0.8, fbm(at * 2.3 + 40.0)) * 0.45;
	float still_dry = max(outside, (dries_at - min(reach, 1.0)) * 0.35 + 0.004 * (1.0 - step(1.0, reach)));
	float bare = smoothstep(-0.006, 0.004, still_dry);
	float rim = (1.0 - smoothstep(0.0, 0.03, abs(still_dry + 0.012))) * 0.3 * (0.4 + vnoise(at * 7.0));
	float halo = (1.0 - smoothstep(0.0, 0.05, still_dry)) * 0.16 * vnoise(at * 9.0 + 3.0);
	float splash = droplets(at) * (1.0 - smoothstep(0.03, 0.1, still_dry)) * 0.4;
	vec3 page = mix(paper_color.rgb, pigment_color.rgb, bare * max(halo, splash));
	COLOR = vec4(mix(pigment_color.rgb, page, bare), max(bare, rim));
}
