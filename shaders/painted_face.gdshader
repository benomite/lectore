shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Face peinte (direction B, ADR 0002) : une aquarelle générée par Gemini posée sur les faces d'un volume
// simple (boîte, prisme, blob). Projection triplanaire en espace monde : la peinture garde la même échelle
// sur toutes les faces, sans pixel étiré, quelle que soit la taille ou la rotation du volume.
// Lumière en paliers (toon) : soleil chaud d'un côté, ombres bleu-violet (pilier 4), aucun dégradé PBR.
// Aucune lettre dans l'image (invariant n°4).

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Côté du carré de peinture, en mètres du monde : la peinture se répète tous les `tile_size` mètres.
uniform float tile_size = 3.0;
// Netteté du raccord entre deux projections (plus haut = raccord plus court, moins de flou sur les arêtes).
uniform float blend_sharpness = 8.0;
// Couleur de l'ombre (bleu-violet) : ce que la face devient quand le soleil ne l'atteint pas.
uniform vec4 shadow_color : source_color = vec4(0.52, 0.48, 0.78, 1.0);
// Nombre de paliers de lumière entre l'ombre et le plein soleil, et douceur de la marche.
uniform int light_steps : hint_range(1, 6) = 2;
uniform float step_softness : hint_range(0.0, 0.5) = 0.04;
uniform float sun_strength : hint_range(0.0, 2.0) = 0.8;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Une projection par axe, pondérées par la normale. Le mur (normale ±x ou ±z) se projette sur le plan
// vertical, le dessus (±y) sur le plan horizontal.
vec3 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(blend_sharpness));
	w /= (w.x + w.y + w.z);
	vec3 cx = texture(painting, p.zy / tile_size).rgb;
	vec3 cy = texture(painting, p.xz / tile_size).rgb;
	vec3 cz = texture(painting, p.xy / tile_size).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void fragment() {
	ALBEDO = triplanar(world_pos, normalize(world_normal)) * tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	// Paliers : floor() donne des marches, smoothstep() en adoucit juste le bord.
	float scaled = lit * float(light_steps);
	float band = (floor(scaled) + smoothstep(0.5 - step_softness, 0.5 + step_softness, fract(scaled))) / float(light_steps);
	band = clamp(band, 0.0, 1.0);
	vec3 sun = LIGHT_COLOR / PI * sun_strength;
	// max() : une seconde lumière n'empile pas l'ombre, elle ne fait que l'éclaircir.
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, sun, band));
}
