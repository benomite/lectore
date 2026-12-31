shader_type canvas_item;
// Post-traitement aquarelle du SEUL monde 3D (ADR 0002).
// Posé sur le SubViewportContainer qui affiche le SubViewport 3D. Les mots écrits sur les feuilles du
// village (`sheet_corners`, voir CrispWords) en ressortent intacts, au pixel près (invariant n°3).
// Une seule passe. Coût : 9 lectures de texture (1 + 8 Sobel, réutilisées pour la bavure et l'effacement du détail),
// 6 fbm de 3 octaves (bavure x2, lavis, nappes, flaques, papier) = 18 vnoise ; la palette ajoute 4 distances.

uniform vec4 paper_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform vec4 edge_color : source_color = vec4(0.290, 0.231, 0.196, 1.0); // sépia

// Palette du carnet (docs/03) : ocre, sauge, terracotta, bleu doux.
uniform vec4 palette_ochre : source_color = vec4(0.914, 0.725, 0.431, 1.0);
uniform vec4 palette_sage : source_color = vec4(0.655, 0.769, 0.478, 1.0);
uniform vec4 palette_terracotta : source_color = vec4(0.851, 0.510, 0.420, 1.0);
uniform vec4 palette_blue : source_color = vec4(0.498, 0.655, 0.788, 1.0);
uniform float palette_mix = 0.3;     // 0 = couleurs d'origine, 1 = collées à la palette (le papier est épargné)

uniform float bleed_px = 3.0;          // amplitude des bavures de forme (pixels)
uniform float bleed_scale = 0.012;     // taille des ondulations des bavures
uniform float wet_bleed = 0.3;       // bords humides : la couleur coule au-delà du trait (0 = net)
uniform float edge_strength = 0.3;    // assombrissement des bords de formes
uniform float edge_width_px = 2.0;
uniform float quantize_levels = 12.0;  // paliers par canal
uniform float quantize_mix = 0.05;     // 0 = aucune quantification, 1 = franche
uniform float wash_variation = 0.07;   // grands lavis : l'aplat varie en larges nappes de teinte et de clarté
uniform float wash_scale = 0.004;      // taille des nappes
uniform float detail_soften = 0.6;     // le détail fin des textures s'efface dans les aplats (0 = intact)
uniform float edge_threshold = 0.45;   // seuls les vrais contours de formes comptent, pas les joints des textures
uniform float wash = 0.02;             // lavis : le pigment est dilué, le papier transparaît
uniform float pool_edge = 0.25;       // pigment qui s'accumule le long des bords
uniform float pool_flat = 0.03;       // pigment qui se dépose en flaques dans les aplats
uniform float pool_scale = 0.012;      // taille des flaques
uniform float grain_strength = 0.05;  // grain du papier
uniform float grain_scale = 0.9;
uniform float pigment_strength = 1.22;
uniform vec4 pigment_pivot : source_color = vec4(0.95, 0.94, 0.90, 1.0);
uniform float grain_pigment = 0.6;     // le pigment se loge dans le creux du grain (0 = grain uniforme)

global uniform vec4 daylight_on_words : source_color;
uniform int sheet_count = 0;
uniform vec2 sheet_corners[128];
uniform vec4 sheet_paper : source_color = vec4(0.961, 0.910, 0.800, 1.0);
uniform vec4 sheet_ink : source_color = vec4(0.141, 0.110, 0.090, 1.0);

bool is_on_a_sheet(vec2 at) {
	for (int sheet = 0; sheet < sheet_count; sheet++) {
		vec2 last = sheet_corners[sheet * 4 + 3];
		int right_turns = 0;
		for (int i = 0; i < 4; i++) {
			vec2 next = sheet_corners[sheet * 4 + i];
			vec2 side = next - last;
			vec2 to_here = at - last;
			right_turns += side.x * to_here.y - side.y * to_here.x > 0.0 ? 1 : 0;
			last = next;
		}
		if (right_turns == 4 || right_turns == 0) {
			return true;
		}
	}
	return false;
}

bool is_ink_or_paper(vec3 color) {
	vec3 ink = sheet_ink.rgb * daylight_on_words.rgb;
	vec3 from_ink = color - ink;
	vec3 to_paper = sheet_paper.rgb * daylight_on_words.rgb - ink;
	float along = clamp(dot(from_ink, to_paper) / dot(to_paper, to_paper), 0.0, 1.0);
	return distance(from_ink, to_paper * along) < 0.05;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v / 0.875;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float palette_weight(vec3 c, vec3 tone) {
	float d = distance(c, tone);
	return exp(-d * d * 30.0);
}

vec3 soft_palette(vec3 c) {
	float wo = palette_weight(c, palette_ochre.rgb);
	float ws = palette_weight(c, palette_sage.rgb);
	float wt = palette_weight(c, palette_terracotta.rgb);
	float wb = palette_weight(c, palette_blue.rgb);
	float total = wo + ws + wt + wb;
	vec3 tone = (palette_ochre.rgb * wo + palette_sage.rgb * ws + palette_terracotta.rgb * wt + palette_blue.rgb * wb) / max(total, 0.0001);
	return mix(c, tone, clamp(total, 0.0, 1.0));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / px; // coordonnées en pixels

	// 1. Bavures de forme : distorsion de l'image par un bruit basse fréquence.
	vec2 n = vec2(fbm(p * bleed_scale), fbm(p * bleed_scale + vec2(37.0, 11.0))) - 0.5;
	vec2 uv = UV + n * 2.0 * bleed_px * px;
	vec3 c = texture(TEXTURE, uv).rgb;

	// 2. Voisinage (8 lectures) : Sobel sur la luminance pour les bords, moyenne des couleurs pour la bavure humide.
	vec2 e = px * edge_width_px;
	vec3 ctl = texture(TEXTURE, uv + vec2(-e.x, -e.y)).rgb;
	vec3 ct = texture(TEXTURE, uv + vec2(0.0, -e.y)).rgb;
	vec3 ctr = texture(TEXTURE, uv + vec2(e.x, -e.y)).rgb;
	vec3 cl = texture(TEXTURE, uv + vec2(-e.x, 0.0)).rgb;
	vec3 cr = texture(TEXTURE, uv + vec2(e.x, 0.0)).rgb;
	vec3 cbl = texture(TEXTURE, uv + vec2(-e.x, e.y)).rgb;
	vec3 cb = texture(TEXTURE, uv + vec2(0.0, e.y)).rgb;
	vec3 cbr = texture(TEXTURE, uv + vec2(e.x, e.y)).rgb;
	float tl = luma(ctl), t = luma(ct), tr = luma(ctr), l = luma(cl);
	float r = luma(cr), bl = luma(cbl), b = luma(cb), br = luma(cbr);
	float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
	float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
	float edge = smoothstep(edge_threshold, edge_threshold + 0.8, length(vec2(gx, gy)));
	float irregular = 0.5 + 0.5 * vnoise(p * 0.05);
	edge *= irregular; // le bord est irrégulier : jamais un contour épais et régulier

	// 3. Bords humides : près d'un bord, la couleur coule vers celle de ses voisins.
	vec3 around = (ctl + ct + ctr + cl + cr + cbl + cb + cbr) * 0.125;
	float wet = smoothstep(edge_threshold, edge_threshold + 0.6, length(vec2(gx, gy))) * (0.6 + 0.4 * irregular);
	c = mix(c, mix(c, around, 0.85), wet * wet_bleed);
	float flat_zone = 1.0 - smoothstep(0.0, edge_threshold, length(vec2(gx, gy)));
	c = mix(c, around, detail_soften * flat_zone);

	// 4. Quantification douce, puis attraction vers la palette (le papier clair et les noirs sont épargnés).
	vec3 q = floor(c * quantize_levels + 0.5) / quantize_levels;
	c = mix(c, q, quantize_mix);
	float inked = smoothstep(0.06, 0.28, distance(c, paper_color.rgb));
	c = mix(c, soft_palette(c), palette_mix * inked);

	// 5. Lavis, puis pigment : flaques dans les aplats, accumulation foncée le long des bords.
	float blotch = fbm(p * 0.006 + vec2(5.0, 9.0));
	float sheet = fbm(p * wash_scale + vec2(13.0, 29.0)) - 0.5;
	c *= 1.0 + sheet * 2.0 * wash_variation;
	c = mix(c, c * vec3(1.04, 1.0, 0.94), smoothstep(-0.2, 0.2, sheet) * wash_variation * 3.0);
	c = mix(c, paper_color.rgb, wash * (0.4 + blotch));
	float pool = fbm(p * pool_scale + vec2(71.0, 3.0));
	float flat_area = flat_zone;
	c *= 1.0 - pool_flat * flat_area * smoothstep(0.4, 0.75, pool) * inked;
	// Au bord le pigment se concentre : plus foncé et plus saturé, teinté sépia.
	vec3 pooled = c * c * edge_color.rgb * 2.2;
	c = mix(c, pooled, clamp(edge * pool_edge + edge * edge_strength * 0.5, 0.0, 1.0));

	// 6. Grain du papier : multiplicatif, plus marqué là où il y a du pigment (granulation).
	vec2 gp = p * grain_scale;
	float fibre = vnoise(gp * vec2(0.35, 1.6));
	float g = fbm(gp) * 0.6 + hash(p) * 0.1 + fibre * 0.3;
	float depth = mix(1.0, 1.0 - luma(c), grain_pigment);
	c *= 1.0 + (g - 0.5) * 2.0 * grain_strength * (0.55 + depth);
	c = mix(c, c * paper_color.rgb / vec3(0.9), 0.2);

	c = pigment_pivot.rgb + (c - pigment_pivot.rgb) * pigment_strength;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
	vec3 untouched = texture(TEXTURE, UV).rgb;
	if (is_on_a_sheet(p) && is_ink_or_paper(untouched)) {
		COLOR.rgb = untouched;
	}
}
