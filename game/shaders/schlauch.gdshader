shader_type spatial;
// Air line. A straight tube (y from 0 to 1) is laid along a cubic curve.
render_mode cull_back;
instance uniform vec3 p0;
instance uniform vec3 p1;
instance uniform vec3 p2;
instance uniform vec3 p3;
uniform vec3 tint:source_color=vec3(.72,.16,.05);
uniform vec3 mark:source_color=vec3(.02,.025,.03);
varying float run;
vec3 at(float t){float u=1.-t;return u*u*u*p0+3.*u*u*t*p1+3.*u*t*t*p2+t*t*t*p3;}
void vertex(){
	float t=VERTEX.y;
	vec3 d=normalize(3.*(1.-t)*(1.-t)*(p1-p0)+6.*(1.-t)*t*(p2-p1)+3.*t*t*(p3-p2)+vec3(1e-5,0.,0.));
	vec3 a=normalize(cross(d,abs(d.x)<.8?vec3(1.,0.,0.):vec3(0.,0.,1.)));
	vec3 b=cross(d,a);
	VERTEX=at(t)+a*VERTEX.x+b*VERTEX.z;
	NORMAL=normalize(a*NORMAL.x+b*NORMAL.z);
	run=t*length(p3-p0);
}
void fragment(){
	float band=smoothstep(.46,.49,abs(fract(run*2.2)-.5));
	ALBEDO=mix(tint,mark,band);
	ROUGHNESS=.46;
	SPECULAR=.45;
}
