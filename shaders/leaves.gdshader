shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 shadow_color : source_color = vec4(0.70, 0.72, 0.86, 1.0);
uniform float sun_strength = 1.12;
uniform float strength = 0.0;
uniform float rustle = 0.025;
uniform float anchor_y = 0.0;
uniform float reach = 1.0;
uniform vec2 wind_direction = vec2(1.0, 0.3);

varying float own_tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float height = clamp((VERTEX.y - anchor_y) / max(reach, 0.001), 0.0, 1.0);
	float phase = foot.x * 0.7 + foot.z * 0.5;
	float gust = sin(TIME * 1.2 + phase) * strength * height;
	float shiver = sin(TIME * 3.4 + phase * 1.7 + VERTEX.x * 2.3 + VERTEX.y * 1.9 + VERTEX.z * 2.1) * rustle * height;
	vec3 push = vec3(wind_direction.x, 0.35, wind_direction.y) * shiver + vec3(wind_direction.x, 0.0, wind_direction.y) * gust;
	VERTEX += mat3(inverse(MODEL_MATRIX)) * push;
	own_tint = fract(sin(dot(foot.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 leaf = texture(painting, UV);
	if (leaf.a < 0.45) {
		discard;
	}
	ALBEDO = leaf.rgb * COLOR.rgb * mix(vec3(0.94, 0.99, 0.95), vec3(1.07, 1.02, 0.92), own_tint);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0);
	float lit = smoothstep(0.22, 0.72, facing) * mix(1.0, ATTENUATION, 0.45);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * sun_strength, lit));
}
