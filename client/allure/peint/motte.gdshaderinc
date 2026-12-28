// Mottes d'herbe posées, dans la carte des hauteurs (carte.gd : SUR_MOTTE, HAUT_MOTTE).
// La carte n'a qu'un point par bloc : entre le pré et le dessus d'une motte, elle dirait
// une rampe. Au-delà de 1, sa densité dit à quelle part `m` du chemin on est ; un brin y
// est sur le pré, puis nulle part (le flanc), puis sur la motte, qui s'arrondit.
void pe_motte(inout vec4 k) {
	float m = clamp((k.g - 1.0) / 4.0, 0.0, 1.0);
	float dessus = step(0.5, m);
	k.r += (dessus - m) * 0.91 - dessus * (1.0 - m) * 0.4;
	k.g = m > 0.20 && m < 0.68 ? -1.0 : mix(min(k.g, 1.0), 0.9, dessus);
}
