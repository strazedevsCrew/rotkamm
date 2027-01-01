// Small lens-like beads are resolved in model space at close range. At speed
// the slightly larger drops draw out in the direction of the slipstream.
float rk_hash(vec2 x){
	vec3 q=fract(vec3(x.xyx)*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
vec3 bead_layer(vec2 coords,float wetness,float speed){
	vec2 st=coords*vec2(67.,66.-16.*speed);
	vec2 id=floor(st);
	vec2 d=fract(st)-vec2(.227+.546*rk_hash(id+1.8),.227+.546*rk_hash(id+6.32));
	float h=rk_hash(id);
	float r=.084+.153*rk_hash(id*.415);
	float f=1.-smoothstep(r*.37,r,length(d));
	float valid=smoothstep(.82-wetness*.583,.965-wetness*.583,h);
	return vec3(d*(f*valid*1.63),f*valid);
}

