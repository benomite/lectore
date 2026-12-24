shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, cull_disabled;
// Ombres de nuages qui glissent sur le sol : un plan posé juste au-dessus, qui multiplie la couleur
// du dessous par un bleu-violet (docs/03 : ombres bleu-violet). Bruit procédural, pas de texture.
// Le temps vient du script (`MovingLight`).

uniform vec4 shadow_color : source_color = vec4(0.357, 0.353, 0.604, 1.0);
uniform float cloud_time = 0.0;
uniform vec2 wind = vec2(0.35, 0.12);
uniform float cloud_scale = 0.18;
uniform float coverage = 0.5;
uniform float strength = 0.4;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * cloud_scale - wind * cloud_time * cloud_scale;
	float n = value_noise(p) * 0.65 + value_noise(p * 2.3 + 7.0) * 0.35;
	float mask = smoothstep(coverage, coverage + 0.2, n);
	// Le bord du plan s'efface : aucune ligne nette là où il s'arrête.
	vec2 e = abs(UV - 0.5);
	float edge = 1.0 - smoothstep(0.3, 0.5, max(e.x, e.y));
	ALBEDO = mix(vec3(1.0), shadow_color.rgb, mask * strength * edge);
	ALPHA = 1.0;
}
