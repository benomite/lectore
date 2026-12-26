shader_type spatial;
// Vent dans le feuillage : le haut du maillage se balance, le bas reste ancré. Le temps vient du
// script (`FoliageSway`), pas de TIME : deux captures à des instants choisis donnent des images
// reproductibles. Sans texture, une seule couleur de feuillage, éclairée par le soleil de la scène.

uniform vec4 albedo : source_color = vec4(0.655, 0.769, 0.478, 1.0);
// Un modèle texturé (l'arbre du kit Kenney, #224) garde sa texture : `use_texture` la lit au lieu de la couleur seule.
uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform bool use_texture = false;
uniform float sway_time = 0.0;
// Amplitude du balancement lent au sommet (mètres) et du frémissement rapide.
uniform float strength = 0.12;
uniform float flutter = 0.03;
uniform float speed = 1.2;
uniform vec2 wind_direction = vec2(1.0, 0.3);
// Hauteur locale sans mouvement, et hauteur locale au-dessus de laquelle le mouvement est complet.
uniform float anchor_y = 0.0;
uniform float reach = 1.0;

void vertex() {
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

void fragment() {
	ALBEDO = use_texture ? texture(albedo_texture, UV).rgb * albedo.rgb : albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
