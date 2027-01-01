shader_type fog;
// The lake/forest layers stay fixed to the landscape and the same wind
// that moves the rain advects the density through them in world space.
uniform sampler3D field : filter_linear, repeat_enable;
uniform vec3 flow=vec3(0.);
uniform float mist=.003;
uniform vec3 color:source_color=vec3(.85,.913,.971);
void fog(){
	vec3 p=(WORLD_POSITION-flow)*vec3(.0076,.026,.0089);
	float n=texture(field,p).r*.74+texture(field,p*2.67+vec3(.1,.4,.71)).r*.26;
	vec3 radial=2.*UVW-1.;
	float fade=(1.-smoothstep(.187,1.,dot(radial.xz,radial.xz)))*(1.-smoothstep(.34,.99,abs(radial.y)));
	float w=1.-smoothstep(.39,.91,UVW.y+.261*(n-.53));
	DENSITY=mist*(.163+1.619*smoothstep(.22,.747,n))*w*fade;
	ALBEDO=color;
	EMISSION=vec3(.071,.085,.098)*(.73+.34*n);
}

