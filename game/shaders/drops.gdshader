shader_type canvas_item;
render_mode unshaded;
uniform sampler2D background : hint_screen_texture,filter_linear,repeat_disable;
uniform float amount=0.;
uniform float motion=0.;
float hash(vec2 p){
	return fract(sin(dot(p,vec2(134.7,342.5)))*42385.89);
}
vec3 drops(vec2 uv, float k,float t){
	vec2 id=floor(uv*k);
	vec2 q=fract(uv*k)-.5;
	float r=hash(id);
	float cycle=fract(r*9.3+t*(.15+.16*r));
	q.x-=.31*sin(r*66.+floor(r*9.3+t*(.15+.16*r))*3.1);
	q.y+=.21*cos(r*38.)-.74*pow(cycle,4.);
	float sz=.048+.091*r;
	q.y*=1.-.53*pow(cycle,3.);
	float d=length(q)/sz;
	float mask=(1.-smoothstep(.35,1.,d))*smoothstep(.04,.18,cycle)*(1.-smoothstep(.67,.96,cycle))*step(.69,r);
	return vec3(q*mask,mask);
}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 p=uv*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec3 d=drops(p,12.,TIME)+drops(p,24.,TIME*.85)*.61;
	// The car fills the middle. Round distortions on it would look like dents.
	float a=amount*smoothstep(.46,.74,length((uv-.5)*vec2(1.3,1.24)));
	vec2 shift=d.xy*.11*a;
	vec3 scene=textureLod(background,uv-shift,0.).rgb;
	scene+=vec3(.69,.85,1.)*max(0.,-d.y)*a;
	COLOR=vec4(scene,1.);
}
