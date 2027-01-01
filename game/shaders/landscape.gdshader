shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D rock : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D meadow : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D meadow_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pattern : filter_linear_mipmap,repeat_enable;
uniform sampler3D cloud_field : filter_linear,repeat_enable;
uniform vec3 sun_dir;
uniform float wind_time=0.;
uniform float wet=0.;
uniform bool ring=false;
varying vec3 wp;
varying vec3 wn;

void vertex(){
	wp=VERTEX;
	wn=normalize(NORMAL);
}
void fragment(){
	vec3 n=normalize(wn);
	float cliff=1.-n.y;
	vec3 q=abs(n);
	q=q*q*q*q;
	q/=q.x+q.y+q.z;
	float dist=length(VERTEX);
	vec2 uv=wp.xz;
	vec3 p=wp*.038;
	vec3 g=texture(meadow,uv*.243).rgb;
	vec3 d=texture(pattern,uv*.013).rgb;
	vec3 macro=texture(pattern,uv*.00135).rgb;
	float mixval=.67*d.r+.33*macro.r;
	vec3 granite=texture(rock,p.xz).rgb*q.y+texture(rock,p.zy).rgb*q.x+texture(rock,p.xy).rgb*q.z;
	float strata=texture(pattern,p.xy*vec2(.143,.47)).r*.9+texture(pattern,p.zy*.17).r*.52;
	granite*=.43+.59*strata+.21*d.g;
	vec3 grass=mix(g*vec3(.58,.75,.66),g*vec3(1.33,1.05,.68),smoothstep(.31,.72,mixval));
	grass*=.57+.77*d.r+.34*macro.g;
	grass=mix(grass,vec3(.034,.083,.045)*(.45+mixval),smoothstep(66.,391.,wp.y)*.87);
	float face=smoothstep(.138,.323,cliff+.36*(d.r-.42)+smoothstep(156.,246.,wp.y)*.29);
	vec3 m=mix(grass,granite,face);
	float snowline=smoothstep(175.,396.,wp.y+(.5-macro.r)*115.);
	float snow=smoothstep(.26,.705,snowline-1.42*cliff-.17*strata+.49*(d.g-.38));
	vec3 stone_high=granite*vec3(.62,.694,.847)*(.55+.83*macro.g);
	m=mix(m,stone_high,smoothstep(185.,263.,wp.y));
	m=mix(m,vec3(.80,.86,.92)*(.73+.24*d.r+.22*strata),snow);
	m=mix(granite*.873,m,smoothstep(.14,3.8,wp.y));
	if(ring){
		float canopy=COLOR.r;
		float urban=COLOR.g;
		float albedo=COLOR.b;
		grass=g*mix(vec3(.748,.926,.78),vec3(1.17,1.08,.61),smoothstep(.27,.58,mixval));
		grass*=.49+.71*d.r+.2*macro.g+.24*albedo;
		grass=mix(grass,vec3(.026,.05,.019)*(.61+mixval),min(1.,canopy*1.038));
		vec3 pave=mix(vec3(.166,.161,.147),vec3(.089,.091,.086),d.r)*(.87+.36*d.g);
		grass=mix(grass,pave,urban*(1.-.82*canopy));
		face=smoothstep(.22,.563,cliff+.34*(d.r-.483));
		m=mix(grass,granite*.71,face);
	}
	vec3 pos=wp+sun_dir*max(0.,(858.-wp.y)/max(.18,sun_dir.y));
	float shad=texture(cloud_field,(pos+vec3(wind_time*5.,0.,wind_time*1.35))*vec3(.00028,.00050,.00028)).r;
	m*=1.-.386*smoothstep(.52,.874,shad)*(1.-wet);
	m*=1.-wet*.21;
	ALBEDO=m;
	ROUGHNESS=mix(.904,.632,wet);
	SPECULAR=.221;
	if(dist<320.){
		vec3 tex_n=mix(texture(meadow_n,uv*.243).rgb,texture(rock_n,uv*.134+wp.y*.064).rgb,face);
		vec3 perturb=vec3(tex_n.x-.5,0.,tex_n.y-.5);
		NORMAL=normalize(NORMAL + (VIEW_MATRIX*vec4(perturb,0.)).xyz*.69*(1.-smoothstep(150.,320.,dist)));
	}
}
