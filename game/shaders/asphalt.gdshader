shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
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
	float x=UV.x;
	float s=UV.y;
	float a=abs(x);
	vec3 m=texture(grime,wp.xz*vec2(.055,.041)).rgb;
	vec3 grain=texture(grime,uv*vec2(.21,.024)).rgb;
	vec3 color=texture(diffuse_map,uv).rgb;
	vec3 n=texture(normal_map,uv).xyz;
	float rough=texture(rough_map,uv).r;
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
			vec3 slab=vec3(.331,.311,.284)*(.75+.31*grain.r+.23*m.r);
			color=mix(color,slab,concrete)*(1.-.64*joint);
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
	color=mix(color,vec3(.57,.59,.56),paint*(.78+grain.r*.18));
	float sc=smoothstep(-aa_y,aa_y,sin(s*1.77));
	vec3 striped=mix(vec3(.71,.727,.687),vec3(.679,.042,.016),sc);
	color=mix(color,striped*(.757+.39*grain.g),curb);
	if(ring){
		float mix_a=.67*texture(grime,wp.xz*.013).r+.33*texture(grime,wp.xz*.00135).r;
		vec3 soil=meadow_color(wp.xz,mix_a,texture(grime,wp.xz*.00135).r,length(VERTEX))*1.05;
		soil=meadow_real(soil,wp.xz);
		float dirt=1.-smoothstep(.0,.3,a-hw+grain.g*.14-.08);
		soil=mix(soil,vec3(.19,.15,.10)*(.32+m.r),dirt*.7);
		color=mix(color,soil,green);
		rough=mix(rough,.946,green);
		w*=1.-.79*green;
	}else{
		color=mix(color,vec3(.039,.189,.169)*(.73+.4*m.r),green);
	}
	float puddle=smoothstep(.57-w*.23,.76-w*.23,m.r*.79+grain.r*.21-rubber*.04)*w;
	float wetness=clamp(w*.79+puddle*.69,0.,1.);
	color*=1.-wetness*.53;
	vec3 sun_p=wp+sun_dir*((858.-wp.y)/max(.18,sun_dir.y));
	float shad=texture(cloud_field,(sun_p+vec3(wind_time*5.,0.,wind_time*1.35))*vec3(.00028,.00050,.00028)).r;
	color*=1.-.24*smoothstep(.59,.87,shad)*(1.-rain);
	color*=1.-(1.-tunnel)*.32;
	ALBEDO=color;
	ROUGHNESS=clamp(mix(rough*.95-.05*paint,.252-.15*puddle,wetness)-rubber*.036,.064,.94);
	SPECULAR=.26+.234*wetness;
	vec2 micro=n.xy-.5;
	float ripple=rain*tunnel;
	if(ripple>.01){
		vec2 uvp=wp.xz*.87;
		micro+=((texture(wave,uvp+vec2(TIME*.105,TIME*.016)).xy-.5)*.37+
			(texture(wave,uvp.yx*1.43-vec2(TIME*.124,TIME*.15)).yx-.5)*.22)*ripple;
	}
	float groove=sin(s*42.)*curb*.06+joint*.075*sin(s*36.);
	NORMAL_MAP=vec3(.5+micro*mix(.81,.133,wetness)+vec2(0.,groove),n.z);
	NORMAL_MAP_DEPTH=.84;
	CLEARCOAT=wetness*wetness*.42;
	CLEARCOAT_ROUGHNESS=.21+.45*(1.-wetness);
}
