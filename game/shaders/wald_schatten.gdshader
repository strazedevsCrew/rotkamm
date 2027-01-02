shader_type spatial;
render_mode cull_disabled, unshaded, alpha_to_coverage;
#include "res://shaders/wald.gdshaderinc"
uniform sampler2D fern_c : source_color, filter_linear_mipmap, repeat_disable;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	abstand = distance(CAMERA_POSITION_WORLD, origin);
	VERTEX += brise(origin,0.,.39*pow(clamp(VERTEX.y/UV2.y,0.,1.),2.));
}
void fragment() {
	vec4 c = texture(fern_c, UV);
	ALBEDO = c.rgb * COLOR.rgb * (1.-.26*wet);
	ALPHA = deckung(c.a,FRAGCOORD.xy);
	ALPHA_SCISSOR_THRESHOLD = .5;
}