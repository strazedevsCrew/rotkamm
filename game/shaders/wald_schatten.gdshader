shader_type spatial;
render_mode cull_disabled, unshaded;
#include "res://shaders/wald.gdshaderinc"
// Only shadows. Dense forest puts dozens of these cards on top of each other, so the
// fragment stage does nothing but the cut, and cards that face the sun edge-on are dropped.
uniform sampler2D fern_c : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sonne = vec3(.456,.568,-.778);
void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (abs(n.y)<.2 && abs(dot(normalize(n.xz),normalize(sonne.xz)))<.5) VERTEX = vec3(0.);
	else VERTEX += brise(MODEL_MATRIX[3].xyz,0.,.39*pow(clamp(VERTEX.y/UV2.y,0.,1.),2.));
}
void fragment() {
	if (texture(fern_c,UV).a<.42) discard;
}
