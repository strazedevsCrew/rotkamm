shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/boden.gdshaderinc"
#include "res://shaders/wiese.gdshaderinc"
#include "res://shaders/waldlicht.gdshaderinc"
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
uniform sampler3D cloud_field : filter_linear,repeat_enable;
uniform vec3 sun_dir;
uniform float wind_time=0.;
uniform float wet=0.;
uniform bool ring=false;
// Nordschleife: real ground from the survey, 1 m per pixel. Colour without trees, cars and
// shadows; art = asphalt, gravel, open field, wood.
uniform sampler2D boden_art : filter_linear_mipmap_anisotropic,repeat_disable;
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
	vec3 px=dFdx(wp);
	vec3 py=dFdy(wp);
	vec3 d=texture(pattern,uv*.013).rgb;
	vec3 fine=texture(pattern,uv*.083).rgb;
	vec3 macro=texture(pattern,uv*.00135).rgb;
	float mixval=.67*d.r+.33*macro.r;
	vec3 tone=meadow_tone(uv,mixval,macro.r);
	float paved=0.;
	float face=0.;
	float snow=0.;
	Scan g;
	float stone_layer=ring?FELS:GRANIT;
	if(ring){
		vec2 bu=(uv+boden_lage.xy)/boden_lage.zw;
		vec3 photo=texture(boden,bu).rgb;
		vec4 art=texture(boden_art,bu);
		float inside=step(0.,bu.x)*step(bu.x,1.)*step(0.,bu.y)*step(bu.y,1.);
		art*=inside;
		photo=mix(vec3(.112,.174,.102),photo,inside);
		vec3 field=clear_photo(photo)*(.88+.3*mixval);
		g=turf(uv,px.xz,py.xz,field,mixval,macro.r,d);
		// Stubble and ploughed earth.
		if(art.b>.02){
			Scan m=scan(ACKER,uv*.43,px.xz*.43,py.xz*.43,d.g);
			m.c*=mix(vec3(1.),field/scan_mean(ACKER),.9);
			g=over(g,m,art.b*.8);
		}
		// Wood: old leaves under the beeches, moss and twigs elsewhere. Far away the roof of the crowns.
		float wood=smoothstep(.22,.78,art.a+.35*(fine.r-.5)+.2*(d.r-.5));
		if(wood>.01){
			Scan m=scan(LAUB,uv*.61,px.xz*.61,py.xz*.61,d.r);
			m.c*=vec3(.62,.60,.56);
			Scan k=scan(MOOS,uv*.41,px.xz*.41,py.xz*.41,d.b);
			k.c*=vec3(.50,.50,.44);
			m=over(m,k,smoothstep(.40,.66,d.g+.3*(macro.g-.5)+.25*(fine.g-.5)));
			m.c=mix(m.c,vec3(.020,.037,.015)*(.7+.6*mixval),smoothstep(260.,900.,dist));
			g=over(g,m,wood);
		}
		// Crisp borders out of the 1 m mask, roughened by grass growing in.
		float rim=.20*(fine.g-.5)+.12*(g.h-.5);
		float soft=max(.10,fwidth(art.g)*.7);
		float stone=smoothstep(.5-soft,.5+soft,art.g+rim*1.6);
		if(stone>.01){
			Scan m=scan(SCHOTTER,uv*.47,px.xz*.47,py.xz*.47,d.g);
			m.c*=mix(vec3(.42),photo*vec3(.60,.58,.54)/scan_mean(SCHOTTER),.85)*(.8+.4*fine.r);
			g=over(g,m,stone);
		}
		soft=max(.06,fwidth(art.r)*.7);
		paved=smoothstep(.5-soft,.5+soft,art.r+rim*.5);
		if(paved>.01){
			Scan m=scan(ALTASPHALT,uv*.33,px.xz*.33,py.xz*.33,d.r);
			vec3 grey=mix(photo,vec3(dot(photo,vec3(.3,.5,.2))),.72);
			m.c*=grey*vec3(.405,.42,.435)/scan_mean(ALTASPHALT)*(.86+.28*fine.r);
			g=over(g,m,paved);
		}
		face=smoothstep(.24,.56,cliff+.34*(d.r-.483)+.22*(fine.g-.5));
		face*=1.-max(paved,stone);
	}else{
		g=turf(uv,px.xz,py.xz,mix(tone,vec3(.034,.062,.030)*(.45+mixval),smoothstep(66.,391.,wp.y)*.87),mixval,macro.r,d);
		face=smoothstep(.138,.323,cliff+.36*(d.r-.42)+.2*(fine.g-.5)+smoothstep(156.,246.,wp.y)*.29);
		face=max(face,1.-smoothstep(.14,3.8,wp.y));
	}
	vec3 world=normalize(vec3(n.x+g.n.x*.9,n.y,n.z-g.n.y*.9));
	if(face>.01){
		vec3 rock_n;
		Scan r=cliff_scan(stone_layer,wp*.31,px*.31,py*.31,n,q,d.b,rock_n);
		// A second, much larger copy gives the face its form from a distance.
		vec3 broad_n;
		Scan big=cliff_scan(stone_layer,wp*.043,px*.043,py*.043,n,q,macro.g,broad_n);
		vec3 mean=scan_mean(stone_layer);
		float strata=texture(pattern,vec2(wp.x+wp.z,wp.y*3.1)*.011).r;
		r.c*=mix(vec3(1.),big.c/mean,.75)*(.66+.5*strata);
		r.c*=ring?vec3(.62,.60,.57):vec3(.78);
		r.a*=mix(1.,big.a,.6);
		rock_n=normalize(rock_n+.8*(broad_n-n));
		float t=smoothstep(.36,.64,face+(r.h-g.h)*1.5*face*(1.-face));
		g.c=mix(g.c,r.c,t);
		g.r=mix(g.r,r.r,t);
		g.a=mix(g.a,r.a,t);
		g.h=mix(g.h,r.h,t);
		world=normalize(mix(world,rock_n,t));
		if(!ring){
			float snowline=smoothstep(175.,396.,wp.y+(.5-macro.r)*115.);
			snow=smoothstep(.26,.705,snowline-1.42*cliff-.17*strata+.49*(d.g-.38)+.2*(r.h-.5));
			g.c=mix(g.c,g.c*vec3(.78,.87,1.06),smoothstep(185.,263.,wp.y));
		}
	}
	vec3 m=mix(g.c*mix(.72,1.,g.a),vec3(.80,.86,.92)*(.73+.24*d.r+.2*d.g),snow);
	vec3 pos=wp+sun_dir*max(0.,(858.-wp.y)/max(.18,sun_dir.y));
	float shad=texture(cloud_field,(pos+vec3(wind_time*5.,0.,wind_time*1.35))*vec3(.00028,.00050,.00028)).r;
	m*=1.-.386*smoothstep(.52,.874,shad)*(1.-wet);
	float pool=paved*smoothstep(.42,.62,wet)*smoothstep(.56,.40,g.h);
	m*=1.-wet*mix(.30,.45,paved);
	vec3 open=wood_light(uv);
	ALBEDO=m*far_shade(open.g,dist,wet);
	AO=mix(g.a,1.,snow)*open.r;
	AO_LIGHT_AFFECT=.22;
	ROUGHNESS=mix(clamp(g.r,.35,1.),mix(.62,mix(.34,.07,pool),paved),wet);
	SPECULAR=mix(mix(.10,.3,wet),.40,max(paved,face));
	NORMAL=normalize((VIEW_MATRIX*vec4(mix(world,n,max(snow,pool*.9)),0.)).xyz);
}
