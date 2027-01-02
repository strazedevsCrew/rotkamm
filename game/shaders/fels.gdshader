shader_type spatial;
render_mode diffuse_burley;
// Boulders: the same rock as the cliffs, moss and lichen where rain stays.
#include "res://shaders/boden.gdshaderinc"
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 n=normalize(wn);
	vec3 q=abs(n);
	q=q*q*q*q;
	q/=q.x+q.y+q.z;
	vec3 d=texture(pattern,wp.xz*.07+wp.y*.05).rgb;
	vec3 world;
	Scan r=cliff_scan(GRANIT,wp*.37,dFdx(wp)*.37,dFdy(wp)*.37,n,q,d.b,world);
	r.c*=COLOR.rgb*(.62+.5*d.r);
	float moss=smoothstep(.35,.85,n.y+.7*(d.g-.5)+.3*(.5-r.h));
	if(moss>.01){
		Scan m=scan_plain(FELS,wp.xz*.5,dFdx(wp.xz)*.5,dFdy(wp.xz)*.5);
		m.c*=vec3(.72,.80,.55);
		r=over(r,m,moss*.8);
	}
	ALBEDO=r.c*mix(.6,1.,r.a);
	AO=r.a;
	AO_LIGHT_AFFECT=.35;
	ROUGHNESS=clamp(r.r,.4,1.);
	SPECULAR=.35;
	NORMAL=normalize((VIEW_MATRIX*vec4(world,0.)).xyz);
}
