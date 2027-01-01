shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D fracture : repeat_disable,filter_linear_mipmap;
uniform float water=0.;
uniform float phase=0.;
uniform float elapsed=0.;
uniform float speed=0.;
uniform vec2 damage=vec2(0.);
uniform bool prototype=false;
uniform bool lc=false;
uniform bool road=false;
varying vec2 pane;
varying float az;
float h(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
vec3 drops(vec2 p,float k,float t){
	vec2 id=floor(p*k);
	float seed=h(id);
	float cycle=fract(seed*7.9+t*(.24+.24*seed));
	vec2 q=fract(p*k)-.5;
	q.x-=.26*cos(seed*74.);
	q.y+=.21*sin(seed*98.)+(.32-.84*speed)*pow(cycle,4.);
	q.y*=1.-.39*pow(cycle,3.);
	float r=.035+.116*seed;
	float z=length(q)/r;
	float vis=(1.-smoothstep(.76,1.05,z))*smoothstep(.01,.095,cycle)*(1.-smoothstep(.762,.98,cycle))*step(.42,seed);
	return vec3(q/r*vis,vis);
}
void vertex(){
	pane=vec2(VERTEX.x-.047, dot(VERTEX-vec3(.047,.782,-.968),vec3(0.,.47414,.88045)));
	az=0.;
	if(lc){
		pane=vec2(VERTEX.x+.04498,dot(VERTEX-vec3(-.04498,.85556,-.71588),vec3(0.,.425,.905)));
	}
	// Saloon: same pane coordinates as in build/eklasse/innen.py.
	if(road)pane=vec2(VERTEX.x,dot(VERTEX-vec3(0.,1.035,-1.03),vec3(0.,.47262,.88127)));
	if(prototype){
		float y=-VERTEX.z;
		float w=.526-.081*smoothstep(.22,.74,y)-.12*smoothstep(.72,.95,y)-.31*smoothstep(.95,1.15,y);
		pane=vec2(VERTEX.x,1.105-y+.409*(VERTEX.y-.682));
		float t=clamp((1.104-y)/.707,.001,1.16);
		float theta=asin(clamp(VERTEX.x/max(.09,w*.959),-.997,.997))*.63662;
		az=(theta+.043+.052*t)/max(.007,(1.-exp(-5.3*t))*(1.015-.287*t));
		az/=1.+min(1.,az*az)*.093;
	}
}
void fragment(){
	vec2 q=pane;
	float a=atan(q.y,q.x);
	float r=length(q);
	float reach=smoothstep(.122,.138,r)*(1.-smoothstep(.794,.82,r))*step(.052,a)*step(a,2.885);
	float pass=acos(1.-2.*clamp((a-.052)/2.833,0.,1.))/6.2831853;
	if(lc){
		// LC blade parks at the passenger edge. The factory linkage sweeps 95 degrees.
		float theta=atan(q.x,max(.0001,q.y));
		pass=acos(clamp((theta+.11345)/.829,-1.,1.))/6.2831853;
		reach=smoothstep(.094,.13,r)*(1.-smoothstep(.704,.728,r))*step(-.945,theta)*step(theta,.715);
	}
	if(prototype){
		pass=acos(-clamp(az,-1.,1.))/6.2831853;
		reach=smoothstep(.018,.083,q.y)*(1.-smoothstep(.97,1.,abs(az)))*(1.-smoothstep(.823,.87,q.y+.201*az*az));
	}
	float dt=min(fract(phase-pass),fract(phase+pass));
	float wet=water*mix(1.,.04+.934*smoothstep(.015,.515,dt),reach);
	if(road){
		// Two blades in step, 96 degrees each, both parked along the lower edge.
		wet=water;
		reach=0.;
		for(int i=0;i<2;i++){
			vec2 c=i==0?vec2(-.545,-.030):vec2(.045,-.045);
			vec2 e=i==0?vec2(.115,.715):vec2(.10,.660);
			vec2 w=pane-c;
			float g=atan(w.x,w.y);
			float turn=(1.50098-g)/1.67552;
			float d1=length(w);
			float in_reach=smoothstep(e.x-.01,e.x+.01,d1)*(1.-smoothstep(e.y-.01,e.y+.01,d1))*step(0.,turn)*step(turn,1.);
			float at=acos(1.-2.*clamp(turn,0.,1.))/6.2831853;
			float age=min(fract(phase-at),fract(phase+at));
			wet=min(wet,water*mix(1.,.04+.934*smoothstep(.015,.515,age),in_reach));
			if(in_reach>reach){reach=in_reach;dt=age;r=d1;}
		}
	}
	vec3 d=drops(q,30.,elapsed)+.691*drops(q+vec2(.13,.027),56.,elapsed*.872);
	float streak=pow(.5+.5*sin(r*961.+2.*sin(339.*r)),7.)*(1.-smoothstep(0.,.14,dt))*reach;
	vec2 pt=q+vec2(.047,0.);
	vec2 uv=vec2((abs(pt.x)-.539)*1.564+.5,(pt.y-.386)*1.61+.5);
	if(prototype)uv=vec2((abs(pt.x)-.24)*2.12+.5,(pt.y-.392)*1.61+.5);
	if(road)uv=vec2((abs(q.x)-.37)*1.5+.5,(q.y-.39)*1.5+.5);
	float dm=mix(damage.x,damage.y,step(0.,pt.x));
	float crack=texture(fracture,uv).r*smoothstep(.335,.81,dm);
	float shard=texture(fracture,uv+vec2(.003,.002)).r*smoothstep(.36,.86,dm);
	vec3 col=textureLod(scene,SCREEN_UV+wet*d.xy*.0096+vec2(.0016*shard),0.).rgb;
	col+=vec3(.53,.69,.8)*max(0.,d.y)*.45;
	col=mix(col,vec3(.009,.013,.024),shard*.52);
	col=mix(col,vec3(.89,.963,1.),clamp(crack,0.,1.));
	col+=vec3(.11,.145,.16)*streak;
	ALBEDO=col;
	ALPHA=clamp(wet*d.z+max(crack,shard)*1.5+water*streak*.32,0.,1.);
}
