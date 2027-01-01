shader_type spatial;
render_mode cull_disabled,depth_draw_opaque;
void fragment(){
	float y=UV.x;
	float s=UV.y;
	float dist=length(VERTEX);
	vec2 net=vec2(s+y*.766,s-y*.766)*6.41;
	vec2 line=abs(fract(net)-.5);
	float d=min(line.x,line.y);
	float duct=abs(mod(y+.16,.745)-.3725);
	float bar=min(abs(y-4.204),abs(y-3.513));
	float width=max(.021,.00157*dist);
	if(min(bar-.012,duct-.006)>0. && (d>width || dist>68.))discard;
	ALBEDO=vec3(.096,.117,.123)*(.71+.415*smoothstep(1.48,3.8,y));
	METALLIC=.46;
	ROUGHNESS=.477;
}
