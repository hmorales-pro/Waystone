// Étoffes du Passeur : la cape respire, l'écharpe retombe dans le dos et se
// soulève au vent (tout se calcule ici). Voir habit.gd. COLOR : sRGB.
shader_type spatial;
render_mode specular_disabled, cull_disabled, world_vertex_coords;
#include "res://client/allure/peint/peint.gdshaderinc"
instance uniform float assis = 0.0; // 1 : la cape s'étale au sol
instance uniform float couche = 0.0; // 1 : tout se serre contre le dos, sur le lit
instance uniform float pied = -1000.0; // hauteur du sol sous les pieds
varying vec3 monde;
varying float bas;
varying float raye; // écharpe : ses rayures claires, vers le bout
varying float bord_;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 v = al_vent(o);
	float t = allure_vent.w;
	raye = 0.0;
	bord_ = UV.x;
	if (UV2.x > 0.5) {
		// Écharpe : deux pans qui sortent de la nuque, se posent sur la cape et
		// retombent ; le vent les soulève et les écarte, sans jamais les raidir.
		float s = UV.y;
		float ph = UV2.y * 2.3;
		float cote = 1.0 - 2.0 * UV2.y;
		mat3 r = mat3(MODEL_MATRIX);
		vec3 w = transpose(r) * vec3(allure_vent.x, 0.0, allure_vent.y) * allure_vent.z;
		float souffle = 0.5 + 0.5 * sin(t * 1.1 + ph);
		float leve = (0.17 + 0.30 * max(w.z, 0.0) + 0.12 * souffle) * s * s;
		float onde = sin(s * 5.4 - t * 2.3 + ph);
		float onde2 = cos(s * 5.4 - t * 2.3 + ph);
		float l = 0.62 - 0.13 * UV2.y;
		vec3 p = vec3(cote * (0.050 + 0.035 * s) + w.x * 0.46 * s * s + sin(s * 3.4 - t * 1.5 + ph) * 0.060 * s,
			0.455 - l * s * (1.0 - 0.32 * leve) + 0.030 * sin(min(s * 9.0, PI)) + onde2 * 0.085 * s,
			0.115 + 0.075 * smoothstep(0.0, 0.16, s) + l * s * 0.47 + leve * 0.42 + (onde * 0.5 + 0.5) * 0.115 * s);
		vec3 serre = vec3(cote * (0.045 + 0.05 * s), 0.455 - l * s * 0.72, 0.125 + 0.07 * smoothstep(0.0, 0.16, s) + 0.03 * s);
		p = mix(p, serre, couche);
		// Ils se vrillent en sens contraires : du dos comme de profil, on voit une étoffe.
		float tors = (sin(s * 2.6 - t * 1.2 + ph) * 0.40 + cote * 0.95) * smoothstep(0.05, 0.85, s);
		vec3 large = vec3(cos(tors), 0.10 * cote, sin(tors) * 0.8);
		p += large * UV.x * mix(0.042, 0.074, smoothstep(0.0, 0.35, s));
		VERTEX = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		VERTEX.y = max(VERTEX.y, pied + 0.045 + 0.02 * s); // couché, ils se posent aussi
		NORMAL = normalize(r * vec3(-sin(tors), 0.40 + onde2 * 0.30 * s, cos(tors)));
		bas = s;
		raye = 1.0;
	} else {
		float u = UV.y * UV.y;
		VERTEX.xz += (v * 0.10 + allure_vent.xy * 0.035) * u;
		VERTEX += NORMAL * sin(UV.x * 16.0 + t * 2.2) * 0.014 * u;
		if (couche > 0.0) {
			vec3 l = transpose(mat3(MODEL_MATRIX)) * (VERTEX - o);
			l.xz *= vec2(1.0 - 0.18 * UV.y * couche, 1.0 - 0.40 * UV.y * couche);
			VERTEX = o + mat3(MODEL_MATRIX) * l;
		}
		if (assis > 0.0) {
			// Assis : elle tombe droit des épaules, puis s'étale en plis au sol.
			vec3 l = transpose(mat3(MODEL_MATRIX)) * (VERTEX - o);
			l.x *= 1.0 - 0.16 * assis * smoothstep(0.15, 0.7, UV.y);
			VERTEX = o + mat3(MODEL_MATRIX) * l;
		}
		float sous = max(pied + 0.035 + 0.022 * sin(UV.x * 38.0) - VERTEX.y, 0.0);
		vec2 dehors = normalize(VERTEX.xz - o.xz + vec2(0.0001, 0.0));
		VERTEX.y += sous;
		VERTEX.xz += dehors * sous * (0.85 + 0.35 * sin(UV.x * 23.0 + 1.0));
		NORMAL = normalize(mix(NORMAL, vec3(dehors.x * 0.35, 1.0, dehors.y * 0.35), clamp(sous * 6.0, 0.0, 0.75)));
		bas = UV.y;
	}
	monde = VERTEX;
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.88);
	float t = texture(pinceau, monde.xy * 0.33 + monde.zz * vec2(0.21, 0.17)).g - 0.5;
	c *= mix(vec3(1.08, 1.03, 0.97), vec3(0.93, 0.92, 0.95), bas) * (1.0 + t * 0.2);
	float w = fwidth(bas) + 0.004;
	float raies = smoothstep(0.045 + w, 0.045, abs(bas - 0.80)) + smoothstep(0.022 + w, 0.022, abs(bas - 0.91));
	c = mix(c, mix(c, vec3(0.92, 0.80, 0.58), 0.72), clamp(raies, 0.0, 1.0) * raye);
	c *= 1.0 - 0.16 * raye * smoothstep(0.72, 1.0, abs(bord_)); // un ourlet
	c *= FRONT_FACING ? 1.0 : 0.86; // l'envers (sa normale est déjà retournée)
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.2;
	pe_feuille = vec4(c * 0.35, 0.45);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
