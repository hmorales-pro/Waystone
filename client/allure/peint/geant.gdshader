// Le géant de mousse : écorce en longs coups de brosse, mousse sombre et profonde dont le
// bout s'éclaircit. Tout se peint dans la pose de fabrication (ge_corps) : quand il marche,
// rien ne glisse sur lui. Opaque, sombre : la lumière est dans ses mains.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#define PE_VARIE
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/carte.gdshaderinc"
#include "res://client/great/geant_os.gdshaderinc"
uniform float butte = 0.0; // 1 : la butte où il dort, qui prend en bas l'herbe d'autour
uniform sampler2D carte : filter_linear, repeat_disable;
varying vec3 monde;

const vec3 ECORCE = vec3(0.250, 0.165, 0.105);
const vec3 ECORCE_OMBRE = vec3(0.095, 0.066, 0.056);
const vec3 MOUSSE = vec3(0.075, 0.155, 0.045);
const vec3 MOUSSE_CLAIRE = vec3(0.270, 0.390, 0.095);
const vec3 FEUILLE = vec3(0.150, 0.290, 0.070);

vec4 pose(vec3 p, vec3 n, float e) { // le pinceau, posé de trois côtés
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(pinceau, p.zy * e) * w.x + texture(pinceau, p.xz * e + 0.31) * w.y + texture(pinceau, p.xy * e + 0.67) * w.z;
}

void vertex() {
	GE_POSER
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 h = normalize(ge_haut);
	vec3 p = ge_corps;
	int genre = int(ge_genre + 0.5);
	vec4 t = pose(p, h, mix(0.16, 0.08, butte)); // une butte : de larges touches, comme le pré
	vec4 g = pose(p * vec3(1.0, 0.30, 1.0), h, 0.62); // étiré en hauteur : des fibres
	vec4 f = pose(p, h, mix(0.55, 0.26, butte));
	vec3 vert = mix(MOUSSE, MOUSSE_CLAIRE, smoothstep(0.30, 0.80, t.g * 0.40 + f.g * 0.45 + ge_leve.y * 0.20)) * (0.75 + f.b * 0.45);
	pe_tendre = 0.24;
	pe_vert = 0.45;
	pe_feuille = vec4(0.10, 0.14, 0.02, 0.36);
	pe_touche = (f.g - 0.5) * 0.35 + (t.r - 0.5) * 0.20;
	vec3 c = vert;
	float reflet = 0.0;
	if (genre == 0) {
		c = mix(ECORCE_OMBRE, ECORCE, smoothstep(0.25, 0.72, g.r * 0.65 + g.b * 0.25 + t.r * 0.15));
		c = mix(c, c * vec3(1.25, 1.12, 0.95), smoothstep(0.62, 0.80, g.g) * 0.7);
		float mousse = smoothstep(0.52, 0.74, ge_leve.y * 0.50 + t.r * 0.55 + (f.a - 0.5) * 0.35 + 0.05);
		c = mix(c, vert, mousse * 0.95);
		pe_vert = mousse * 0.45;
	} else if (genre == 2) { // au pied sombre, au bout clair, des fils sur toute la longueur
		float bout = COLOR.r;
		vec4 fil = texture(pinceau, vec2(p.x * 1.4 + p.z * 1.4 + COLOR.g * 7.0, p.y * 0.16));
		c = mix(MOUSSE * 0.62, mix(MOUSSE, MOUSSE_CLAIRE, 0.45 + 0.55 * COLOR.g), smoothstep(0.35, 1.0, bout * 0.75 + fil.g * 0.35)) * (0.72 + fil.b * 0.5);
		pe_tendre = 0.40;
	} else if (genre == 3) {
		// Un creux : noir au fond, il se perd dans la mousse au bord.
		float bord = smoothstep(0.45, 0.95, length(ge_aux.xy) + (f.g - 0.5) * 0.35);
		c = mix(vec3(0.010, 0.012, 0.009), MOUSSE * 0.55, bord);
		pe_feuille = vec4(0.0, 0.0, 0.0, -1.0);
		reflet = smoothstep(0.34, 0.08, distance(ge_aux.xy, vec2(0.16, 0.22))); // ses lucioles
	} else if (genre == 4) {
		c = mix(FEUILLE * 0.6, FEUILLE * 1.5, smoothstep(0.3, 0.75, f.g * 0.6 + t.r * 0.25 + h.y * 0.25));
	}
	if (butte > 0.0) {
		// Dans le pré, il en prend l'herbe ; dans le sable, la boue ou au bord de l'eau, sa
		// mousse va jusqu'en bas.
		vec4 k = texture(carte, (monde.xz - peint_carte.xy) / peint_carte.z);
		float pre = mix(1.0, ca_pre(k) * (1.0 - clamp(k.a, 0.0, 1.0)), peint_carte.w);
		pre = smoothstep(0.15, 0.55, pre + (t.g - 0.5) * 0.5);
		float ton;
		vec3 pied = pe_herbe(monde.xz, vec4(1.0, 0.0, 0.0, 0.0), ton);
		c = mix(c, mix(pied, pe_pointe(pied, ton), 0.52), mix(0.30, 1.0, pre * smoothstep(3.6, 0.4, p.y + (t.r - 0.5) * 4.0)));
		// Tout contre, le grain de la mousse : de loin, il ne ferait que du bruit.
		c *= 1.0 + (g.g + f.a - 1.0) * 0.55 * smoothstep(7.0, 2.0, distance(monde, CAMERA_POSITION_WORLD));
	}
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.72, 0.34) * reflet * 0.22;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 nn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(pe_ambiance(nn, ALBEDO), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
