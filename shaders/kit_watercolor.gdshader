shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Aquarelle des modèles du kit Kenney (#222) : même langage que painted_face.gdshader (peinture de Gemini
// en projection triplanaire monde, lumière en paliers, ombres bleu-violet), pour des maillages 3D réels.
// La palette plate du kit (`kit_palette`) ne fait que nuancer la peinture (volets, vitres, accents) ; elle
// n'est jamais affichée telle quelle. Aucune lettre dans l'image (invariant n°4) ; les étiquettes restent
// hors de ce pipeline (invariant n°3).

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D kit_palette : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tile_size = 2.0;
uniform float blend_sharpness = 6.0;
// Part de la couleur de palette du kit qui nuance la peinture (0 = peinture pure).
uniform float palette_mix : hint_range(0.0, 1.0) = 0.35;
uniform bool painted_in_uv = false;
uniform vec4 shadow_color : source_color = vec4(0.74, 0.71, 0.86, 1.0);
uniform int light_steps : hint_range(1, 6) = 2;
uniform float step_softness : hint_range(0.0, 0.5) = 0.06;
uniform float sun_strength : hint_range(0.0, 2.0) = 1.05;
uniform float light_wrap : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_weight : hint_range(0.0, 1.0) = 1.0;
// Lavis : la peinture se dilue vers `wash_color` (0 = peinture pure).
uniform vec4 wash_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform float wash : hint_range(0.0, 1.0) = 0.0;

global uniform vec3 postman_chest;

uniform float washed_out_from = 0.0;
uniform float washed_out_at = 0.0;
uniform float strength = 0.0;
uniform float flutter = 0.0;
uniform float speed = 1.2;
uniform vec2 wind_direction = vec2(1.0, 0.3);
uniform float anchor_y = 0.0;
uniform float reach = 1.0;
uniform float breath = 0.0;
uniform float breaths_per_second = 0.35;

const float WINDOW_INNER = 0.95;
const float WINDOW_OUTER = 2.1;

varying vec3 world_pos;
varying vec3 world_normal;

float paper_grain(vec2 at) {
	return fract(sin(dot(floor(at / 3.0), vec2(127.1, 311.7))) * 43758.5453);
}

float hides_the_postman(vec3 point, vec3 eye) {
	vec3 sight = postman_chest - eye;
	float along = dot(point - eye, sight) / max(dot(sight, sight), 0.001);
	float aside = distance(point, eye + sight * along);
	return along > 0.0 && along < 0.97 ? 1.0 - smoothstep(WINDOW_INNER, WINDOW_OUTER, aside / max(along, 0.001)) : 0.0;
}

void vertex() {
	// La peinture se pose sur le modèle au repos : elle ne glisse pas quand le feuillage se balance.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX.y += (VERTEX.y - anchor_y) * breath * sin(TIME * breaths_per_second * TAU + MODEL_MATRIX[3].x);
	if (strength > 0.0 || flutter > 0.0) {
		float h = clamp((VERTEX.y - anchor_y) / max(reach, 0.001), 0.0, 1.0);
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = origin.x * 0.7 + origin.z * 0.5;
		float slow = sin(TIME * speed + phase);
		float quick = sin(TIME * speed * 3.1 + phase * 1.7 + VERTEX.x * 4.0 + VERTEX.z * 3.0);
		vec2 dir = wind_direction / max(length(wind_direction), 0.001);
		float amount = (strength * slow + flutter * quick) * h;
		vec3 world_push = vec3(dir.x, 0.0, dir.y) * amount;
		VERTEX += mat3(inverse(MODEL_MATRIX)) * world_push;
	}
}

vec3 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(blend_sharpness));
	w /= (w.x + w.y + w.z);
	vec3 cx = texture(painting, p.zy / tile_size).rgb;
	vec3 cy = texture(painting, p.xz / tile_size).rgb;
	vec3 cz = texture(painting, p.xy / tile_size).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void fragment() {
	if (!IN_SHADOW_PASS && washed_out_from > 0.0) {
		float washed = smoothstep(washed_out_at, washed_out_from, distance(world_pos, CAMERA_POSITION_WORLD));
		washed *= 1.0 - hides_the_postman(world_pos, CAMERA_POSITION_WORLD);
		if (washed < 1.0 && paper_grain(FRAGCOORD.xy) >= washed) {
			discard;
		}
	}
	vec3 paint = (painted_in_uv ? texture(painting, UV).rgb : triplanar(world_pos, normalize(world_normal))) * tint.rgb;
	vec3 kit = texture(kit_palette, UV).rgb;
	paint = mix(paint, clamp(paint * kit * 1.6, 0.0, 1.0), palette_mix);
	ALBEDO = mix(paint, wash_color.rgb, wash);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = (dot(NORMAL, LIGHT) + light_wrap) / (1.0 + light_wrap);
	float lit = clamp(facing, 0.0, 1.0) * mix(1.0, ATTENUATION, shadow_weight);
	float scaled = lit * float(light_steps);
	float band = (floor(scaled) + smoothstep(0.5 - step_softness, 0.5 + step_softness, fract(scaled))) / float(light_steps);
	band = clamp(band, 0.0, 1.0);
	vec3 sun = LIGHT_COLOR / PI * sun_strength;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shadow_color.rgb, sun, band));
}
