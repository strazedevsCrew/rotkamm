shader_type spatial;
// Stamped 2/2 twill, with a second specular lobe from the clear resin.
// Tangent-space mapping makes the highlights follow the rotating yoke.
uniform sampler2D tow : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float density=1.0;
uniform float sheen=1.0;
void fragment() {
	vec2 st=UV*density;
	vec3 thread=texture(tow,st).rgb;
	vec3 tangent_normal=texture(relief,st).rgb;
	vec3 ray=normalize(VIEW);
	vec2 axes=vec2(dot(TANGENT,ray),dot(BINORMAL,ray));
	float fibre=smoothstep(.003,.018,thread.g);
	// Match the 40-tow map. Fade the diagonal sheen before the weave
	// gets smaller than a pixel, also on the angled switch console.
	float band=10.0*(st.x+st.y);
	float resolved=1.0-smoothstep(.15,.43,fwidth(band));
	float crossing=sin(6.2831853*band)*resolved;
	float satin=0.86+0.29*(axes.x*axes.x-axes.y*axes.y)*(fibre*2.0-1.0);
	vec3 yarn=max(vec3(.0028),thread*1.94-vec3(.004))*satin*sheen*(1.0+.54*crossing);
	ALBEDO=yarn;
	NORMAL_MAP=tangent_normal;
	NORMAL_MAP_DEPTH=.205;
	ROUGHNESS=mix(.45,.325,fibre)-.042*crossing;
	METALLIC=.28;
	SPECULAR=.33;
	CLEARCOAT=.35;
	CLEARCOAT_ROUGHNESS=.27;
	EMISSION=yarn*.18;
}
