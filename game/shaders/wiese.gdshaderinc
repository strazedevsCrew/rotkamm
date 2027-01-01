// One meadow for the ground, the verge and the blades standing on it, so all
// three always have the same colour at the same place.
uniform sampler2D meadow : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D meadow_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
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
