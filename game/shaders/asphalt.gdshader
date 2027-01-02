shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/boden.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wave : hint_normal, filter_linear_mipmap,repeat_enable;
uniform sampler3D cloud_field : filter_linear,repeat_enable;
uniform vec3 sun_dir;
uniform float wind_time=0.;
uniform float wet=0.;
uniform float rain=0.;
uniform bool is_pit=false;
uniform bool ring=false;
uniform sampler2D stencils : filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://shaders/wiese.gdshaderinc"
#include "res://shaders/waldlicht.gdshaderinc"
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float line(float d,float w,float aa){
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}
float stencil(vec2 p,float width,float aa,float side,float scale){
	float index=floor(p.y/scale);
	vec3 q=fract(vec3(index+side,index+side*7.,index)*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	q=fract((q.xxy+q.yzz)*q.zyx);
	float y=p.y-index*scale-scale*(.21+.53*q.z);
	float x=p.x+(width-1.42)*mix(-.81,.81,q.y);
	x+=y*(q.x-.5)*.51;
	y+=x*(q.z-.5)*.37;
	float u=x/(2.11+q.z*3.64)+.5;
	float v=.5-y/(.71+q.y*1.381);
	float edge=max(abs(u-.5),abs(v-.5));
	vec2 st=vec2(clamp(u,.0,1.),(floor(q.x*32.)+clamp(v,.0,.996))/32.);
	float mask=texture(stencils,st).r;
	return mask*(1.-smoothstep(.451,.5,edge))*smoothstep(.18,.37,q.z)*(1.-smoothstep(.18,.34,aa));
}
void fragment(){
	vec2 uv=UV*.237;
	vec2 dx=dFdx(UV);
	vec2 dy=dFdy(UV);
	float x=UV.x;
	float s=UV.y;
	float a=abs(x);
	vec3 m=texture(grime,wp.xz*vec2(.055,.041)).rgb;
	vec3 grain=texture(grime,uv*vec2(.21,.024)).rgb;
	// Sections of different age, mended patches and a paving seam with its bitumen.
	float age=texture(grime,vec2(.37,s*.00041)).g;
	Scan g=scan(ASPHALT,UV*.5,dx*.5,dy*.5,m.g);
	g.c*=mix(vec3(.050,.052,.056),vec3(.098,.098,.097),smoothstep(.35,.62,age+.16*(m.r-.5)))/scan_mean(ASPHALT);
	// Some stretches between two joints still carry their old, cracked surface.
	float part=floor((s+7.3+48.5)/97.);
	float old=step(.78,fract(sin(part*91.7+3.1)*43758.5))*step(1.,abs(s-20.)/60.);
	if(old>.01){
		Scan o=scan(ALTASPHALT,UV*vec2(.21,.19),dx*vec2(.21,.19),dy*vec2(.21,.19),m.g*.5);
		o.c*=vec3(.088,.088,.086)/scan_mean(ALTASPHALT);
		g=Scan(mix(g.c,o.c,old),mix(g.h,o.h,old),mix(g.n,o.n,old),mix(g.r,o.r,old),mix(g.a,o.a,old));
	}
	float tarred=0.;
	if(!is_pit){
		float cell=floor(s/23.);
		vec4 q=fract(sin(cell*vec4(12.99,78.23,37.72,53.11))*vec4(43758.5,22578.1,19642.3,31415.9));
		vec2 at=vec2(x-mix(-3.3,3.3,q.y),s-(cell+.5)*23.);
		vec2 size=vec2(mix(.7,1.7,q.z),mix(2.,8.,q.w));
		at+=.05*(m.rg-.5);
		float out_=max(abs(at.x)-size.x,abs(at.y)-size.y);
		float there=step(q.x,.26);
		float mend=there*(1.-smoothstep(-.02,.02,out_));
		g.c*=mix(1.,mix(.62,1.25,step(.45,q.w)),mend);
		tarred=there*(1.-smoothstep(.018,.045,abs(out_)+.03*grain.b));
		float seam=x+.45*sin(age*9.)+.05*(texture(grime,vec2(s*.031,.2)).r-.5);
		tarred=max(tarred,(1.-smoothstep(.012,.035,abs(seam)+.02*grain.b))*smoothstep(.44,.52,age));
		float joint_y=mod(s+7.3,97.)-48.5+.06*(m.g-.5);
		tarred=max(tarred,1.-smoothstep(.015,.04,abs(joint_y)+.02*grain.b));
		g.c=mix(g.c,vec3(.018,.018,.020),tarred*.86);
		g.r=mix(g.r,.52,tarred);
		g.n*=1.-.8*tarred;
	}
	vec3 color=g.c*mix(.55,1.,g.a);
	float rough=clamp(.62+.42*g.r-.10*tarred,.3,1.);
	vec2 relief=g.n;
	float cavity=g.a;
	float aa=max(.012,fwidth(x)*.68);
	float aa_y=max(.014,fwidth(s)*.7);
	float rubber=0.;
	float paint=0.;
	float curb=0.;
	float green=0.;
	float hw=ring?UV2.x:6.68;
	float tunnel=ring?1.:1.-UV2.x;
	float bowl=ring?COLOR.g:0.;
	float joint=0.;
	float w=wet*tunnel;
	if(!is_pit){
		float drift=x-UV2.y+(grain.r-.5)*.51;
		float path = 1.-smoothstep(.15,1.56,abs(abs(drift)-.93));
		rubber=path*(.44+grain.g*.51)*smoothstep(.2,3.8,abs(UV2.y));
		float grooves=abs(abs(drift)-.91);
		rubber += line(grooves,.114,aa)*(.32+grain.b*.6)*smoothstep(2.4,4.,abs(UV2.y));
		paint=line(a-hw+.154,ring?.078:.102,aa);
		curb=smoothstep(6.738-aa,6.738+aa,a)*(1.-smoothstep(7.556-aa,7.556+aa,a));
		green=smoothstep(7.55-aa,7.55+aa,a);
		float gap=abs(mod(s+5.,10.)-5.);
		float dashed=line(x,.046,aa)*(1.-smoothstep(1.48-aa_y,1.48+aa_y,gap));
		if(ring){
			float edge=smoothstep(.03-aa,.12+aa,a-hw);
			curb=edge*(1.-smoothstep(.82-aa,.90+aa,a-hw))*COLOR.r;
			green=edge*(1.-curb);
			float concrete=bowl*smoothstep(-4.13-aa,-4.04+aa,x)*(1.-smoothstep(.04-aa,.16+aa,x));
			joint=max(line(mod(s+.37,2.4)-1.2,.018,aa_y),line(x+1.91,.013,aa))*concrete;
			if(concrete>.01){
				Scan k=scan(BETON,UV*.41,dx*.41,dy*.41,m.b);
				vec3 slab=vec3(.270,.252,.226)*(.72+.34*grain.r+.27*m.r)*k.c/scan_mean(BETON);
				// Every slab was cast on its own day.
				slab*=.90+.2*fract(sin(floor((s+1.57)/2.4)*12.99)*43758.5);
				color=mix(color,slab,concrete);
				relief=mix(relief,k.n,concrete);
				rough=mix(rough,.55+.4*k.r,concrete);
				cavity=mix(cavity,k.a,concrete);
			}
			color*=1.-.64*joint;
			float art=stencil(UV,hw,aa_y,1.,11.1);
			float art2=stencil(UV,hw,aa_y,7.,17.3);
			float wear=(.421+.537*grain.r)*smoothstep(.163,.578,m.g+.41*grain.g);
			wear*=1.-smoothstep(hw-.48,hw,a);
			wear*=smoothstep(41.,75.,abs(s))*(1.-concrete);
			color=mix(color,vec3(.717,.709,.679),art*wear*.85);
			vec3 ink=mix(vec3(.674,.552,.159),vec3(.661,.657,.704),step(.28,grain.g));
			color=mix(color,ink,art2*.62*wear);
			rubber+=.24*path;
		}else{
			paint=max(paint,.44*dashed);
		}
		float row=mod(s+4.,16.)-8.;
		float grid_x=abs(x-2.85*sign(sin(3.14159265*(s+2.)/8.)));
		float split=mod(s+4.,8.)-4.;
		if(s<-.88 && s>(ring?-49.:-90.)){
			float bar=line(split,.06,aa_y)*step(grid_x,1.48);
			float edge=line(grid_x-1.42,.054,aa)*step(split,0.)*step(-1.48,split);
			paint=max(paint,max(bar,edge));
		}
		float start=line(s,.502,aa_y);
		float checker=mod(floor(x*2.)+floor(s*2.),2.);
		paint=mix(paint,checker,start);
		color*=1.-start*(1.-checker)*.79;
	}
	color*=.66+.48*grain.g+.43*(m.r-.28);
	color*=1.-clamp(rubber,0.,1.4)*.403;
	rough-=clamp(rubber,0.,1.2)*.10;
	// Worn paint: the stones come through first, the hollows keep the colour.
	float worn=smoothstep(.10,.34,(1.-g.h)*.5+.62*grain.r+.22*m.g-.30*clamp(rubber,0.,1.));
	float film=paint*mix(.30,.95,worn);
	color=mix(color,vec3(.50,.50,.475)*(.80+.25*grain.g)*mix(.8,1.,cavity),film);
	relief*=1.-.45*film;
	float sc=smoothstep(-aa_y,aa_y,sin(s*1.77));
	if(curb>.005){
		// Concrete kerb: paint scuffed by tyres, chipped down to the grey, dirt along both edges.
		Scan k=scan(BETON,UV.yx*.63,dx.yx*.63,dy.yx*.63,m.g);
		k.n=k.n.yx;
		vec3 coat=mix(vec3(.545,.540,.505),vec3(.375,.034,.022),sc)*(.70+.30*grain.g+.22*m.r);
		float across=ring?a-hw:a-6.738;
		float chipped=smoothstep(.60,.72,.55*texture(grime,UV*vec2(.9,.31)).r+.45*texture(grime,UV.yx*vec2(.17,1.3)).g+.10*(1.-k.h));
		vec3 bare=vec3(.235,.225,.205)*k.c/scan_mean(BETON);
		coat=mix(coat,bare,chipped*.85);
		float tyre=smoothstep(.45,.75,texture(grime,UV*vec2(1.9,.013)).b+.18*(grain.b-.5))*(1.-smoothstep(.15,.75,across));
		coat*=1.-.62*tyre;
		float soot=1.-smoothstep(.0,.14,min(abs(across-.02),abs(across-.84))+.10*(m.g-.4));
		coat=mix(coat,vec3(.075,.062,.045),soot*.65);
		coat*=mix(.7,1.,k.a);
		color=mix(color,coat,curb);
		relief=mix(relief,k.n*.8,curb);
		rough=mix(rough,.52+.35*k.r,curb);
		cavity=mix(cavity,k.a,curb);
	}
	if(ring){
		if(green>.005){
			vec3 d=texture(grime,wp.xz*.013).rgb;
			float far=texture(grime,wp.xz*.00135).r;
			float mix_a=.67*d.r+.33*far;
			vec2 wx=dFdx(wp).xz;
			vec2 wy=dFdy(wp).xz;
			Scan k=turf(wp.xz,wx,wy,meadow_tone(wp.xz,mix_a,far),mix_a,far,d);
			// Gravel, rubber crumbs and bare earth where wheels run wide.
			float dirt=1.-smoothstep(.0,.55,a-hw-COLOR.r*.86+.30*(m.g-.45)+.22*(grain.g-.5));
			if(dirt>.01){
				Scan e=scan(ACKER,wp.xz*.47,wx*.47,wy*.47,d.g);
				e.c*=vec3(.100,.082,.058)/scan_mean(ACKER);
				Scan f=scan(SCHOTTER,wp.xz*.55,wx*.55,wy*.55,d.b);
				f.c*=vec3(.165,.155,.140)/scan_mean(SCHOTTER);
				k=over(k,over(e,f,.45),dirt*.95);
			}
			color=mix(color,k.c*mix(.72,1.,k.a),green);
			// The strip lies across the road: turn the relief from north and east to the road.
			vec2 ax=normalize(vec2(wx.x*dy.y-wy.x*dx.y,wx.y*dy.y-wy.y*dx.y)*sign(dx.x*dy.y-dx.y*dy.x)+vec2(1e-6));
			vec2 kn=vec2(k.n.x,-k.n.y);
			relief=mix(relief,vec2(dot(kn,ax),dot(kn,vec2(-ax.y,ax.x))),green);
			cavity=mix(cavity,k.a,green);
			rough=mix(rough,.93,green);
		}
		w*=1.-.79*green;
	}else{
		color=mix(color,vec3(.030,.120,.100)*(.66+.34*m.r+.25*grain.g)*(g.c/max(vec3(dot(g.c,vec3(.33))),vec3(.01))*.5+.5),green);
	}
	float puddle=smoothstep(.57-w*.23,.76-w*.23,m.r*.79+grain.r*.21-rubber*.04+.10*(.5-g.h))*w;
	float wetness=clamp(w*.79+puddle*.69,0.,1.);
	color*=1.-wetness*.53;
	vec3 sun_p=wp+sun_dir*((858.-wp.y)/max(.18,sun_dir.y));
	float shad=texture(cloud_field,(sun_p+vec3(wind_time*5.,0.,wind_time*1.35))*vec3(.00028,.00050,.00028)).r;
	color*=1.-.24*smoothstep(.59,.87,shad)*(1.-rain);
	color*=1.-(1.-tunnel)*.32;
	vec3 open=wood_light(wp.xz);
	ALBEDO=color*far_shade(open.g,length(VERTEX),rain);
	ROUGHNESS=clamp(mix(rough*.95-.10*paint,.252-.15*puddle,wetness)-rubber*.036,.064,.94);
	SPECULAR=.26+.234*wetness;
	vec2 micro=relief*.5;
	float ripple=rain*tunnel;
	if(ripple>.01){
		vec2 uvp=wp.xz*.87;
		micro+=((texture(wave,uvp+vec2(TIME*.105,TIME*.016)).xy-.5)*.37+
			(texture(wave,uvp.yx*1.43-vec2(TIME*.124,TIME*.15)).yx-.5)*.22)*ripple;
	}
	float groove=sin(s*42.)*curb*.06+joint*.075*sin(s*36.);
	AO=cavity*open.r;
	AO_LIGHT_AFFECT=.18;
	NORMAL_MAP=vec3(.5+micro*mix(.95,.133,wetness)+vec2(0.,groove),1.);
	NORMAL_MAP_DEPTH=.84;
	CLEARCOAT=wetness*wetness*.42;
	CLEARCOAT_ROUGHNESS=.21+.45*(1.-wetness);
}
