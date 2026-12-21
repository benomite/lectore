shader_type spatial;
render_mode cull_disabled;
// Façade peinte : l'aquarelle est générée sur fond papier ; on détache le papier (alpha) pour que
// la façade se pose sur la géométrie. Aucune lettre dans l'image (invariant n°4).

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 paper_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float cutoff = 0.06;
uniform float softness = 0.05;

void fragment() {
	vec4 t = texture(painting, UV);
	float d = distance(t.rgb, paper_color.rgb);
	float a = smoothstep(cutoff, cutoff + softness, d);
	if (a < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
