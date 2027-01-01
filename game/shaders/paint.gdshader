shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/metal_fold.gdshaderinc"
#include "res://shaders/beads.gdshaderinc"
uniform vec4 tint : source_color=vec4(.9,.1,.036,1.);
uniform sampler2D orange_peel : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float water:hint_range(0.,1.)=0.;
uniform float speed:hint_range(0.,1.)=0.;
varying vec3 model_pos;
varying vec3 orig;
void vertex(){
	orig=VERTEX;
	VERTEX+=finish_fold(VERTEX);
	model_pos=VERTEX;
}
void fragment(){
	vec3 p=model_pos;
	float scale=1.-smoothstep(4.,15.,-VERTEX.z);
	float nv=clamp(abs(dot(NORMAL,VIEW)),.0,1.);
	vec3 spray=texture(orange_peel,UV*.668).xyz;
	vec2 normal=spray.xy-.5;
	float coat_rough=.103;
	float dark=.0;
	float gloss=.0;
	vec3 droplets=vec3(0.);
	if(water>.015 && scale>.0){
		vec2 coords=orig.xz+orig.y*vec2(.71,.91);
		droplets=bead_layer(coords,water,speed)*scale*smoothstep(.016,.417,water);
		normal+=droplets.xy*1.13;
		coat_rough+=droplets.z*.087;
	}
	if(dent_count>0){
		vec3 dx=dFdx(p);
		vec3 dy=dFdy(p);
		vec3 face=normalize(cross(dx,dy));
		vec3 relief=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*face);
		float point=clamp(length(orig-p)*22.,0.,1.);
		NORMAL=normalize(mix(NORMAL,relief,.38*point));
		dark=point*.12;
		gloss=point*.16;
	}
	float grain=clamp((spray.r+spray.g-1.)*1.04,-.055,.055);
	float layer=pow(1.-nv,2.17);
	vec3 deep=tint.rgb*(.769+.181*nv+.054*water)+vec3(.0018);
	ALBEDO=deep*(1.-dark+grain*scale)+vec3(.0076,.01,.0127)*layer;
	// A solid black has no flakes, it lives from the reflection of the sky.
	float solid=1.-smoothstep(.0045,.0095,dot(tint.rgb,vec3(.33)));
	METALLIC=mix(.54+.038*nv,.0,solid);
	ROUGHNESS=mix(mix(.23,.09,solid),.144,water)+gloss+.037*droplets.z;
	SPECULAR=mix(.456,.74,solid);
	CLEARCOAT=.874+.117*water;
	CLEARCOAT_ROUGHNESS=coat_rough+.036*dark;
	NORMAL_MAP=vec3(.5+normal,1.);
	NORMAL_MAP_DEPTH=.171+.686*water;
}

