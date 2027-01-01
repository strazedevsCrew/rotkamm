shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wave : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wet=0.;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 n=texture(wave,p.xz*.052+TIME*vec2(-.01,.028)).rg;
	n+=(texture(wave,p.zx*.104+TIME*vec2(-.033,.013)).gr-.5)*.49;
	ALBEDO=mix(vec3(.017,.168,.192),vec3(.016,.054,.084),wet);
	NORMAL_MAP=vec3(.5+(n-.5)*(.291+.31*wet),1.);
	ROUGHNESS=.166+wet*.13;
	SPECULAR=.73;
	METALLIC=.114;
}
