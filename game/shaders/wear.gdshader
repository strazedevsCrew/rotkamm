shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform sampler2D abrasion : repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://shaders/metal_fold.gdshaderinc"
uniform vec4 main_hits=vec4(0.0);
uniform vec3 left_hits=vec3(0.);
uniform vec3 right_hits=vec3(0.);
varying vec3 model_pos;
void vertex(){
	VERTEX+=finish_fold(VERTEX);
	model_pos=VERTEX;
	VERTEX+=NORMAL*.00065;
}
void fragment(){
	vec3 p=model_pos;
	float a=abs(p.x);
	vec3 hit=mix(left_hits,right_hits,smoothstep(-.44,.44,p.x));
	float impact=max(hit.x*smoothstep(.86,1.99,-p.z),hit.z*smoothstep(1.05,1.94,p.z));
	impact=max(impact,hit.y*smoothstep(.62,.85,a)*(1.-smoothstep(.62,1.39,abs(p.z))));
	impact=max(impact,mix(main_hits.y,main_hits.x,step(0.,-p.z))*smoothstep(1.48,2.1,abs(p.z)));
	float point_mask=0.;
	for(int i=0;i<dent_count;i++){
		vec4 d=dents[i];
		if(d.w>.005){
			vec3 delta=p-d.xyz;
			float k=step(abs(d.z),1.87)*smoothstep(.525,.877,abs(d.x));
			vec3 shape=mix(vec3(.4,.226,.397),vec3(.307,.166,.749),k);
			float dist=length(delta/(shape*(.55+d.w*1.14)));
			point_mask=max(point_mask,(1.-smoothstep(.196,1.3,dist))*d.w);
		}
	}
	float upper=1.-smoothstep(.808,.932,p.y);
	float wing=smoothstep(1.725,2.1,p.z)*smoothstep(.89,1.,p.y);
	float corner=clamp(smoothstep(.36,.946,a)*.57+smoothstep(1.47,2.13,abs(p.z))*.36+.23,0.,1.);
	float sel=smoothstep(.71,.95,a)*(1.-smoothstep(1.79,2.06,abs(p.z)));
	vec2 xy=vec2(mix(p.x,p.z*sign(p.x),sel),p.y);
	xy+=vec2(.024*sin(15.*p.y),.035*sin(3.21*xy.x)+.013*sin(9.*xy.x));
	vec3 s=texture(abrasion,xy*vec2(.689,1.68)).rgb;
	float roughmix=.43*s.r+.24*s.g+.33*s.b;
	float exposed=clamp(impact*(.4+corner*.98),0.,1.);
	float band=1.-smoothstep(.17,.39,abs(p.y-.487));
	float amount=clamp((exposed*(upper*(.376+.433*band)+wing*.74)*.55+point_mask*.80)*.82,0.,1.);
	float fold=max(main_hits.z*smoothstep(.874,1.82,-p.z),main_hits.w*smoothstep(1.18,1.84,p.z));
	amount=max(amount,fold*.523*smoothstep(.414,.63,p.y)*(1.-smoothstep(.86,1.01,p.y)));
	float lines=smoothstep(.47,.81,s.b)*smoothstep(.18,.67,s.g+amount*.08);
	float core=smoothstep(.69,.85,.67*s.r+.33*s.g+amount*.177);
	float paint=clamp(.19+amount*1.36,0.,1.)*max(core,lines);
	float dirt=smoothstep(.293,.682,s.g+amount*.067)*(.113+.411*amount);
	float mask=clamp((paint*.991+dirt)*smoothstep(.073,.34,amount),0.,1.);
	vec3 base=mix(vec3(.021,.017,.015),vec3(.243,.259,.26),smoothstep(.14,.83,s.r));
	base=mix(base,vec3(.36,.38,.39),paint);
	if(mask<.014)discard;
	ALBEDO=base;
	METALLIC=paint*.685;
	ROUGHNESS=.394+.484*roughmix;
	// Scratches lie in the paint, they do not cover it like chalk.
	ALPHA=mask*.78;
}
