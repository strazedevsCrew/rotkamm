// One meadow for the ground, the verge and the blades standing on it, so all
// three always have the same colour at the same place. Needs boden.gdshaderinc.
// Nordschleife: real ground colour from the survey, 1 m per pixel, without trees and shadows.
uniform sampler2D boden : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 boden_lage=vec4(4003.025,3502.647,8006.05,7005.294);
uniform float boden_anteil=0.;
// Broad patches: fresh, lush and dry grass. a and b are two noise scales 0..1.
vec3 meadow_tint(float a,float b){
	vec3 c=mix(vec3(.050,.083,.026),vec3(.078,.098,.033),smoothstep(.3,.68,a));
	c=mix(c,vec3(.125,.112,.046),smoothstep(.56,.84,b)*.55);
	return c*(.80+.42*a);
}
// Take the haze of the flight out of the picture.
vec3 clear_photo(vec3 photo){
	return max(photo-vec3(.018,.021,.038),vec3(.004))*vec3(1.,.95,.84);
}
// Colour of the meadow at one place without the structure of single blades.
vec3 meadow_tone(vec2 p,float a,float b){
	vec3 c=meadow_tint(a,b);
	if(boden_anteil<=0.)return c;
	vec3 photo=clear_photo(textureLod(boden,(p+boden_lage.xy)/boden_lage.zw,2.5).rgb);
	return mix(c,photo*(.86+.3*a),boden_anteil);
}
// Turf: the grass scan, with moss, old stalks and bare soil where the noise opens it.
Scan turf(vec2 p,vec2 dx,vec2 dy,vec3 tone,float a,float b,vec3 d){
	Scan g=scan(WIESE,p*.52,dx*.52,dy*.52,d.g);
	g.c*=tone/scan_mean(WIESE);
	float thin=smoothstep(.52,.74,.55*d.b+.45*b+.16*(d.r-.5));
	if(thin>.01){
		Scan m=scan(MOOS,p*.37+.31,dx*.37,dy*.37,d.r);
		m.c*=mix(vec3(1.),tone/scan_mean(MOOS),.62);
		g=over(g,m,thin*.72);
	}
	return g;
}
