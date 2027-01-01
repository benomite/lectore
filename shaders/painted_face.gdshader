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
uniform vec4 shadow_color : source_color = vec4(0.68, 0.63, 0.85, 1.0);
// Nombre de paliers de lumière entre l'ombre et le plein soleil, et douceur de la marche.
uniform int light_steps : hint_range(1, 6) = 2;
uniform float step_softness : hint_range(0.0, 0.5) = 0.04;
uniform float sun_strength : hint_range(0.0, 2.0) = 1.05;
// Lumière enveloppante (#199) : 0 = la face s'éteint à 90° du soleil ; plus haut, la lumière tourne
// autour du volume (un feuillage rond se peint en douceur, sans bande dure à travers la boule).
uniform float light_wrap : hint_range(0.0, 1.0) = 0.0;
// Part de l'ombre portée dans la lumière (#199) : 1 = ombre pleine ; plus bas, l'ombre portée ne fait
// que voiler la face (pas de rayure d'ombre nette en travers d'un feuillage).
uniform float shadow_weight : hint_range(0.0, 1.0) = 1.0;
// Lavis (#199) : la peinture se dilue vers `wash_color` (0 = peinture pure). Un sol lavé est plus clair
// et plus calme, pour que les personnages et les maisons s'en détachent.
uniform vec4 wash_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform float wash : hint_range(0.0, 1.0) = 0.0;
// Peinture ramenée à sa valeur (#321) : 1 = la peinture ne garde que son grain clair-obscur, la teinte
// la colore seule. Un bois peint en bleu-vert devient un bois chaud sans perdre ses veines.
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;

uniform bool painted_on_the_model = false;
uniform bool painted_along_the_grain = false;

uniform float sway_time = 0.0;
uniform float strength = 0.0;
uniform float flutter = 0.0;
uniform float speed = 1.2;
uniform vec2 wind_direction = vec2(1.0, 0.3);
uniform float anchor_y = 0.0;
uniform float reach = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 painted_pos;
varying vec3 painted_normal;

void vertex() {
	// La peinture se pose sur le volume au repos : elle ne glisse pas quand le feuillage se balance.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	painted_pos = painted_on_the_model ? VERTEX : world_pos;
	painted_normal = painted_on_the_model ? NORMAL : world_normal;
	if (strength > 0.0 || flutter > 0.0) {
		float h = clamp((VERTEX.y - anchor_y) / max(reach, 0.001), 0.0, 1.0);
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = origin.x * 0.7 + origin.z * 0.5;
		float slow = sin(sway_time * speed + phase);
		float quick = sin(sway_time * speed * 3.1 + phase * 1.7 + VERTEX.x * 4.0 + VERTEX.z * 3.0);
		vec2 dir = wind_direction / max(length(wind_direction), 0.001);
		float amount = (strength * slow + flutter * quick) * h;
		vec3 world_push = vec3(dir.x, 0.0, dir.y) * amount;
		VERTEX += mat3(inverse(MODEL_MATRIX)) * world_push;
	}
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
	vec3 painted = painted_along_the_grain ? texture(painting, UV / tile_size).rgb : triplanar(painted_pos, normalize(painted_normal));
	vec3 paint = mix(painted, vec3(dot(painted, vec3(0.299, 0.587, 0.114))), desaturate) * tint.rgb;
	ALBEDO = mix(paint, wash_color.rgb, wash);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = (dot(NORMAL, LIGHT) + light_wrap) / (1.0 + light_wrap);
	float lit = clamp(facing, 0.0, 1.0) * mix(1.0, ATTENUATION, shadow_weight);
	// Paliers : floor() donne des marches, smoothstep() en adoucit juste le bord.
	float scaled = lit * float(light_steps);
	float band = (floor(scaled) + smoothstep(0.5 - step_softness, 0.5 + step_softness, fract(scaled))) / float(light_steps);
	band = clamp(band, 0.0, 1.0);
	vec3 sun = LIGHT_COLOR / PI * sun_strength;
	// max() : une seconde lumière n'empile pas l'ombre, elle ne fait que l'éclaircir.
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, sun, band));
}
