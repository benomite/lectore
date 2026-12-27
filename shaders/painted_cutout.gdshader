shader_type spatial;
render_mode cull_disabled;
// Façade peinte : l'aquarelle est générée sur fond papier ; on détache le papier (alpha) pour que
// la façade se pose sur la géométrie ; une image détourée (fond transparent) se découpe par son alpha.
// Aucune lettre dans l'image (invariant n°4).

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 paper_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Sous-rectangle de la feuille (x, y, largeur, hauteur en UV) et miroir horizontal : un personnage
// ou un objet se découpe d'une feuille qui en porte plusieurs.
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool flip_h = false;
uniform float cutoff = 0.06;
uniform float softness = 0.05;

void fragment() {
	vec2 uv = vec2(flip_h ? 1.0 - UV.x : UV.x, UV.y);
	vec4 t = texture(painting, uv_rect.xy + uv * uv_rect.zw);
	float d = distance(t.rgb, paper_color.rgb);
	float a = smoothstep(cutoff, cutoff + softness, d) * t.a;
	if (a < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
