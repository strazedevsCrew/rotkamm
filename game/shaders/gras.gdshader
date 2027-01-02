shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Blades beside the road. Every clump of a tile is placed in the vertex stage:
// s along the track and a distance from its edge, looked up in two small maps.
#include "res://shaders/boden.gdshaderinc"
#include "res://shaders/wiese.gdshaderinc"
#include "res://shaders/waldlicht.gdshaderinc"
varying float himmel;
uniform sampler2D centers : filter_nearest, repeat_disable;
uniform sampler2D rights : filter_nearest, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
uniform int rows=1;
uniform float cell=2.;
uniform float start_x=0.;
uniform float reach=60.;
uniform float total=1.;
uniform float wind_time=0.;
uniform vec2 wind=vec2(1.,.3);
uniform float wet=0.;
uniform vec3 eye=vec3(0.);
instance uniform float start=0.;
varying vec3 tone;
varying float tip;
varying vec3 head;
vec4 two(sampler2D t,int col,float r){
	int i=int(floor(r));
	return mix(texelFetch(t,ivec2(col,((i%rows)+rows)%rows),0),texelFetch(t,ivec2(col,((i+1)%rows+rows)%rows),0),fract(r));
}
void vertex(){
	// INSTANCE_CUSTOM: s in the tile, signed 0..1 column, random, size
	float side=INSTANCE_CUSTOM.y<0.?0.:1.;
	float u=abs(INSTANCE_CUSTOM.y);
	float z=INSTANCE_CUSTOM.z;
	float r=(start+INSTANCE_CUSTOM.x)/cell;
	vec4 c=two(centers,0,r);
	vec4 right=two(rights,0,r);
	float q=u*39.;
	int k=int(floor(q));
	int base=int(side)*40;
	vec2 g=mix(two(ground,base+k,r).xy,two(ground,base+min(k+1,39),r).xy,fract(q));
	float out_=.05+2.6*u+33.*u*u;
	float x=(right.w+start_x+out_)*(side*2.-1.);
	vec3 up=vec3(0.,1.,0.);
	vec3 root=c.xyz+right.xyz*x+up*g.x;
	float dist=distance(root,eye);
	// Late clumps of the list leave first. What stays grows wider and covers the same ground.
	float rank=float(INSTANCE_ID)/total;
	float last=reach*(rank<.14?1.:(rank<.36?mix(.48,.40,(rank-.14)/.22):mix(.20,.12,(rank-.36)/.64)));
	float shrink=(1.-smoothstep(last*.62,last,dist))*smoothstep(.25+.5*z,.45+.5*z,g.y);
	vec3 d=textureLod(pattern,root.xz*.013,0.).rgb;
	float b=textureLod(pattern,root.xz*.00135,0.).r;
	float a=.67*d.r+.33*b;
	// The strip next to the road is mown, behind the rails the meadow stands high.
	vec2 rails=two(centers,1,r).xy;
	float wild=smoothstep(.5,2.6,abs(x)-(side>.5?rails.y:rails.x)+1.4*(d.g-.5));
	float tall=mix(.070,.27,wild)*(.55+1.0*a)*INSTANCE_CUSTOM.w;
	float ang=z*43.;
	mat2 spin=mat2(vec2(cos(ang),sin(ang)),vec2(-sin(ang),cos(ang)));
	vec3 v=VERTEX;
	tip=clamp(v.y,0.,1.);
	float kind=fract(z*91.7);
	float stalk=COLOR.g*step(.72,kind)*wild;
	float there=mix(1.,stalk,COLOR.g);
	float wide=1.+dist*mix(.030,.016,COLOR.g);
	v.xz=spin*v.xz*mix(1.,1.7,wild)*mix(1.,wide,.75);
	v.y*=tall*mix(1.,1.25,COLOR.g);
	v*=shrink*there;
	float gust=sin(wind_time*1.7+root.x*.31+root.z*.23)+.5*sin(wind_time*4.1+root.x*1.3+z*9.);
	v.xz+=wind*(.05+.035*gust)*tip*tip*tall*1.6*shrink;
	VERTEX=root+v-up*.012;
	NORMAL=normalize(mix(up,normalize(vec3(v.x,.15,v.z)),.34));
	himmel=wood_light(root.xz).r;
	vec3 base_=meadow_tone(root.xz,a,b);
	tone=base_*(.72+.62*COLOR.r);
	// Every clump has some old, straw coloured blades; dry patches have more of them.
	float straw=step(1.-mix(.06,.34,smoothstep(.45,.8,b+.3*(d.b-.5))),fract(COLOR.r*7.3+z*3.7));
	tone=mix(tone,vec3(.190,.165,.072)*(.7+.6*COLOR.r),straw*.8);
	// Seed heads, some white and yellow flowers in groups.
	float bloom=step(.66,d.b+.10*(fract(z*17.3)-.5))*step(.45,fract(z*31.9));
	head=mix(vec3(.175,.140,.075),mix(vec3(.42,.41,.36),vec3(.46,.32,.03),step(.5,fract(z*5.1+d.g))),bloom);
	tone=mix(tone,head,COLOR.b);
}
void fragment(){
	ALBEDO=tone*mix(.36,1.28,smoothstep(0.,.8,tip))*(1.-.2*wet);
	AO=himmel;
	ROUGHNESS=mix(.82,.5,wet);
	SPECULAR=mix(.10,.4,wet);
	BACKLIGHT=tone*.55*tip;
	if(!FRONT_FACING)NORMAL=-NORMAL;
}
