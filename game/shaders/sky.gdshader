shader_type sky;
render_mode use_half_res_pass;
uniform sampler3D cloud_field : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(-0.74,0.32,-0.59);
uniform float wet = 0.0;
uniform float wind_time = 0.0;
uniform int steps : hint_range(8,56) = 24;
uniform bool clouds = true;

float density(vec3 p) {
	float h = clamp((p.y - 660.0)/548.0,0.0,1.0);
	vec3 uv = (p+vec3(wind_time*5.0,0.,wind_time*1.35))*vec3(.00028,.00050,.00028);
	float shape = textureLod(cloud_field,uv,0.0).r;
	float details = textureLod(cloud_field,uv*3.1 + vec3(0.,0.,wind_time*.00055),0.0).r;
	float wisps = textureLod(cloud_field,uv*9.63 + vec3(wind_time*.0012,0.,0.),0.0).r;
	float edge = 0.36*abs(h-.42) + (1.-smoothstep(0.,.095,h))*.62 + smoothstep(.62,1.,h)*.31;
	return clamp((shape*.793+details*.154+wisps*.053 - mix(.539,.298,wet) - edge)*4.8,0.,1.);
}

vec4 clouds_ray(vec3 dir) {
	float sa = dot(dir,sun_dir);
	vec3 origin = vec3(POSITION.x,0.,POSITION.z);
	float first = 660./max(dir.y,.022);
	float length_ray = min(548./max(dir.y,.022),4300.);
	float step_len = length_ray/float(steps);
	vec3 start = origin+dir*(first+.4*step_len);
	vec3 c = vec3(0.);
	float tr = 1.;
	float phase = .105 + .34*pow(max(sa,0.),6.) + 1.15*pow(max(sa,0.),40.);
	for(int i=0;i<56;i++){
		if(i>=steps || tr<.02)break;
		vec3 pos = start+dir*float(i)*step_len;
		float rho = density(pos);
		if(rho>.003){
			float shad = density(pos+sun_dir*56.)*.85 + density(pos+sun_dir*153.)*.93 + density(pos+sun_dir*339.)*1.17;
			float light_path = exp(-2.3*shad);
			float height = smoothstep(653.,1120.,pos.y);
			vec3 ambient = mix(vec3(.29,.375,.515),vec3(.93,1.02,1.12),height);
			vec3 bouncing = vec3(.50,.28,.18)*exp(-shad*.54);
			vec3 direct = vec3(1.,.762,.433)*(1.22+phase*3.1)*light_path;
			vec3 sunlight = ambient+bouncing+direct;
			vec3 storm = mix(vec3(.105,.142,.209),vec3(.48,.55,.65),height) + vec3(.42,.43,.45)*light_path;
			float opacity = 1.-exp(-step_len*rho*.022);
			c += tr*opacity*mix(sunlight,storm,wet);
			tr *= 1.-opacity;
		}
	}
	float fade=smoothstep(.018,.138,dir.y);
	return vec4(c,1.-tr)*fade;
}
void sky(){
	vec3 dir=normalize(EYEDIR);
	float h=clamp(dir.y,0.,1.);
	float s=max(dot(dir,sun_dir),0.);
	if(AT_HALF_RES_PASS){
		vec4 cc=vec4(0.);
		if(clouds && h>.018 && !AT_CUBEMAP_PASS){
			cc=clouds_ray(dir);
		}
		COLOR=cc.rgb;
		ALPHA=cc.a;
	} else {
		vec3 dusk=mix(vec3(1.04,1.21,1.34),vec3(2.6,1.4,.666),s*s*s);
		vec3 air = mix(dusk, vec3(.073,.283,.597),pow(smoothstep(-.02,.475,h),.345));
		air = mix(air,vec3(.041,.125,.32),smoothstep(.42,.95,h));
		vec3 gray = mix(vec3(.648,.765,.891),vec3(.089,.136,.213),pow(h,.68));
		vec3 sky_color = mix(air,gray,wet);
		vec3 halo = vec3(1.,.616,.295) * (pow(s,9.)*.72+pow(s,120.)*.94+pow(s,900.)*2.6);
		sky_color += halo*(1.-wet);
		if(dir.y<0.) sky_color=mix(sky_color,vec3(.082,.097,.117),smoothstep(-.008,.26,-dir.y));
		if(!AT_CUBEMAP_PASS) {
			float disk=smoothstep(.99988,.999965,s);
			sky_color+=vec3(10.,7.53,4.52)*disk*(1.-wet);
			vec4 cloud=HALF_RES_COLOR;
			sky_color=sky_color*(1.-cloud.a)+cloud.rgb;
		} else {
			sky_color=mix(sky_color,vec3(.73,.78,.85),(.085+wet*.111)*h);
			sky_color+=vec3(4.,2.,.84)*pow(s,320.)*(1.-wet);
		}
		sky_color=mix(sky_color,vec3(.269,.336,.405),wet*(1.-smoothstep(.03,.24,h))*.61);
		COLOR=sky_color*mix(.51,.91,wet);
	}
}
