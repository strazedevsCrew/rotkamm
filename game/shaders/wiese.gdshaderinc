// One meadow for the ground, the verge and the blades standing on it, so all
// three always have the same colour at the same place.
uniform sampler2D meadow : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D meadow_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
// Nordschleife: real ground colour from the survey, 1 m per pixel, without trees and shadows.
uniform sampler2D boden : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 boden_lage=vec4(4003.025,3502.647,8006.05,7005.294);
uniform float boden_anteil=0.;
const mat2 TURN=mat2(vec2(.7986,.6018),vec2(-.6018,.7986));
// Broad patches: fresh, lush and dry grass. a and b are two noise scales 0..1.
vec3 meadow_tint(float a,float b){
	vec3 c=mix(vec3(.58,.80,.66),vec3(.84,.95,.76),smoothstep(.3,.68,a));
	c=mix(c,vec3(1.12,1.02,.80),smoothstep(.56,.84,b)*.5);
	return c*(.72+.42*a);
}
vec3 meadow_color(vec2 p,float a,float b,float dist){
	// Two turned copies in different sizes hide the repetition of the picture.
	vec3 near=texture(meadow,p*.46).rgb;
	vec3 wide=texture(meadow,TURN*p*.131+.37).rgb;
	vec3 c=mix(near,wide,clamp(.34+.30*smoothstep(25.,120.,dist)+.5*(b-.5),0.,1.));
	return c*meadow_tint(a,b)*1.12;
}
// Take the haze of the flight out of the picture.
vec3 clear_photo(vec3 photo){
	return max(photo-vec3(.018,.021,.038),vec3(.004))*vec3(1.,.95,.84);
}
// The verge and its blades follow the real ground. Level 3 keeps single pixels out.
vec3 meadow_real(vec3 c,vec2 p){
	if(boden_anteil<=0.)return c;
	vec3 photo=clear_photo(textureLod(boden,(p+boden_lage.xy)/boden_lage.zw,3.).rgb);
	vec3 middle=max(textureLod(meadow,vec2(.5),12.).rgb*.92,vec3(.01));
	return mix(c,c/middle*photo,boden_anteil);
}
