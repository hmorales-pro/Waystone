shader_type canvas_item;
// Le paysage du menu, à peine animé : l'eau ondule, le radeau tangue, les
// nuages bougent, la fenêtre et le feu vacillent, la fumée monte, trois oiseaux
// passent. Tout est dessiné sur l'image fixe (client/menu/paysage.webp) : rien
// du monde n'est chargé.
// Les endroits sont donnés en points de cette image (1920 × 1080) : si elle est
// refaite, les replacer ici.

const vec2 IMAGE = vec2(1920.0, 1080.0);
// Le bord de l'eau, à gauche puis à droite de l'image.
const float RIVE_GAUCHE = 490.0;
const float RIVE_DROITE = 520.0;
// Le radeau, son Passeur et sa perche : centre et demi-côtés ; autour, l'eau s'étire.
const vec2 RADEAU = vec2(1388.0, 752.0);
const vec2 RADEAU_DEMI = vec2(268.0, 152.0);
const float RADEAU_FONDU = 90.0;
const vec2 FENETRE = vec2(999.0, 345.0);
const vec2 FEU = vec2(903.0, 380.0);

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x),
		mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clarte(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Un oiseau : deux ailes en arc, qui battent puis planent.
float oiseau(vec2 p, float envergure, float battement) {
	p.x = abs(p.x);
	float t = clamp(p.x / envergure, 0.0, 1.0);
	float aile = -sin(t * 2.4) * envergure * 0.28 * battement + t * t * envergure * 0.18;
	float epaisseur = mix(2.6, 0.6, t);
	return (1.0 - smoothstep(epaisseur - 0.8, epaisseur + 0.8, abs(p.y - aile))) * step(p.x, envergure);
}

void fragment() {
	// La vue respire : un zoom et un glissement très lents.
	float zoom = 1.014 + 0.006 * sin(TIME * 0.11);
	vec2 uv = (UV - 0.5) / zoom + 0.5 + vec2(sin(TIME * 0.073), sin(TIME * 0.097)) * 0.0035;
	vec2 p = uv * IMAGE;

	// Le radeau : il monte, descend et roule un peu, d'un seul bloc.
	vec2 loin = max(abs(p - RADEAU) - RADEAU_DEMI, vec2(0.0));
	float radeau = 1.0 - smoothstep(0.0, RADEAU_FONDU, length(loin));
	float houle = sin(TIME * 1.45) * 5.0 + sin(TIME * 0.83 + 1.7) * 2.0;
	float roulis = sin(TIME * 1.05 + 0.6) * 0.009;
	vec2 bras = p - RADEAU;
	vec2 tangage = vec2(-bras.y * roulis, bras.x * roulis + houle);

	// L'eau : de petites rides au loin, plus larges devant.
	float rive = mix(RIVE_GAUCHE, RIVE_DROITE, uv.x);
	float eau = smoothstep(rive, rive + 26.0, p.y);
	float fond = clamp((p.y - rive) / (IMAGE.y - rive), 0.0, 1.0);
	float perspective = 1.0 / (0.12 + fond);
	vec2 sur_eau = vec2(p.x * 0.012 * (0.4 + perspective * 0.25), perspective * 9.0);
	vec2 rides = vec2(
		bruit(sur_eau + vec2(TIME * 0.35, TIME * 0.9)) - 0.5,
		bruit(sur_eau * 1.7 - vec2(TIME * 0.5, -TIME * 0.6)) - 0.5);
	vec2 onde = rides * vec2(16.0, 7.0) * (0.25 + 0.75 * fond) * eau * (1.0 - radeau);

	// Les nuages : seulement là où tout est clair alentour, les crêtes ne bougent pas.
	float ciel = (1.0 - smoothstep(330.0, 420.0, p.y));
	if (ciel > 0.0) {
		vec2 pas = vec2(9.0) / IMAGE;
		float autour = min(
			min(clarte(texture(TEXTURE, uv + vec2(pas.x, 0.0)).rgb), clarte(texture(TEXTURE, uv - vec2(pas.x, 0.0)).rgb)),
			min(clarte(texture(TEXTURE, uv + vec2(0.0, pas.y)).rgb), clarte(texture(TEXTURE, uv - vec2(0.0, pas.y)).rgb)));
		ciel *= smoothstep(0.64, 0.72, autour);
	}
	vec2 derive = vec2(
		bruit(p * 0.008 + vec2(TIME * 0.12, 0.0)) - 0.5,
		bruit(p * 0.011 - vec2(TIME * 0.09, 3.7)) - 0.5) * vec2(11.0, 6.0) * ciel;

	vec3 couleur = texture(TEXTURE, uv + (onde + derive + tangage * radeau) / IMAGE).rgb;

	// Des éclats sur l'eau.
	float eclat = bruit(sur_eau * vec2(1.3, 6.0) + vec2(TIME * 0.5, TIME * 2.0))
		* bruit(sur_eau * vec2(0.9, 4.5) - vec2(TIME * 0.7, TIME * 0.6));
	couleur += vec3(1.0, 0.93, 0.8) * smoothstep(0.55, 0.8, eclat) * 0.18 * eau * (1.0 - radeau) * (1.0 - fond * 0.6);

	// La fenêtre et le feu.
	float flamme = bruit(vec2(TIME * 6.0, 0.5)) * 0.6 + bruit(vec2(TIME * 13.0, 9.5)) * 0.4;
	vec2 vitre = abs(p - FENETRE) / vec2(22.0, 11.0);
	float dedans = 1.0 - smoothstep(0.7, 1.1, max(vitre.x, vitre.y));
	couleur += vec3(1.0, 0.72, 0.3) * dedans * (flamme - 0.5) * 0.22;
	float lueur = exp(-dot(p - FEU, p - FEU) / 420.0);
	couleur += vec3(1.0, 0.55, 0.2) * lueur * (0.12 + 0.35 * flamme);

	// La fumée du feu.
	for (int i = 0; i < 5; i++) {
		float age = fract(TIME * 0.11 + float(i) * 0.2);
		vec2 centre = FEU + vec2(-4.0 - age * age * 46.0 + sin(age * 7.0 + float(i)) * 5.0, -12.0 - age * 120.0);
		float rayon = 4.0 + age * 17.0;
		float voile = (1.0 - smoothstep(rayon * 0.3, rayon, length(p - centre))) * smoothstep(0.0, 0.15, age) * (1.0 - age);
		couleur = mix(couleur, vec3(0.93, 0.9, 0.88), voile * 0.4);
	}

	// Trois oiseaux, qui traversent puis se font attendre.
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float vol = mod(TIME * 62.0 + 1150.0 - n * 58.0, IMAGE.x + 1300.0) - 120.0;
		vec2 place = vec2(vol, 150.0 + n * 27.0 - vol * 0.035 + sin(TIME * 0.7 + n * 2.1) * 9.0);
		float bat = sin(TIME * 7.0 + n * 1.9) * smoothstep(-0.2, 0.5, sin(TIME * 0.9 + n * 2.6));
		couleur = mix(couleur, vec3(0.27, 0.22, 0.27), oiseau(p - place, 15.0 - n * 2.0, 0.35 + 0.65 * bat) * 0.8);
	}

	COLOR = vec4(couleur, 1.0);
}
