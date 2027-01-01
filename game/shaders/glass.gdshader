shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
uniform sampler2D cracks:repeat_disable,filter_linear_mipmap;
uniform int pane=0;
uniform vec2 damage=vec2(0.);
uniform float water=0.;
uniform float smoke=0.; // neutral dark tint of the road car
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
	vec3 p=local_pos;
	vec3 n=FRONT_FACING?NORMAL:-NORMAL;
	float facing=abs(dot(n,VIEW));
	float edge=pow(1.-clamp(facing,0.,1.),3.);
	float side=step(0.,p.x);
	float dent=mix(damage.x,damage.y,smoothstep(-.55,.55,p.x));
	vec2 st=vec2((abs(p.x)-.383)*1.24+.5,(p.y-1.011)*1.64+.5);
	if(pane==1){st=vec2((p.z+.142)*.758+.5,(p.y-1.022)*2.+.5);}
	if(pane==2){st=vec2(p.x*.813+.51,(p.y-1.028)*1.62+.51);}
	float line=texture(cracks,st).r;
	float secondary=texture(cracks,vec2(.9-st.y*.69,st.x*1.34+.121)).r;
	float crack=(line*smoothstep(.077,.622,dent)+secondary*smoothstep(.484,.987,dent));
	// Laminated glass stays clear between the cracks, with a little haze around the star.
	float star=1.-smoothstep(.05,.42,length(st-.5));
	float shatter=crack*1.1+smoothstep(.6,1.,dent)*.10*star;
	float a=clamp(.318+edge*.567+(pane==0?.015:.133)+shatter*.81+water*.074,.0,.978);
	a=min(a+smoke*(1.-a),.985);
	ALBEDO=mix(mix(vec3(.029,.061,.084),vec3(.010,.012,.014),step(.01,smoke)),vec3(.71,.828,.93),clamp(shatter,.0,1.));
	METALLIC=mix(.355,.12,step(.01,smoke));
	SPECULAR=.753;
	ROUGHNESS=.068+shatter*.323+water*.051;
	CLEARCOAT=.76;
	CLEARCOAT_ROUGHNESS=.066;
	ALPHA=a;
}

