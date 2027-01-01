shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float revs=0.;
uniform bool lc=false;
uniform bool cowl=false;
varying float lamp;
void vertex(){
	lamp=clamp(round(VERTEX.x/.00992857)+6.,0.,12.);
	if(lc) lamp=clamp(round((cowl?(VERTEX.x+.362)/.0156:VERTEX.x/.01))+(cowl?5.:4.),0.,cowl?10.:8.);
}
void fragment(){
	vec3 hue=lamp<8.?vec3(.066,1.,.181):(lamp<11.?vec3(1.,.634,.025):vec3(1.,.041,.014));
	float hot=step(.51+lamp*.035,revs);
	if(lc){
		float ratio=lamp/(cowl?10.:8.);
		hot=step(.816+.1605*ratio,revs);
		hue=ratio<.4?vec3(.016,1.,.09):(ratio<.8?vec3(1.,.645,.014):(ratio<.99?vec3(1.,.024,.024):vec3(.028,.198,1.)));
	}
	if(revs>(lc?.99:.961))hue=mix(vec3(.13,.006,.003),vec3(1.,.023,.008),step(.0,sin(TIME*44.)));
	ALBEDO=mix(hue*.049,hue*3.48,hot);
}
