// Ce que tous les shaders d'une allure reçoivent, tenu à jour chaque image par
// client/allure/donnees.gd (« global uniform », déclarés dans project.godot).
// À inclure : #include "res://client/allure/commun.gdshaderinc"

global uniform vec4 allure_vent;     // xy : direction (x, z) unitaire ; z : force 0 à 1 ; w : phase (avance avec le temps)
global uniform vec4 allure_vent_lieu; // le vent tourne : xy, voir al_long et al_travers ; zw : chemin fait par l'air (x, z), dans le temps de la phase
global uniform vec4 allure_heure;    // x : heure 0 à 1 (0,25 lever, 0,5 midi, 0,75 coucher) ; y : jour ; z : nuit ; w : crépuscule (0 à 1)
global uniform vec4 allure_soleil;   // xyz : vers l'astre qui éclaire (soleil, ou lune la nuit) ; w : énergie du soleil, ou dans l'aventure peinte ce qu'on voit de l'astre
global uniform vec4 allure_joueur;   // xyz : pieds du joueur local ; w : 1 s'il est là
global uniform vec4 allure_pierre_0; // les 4 pierres de chemin les plus proches : xyz ; w : -1 aucune, 0 endormie, jusqu'à 1 éveillée
global uniform vec4 allure_pierre_1;
global uniform vec4 allure_pierre_2;
global uniform vec4 allure_pierre_3;

// Distance (blocs) où s'arrête le pays montré (WS.VIEW_DISTANCE), et largeur de
// la bande où les arbres poussent du sol à mesure qu'on approche.
const float AL_PORTEE = 160.0;
const float AL_POUSSE = 26.0;

// Part (0 à 1) d'un arbre planté en `pied` (monde) à montrer : rien au-delà du
// terrain dessiné. À appliquer autour du pied dans vertex() (voir arbre.gdshader).
float al_pousse(vec3 pied) {
	return 1.0 - smoothstep(AL_PORTEE - AL_POUSSE, AL_PORTEE - 4.0, distance(pied.xz, allure_joueur.xz));
}

float al_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Bruit doux 0 à 1, sans texture.
float al_bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(al_hash(i), al_hash(i + vec2(1.0, 0.0)), f.x),
		mix(al_hash(i + vec2(0.0, 1.0)), al_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float al_eveil_de(vec3 p, vec4 pierre, float rayon, float fondu) {
	if (pierre.w <= 0.0) {
		return 0.0;
	}
	float r = rayon * pierre.w;
	return (1.0 - smoothstep(max(r - fondu, 0.0), r, distance(p.xz, pierre.xz))) * step(0.001, pierre.w);
}

// Éveil du pays en `p` (monde) : 1 près d'une pierre rallumée, 0 au-delà de
// `rayon` blocs, bord fondu sur `fondu` blocs. S'étend quand on la rallume.
float al_eveil(vec3 p, float rayon, float fondu) {
	return max(max(al_eveil_de(p, allure_pierre_0, rayon, fondu), al_eveil_de(p, allure_pierre_1, rayon, fondu)),
		max(al_eveil_de(p, allure_pierre_2, rayon, fondu), al_eveil_de(p, allure_pierre_3, rayon, fondu)));
}

// Pierre la plus proche de `p` : x = distance à plat (1e5 : aucune), y = éveil.
vec2 al_pierre(vec3 p) {
	vec2 r = vec2(100000.0, 0.0);
	vec4 t[4] = vec4[](allure_pierre_0, allure_pierre_1, allure_pierre_2, allure_pierre_3);
	for (int i = 0; i < 4; i++) {
		float d = distance(p.xz, t[i].xz);
		if (t[i].w >= 0.0 && d < r.x) {
			r = vec2(d, t[i].w);
		}
	}
	return r;
}

// Distance de `p` (x, z) le long du vent, et en travers : pour ce qui traverse le
// pays avec lui. À partir du joueur, sinon tout glisserait quand le vent tourne, et
// d'autant plus vite qu'on est loin de l'origine du monde.
float al_long(vec2 p) {
	return dot(p, allure_vent.xy) + allure_vent_lieu.x;
}
float al_travers(vec2 p) {
	return dot(p, vec2(-allure_vent.y, allure_vent.x)) + allure_vent_lieu.y;
}

// Vent en `p` : déplacement (x, z) d'une pointe souple, de l'ordre de ±1, déjà
// multiplié par la force. Les rafales traversent le pays dans le sens du vent.
vec2 al_vent(vec3 p) {
	float long_ = al_long(p.xz);
	float t = allure_vent.w;
	float rafale = 0.55 + 0.45 * sin(long_ * 0.11 - t * 0.9 + al_bruit(p.xz * 0.05) * 4.0);
	float frisson = sin(long_ * 0.9 - t * 3.1 + p.x * 0.7) * 0.35 + sin(p.z * 1.3 - t * 2.3) * 0.2;
	vec2 cote = vec2(-allure_vent.y, allure_vent.x);
	return (allure_vent.xy * (rafale * 0.8 + frisson * rafale) + cote * frisson * 0.5) * allure_vent.z;
}
