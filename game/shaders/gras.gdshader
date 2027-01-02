shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Blades beside the road. Every clump of a tile is placed in the vertex stage:
// s along the track and a distance from its edge, looked up in two small maps.
#include "res://shaders/wiese.gdshaderinc"
uniform sampler2D centers : filter_nearest, repeat_disable;
uniform sampler2D rights : filter_nearest, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
uniform int rows=1;
uniform float cell=2.;
uniform float start_x=0.;
uniform float reach=60.;
uniform float wind_time=0.;
uniform vec2 wind=vec2(1.,.3);
uniform float wet=0.;
uniform vec3 eye=vec3(0.);
instance uniform float start=0.;
varying vec3 tone;
varying float tip;
vec4 two(sampler2D t,int col,float r){
	int i=int(floor(r));
	return mix(texelFetch(t,ivec2(col,((i%rows)+rows)%rows),0),texelFetch(t,ivec2(col,((i+1)%rows+rows)%rows),0),fract(r));
}
void vertex(){
	// INSTANCE_CUSTOM: s in the tile, signed 0..1 column, random, size
	float side=INSTANCE_CUSTOM.y<0.?0.:1.;
	float u=abs(INSTANCE_CUSTOM.y);
	float r=(start+INSTANCE_CUSTOM.x)/cell;
	vec4 c=two(centers,0,r);
	vec3 right=two(rights,0,r).xyz;
	float hw=two(rights,0,r).w;
	float q=u*23.;
	int k=int(floor(q));
	int base=int(side)*24;
	vec2 g=mix(two(ground,base+k,r).xy,two(ground,base+min(k+1,23),r).xy,fract(q));
	float x=(hw+start_x+.05+2.6*u+13.4*u*u)*(side*2.-1.);
	vec3 up=vec3(0.,1.,0.);
	vec3 root=c.xyz+right*x+up*g.x;
	float dist=distance(root,eye);
	float shrink=(1.-smoothstep(reach*.55,reach,dist))*smoothstep(.25+.5*INSTANCE_CUSTOM.z,.45+.5*INSTANCE_CUSTOM.z,g.y);
	float a=.67*textureLod(pattern,root.xz*.013,0.).r+.33*textureLod(pattern,root.xz*.00135,0.).r;
	float b=textureLod(pattern,root.xz*.00135,0.).r;
	// The strip next to the road is mown, further out the grass stands higher.
	float tall=mix(.085,.25,smoothstep(.16,.5,u))*(.7+.75*a)*INSTANCE_CUSTOM.w;
	float ang=INSTANCE_CUSTOM.z*43.;
	mat2 spin=mat2(vec2(cos(ang),sin(ang)),vec2(-sin(ang),cos(ang)));
	vec3 v=VERTEX;
	tip=v.y;
	float spread=mix(.75,1.25,INSTANCE_CUSTOM.w*.5);
	v.xz=spin*v.xz*spread*max(shrink,.001);
	v.y*=tall*shrink;
	float gust=sin(wind_time*1.7+root.x*.31+root.z*.23)+.5*sin(wind_time*4.1+root.x*1.3+INSTANCE_CUSTOM.z*9.);
	v.xz+=wind*(.05+.035*gust)*tip*tip*tall*4.*.35;
	VERTEX=root+v-up*.012;
	NORMAL=normalize(mix(up,normalize(vec3(v.x,.15,v.z)),.28));
	vec3 near=textureLod(meadow,root.xz*.46,4.).rgb;
	tone=mix(near,textureLod(meadow,root.xz*.46,9.).rgb,.5)*meadow_tint(a,b)*1.12*(.86+.3*fract(INSTANCE_CUSTOM.z*7.3));
	tone=meadow_real(tone,root.xz);
	tone=mix(tone,tone*vec3(1.45,1.2,.8),step(.93,fract(INSTANCE_CUSTOM.z*3.7)));
}
void fragment(){
	ALBEDO=tone*mix(.55,1.5,tip)*(1.-.2*wet);
	ROUGHNESS=mix(.9,.6,wet);
	BACKLIGHT=tone*.35*tip;
	if(!FRONT_FACING)NORMAL=-NORMAL;
}
