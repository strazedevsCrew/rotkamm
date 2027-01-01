shader_type spatial;
render_mode cull_disabled,depth_draw_never;
// Share of a pixel that is covered by wires of half width w, one per unit.
// The exact area keeps the net calm at any distance, without cut out pixels.
float wires(float x,float w,float size){
	size=max(size,1e-4);
	vec2 at=x+vec2(.5,-.5)*size;
	vec2 sum=floor(at)*2.*w+clamp(fract(at)-.5+w,0.,2.*w);
	return clamp((sum.x-sum.y)/size,0.,1.);
}
void fragment(){
	float y=UV.x;
	float s=UV.y;
	float dist=length(VERTEX);
	vec2 net=vec2(s+y*.766,s-y*.766)*6.41;
	vec2 size=fwidth(net);
	// Real wire is thinner. Far away it gets some body, or the fence would vanish.
	float w=mix(.024,.05,smoothstep(9.,60.,dist));
	float mesh=1.-(1.-wires(net.x,w,size.x))*(1.-wires(net.y,w,size.y));
	mesh*=1.-.45*smoothstep(50.,190.,dist);
	float duct=abs(mod(y+.16,.745)-.3725)-.006;
	float bar=min(abs(y-4.204),abs(y-3.513))-.012;
	float grain=max(fwidth(y),1e-4);
	float solid=clamp(.5-min(duct,bar)/grain,0.,1.)*min(1.,.02/grain);
	ALBEDO=vec3(.096,.117,.123)*(.71+.415*smoothstep(1.48,3.8,y));
	ALPHA=1.-(1.-mesh)*(1.-solid);
	METALLIC=.46;
	ROUGHNESS=.477;
}
