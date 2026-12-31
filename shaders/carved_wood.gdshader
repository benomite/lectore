shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D carving : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 groove_color : source_color = vec4(0.14, 0.11, 0.09, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform vec2 board = vec2(1.0);
uniform float tile_size = 1.4;
uniform float seed = 0.0;
uniform float bevel = 0.006;
uniform float groove_depth = 0.9;

varying vec2 at;

float carved(vec2 spot) {
	vec2 uv = vec2(spot.x, -spot.y) / board + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(carving, uv).r;
}

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	vec3 wood = texture(painting, vec2(at.y, at.x) / tile_size + vec2(seed * 0.37, seed * 0.71)).rgb;
	float grain = dot(wood, vec3(0.299, 0.587, 0.114));
	vec3 paint = wood * tint.rgb;
	float hollow = smoothstep(0.3, 0.7, carved(at));
	vec3 burnt = groove_color.rgb * mix(0.75, 1.5, grain);
	float lower_lip = clamp(carved(at + vec2(-bevel, bevel)) - carved(at + vec2(bevel, -bevel)), -1.0, 1.0);
	paint = mix(paint, burnt, hollow * groove_depth);
	paint *= 1.0 + max(lower_lip, 0.0) * (1.0 - hollow) * 0.35;
	ALBEDO = clamp(paint, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(0.25, 0.4, clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, LIGHT_COLOR / PI * 1.05, lit));
}
