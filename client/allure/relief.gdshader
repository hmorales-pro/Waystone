// Terrain de l'allure de base. Reçoit par sommet (voir ReliefMesh) : la normale
// douce, la pente, le creux, les parts de chaque matière et de chaque contrée.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://client/allure/commun.gdshaderinc"

uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 herbe : source_color;
uniform vec3 herbe_foret : source_color;
uniform vec3 herbe_marais : source_color;
uniform vec3 herbe_montagne : source_color;
uniform vec3 sable : source_color;
uniform vec3 sable_mouille : source_color;
uniform vec3 neige : source_color;
uniform vec3 boue : source_color;
uniform vec3 argile : source_color;
uniform vec3 roche : source_color;
uniform vec3 roche_sombre : source_color;
uniform float niveau_mer;
// Pente (0 plat, 1 vertical) où la roche commence à affleurer, et largeur.
uniform float roche_pente;
uniform float roche_fondu;

varying vec3 monde;
varying vec4 matiere; // herbe, sable, neige, boue
varying vec4 contree; // forêt, marais, montagne, plage
varying vec4 divers;  // argile, mousse luisante, roche noircie, terre remuée

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	matiere = CUSTOM0;
	contree = CUSTOM1;
	divers = CUSTOM2;
}

void fragment() {
	float grand = texture(bruit, monde.xz * 0.011).r;
	// La hauteur entre dans les deux petits bruits : rien ne s'étire en falaise.
	float moyen = texture(bruit, monde.xz * 0.045 + monde.y * vec2(0.031, 0.022) + vec2(0.31, 0.17)).r;
	float fin = texture(bruit, monde.xz * 0.21 + monde.y * vec2(0.13, 0.16)).r;

	// Chaque matière garde sa couleur ; le bruit dentelle les limites.
	float n = (moyen - 0.5) * 0.7 + (fin - 0.5) * 0.45;
	vec4 m = matiere;
	float r0 = clamp(1.0 - dot(m, vec4(1.0)) - divers.x - divers.y, 0.0, 1.0);
	// L'argile affleure sous l'herbe : des plaques fondues, jamais un aplat.
	float fh = smoothstep(0.34, 0.66, m.x + divers.y + divers.x * 0.42 + n * 0.6);

	vec3 vert = mix(herbe, herbe_foret, contree.x);
	vert = mix(vert, herbe_marais, contree.y);
	vert = mix(vert, herbe_montagne, contree.z);
	vert *= mix(vec3(0.90, 0.97, 1.0), vec3(1.10, 1.03, 0.88), smoothstep(0.3, 0.7, grand));

	float mouille = 1.0 - smoothstep(niveau_mer + 0.15, niveau_mer + 0.75, monde.y + n * 0.5);
	vec3 clair = mix(sable, sable_mouille, mouille);
	float autres = max(m.y + m.z + m.w + divers.x + r0, 0.001);
	// Grandes assises de roche, penchées et inégales, puis des taches.
	float assise = monde.y * 0.045 + dot(monde.xz, vec2(0.010, 0.006)) + (grand - 0.5) * 0.5;
	vec3 strates = mix(roche_sombre, roche, clamp(0.55 + (texture(bruit, vec2(assise, dot(monde.xz, vec2(0.004, 0.006)))).r - 0.5) * 1.1
		+ (moyen - 0.5) * 0.7, 0.0, 1.0));
	vec3 sol = (clair * m.y + neige * m.z + boue * m.w + argile * divers.x + strates * r0) / autres;
	vec3 c = mix(sol, vert, fh);

	// La roche affleure dans les pentes, l'herbe tient sur les replats.
	float seuil = roche_pente + m.y * 0.12;
	float pierre = smoothstep(seuil, seuil + roche_fondu, UV.x + n * 0.22);
	pierre *= 1.0 - m.z * 0.45;
	c = mix(c, strates, pierre);

	// Autour d'une veine (genre de 0 à ReliefMesh.SUIE) : la roche noircit.
	float suie = divers.z > 0.5 ? 0.0 : divers.z * 2.55;
	c = mix(c, c * vec3(0.36, 0.38, 0.46), smoothstep(0.20, 0.75, suie + n * 0.5));

	// Creusé ou posé par un joueur : la couleur du bloc, d'un bord que le bruit dentelle
	// (0 dans le pré, 1 au milieu d'un trou ; une motte d'herbe posée reste verte).
	c = mix(c, COLOR.rgb * (0.90 + 0.20 * moyen), divers.w < 0.004 ? 0.0 : smoothstep(0.38, 0.62, divers.w + n * 0.6));

	c *= 1.0 + (fin - 0.5) * 0.12;
	c *= 1.0 - smoothstep(0.5, 1.0, UV.y) * 0.25;
	ALBEDO = c;
	// 1 : la passe des arêtes laisse le terrain tranquille (voir edge_overlay).
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
	EMISSION = COLOR.rgb * COLOR.a * mix(0.12, 0.4, allure_heure.z);
}
