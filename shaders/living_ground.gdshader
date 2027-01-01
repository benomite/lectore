shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_now : filter_linear, repeat_disable;
uniform vec2 metres = vec2(27.0, 30.0);
uniform vec3 aimed_at = vec3(0.0, 0.0, -1.0);
uniform float aim_strength = 0.0;
uniform vec4 paper : source_color = vec4(0.985, 0.965, 0.91, 1.0);
uniform vec4 dry_earth : source_color = vec4(0.80, 0.68, 0.48, 1.0);
uniform vec4 wet_earth : source_color = vec4(0.58, 0.50, 0.37, 1.0);
uniform vec4 pencil : source_color = vec4(0.290, 0.231, 0.196, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform float sun_strength = 1.05;

varying vec3 world_pos;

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

float height(vec2 uv) {
	return textureLod(earth_now, uv, 0.0).r;
}

void vertex() {
	vec2 near = 0.3 / metres;
	VERTEX.y = height(UV);
	float across = height(UV + vec2(near.x, 0.0)) - height(UV - vec2(near.x, 0.0));
	float down = height(UV + vec2(0.0, near.y)) - height(UV - vec2(0.0, near.y));
	NORMAL = normalize(vec3(-across, 0.6, -down));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec4 here = textureLod(earth_now, UV, 0.0);
	float wobble = (vnoise(p * 1.7) - 0.5) * 0.35 + (vnoise(p * 6.0) - 0.5) * 0.2;
	float blooms = vnoise(p * 0.45 + 17.0);
	vec3 meadow = texture(grass, p / 6.0).rgb;
	meadow = mix(meadow, meadow * vec3(1.22, 1.10, 0.78), smoothstep(0.35, 0.8, vnoise(p * 0.11)));
	meadow = mix(meadow, paper.rgb, 0.28 + 0.24 * smoothstep(0.5, 0.95, blooms));
	meadow = mix(meadow, meadow * vec3(0.80, 0.98, 0.74), here.b * 0.7);
	vec3 soil = mix(dry_earth.rgb, wet_earth.rgb, here.b) * mix(0.88, 1.10, vnoise(p * 2.3));
	soil = mix(soil, paper.rgb, (1.0 - here.b) * 0.30 * smoothstep(0.45, 0.85, vnoise(p * 3.1 + 8.0)));
	float bared = here.g + wobble;
	float edge = smoothstep(0.38, 0.52, bared);
	vec3 painted = mix(meadow, soil, edge);
	painted = mix(painted, paper.rgb, smoothstep(0.16, 0.0, abs(bared - 0.40)) * 0.35 * smoothstep(0.02, 0.2, here.g));
	float ring = abs(distance(p, aimed_at.xy) - aimed_at.z + (vnoise(p * 5.0) - 0.5) * 0.07);
	painted = mix(painted, pencil.rgb, smoothstep(0.035, 0.012, ring) * (0.5 + 0.5 * vnoise(p * 9.0)) * aim_strength);
	ALBEDO = painted;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(0.0, 0.6, clamp(dot(NORMAL, LIGHT) * 1.3, 0.0, 1.0) * ATTENUATION);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * sun_strength, lit));
}
