shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D crown: source_color,filter_linear_mipmap,repeat_disable;
void vertex(){
	// The second layer consists of three intersecting crown silhouettes.
	// Use a common upward normal for even lighting on all sides.
	NORMAL=vec3(.0,1.,.0);
}
void fragment(){
	vec4 leaf=texture(crown,UV);
	ALBEDO=leaf.rgb*COLOR.rgb*1.167;
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=.33;
	NORMAL=normalize((VIEW_MATRIX*vec4(.0,1.,.0,.0)).xyz);
	SPECULAR=.083;
	ROUGHNESS=.957;
}
