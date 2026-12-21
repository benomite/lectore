shader_type canvas_item;
// Post-traitement aquarelle du SEUL monde 3D (ADR 0002).
// Posé sur le SubViewportContainer qui affiche le SubViewport 3D. Les textes vivent dans un
// CanvasLayer au-dessus : ils ne passent jamais ici (invariant n°3).

uniform vec4 paper_color : source_color = vec4(0.969, 0.941, 0.882, 1.0);
uniform vec4 edge_color : source_color = vec4(0.290, 0.231, 0.196, 1.0); // sépia
uniform float bleed_px = 2.5;          // amplitude des bavures (pixels)
uniform float bleed_scale = 0.012;     // taille des ondulations des bavures
uniform float edge_strength = 0.55;    // assombrissement des bords de formes
uniform float edge_width_px = 1.5;
uniform float quantize_levels = 6.0;   // paliers par canal
uniform float quantize_mix = 0.45;     // 0 = aucune quantification, 1 = franche
uniform float wash = 0.12;             // lavis : le pigment est dilué, le papier transparaît
uniform float grain_strength = 0.16;
uniform float grain_scale = 0.8;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / px; // coordonnées en pixels

	// 1. Bavures : légère distorsion de l'image par un bruit basse fréquence.
	vec2 n = vec2(fbm(p * bleed_scale), fbm(p * bleed_scale + vec2(37.0, 11.0))) - 0.5;
	vec2 uv = UV + n * 2.0 * bleed_px * px;
	vec3 c = texture(TEXTURE, uv).rgb;

	// 2. Bords de formes : Sobel sur la luminance, bord foncé façon pigment qui s'accumule.
	vec2 e = px * edge_width_px;
	float tl = luma(texture(TEXTURE, uv + vec2(-e.x, -e.y)).rgb);
	float t = luma(texture(TEXTURE, uv + vec2(0.0, -e.y)).rgb);
	float tr = luma(texture(TEXTURE, uv + vec2(e.x, -e.y)).rgb);
	float l = luma(texture(TEXTURE, uv + vec2(-e.x, 0.0)).rgb);
	float r = luma(texture(TEXTURE, uv + vec2(e.x, 0.0)).rgb);
	float bl = luma(texture(TEXTURE, uv + vec2(-e.x, e.y)).rgb);
	float b = luma(texture(TEXTURE, uv + vec2(0.0, e.y)).rgb);
	float br = luma(texture(TEXTURE, uv + vec2(e.x, e.y)).rgb);
	float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
	float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
	float edge = smoothstep(0.08, 0.5, length(vec2(gx, gy)));
	// Le bord est irrégulier : jamais un contour épais et régulier.
	edge *= 0.5 + 0.5 * vnoise(p * 0.05);

	// 3. Quantification douce : aplats, pas de dégradé lisse.
	vec3 q = floor(c * quantize_levels + 0.5) / quantize_levels;
	c = mix(c, q, quantize_mix);

	// 4. Lavis et bords foncés.
	float blotch = fbm(p * 0.006 + vec2(5.0, 9.0));
	c = mix(c, paper_color.rgb, wash * (0.4 + blotch));
	c = mix(c, c * edge_color.rgb * 1.6, edge * edge_strength);

	// 5. Grain du papier : multiplicatif, clair et foncé autour de 1.
	float g = fbm(p * grain_scale) * 0.65 + hash(p) * 0.35;
	c *= 1.0 + (g - 0.5) * 2.0 * grain_strength;
	c = mix(c, c * paper_color.rgb / vec3(0.9), 0.5);

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
