shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Galvanised rail after many winters: dull zinc with spangle, running dirt, rust at the
// bolts and seams, scrapes where cars have touched it. Painted red and white at some corners.
uniform sampler2D dirt : filter_linear_mipmap_anisotropic,repeat_enable;
// Silbersee: swept profile, the height comes from the place above the road. Never painted.
uniform bool valley=false;
#include "res://shaders/waldlicht.gdshaderinc"
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float h=UV.x;
	float s=UV.y;
	vec3 noise=texture(dirt,vec2(s*.061,h*.79)).rgb;
	vec3 fine=texture(dirt,vec2(s*.77,h*3.4)).rgb;
	vec3 spangle=texture(dirt,vec2(s*2.9,h*9.)).rgb;
	float run=texture(dirt,vec2(s*1.7,h*.06)).g;
	float seam_d=abs(mod(s,4.)-2.);
	float seam=1.-smoothstep(.005,.021,seam_d);
	float line=1.-smoothstep(.011,.026,abs(mod(h-.101,.248)-.124));
	vec3 zinc=vec3(.300,.312,.322)*(.62+.38*noise.r+.20*fine.r+.16*spangle.g);
	float paint=0.;
	if(!valley && (abs(s)<97. || abs(s-240.)<45. || abs(s-7748.)<96. || abs(s-12096.)<84. || abs(s-14268.)<81. || abs(s-16910.)<55. || abs(s-20549.)<73.))paint=1.;
	vec3 painted=mix(vec3(.50,.505,.48),vec3(.350,.030,.022),step(.5,fract(s*.129)));
	painted*=.62+.5*noise.g+.14*fine.b;
	// Long horizontal scrapes take the paint and polish the zinc.
	float scrape=smoothstep(.62,.70,texture(dirt,vec2(s*.043,h*5.3)).b+.10*(fine.g-.5))*smoothstep(.50,.62,noise.b);
	float chips=smoothstep(.66,.72,.6*fine.r+.4*spangle.b+.12*seam);
	paint*=1.-max(scrape*.9,chips*.85);
	float bolt=length(vec2(mod(s+1.,2.)-1.,mod(h+.011,.247)-.123));
	float brad=1.-smoothstep(.007,.021,bolt);
	vec3 m=mix(zinc,painted,paint);
	float grime=smoothstep(.35,.85,run)*.22+.34*(1.-smoothstep(.12,.62,h));
	m=mix(m,vec3(.085,.080,.066)*(.7+.6*noise.g),grime*.72);
	float rust=(1.-smoothstep(.01,.11,bolt+.07*fine.g))*smoothstep(.35,.6,noise.r)+(1.-smoothstep(.0,.09,seam_d+.06*fine.b))*.6;
	rust=clamp(rust*smoothstep(.3,.62,fine.r+.25*noise.b),0.,1.);
	m=mix(m,vec3(.150,.062,.022)*(.6+.8*fine.g),rust*.75);
	m*=1.-.30*seam-.10*line+.10*brad;
	ALBEDO=m;
	AO=wood_light(wp.xz).r;
	METALLIC=clamp(mix(.72,.0,paint)-.55*grime-.7*rust,0.,1.);
	ROUGHNESS=clamp(mix(.50,.46,paint)+.20*(noise.b-.4)+.18*(spangle.r-.5)+.25*grime+.35*rust-.14*scrape,.22,.95);
	SPECULAR=.42;
}
