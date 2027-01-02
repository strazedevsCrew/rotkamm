// Inputs are linear. Positive intervals fade out, reversed intervals fade in.
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float wind_time = 0.0;
uniform float weich_von = 0.0;
uniform float weich_bis = 0.0;
// The middle level also fades in where the near level fades out.
uniform vec2 innen = vec2(0.0);

varying float abstand;
// True if the dither hides the whole tree: the vertex stage then drops it.
bool verborgen() {
	float breite = weich_bis - weich_von;
	if (innen.y > 0. && abstand < innen.x) return true;
	return abs(breite) > .001 && (breite > 0. ? abstand > weich_bis : abstand < weich_bis);
}
float deckung(float a, vec2 pixel) {
	float n = fract(52.982 * fract(dot(pixel, vec2(.06711056,.00583715))));
	float breite = weich_bis - weich_von;
	if (innen.y > 0. && n >= smoothstep(innen.x, innen.y, abstand)) return 0.0;
	if (abs(breite) > .001) {
		float f = smoothstep(min(weich_von,weich_bis), max(weich_von,weich_bis), abstand);
		if ((breite > 0.0 && n < f) || (breite < 0.0 && n >= f)) return 0.0;
	}
	// Narrow, screen-stable stochastic edge for non-MSAA views.
	return smoothstep(.29, .55, a + .09 * (n - .5));
}

vec3 brise(vec3 origin, float phase, float weight) {
	float t = wind_time * 1.41 + dot(origin.xz,vec2(.13,.21));
	float gust = sin(t) + .36*sin(t*1.83 + .8);
	float wave = sin(t*2.7 + phase) * .023;
	return vec3(1.,.04,.43) * weight * (.105*gust + wave);
}