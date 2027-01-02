shader_type spatial;
render_mode cull_disabled, diffuse_lambert, alpha_to_coverage;
#include "res://shaders/wald.gdshaderinc"
#include "res://shaders/waldlicht.gdshaderinc"
varying vec2 licht;

uniform sampler2D zweig_c : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D zweig_n : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 huelle;
// The shadow of a tree comes from flat cards through its own axis. Without care they cut the
// crown into a light and a dark half with a hard round border.
uniform vec3 sonne = vec3(.456,.568,-.778);
varying float vor;
varying float tiefe;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	abstand = distance(CAMERA_POSITION_WORLD, origin);
	// No COLOR_0 in GLB. COLOR remains exclusively available for MultiMesh tint.
	VERTEX += brise(origin, floor(UV2.y), fract(UV2.y));
	if (verborgen()) VERTEX = vec3(0.);
	huelle = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Look for shadows from the sunny side of the own cards. Depth in the crown replaces them.
	vec2 hin = normalize(sonne.xz);
	vec2 rel = (MODEL_MATRIX * vec4(VERTEX,1.)).xz - origin.xz;
	float laengs = dot(rel,hin);
	float quer = abs(dot(rel,vec2(-hin.y,hin.x)));
	vor = max(0.,.7 + 1.15*quer - laengs)/length(normalize(sonne).xz);
	tiefe = smoothstep(1.,-5.,laengs);
	// Under a closed roof of crowns only the tops see the sky.
	vec3 offen = wood_light(origin.xz);
	float hoch = (MODEL_MATRIX * vec4(VERTEX,1.)).y - origin.y;
	licht = vec2(mix(mix(.34,1.,offen.r),1.,smoothstep(1.,15.,hoch)),offen.b);
}

void fragment() {
	bool holz = UV.y > .9;
	vec2 st = holz ? vec2(UV.x, .754 + .242 * fract(-UV.y)) : UV;
	vec2 scale = holz ? vec2(1.,-.242) : vec2(1.);
	vec2 dx = dFdx(UV)*scale, dy = dFdy(UV)*scale;
	// Very oblique cutouts collapse into streaks. Fade only those edge-on
	// fragments and avoid pulling neighbouring tiles into the footprint.
	vec3 plane = cross(dFdx(VERTEX),dFdy(VERTEX));
	float angle = abs(dot(plane,VIEW))/max(length(plane),1.e-10);
	float w = max(length(dx),length(dy));
	float guard = holz ? 1. : min(1.,.026/max(w,.00001));
	dx *= guard;
	dy *= guard;
	vec4 c = textureGrad(zweig_c, st, dx, dy);
	c.a *= smoothstep(.015,.205,angle);
	vec3 detail = textureGrad(zweig_n, st, dx, dy).rgb;
	vec3 n = normalize(huelle);
	vec3 t = normalize(cross(n, abs(n.y) < .99 ? vec3(0.,1.,0.) : vec3(1.,0.,0.)));
	vec2 relief = (detail.xy*2.-1.)*(holz ? .68 : .83);
	n = normalize(n + relief.x*t + relief.y*cross(t,n));
	vec3 farbe = c.rgb * COLOR.rgb * UV2.x * (1.-.26*wet);
	if (!holz) {
		farbe = mix(farbe,vec3(dot(farbe,vec3(.23,.66,.11))),.105);
		farbe *= vec3(.90,.94,1.05);
	}
	NORMAL = mat3(VIEW_MATRIX)*n;
	farbe *= far_shade(licht.y,abstand,wet);
	farbe *= 1.-.42*tiefe*(1.-wet);
	LIGHT_VERTEX = VERTEX + mat3(VIEW_MATRIX)*normalize(sonne)*vor;
	ALBEDO = farbe;
	AO = licht.x;
	BACKLIGHT = holz ? vec3(0.) : farbe * detail.b * vec3(.51,.63,.36);
	ROUGHNESS = mix(.87,.49,wet);
	SPECULAR = mix(.11,.26,wet);
	ALPHA = deckung(holz ? 1. : c.a, FRAGCOORD.xy);
	ALPHA_SCISSOR_THRESHOLD = .5;
}