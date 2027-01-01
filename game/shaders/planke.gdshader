shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D dirt : filter_linear_mipmap,repeat_enable;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float h=UV.x;
	float s=UV.y;
	vec3 noise=texture(dirt,vec2(s*.061,h*.79)).rgb;
	float dirt2=texture(dirt,vec2(s*.77,h*3.4)).r;
	float seam=1.-smoothstep(.005,.021,abs(mod(s,4.)-2.));
	float line=1.-smoothstep(.011,.026,abs(mod(h-.101,.248)-.124));
	vec3 zinc=vec3(.443,.461,.483)*(.674+.4*noise.r+.22*dirt2);
	float paint=0.;
	if(abs(s)<97. || abs(s-240.)<45. || abs(s-7748.)<96. || abs(s-12096.)<84. || abs(s-14268.)<81. || abs(s-16910.)<55. || abs(s-20549.)<73.)paint=1.;
	vec3 painted=mix(vec3(.681,.708,.676),vec3(.577,.02,.014),step(.5,fract(s*.129)));
	painted*=.65+.6*noise.g;
	float bolt=length(vec2(mod(s+1.,2.)-1.,mod(h+.011,.247)-.123));
	float brad=1.-smoothstep(.007,.021,bolt);
	vec3 m=mix(zinc,painted,paint*(.71+.28*noise.g));
	m*=.78+.22*smoothstep(.15,.83,h);
	m*=1.-.24*seam-.071*line+.12*brad;
	ALBEDO=m;
	METALLIC=mix(.664,.19,paint);
	ROUGHNESS=.374+.18*noise.b+.056*dirt2;
	SPECULAR=.38;
}
