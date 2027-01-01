shader_type spatial;
render_mode cull_disabled;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
varying vec3 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec3 material=COLOR.rgb;
	float wall=COLOR.a;
	vec3 q=texture(variation,UV*vec2(.165,.228)).rgb;
	float aa=max(.008,length(fwidth(UV))*.47);
	vec2 grid=UV*vec2(.335,.34);
	vec2 f=abs(fract(grid-vec2(.0,.053))-.5);
	float glass=(1.-smoothstep(.238-aa*.32,.24+aa*.32,max(f.x,f.y)))*wall;
	float sash=1.-smoothstep(.006,.018+.22*aa,min(f.x,f.y));
	float light=texture(variation,floor(grid)*.235+point.xz*.0005).r;
	vec3 base=material*(.806+.39*q.g);
	base*=mix(1.,.61+.39*smoothstep(-.1,2.,UV.y),wall);
	float tiles=smoothstep(.012,.036,abs(fract(UV.y*4.06)-.5));
	base*=1.-(1.-wall)*.117*(1.-tiles);
	vec3 pane=mix(vec3(.027,.049,.063),vec3(.169,.243,.29),light);
	pane=mix(pane,vec3(.476,.505,.527),sash*.541);
	glass*=1.-smoothstep(.6,2.,aa);
	ALBEDO=mix(base,pane,glass);
	METALLIC=mix(.072,.426,glass);
	ROUGHNESS=mix(.89,.227,glass);
}
