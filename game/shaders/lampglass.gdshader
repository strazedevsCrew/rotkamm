shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_back, specular_schlick_ggx;
// Lamp cover: see-through when looked at straight, a mirror at a shallow angle.
uniform vec4 tint : source_color=vec4(.6,.04,.06,1.);
uniform float density:hint_range(0.,1.)=.45;
void fragment(){
	float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.2);
	float a=mix(density,min(.9,density+.34),edge);
	ALBEDO=tint.rgb*a;
	ALPHA=a;
	METALLIC=0.;
	ROUGHNESS=.035;
	SPECULAR=.72;
}
