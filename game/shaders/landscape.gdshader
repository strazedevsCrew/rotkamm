shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D rock : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
#include "res://shaders/wiese.gdshaderinc"
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
uniform sampler3D cloud_field : filter_linear,repeat_enable;
uniform vec3 sun_dir;
uniform float wind_time=0.;
uniform float wet=0.;
uniform bool ring=false;
// Nordschleife: real ground from the survey, 1 m per pixel. Colour without trees, cars and
// shadows; art = asphalt, gravel, open field, wood.
uniform sampler2D boden_art : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D tar : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 wp;
varying vec3 wn;

void vertex(){
	wp=VERTEX;
	wn=normalize(NORMAL);
}
void fragment(){
	vec3 n=normalize(wn);
	float cliff=1.-n.y;
	vec3 q=abs(n);
	q=q*q*q*q;
	q/=q.x+q.y+q.z;
	float dist=length(VERTEX);
	vec2 uv=wp.xz;
	vec3 p=wp*.038;

	vec3 d=texture(pattern,uv*.013).rgb;
	vec3 macro=texture(pattern,uv*.00135).rgb;
	float mixval=.67*d.r+.33*macro.r;
	vec3 granite=texture(rock,p.xz).rgb*q.y+texture(rock,p.zy).rgb*q.x+texture(rock,p.xy).rgb*q.z;
	float strata=texture(pattern,p.xy*vec2(.143,.47)).r*.9+texture(pattern,p.zy*.17).r*.52;
	granite*=.43+.59*strata+.21*d.g;
	vec3 grass=meadow_color(uv,mixval,macro.r,dist);
	grass=mix(grass,vec3(.034,.083,.045)*(.45+mixval),smoothstep(66.,391.,wp.y)*.87);
	float face=smoothstep(.138,.323,cliff+.36*(d.r-.42)+smoothstep(156.,246.,wp.y)*.29);
	vec3 m=mix(grass,granite,face);
	float snowline=smoothstep(175.,396.,wp.y+(.5-macro.r)*115.);
	float snow=smoothstep(.26,.705,snowline-1.42*cliff-.17*strata+.49*(d.g-.38));
	vec3 stone_high=granite*vec3(.62,.694,.847)*(.55+.83*macro.g);
	m=mix(m,stone_high,smoothstep(185.,263.,wp.y));
	m=mix(m,vec3(.80,.86,.92)*(.73+.24*d.r+.22*strata),snow);
	m=mix(granite*.873,m,smoothstep(.14,3.8,wp.y));
	float paved=0.;
	if(ring){
		vec2 bu=(uv+boden_lage.xy)/boden_lage.zw;
		vec3 photo=texture(boden,bu).rgb;
		vec4 art=texture(boden_art,bu);
		float inside=step(0.,bu.x)*step(bu.x,1.)*step(0.,bu.y)*step(bu.y,1.);
		art*=inside;
		photo=mix(vec3(.112,.174,.102),photo,inside);
		vec3 field=clear_photo(photo);
		vec3 blades=texture(meadow,uv*.46).rgb/max(textureLod(meadow,vec2(.5),12.).rgb,vec3(.01));
		vec3 wide=texture(meadow,TURN*uv*.131+.37).rgb/max(textureLod(meadow,vec2(.5),12.).rgb,vec3(.01));
		float closeup=1.-smoothstep(60.,260.,dist);
		vec3 leaf=mix(vec3(1.),mix(blades,wide,.35),.35+.5*closeup);
		grass=field*leaf*(.88+.3*mixval);
		// Stubble and ploughed earth keep their own colour with less blade texture.
		vec3 clod=vec3(.74+.52*texture(rock,uv*.31).g/max(textureLod(rock,vec2(.5),12.).g,.01)*.5+.18*d.r);
		grass=mix(grass,field*clod,art.b*.8);
		// Wood: needles, old leaves, moss. Far away the closed roof of the crowns.
		vec3 litter=mix(vec3(.060,.040,.022),vec3(.036,.050,.017),smoothstep(.35,.7,d.g+.3*(macro.g-.5)))*mix(vec3(1.),blades,.55)*(.7+.6*d.r);
		litter=mix(litter,vec3(.020,.037,.015)*(.7+.6*mixval),smoothstep(260.,900.,dist));
		grass=mix(grass,litter,smoothstep(.3,.75,art.a+.3*(d.r-.5)));
		// Crisp borders out of the 1 m mask, roughened by grass growing in.
		float rim=.16*(d.g-.5)+.10*(blades.g-1.)*closeup;
		float soft=max(.05,fwidth(art.g)*.7);
		float stone=smoothstep(.5-soft,.5+soft,art.g+rim*1.6);
		vec3 grit=texture(rock,uv*.23).rgb/max(textureLod(rock,vec2(.5),12.).rgb,vec3(.01));
		grass=mix(grass,photo*vec3(.60,.58,.54)*mix(vec3(1.),grit,.35+.45*closeup)*(.86+.28*d.r),stone);
		soft=max(.04,fwidth(art.r)*.7);
		paved=smoothstep(.5-soft,.5+soft,art.r+rim*.5);
		vec3 tarmac=texture(tar,uv*.21).rgb/max(textureLod(tar,vec2(.5),12.).rgb,vec3(.01));
		vec3 grey=mix(photo,vec3(dot(photo,vec3(.3,.5,.2))),.72);
		grass=mix(grass,grey*vec3(.405,.42,.435)*mix(vec3(1.),tarmac,.3+.5*closeup)*(.9+.2*d.r),paved);
		face=smoothstep(.22,.563,cliff+.34*(d.r-.483));
		face*=1.-max(paved,stone);
		m=mix(grass,granite*.71,face);
	}
	vec3 pos=wp+sun_dir*max(0.,(858.-wp.y)/max(.18,sun_dir.y));
	float shad=texture(cloud_field,(pos+vec3(wind_time*5.,0.,wind_time*1.35))*vec3(.00028,.00050,.00028)).r;
	m*=1.-.386*smoothstep(.52,.874,shad)*(1.-wet);
	m*=1.-wet*.21;
	ALBEDO=m;
	ROUGHNESS=mix(.904,mix(.632,.3,paved),wet);
	SPECULAR=.221;
	if(dist<320.){
		vec3 tex_n=mix(texture(meadow_n,uv*.46).rgb,texture(rock_n,uv*.134+wp.y*.064).rgb,face);
		vec3 perturb=vec3(tex_n.x-.5,0.,tex_n.y-.5);
		NORMAL=normalize(NORMAL + (VIEW_MATRIX*vec4(perturb,0.)).xyz*.69*(1.-smoothstep(150.,320.,dist)));
	}
}
