shader_type spatial;
render_mode cull_disabled, diffuse_lambert, alpha_to_coverage, skip_vertex_transform;
#include "res://shaders/wald.gdshaderinc"
#include "res://shaders/waldlicht.gdshaderinc"
varying flat vec2 licht;
uniform sampler2D fern_c : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fern_n : filter_linear_mipmap, repeat_disable;
varying flat vec3 ansicht;
varying flat vec3 sicht;
varying flat vec3 rechts;
varying flat float feld;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	abstand = distance(CAMERA_POSITION_WORLD, origin);
	// One mesh for all species: INSTANCE_CUSTOM holds atlas field, height and card width.
	bool gemeinsam = INSTANCE_CUSTOM.w > .5;
	feld = gemeinsam ? INSTANCE_CUSTOM.x : UV2.x;
	float hoehe = gemeinsam ? INSTANCE_CUSTOM.y : UV2.y;
	vec3 center = origin + MODEL_MATRIX[1].xyz * (.5 * hoehe);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - center);
	vec3 local = normalize(to_eye * mat3(normalize(MODEL_MATRIX[0].xyz),
		normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz)));
	float az = fract(atan(local.x,local.z) / TAU + 1.) * 8.;
	ansicht = vec3(floor(az), smoothstep(.0,1.,fract(az)), smoothstep(.19,.81,local.y));
	vec3 right = normalize(cross(vec3(0.,1.,0.),to_eye)+vec3(.000001,0.,0.));
	vec3 up = cross(to_eye,right);
	float side = gemeinsam ? INSTANCE_CUSTOM.z : 2.*abs(VERTEX.x);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world = center + side * (right*(UV.x-.5)*sx + up*(.5-UV.y)*mix(sy,sx,ansicht.z));
	world += brise(origin,0.,.39*pow(1.-UV.y,2.));
	// View space directly: light, shadow and fog need the real place of the card.
	VERTEX = verborgen() ? vec3(0.,0.,9.) : (VIEW_MATRIX*vec4(world,1.)).xyz;
	NORMAL = (VIEW_MATRIX*vec4(to_eye,0.)).xyz;
	vec3 offen = wood_light(origin.xz);
	licht = vec2(mix(.34,1.,offen.r),offen.b);
	sicht = to_eye;
	rechts = right;
}

void fragment() {
	float x = round(feld);
	vec2 at = (vec2(8.+408.*x,8.) + UV*400.)/4096.;
	vec2 a = at + vec2(0.,ansicht.x*408./4096.);
	vec2 b = at + vec2(0.,mod(ansicht.x+1.,8.)*408./4096.);
	vec2 c = at + vec2(0.,8.*408./4096.);
	vec4 ca = texture(fern_c,a);
	vec4 cb = texture(fern_c,b);
	vec4 cc = texture(fern_c,c);
	vec3 weights = vec3((1.-ansicht.y)*(1.-ansicht.z),ansicht.y*(1.-ansicht.z),ansicht.z)
		* vec3(ca.a,cb.a,cc.a);
	float opacity = dot(weights,vec3(1.));
	weights /= max(opacity,.0001);
	vec3 farbe = mat3(ca.rgb,cb.rgb,cc.rgb)*weights * COLOR.rgb * (1.-.26*wet);
	vec3 nor = mat3(texture(fern_n,a).rgb,texture(fern_n,b).rgb,texture(fern_n,c).rgb)*weights*2.-1.;
	NORMAL = normalize(mat3(VIEW_MATRIX)*mat3(rechts,cross(sicht,rechts),sicht)*nor);
	farbe *= far_shade(licht.y,abstand,wet);
	ALBEDO = farbe;
	AO = mix(1.,licht.x,smoothstep(.35,1.,UV.y)*(1.-ansicht.z));
	BACKLIGHT = farbe * (x < 3.5 ? .18 : .35);
	ROUGHNESS = mix(.87,.49,wet);
	SPECULAR = mix(.11,.26,wet);
	// Compensate for the second silhouette filter on magnified cutouts.
	float lod = length(fwidth(UV)*400.);
	float korrektur = (x < 3.5 ? .082 : .034) * (1.-smoothstep(.5,2.4,lod));
	ALPHA = deckung(opacity-korrektur,FRAGCOORD.xy);
	ALPHA_SCISSOR_THRESHOLD = .5;
}