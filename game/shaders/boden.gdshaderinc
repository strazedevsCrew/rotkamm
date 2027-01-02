// Photo scans, 4096 pixels each. scan_c: colour and height. scan_n: normal x/y, roughness, cavities.
uniform sampler2DArray scan_c : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray scan_n : filter_linear_mipmap_anisotropic,repeat_enable;
const float WIESE=0.;
const float LAUB=1.;
const float MOOS=2.;
const float SCHOTTER=3.;
const float ACKER=4.;
const float FELS=5.;
const float BETON=6.;
const float ASPHALT=7.;
const float ALTASPHALT=8.;
const float GRANIT=9.;
struct Scan{
	vec3 c;
	float h;
	vec2 n;
	float r;
	float a;
};
// Average colour of a scan, to give it another colour and keep only its structure.
vec3 scan_mean(float layer){
	return max(textureLod(scan_c,vec3(.5,.5,layer),12.).rgb,vec3(.004));
}
Scan scan_plain(float layer,vec2 uv,vec2 dx,vec2 dy){
	vec4 c=textureGrad(scan_c,vec3(uv,layer),dx,dy);
	vec4 n=textureGrad(scan_n,vec3(uv,layer),dx,dy);
	return Scan(c.rgb,c.a,n.xy*2.-1.,n.z,n.w);
}
// Two shifted copies of the picture, exchanged along a slow noise: no visible repetition.
Scan scan(float layer,vec2 uv,vec2 dx,vec2 dy,float noise){
	float k=noise*8.;
	float i=floor(k);
	float f=fract(k);
	vec2 o1=sin(vec2(3.,7.)*i)*.5;
	vec2 o2=sin(vec2(3.,7.)*(i+1.))*.5;
	Scan a=scan_plain(layer,uv+o1,dx,dy);
	Scan b=scan_plain(layer,uv+o2,dx,dy);
	float t=smoothstep(.25,.75,f+.3*(b.h-a.h));
	return Scan(mix(a.c,b.c,t),mix(a.h,b.h,t),mix(a.n,b.n,t),mix(a.r,b.r,t),mix(a.a,b.a,t));
}
// The higher grains of both grounds stay on top where one runs into the other.
Scan over(Scan a,Scan b,float w){
	w=clamp(w,0.,1.);
	float t=smoothstep(.36,.64,w+(b.h-a.h)*1.7*w*(1.-w));
	return Scan(mix(a.c,b.c,t),mix(a.h,b.h,t),mix(a.n,b.n,t),mix(a.r,b.r,t),mix(a.a,b.a,t));
}
// Rock seen from three sides. Returns the colour, the height and a world normal.
Scan cliff_scan(float layer,vec3 p,vec3 dx,vec3 dy,vec3 n,vec3 q,float noise,out vec3 world){
	Scan s=Scan(vec3(0.),0.,vec2(0.),0.,0.);
	world=vec3(0.);
	vec3 side=sign(n);
	if(q.x>.02){
		Scan a=scan(layer,vec2(p.z,-p.y),vec2(dx.z,-dx.y),vec2(dy.z,-dy.y),noise);
		s.c+=a.c*q.x;s.h+=a.h*q.x;s.r+=a.r*q.x;s.a+=a.a*q.x;
		world+=normalize(vec3(n.x,n.y+a.n.y,n.z+a.n.x))*q.x;
	}
	if(q.y>.02){
		Scan a=scan(layer,p.xz,dx.xz,dy.xz,noise);
		s.c+=a.c*q.y;s.h+=a.h*q.y;s.r+=a.r*q.y;s.a+=a.a*q.y;
		world+=normalize(vec3(n.x+a.n.x,n.y,n.z-a.n.y))*q.y;
	}
	if(q.z>.02){
		Scan a=scan(layer,vec2(p.x,-p.y),vec2(dx.x,-dx.y),vec2(dy.x,-dy.y),noise);
		s.c+=a.c*q.z;s.h+=a.h*q.z;s.r+=a.r*q.z;s.a+=a.a*q.z;
		world+=normalize(vec3(n.x+a.n.x,n.y+a.n.y,n.z))*q.z;
	}
	return s;
}
